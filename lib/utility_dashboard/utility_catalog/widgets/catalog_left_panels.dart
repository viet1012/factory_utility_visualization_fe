import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../catalog_view_models.dart';

/// Cot dieu huong DUY NHAT cua Signal monitor (gop 2 cot cu "SCADA / Box
/// tree" + "Device list"):
///
///   ▾ A1                         2 boxes
///     ▸ DB-03          ●  2 dev
///     ▾ DB-P1          ●  2 dev      <- box dang chon mo ra danh sach device
///         DP-P1_ES35-SW     3/3  ●   <- device dang chon
///         DP-P1_MFM384    22/22  ●
///
/// - Bam box: chon box (tu chon device dau tien nhu truoc).
/// - Bam device: mo bang signal cua device.
/// - SCADA co box loi: hien so cam ngay tren dong SCADA (khong can mo).
class CatalogNavigatorPanel extends StatefulWidget {
  final List<CatalogTreeGroup> groups;
  final String? selectedTreeKey;
  final String? selectedDeviceKey;

  /// Dang loc (search / filter): ghi "matching" o tieu de.
  final bool filtered;

  final ValueChanged<String> onBoxSelected;
  final void Function(String treeKey, String deviceKey) onDeviceSelected;

  const CatalogNavigatorPanel({
    super.key,
    required this.groups,
    required this.selectedTreeKey,
    required this.selectedDeviceKey,
    required this.filtered,
    required this.onBoxSelected,
    required this.onDeviceSelected,
  });

  @override
  State<CatalogNavigatorPanel> createState() => _CatalogNavigatorPanelState();
}

class _CatalogNavigatorPanelState extends State<CatalogNavigatorPanel> {
  /// SCADA dang thu gon (mac dinh: mo het).
  final Set<String> _collapsed = {};

  /// Chi hien box co signal cu (de xu ly nhanh).
  bool _issuesOnly = false;

  /// Gan vao dong device dang chon: tu cuon toi khi doi bang ↑ ↓.
  final GlobalKey _selectedRowKey = GlobalKey();

  @override
  void didUpdateWidget(covariant CatalogNavigatorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDeviceKey == widget.selectedDeviceKey) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _selectedRowKey.currentContext;
      if (ctx == null || !mounted) return;
      // Chi cuon khi dong nam ngoai vung nhin (2 lenh deu no-op neu da thay).
      const duration = Duration(milliseconds: 180);
      Scrollable.ensureVisible(
        ctx,
        duration: duration,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        ctx,
        duration: duration,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final issueCount = widget.groups.where((g) => g.staleDeviceCount > 0).length;
    // Het box loi thi tu tat che do "chi loi" (khong de danh sach trong).
    final issuesOnly = _issuesOnly && issueCount > 0;

    final scadaGroups = <String, List<CatalogTreeGroup>>{};
    for (final group in widget.groups) {
      if (issuesOnly && group.staleDeviceCount == 0) continue;
      scadaGroups.putIfAbsent(group.scadaId, () => []).add(group);
    }

    final deviceCount = widget.groups.fold<int>(0, (n, g) => n + g.deviceCount);
    final issueBoxes = issueCount;

    return Container(
      color: Ucs.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Ucs.border)),
            ),
            child: Row(
              children: [
                Text(
                  widget.filtered ? 'MATCHING DEVICES' : 'DEVICES',
                  style: Ucs.t11(w: FontWeight.w600).copyWith(letterSpacing: .6),
                ),
                const SizedBox(width: 8),
                Text('$deviceCount', style: Ucs.t13(w: FontWeight.w600)),
                const Spacer(),
                // Bam: chi hien box co signal cu; bam lai: hien tat ca.
                if (issueBoxes > 0)
                  Tooltip(
                    message: issuesOnly
                        ? 'Show all boxes'
                        : 'Show only the $issueBoxes box(es) with stale signals',
                    child: InkWell(
                      onTap: () => setState(() => _issuesOnly = !_issuesOnly),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: issuesOnly ? Ucs.warn.withValues(alpha: .16) : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Ucs.warn.withValues(alpha: issuesOnly ? .6 : .3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.warning_amber_rounded, size: 13, color: Ucs.warn),
                            const SizedBox(width: 4),
                            Text(
                              issuesOnly ? 'Issues $issueBoxes' : '$issueBoxes',
                              style: Ucs.t11(color: Ucs.warn, w: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (scadaGroups.length > 1) ...[
                  const SizedBox(width: 6),
                  _IconAction(
                    tooltip: _collapsed.length == scadaGroups.length ? 'Expand all' : 'Collapse all',
                    icon: _collapsed.length == scadaGroups.length
                        ? Icons.unfold_more_rounded
                        : Icons.unfold_less_rounded,
                    onTap: () => setState(() {
                      if (_collapsed.length == scadaGroups.length) {
                        _collapsed.clear();
                      } else {
                        _collapsed.addAll(scadaGroups.keys);
                      }
                    }),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: widget.groups.isEmpty
                ? Center(
                    child: Text(
                      widget.filtered ? 'No device matches' : 'No devices',
                      style: Ucs.t13(color: Ucs.muted),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
                    children: [
                      for (final entry in scadaGroups.entries) ...[
                        _ScadaRow(
                          name: entry.key,
                          boxes: entry.value,
                          collapsed: _collapsed.contains(entry.key),
                          onTap: () => setState(() {
                            if (!_collapsed.remove(entry.key)) _collapsed.add(entry.key);
                          }),
                        ),
                        if (!_collapsed.contains(entry.key))
                          for (final group in entry.value) ...[
                            _BoxRow(
                              group: group,
                              selected: widget.selectedTreeKey == group.key,
                              onTap: () => widget.onBoxSelected(group.key),
                            ),
                            if (widget.selectedTreeKey == group.key)
                              for (final device in group.devices)
                                _DeviceRow(
                                  key: widget.selectedDeviceKey == device.key
                                      ? _selectedRowKey
                                      : null,
                                  device: device,
                                  selected: widget.selectedDeviceKey == device.key,
                                  onTap: () => widget.onDeviceSelected(group.key, device.key),
                                ),
                          ],
                        const SizedBox(height: 6),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ScadaRow extends StatelessWidget {
  final String name;
  final List<CatalogTreeGroup> boxes;
  final bool collapsed;
  final VoidCallback onTap;

  const _ScadaRow({
    required this.name,
    required this.boxes,
    required this.collapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final issues = boxes.where((b) => b.staleDeviceCount > 0).length;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 6, 6),
        child: Row(
          children: [
            Icon(
              collapsed ? Icons.chevron_right_rounded : Icons.expand_more_rounded,
              size: 18,
              color: Ucs.muted,
            ),
            const SizedBox(width: 4),
            const Icon(Icons.hub_outlined, size: 15, color: Ucs.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t13(w: FontWeight.w600),
              ),
            ),
            if (issues > 0) ...[
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Ucs.warn),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              '${boxes.length} ${boxes.length == 1 ? 'box' : 'boxes'}',
              style: Ucs.t11(),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoxRow extends StatelessWidget {
  final CatalogTreeGroup group;
  final bool selected;
  final VoidCallback onTap;

  const _BoxRow({required this.group, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final warn = group.staleDeviceCount > 0;

    return Padding(
      padding: const EdgeInsets.only(left: 14, bottom: 2),
      child: Material(
        color: selected ? Ucs.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          hoverColor: Ucs.surface,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: selected ? Ucs.border : Colors.transparent),
            ),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
                  size: 16,
                  color: selected ? Ucs.text : Ucs.muted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    group.boxId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ucs.t13(
                      color: selected ? Ucs.text : Ucs.text.withValues(alpha: .85),
                      w: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                Tooltip(
                  message: '${group.deviceCount} devices · ${group.signalCount} signals'
                      '${warn ? ' · ${group.staleDeviceCount} with stale signals' : ''}',
                  child: Text('${group.deviceCount} dev', style: Ucs.t11()),
                ),
                const SizedBox(width: 8),
                _Dot(color: warn ? Ucs.warn : Ucs.good),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  final CatalogDeviceGroup device;
  final bool selected;
  final VoidCallback onTap;

  const _DeviceRow({
    super.key,
    required this.device,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (device.health) {
      DeviceHealth.online => Ucs.good,
      DeviceHealth.warning => Ucs.warn,
      DeviceHealth.offline => Ucs.limit,
    };

    return Padding(
      padding: const EdgeInsets.only(left: 34, bottom: 2),
      child: Material(
        color: selected ? Ucs.water.withValues(alpha: .10) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          hoverColor: Ucs.surface,
          child: Container(
            height: 34,
            padding: const EdgeInsets.only(left: 10, right: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border(
                left: BorderSide(
                  color: selected ? Ucs.water : Ucs.border,
                  width: selected ? 2 : 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    device.boxDeviceId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ucs.t13(
                      color: selected ? Ucs.text : Ucs.muted,
                      w: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                Tooltip(
                  message: '${device.onlineCount} of ${device.signalCount} signals online',
                  child: Text(
                    '${device.onlineCount}/${device.signalCount}',
                    style: Ucs.t11(color: device.staleCount > 0 ? Ucs.warn : Ucs.muted),
                  ),
                ),
                const SizedBox(width: 8),
                _Dot(color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;

  const _Dot({required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class _IconAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _IconAction({required this.tooltip, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 16, color: Ucs.muted),
      ),
    ),
  );
}

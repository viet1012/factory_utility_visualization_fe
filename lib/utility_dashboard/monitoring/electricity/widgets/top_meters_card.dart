import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'power_usage_header.dart' show SegmentToggle;
import 'purpose_table_card.dart' show OpenMeterCallback, purposeColor;

/// Mot meter kem nhom + fac (gom tu byPurpose -> byFactory -> meters).
class _MeterItem {
  final PurposeSlot slot;
  final String facId;
  final PowerPurposeMeter meter;

  const _MeterItem(this.slot, this.facId, this.meter);

  double? get delta {
    final cur = meter.kwh;
    final prev = meter.prevKwh;
    return cur == null || prev == null ? null : cur - prev;
  }
}

/// Sap xep: dung nhieu nhat / tang nhieu nhat (kWh tuyet doi, khong theo %
/// de meter nho tang 200% khong chiem dau danh sach).
enum _Sort { usage, rise }

/// "Top meters": meter dien luoi tieu thu nhieu nhat ky nay (du lieu san co
/// trong byPurpose, BE phan loai theo sheet ElectricBoxUse).
///
/// Dong 2 tang (vua cot hep):
/// ```
/// (1) ACP-1                              1,431 kWh  ↑0.9%
///     Fac C · Compressed air · Common PM    Dec 6: 1,419
///     █████████████████████████▏
/// ```
/// [expand] (bo cuc 1 trang): lap day phan cao con lai, danh sach cuon;
/// khong expand: hien [maxItems] dong dau.
class TopMetersCard extends StatefulWidget {
  final PowerUsageResponse data;
  final bool expand;
  final int maxItems;
  final OpenMeterCallback? onOpenMeter;

  const TopMetersCard({
    super.key,
    required this.data,
    this.expand = false,
    this.maxItems = 10,
    this.onOpenMeter,
  });

  /// Duoi chieu cao nay (man thap) an han card de khong bi bop meo.
  static const double minUsefulHeight = 120;

  @override
  State<TopMetersCard> createState() => _TopMetersCardState();
}

class _TopMetersCardState extends State<TopMetersCard> {
  _Sort _sort = _Sort.usage;

  /// null = tat ca fac.
  String? _fac;

  List<_MeterItem> _allItems() {
    final items = <_MeterItem>[];
    for (final row in resolvePurposeRows(widget.data.byPurpose)) {
      final p = row.purpose;
      if (p == null) continue;
      for (final f in p.byFactory) {
        for (final m in f.meters) {
          items.add(_MeterItem(row.slot, normalizeFacId(f.facId), m));
        }
      }
    }
    return items;
  }

  static String _short(String range, String fallback) =>
      range != kMissingValue && range.length <= 8 ? range : fallback;

  @override
  Widget build(BuildContext context) {
    final all = _allItems();
    if (all.isEmpty) return const SizedBox.shrink();

    final facs = {for (final i in all) i.facId}.toList()..sort();
    final fac = facs.contains(_fac) ? _fac : null;

    final filtered = [
      for (final i in all)
        if (fac == null || i.facId == fac) i,
    ];
    if (_sort == _Sort.usage) {
      filtered.sort((a, b) => (b.meter.kwh ?? 0).compareTo(a.meter.kwh ?? 0));
    } else {
      // Chi meter thuc su tang; giam / khong doi thi khong dang xem o day.
      filtered
        ..removeWhere((i) => (i.delta ?? 0) <= 0)
        ..sort((a, b) => (b.delta ?? 0).compareTo(a.delta ?? 0));
    }

    final shown = widget.expand
        ? filtered
        : filtered.take(widget.maxItems).toList();
    var max = 0.0;
    for (final i in shown) {
      max = math.max(max, math.max(i.meter.kwh ?? 0, i.meter.prevKwh ?? 0));
    }

    final d = widget.data;
    final curLabel = _short(formatPlantRange(d.from, d.to), 'This');
    final prevLabel = _short(formatPlantRange(d.prevFrom, d.prevTo), 'Prev');

    Widget row(int index) {
      final item = shown[index];
      return _MeterRow(
        rank: index + 1,
        item: item,
        max: max,
        sort: _sort,
        prevLabel: prevLabel,
        onTap: widget.onOpenMeter == null
            ? null
            : () => widget.onOpenMeter!(item.facId, item.meter.boxDeviceId),
      );
    }

    final Widget list;
    if (shown.isEmpty) {
      list = Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            _sort == _Sort.rise
                ? 'No meter used more than $prevLabel 👍'
                : 'No meter data',
            style: Ucs.t13(color: Ucs.muted),
          ),
        ),
      );
    } else if (widget.expand) {
      list = ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: shown.length,
        itemBuilder: (_, i) => row(i),
      );
    } else {
      list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (var i = 0; i < shown.length; i++) row(i)],
      );
    }

    return ElectricityCard(
      title: 'Top meters',
      subtitle: '${filtered.length} meters',
      accent: Ucs.chartFacA,
      expand: widget.expand,
      trailing: SegmentToggle<_Sort>(
        values: _Sort.values,
        selected: _sort,
        labelOf: (s) => s == _Sort.usage ? 'Most used' : 'Biggest rise',
        onChanged: (s) => setState(() => _sort = s),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Loc nhanh theo fac.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _FacChip(
                label: 'All',
                color: Ucs.muted,
                selected: fac == null,
                onTap: () => setState(() => _fac = null),
              ),
              for (final f in facs)
                _FacChip(
                  label: ElectricityColors.label(f),
                  color: ElectricityColors.factory(f),
                  selected: fac == f,
                  onTap: () => setState(() => _fac = fac == f ? null : f),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (widget.expand) Expanded(child: list) else list,
          const SizedBox(height: 6),
          _Legend(
            curLabel: curLabel,
            prevLabel: prevLabel,
            clickable: widget.onOpenMeter != null,
          ),
        ],
      ),
    );
  }
}

class _FacChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _FacChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: .16) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? color.withValues(alpha: .7) : Ucs.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Ucs.t11(
                  color: selected ? Ucs.text : Ucs.muted,
                  w: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MeterRow extends StatefulWidget {
  final int rank;
  final _MeterItem item;
  final double max;
  final _Sort sort;
  final String prevLabel;
  final VoidCallback? onTap;

  const _MeterRow({
    required this.rank,
    required this.item,
    required this.max,
    required this.sort,
    required this.prevLabel,
    this.onTap,
  });

  @override
  State<_MeterRow> createState() => _MeterRowState();
}

class _MeterRowState extends State<_MeterRow> {
  bool _hover = false;

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final m = item.meter;
    final color = purposeColor(item.slot);
    final max = widget.max;
    final frac = max <= 0 ? 0.0 : ((m.kwh ?? 0) / max).clamp(0.0, 1.0);
    final prevFrac = max <= 0 ? 0.0 : ((m.prevKwh ?? 0) / max).clamp(0.0, 1.0);
    final top3 = widget.rank <= 3;

    final context2 = [
      ElectricityColors.label(item.facId),
      item.slot.label,
      ?m.costCenter,
    ].join(' · ');

    final delta = item.delta;
    final rising = widget.sort == _Sort.rise;

    // Gia tri chinh ben phai: dung nhieu -> kWh; tang nhieu -> +kWh tang them.
    final mainValue = rising && delta != null
        ? '+${fmtKwh(delta)}'
        : fmtKwh(m.kwh);
    final mainColor = rising ? ElectricityColors.up : Ucs.text;
    final subValue = rising
        ? '${fmtKwh(m.kwh)} vs ${fmtKwh(m.prevKwh)}'
        : '${widget.prevLabel}: ${fmtKwh(m.prevKwh)}';

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: const EdgeInsets.fromLTRB(4, 7, 6, 8),
      decoration: BoxDecoration(
        color: _hover ? Ucs.text.withValues(alpha: .04) : Colors.transparent,
        border: const Border(
          bottom: BorderSide(color: ElectricityColors.cardBorder),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Huy hieu hang: top 3 to mau nhom.
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: top3 ? color.withValues(alpha: .18) : Colors.transparent,
              border: Border.all(
                color: top3 ? color.withValues(alpha: .6) : Ucs.border,
              ),
            ),
            child: Text(
              '${widget.rank}',
              style: Ucs.t11(
                color: top3 ? Ucs.text : Ucs.muted,
                w: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        m.label.isEmpty ? m.boxDeviceId : m.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Ucs.t13(w: FontWeight.w700),
                      ),
                    ),
                    if (widget.onTap != null)
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 140),
                        opacity: _hover ? 1 : 0,
                        child: const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.show_chart_rounded,
                            size: 14,
                            color: Ucs.muted,
                          ),
                        ),
                      ),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: mainValue,
                            style: Ucs.t15(
                              color: mainColor,
                              w: FontWeight.w700,
                            ).copyWith(fontFeatures: _tabular),
                          ),
                          TextSpan(
                            text: ' kWh',
                            style: Ucs.t11(color: Ucs.muted),
                          ),
                        ],
                      ),
                      maxLines: 1,
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 62,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: ChangeBadge(changePct: m.changePct, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Ucs.t11(color: Ucs.muted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      subValue,
                      maxLines: 1,
                      style: Ucs.t11(
                        color: Ucs.muted,
                      ).copyWith(fontFeatures: _tabular),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _bar(color, frac, prevFrac),
              ],
            ),
          ),
        ],
      ),
    );

    return MouseRegion(
      cursor: widget.onTap == null
          ? MouseCursor.defer
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: widget.onTap == null
            ? content
            : Tooltip(
                message: 'Open hourly chart of this meter',
                waitDuration: const Duration(milliseconds: 600),
                child: content,
              ),
      ),
    );
  }

  /// Thanh ky nay + vach ky truoc (cung kieu bang purpose).
  Widget _bar(Color color, double frac, double prevFrac) {
    return SizedBox(
      height: 10,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Container(
            width: double.infinity,
            height: 5,
            decoration: BoxDecoration(
              color: ElectricityColors.track,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          if (frac > 0)
            FractionallySizedBox(
              widthFactor: math.max(frac, .01),
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: .55), color],
                  ),
                ),
              ),
            ),
          if (prevFrac > 0)
            Align(
              alignment: Alignment(prevFrac * 2 - 1, 0),
              child: Container(
                width: 2,
                height: 10,
                color: Ucs.text.withValues(alpha: .8),
              ),
            ),
        ],
      ),
    );
  }
}

/// Chu giai cuoi card bang ngon ngu de hieu, dung ngay that.
class _Legend extends StatelessWidget {
  final String curLabel;
  final String prevLabel;
  final bool clickable;

  const _Legend({
    required this.curLabel,
    required this.prevLabel,
    required this.clickable,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 5,
              decoration: BoxDecoration(
                color: Ucs.muted,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 6),
            Text(curLabel, style: Ucs.t11()),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 2,
              height: 10,
              color: Ucs.text.withValues(alpha: .8),
            ),
            const SizedBox(width: 6),
            Text(prevLabel, style: Ucs.t11()),
          ],
        ),
        Text('Color = purpose', style: Ucs.t11()),
        if (clickable)
          Text(
            'Click a meter for its hourly chart',
            style: Ucs.t11(color: Ucs.chartRef),
          ),
      ],
    );
  }
}

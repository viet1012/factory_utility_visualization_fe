import 'package:flutter/material.dart';

import '../shared/formatters/period_basis_formatter.dart';
import '../shared/navigation/fade_indexed_stack.dart';
import '../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import 'electric_consumption/electric_consumption_screen.dart';
import 'electricity/electricity_screen.dart';
import 'electricity/widgets/electricity_style.dart';

/// Nhom tien ich tren thanh tab con: Electricity (2 goc nhin) | Water.
enum MonitoringGroup {
  electricity('Electricity', Icons.bolt_rounded, Ucs.elec),
  water('Water', Icons.water_drop_outlined, Ucs.water);

  const MonitoringGroup(this.label, this.icon, this.color);

  final String label;
  final IconData icon;

  /// Mau icon khi nhom / tab dang chon.
  final Color color;
}

/// Thu tu enum = thu tu tren thanh tab va index cua IndexedStack.
enum MonitoringSubTab {
  electricity(
    'Live',
    Icons.timeline_rounded,
    MonitoringGroup.electricity,
    'Live power usage · day / week / month',
  ),
  electricConsumption(
    'Bill period',
    Icons.receipt_long_outlined,
    MonitoringGroup.electricity,
    'Daily consumption & cost per bill period '
        '(${PeriodBasisFormatter.billPeriodSpanText}), '
        'as in the F2 Excel report',
  ),
  electricReport(
    'Report',
    Icons.summarize_outlined,
    MonitoringGroup.electricity,
    'Monthly report: time-band split (EVN) and consumption by category',
  ),
  waterCheck(
    'Water',
    Icons.water_drop_outlined,
    MonitoringGroup.water,
    'Water facility check',
  );

  const MonitoringSubTab(this.label, this.icon, this.group, this.hint);

  final String label;
  final IconData icon;
  final MonitoringGroup group;

  /// Tooltip khi re chuot.
  final String hint;
}

/// Tab MONITORING: Electricity (Live | Bill period) | Water. Polling scope
/// cua tung sub-tab do dashboard bat / tat qua [onChanged].
///
/// Live / Bill period: thanh tab con la mot hang rieng phia tren.
/// Water check: thanh tab con nam cung hang tieu de cua man (truyen vao
/// [waterCheckBuilder]).
class MonitoringScreen extends StatelessWidget {
  final MonitoringSubTab selected;
  final ValueChanged<MonitoringSubTab> onChanged;
  final ElectricityScreen electricity;
  final ElectricConsumptionScreen electricConsumption;
  final Widget electricReport;

  /// [subTabs]: thanh tab con dat trong header Water check (null khi an).
  final Widget Function(Widget? subTabs) waterCheckBuilder;

  /// WATER CHECK full screen: an thanh sub-tab.
  final bool hideSubTabBar;

  const MonitoringScreen({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.electricity,
    required this.electricConsumption,
    required this.electricReport,
    required this.waterCheckBuilder,
    this.hideSubTabBar = false,
  });

  @override
  Widget build(BuildContext context) {
    final subTabs = hideSubTabBar
        ? null
        : MonitoringSubTabBar(selected: selected, onChanged: onChanged);

    Widget withTabRow(Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (subTabs != null) ...[
          Align(alignment: Alignment.centerLeft, child: subTabs),
          const SizedBox(height: 8),
        ],
        Expanded(child: child),
      ],
    );

    return FadeIndexedStack(
      index: selected.index,
      children: [
        for (final tab in MonitoringSubTab.values)
          // IndexedStack khong tat ticker cua sub-tab an.
          TickerMode(
            enabled: tab == selected,
            child: switch (tab) {
              MonitoringSubTab.electricity => withTabRow(electricity),
              MonitoringSubTab.electricConsumption => withTabRow(
                electricConsumption,
              ),
              MonitoringSubTab.electricReport => withTabRow(electricReport),
              MonitoringSubTab.waterCheck => waterCheckBuilder(subTabs),
            },
          ),
      ],
    );
  }
}

/// `⚡ Electricity [Live] [Bill period] │ [💧 Water]`: tab gom theo nhom
/// tien ich trong mot khung bo tron, gon (cao 30) de dat chung hang tieu de
/// cua Water check. Cung kieu voi [SegmentToggle] (Day / Week / Month): nen
/// track phang, tab chon = nen card + vien manh, khong gradient / glow (che
/// do sang la smart invert nen hieu ung dam se rat nang).
///
/// Nhom co nhieu tab hien nhan nhom (bam vao chon tab dau cua nhom); nhom
/// mot tab chi hien nut cua tab do (kem icon nhom).
class MonitoringSubTabBar extends StatelessWidget {
  final MonitoringSubTab selected;
  final ValueChanged<MonitoringSubTab> onChanged;

  const MonitoringSubTabBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    for (final group in MonitoringGroup.values) {
      final tabs = [
        for (final tab in MonitoringSubTab.values)
          if (tab.group == group) tab,
      ];
      if (tabs.isEmpty) continue;

      if (children.isNotEmpty) {
        children.add(
          Container(
            width: 1,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: ElectricityColors.cardBorder,
          ),
        );
      }

      final groupActive = selected.group == group;
      if (tabs.length > 1) {
        children.add(
          _GroupLabel(
            group: group,
            active: groupActive,
            onTap: groupActive ? null : () => onChanged(tabs.first),
          ),
        );
      }
      for (final tab in tabs) {
        children.add(
          _SubTabPill(
            tab: tab,
            // Nhom mot tab: nut mang icon nhom thay cho nhan nhom.
            showIcon: tabs.length == 1,
            selected: tab == selected,
            onTap: () => onChanged(tab),
          ),
        );
      }
    }

    return Container(
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: ElectricityColors.track,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: ElectricityColors.cardBorder),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final MonitoringGroup group;
  final bool active;
  final VoidCallback? onTap;

  const _GroupLabel({
    required this.group,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 6, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(group.icon, size: 14, color: active ? group.color : Ucs.muted),
            const SizedBox(width: 4),
            Text(
              group.label,
              style: Ucs.t11(color: Ucs.muted, w: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubTabPill extends StatefulWidget {
  final MonitoringSubTab tab;
  final bool showIcon;
  final bool selected;
  final VoidCallback onTap;

  const _SubTabPill({
    required this.tab,
    required this.showIcon,
    required this.selected,
    required this.onTap,
  });

  static const Duration _duration = Duration(milliseconds: 180);

  @override
  State<_SubTabPill> createState() => _SubTabPillState();
}

class _SubTabPillState extends State<_SubTabPill> {
  bool _hover = false;

  void _setHover(bool value) {
    if (_hover != value) setState(() => _hover = value);
  }

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    final selected = widget.selected;

    final iconColor = selected
        ? tab.group.color
        : (_hover ? Ucs.text : Ucs.muted);
    final textColor = selected || _hover ? Ucs.text : Ucs.muted;

    // Khong tooltip: hint dai hay bi ket lai tren man khi chuyen tab.
    return MouseRegion(
      cursor: selected ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => _setHover(true),
      onExit: (_) => _setHover(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selected ? null : widget.onTap,
        child: AnimatedContainer(
          duration: _SubTabPill._duration,
          curve: Curves.easeOutCubic,
          // Cao full thanh tab thay vi chi bang chu.
          height: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected
                ? ElectricityColors.cardBg
                : Colors.white.withValues(alpha: _hover ? .05 : 0),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected
                  ? ElectricityColors.cardBorder
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.showIcon ? tab.group.icon : tab.icon,
                size: 14,
                color: iconColor,
              ),
              const SizedBox(width: 5),
              Text(
                tab.label,
                style: Ucs.t13(
                  color: textColor,
                  w: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

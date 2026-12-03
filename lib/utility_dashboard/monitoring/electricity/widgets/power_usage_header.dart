import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../controller/power_usage_controller.dart';
import '../model/power_usage.dart';
import 'electricity_style.dart';

/// Tieu de bao cao (cung co / dam voi Overview): `⚡ Power usage  ● LIVE`,
/// phu de = pham vi + ky dang xem vs ky so sanh; ben phai la Day | Week |
/// Month.
///
/// kWh va USD hien song song tren hang KPI nen khong con toggle don vi.
class PowerUsageHeader extends StatelessWidget {
  final PowerUsageController controller;

  const PowerUsageHeader({super.key, required this.controller});

  String _subtitle() {
    final data = controller.data;
    if (data == null) return 'All factories';

    var current = formatPlantRange(data.from, data.to);
    if (controller.isViewingToday && current != kMissingValue) {
      final end = PlantTime.tryParse(data.to);
      final hour = end != null && !end.isMidnight
          ? end.hour
          : DateTime.now().hour;
      current = '$current, until ${PlantTime.formatHour(hour)}';
    }
    final previous = formatPlantRange(data.prevFrom, data.prevTo);

    return 'All factories  ·  $current  vs  $previous';
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(UtilityKind.elec.icon, size: 22, color: Ucs.elec),
                const SizedBox(width: 8),
                Text('Power usage', style: Ucs.t24()),
                if (controller.isViewingToday) ...[
                  const SizedBox(width: 12),
                  const _LiveBadge(),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _subtitle(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t13(color: Ucs.muted),
            ),
          ],
        ),
        SegmentToggle<PowerPeriod>(
          values: PowerPeriod.values,
          selected: controller.period,
          labelOf: (p) => p.label,
          onChanged: controller.setPeriod,
        ),
      ],
    );
  }
}

/// `● LIVE`: so lieu dang tu lam moi moi phut (chi khi xem hom nay).
class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Refreshes every minute',
      waitDuration: const Duration(milliseconds: 300),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Ucs.good.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Ucs.good,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text('LIVE', style: electricityCaps(color: Ucs.good)),
          ],
        ),
      ),
    );
  }
}

/// Segmented control giong UcsSegmented cua Overview: o chon = nen surface
/// + vien manh, o khac chu xam.
class SegmentToggle<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  const SegmentToggle({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: ElectricityColors.track,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: ElectricityColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final value in values)
            _Segment(
              label: labelOf(value),
              selected: value == selected,
              onTap: () => onChanged(value),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: selected ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? ElectricityColors.cardBg : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected
                  ? ElectricityColors.cardBorder
                  : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: Ucs.t13(
              color: selected ? Ucs.text : Ucs.muted,
              w: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

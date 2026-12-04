import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'purpose_table_card.dart' show OpenMeterCallback, purposeColor;

/// Mot meter kem nhom + fac (gom tu byPurpose -> byFactory -> meters).
class _MeterItem {
  final PurposeSlot slot;
  final String facId;
  final PowerPurposeMeter meter;

  const _MeterItem(this.slot, this.facId, this.meter);
}

/// "Top meters": meter dien luoi tieu thu nhieu nhat ky nay (du lieu san co
/// trong byPurpose, BE phan loai theo sheet ElectricBoxUse).
///
/// ```
/// #1 ● DB-P8   Fac A · Machining · PRESS   ████████▏  7,034 / 6,880   ↑2.2%
/// ```
/// [expand] (bo cuc 1 trang): lap day phan cao con lai, danh sach cuon;
/// khong expand: hien [maxItems] dong dau.
class TopMetersCard extends StatelessWidget {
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

  List<_MeterItem> _items() {
    final items = <_MeterItem>[];
    for (final row in resolvePurposeRows(data.byPurpose)) {
      final p = row.purpose;
      if (p == null) continue;
      for (final f in p.byFactory) {
        for (final m in f.meters) {
          items.add(_MeterItem(row.slot, f.facId, m));
        }
      }
    }
    items.sort((a, b) => (b.meter.kwh ?? 0).compareTo(a.meter.kwh ?? 0));
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    if (items.isEmpty) return const SizedBox.shrink();

    final shown = expand ? items : items.take(maxItems).toList();
    var max = 0.0;
    for (final i in shown) {
      max = math.max(max, math.max(i.meter.kwh ?? 0, i.meter.prevKwh ?? 0));
    }

    Widget row(int index) => _MeterRow(
      rank: index + 1,
      item: shown[index],
      max: max,
      onTap: onOpenMeter == null
          ? null
          : () => onOpenMeter!(
              shown[index].facId,
              shown[index].meter.boxDeviceId,
            ),
    );

    return ElectricityCard(
      title: 'Top meters',
      subtitle: '${items.length} grid meters · by kWh',
      accent: Ucs.chartFacA,
      expand: expand,
      child: expand
          ? ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: shown.length,
              itemBuilder: (_, i) => row(i),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (var i = 0; i < shown.length; i++) row(i)],
            ),
    );
  }
}

class _MeterRow extends StatelessWidget {
  final int rank;
  final _MeterItem item;
  final double max;
  final VoidCallback? onTap;

  const _MeterRow({
    required this.rank,
    required this.item,
    required this.max,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final m = item.meter;
    final color = purposeColor(item.slot);
    final frac = max <= 0 ? 0.0 : ((m.kwh ?? 0) / max).clamp(0.0, 1.0);
    final prevFrac = max <= 0 ? 0.0 : ((m.prevKwh ?? 0) / max).clamp(0.0, 1.0);

    final context2 = [
      ElectricityColors.label(item.facId),
      item.slot.label,
      ?m.costCenter,
    ].join(' · ');

    return InkWell(
      onTap: onTap,
      hoverColor: Ucs.text.withValues(alpha: .035),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: ElectricityColors.cardBorder),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text('#$rank', style: Ucs.t11(color: Ucs.chartRef)),
            ),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            // Ten + ngu canh.
            Expanded(
              flex: 34,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: m.label.isEmpty ? m.boxDeviceId : m.label,
                      style: Ucs.t13(w: FontWeight.w600),
                    ),
                    TextSpan(
                      text: '  $context2',
                      style: Ucs.t11(color: Ucs.chartRef),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            // Thanh ky nay + vach ky truoc (cung kieu bang purpose).
            Expanded(
              flex: 26,
              child: SizedBox(
                height: 12,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      width: double.infinity,
                      height: 6,
                      decoration: BoxDecoration(
                        color: ElectricityColors.track,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    if (frac > 0)
                      FractionallySizedBox(
                        widthFactor: math.max(frac, .01),
                        child: Container(
                          height: 6,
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
                          height: 12,
                          color: Ucs.text.withValues(alpha: .8),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 120,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: fmtKwh(m.kwh),
                      style: Ucs.t13(w: FontWeight.w600),
                    ),
                    TextSpan(
                      text: '  /  ${fmtKwh(m.prevKwh)}',
                      style: Ucs.t11(color: Ucs.muted),
                    ),
                  ],
                ),
                textAlign: TextAlign.right,
                maxLines: 1,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 64,
              child: Align(
                alignment: Alignment.centerRight,
                child: ChangeBadge(changePct: m.changePct, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

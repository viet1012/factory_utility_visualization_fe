import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';

Color purposeColor(PurposeSlot slot) => switch (slot) {
  PurposeSlot.machining => const Color(0xFFF59E0B),
  PurposeSlot.heatFurnace => const Color(0xFFEF4444),
  PurposeSlot.airConditioning => const Color(0xFF10B981),
  PurposeSlot.compressedAir => ElectricityColors.compressedAir,
  PurposeSlot.lighting => const Color(0xFFFDE047),
  PurposeSlot.other => ElectricityColors.other,
};

class _Segment {
  final String label;
  final Color color;
  final double current;
  final double previous;

  const _Segment(this.label, this.color, this.current, this.previous);
}

// ============================================================
// PERIOD VS PERIOD
// ============================================================

/// 2 cot chong (Previous | Current). Tam thoi chong theo fac cho den khi co
/// >= 3 purpose duoc map meter.
class PeriodCompareCard extends StatelessWidget {
  final PowerUsageResponse data;

  /// true: chart cao theo phan con lai cua card (bo cuc 1 trang).
  final bool expand;

  const PeriodCompareCard({super.key, required this.data, this.expand = false});

  /// Ca cot (nhan tong + thanh + caption) khi khong [expand].
  static const double _chartHeight = 200;

  /// Cot hep, dat giua -> gon, khong thanh "khoi mau" lon.
  static const double _columnMaxWidth = 76;

  List<_Segment> _segments(bool byPurpose) {
    if (byPurpose) {
      return [
        for (final row in resolvePurposeRows(data.byPurpose))
          if (row.mapped)
            _Segment(
              row.slot.label,
              purposeColor(row.slot),
              row.purpose!.kwh ?? 0,
              row.purpose!.prevKwh ?? 0,
            ),
      ];
    }
    return [
      for (final f in data.byFactory)
        _Segment(
          ElectricityColors.label(f.facId),
          ElectricityColors.factory(f.facId),
          f.kwh ?? 0,
          f.prevKwh ?? 0,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final mappedPurposes = resolvePurposeRows(
      data.byPurpose,
    ).where((r) => r.mapped).length;
    final byPurpose = data.purposeConfigured && mappedPurposes >= 3;
    final segments = _segments(byPurpose);

    final prevTotal = segments.fold<double>(0, (s, e) => s + e.previous);
    final curTotal = segments.fold<double>(0, (s, e) => s + e.current);
    final maxTotal = math.max(prevTotal, curTotal);

    Widget column(String caption, double total, bool previous) => Expanded(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _columnMaxWidth),
          child: _StackedColumn(
            caption: caption,
            total: total,
            maxTotal: maxTotal,
            values: [
              for (final s in segments)
                (s.color, previous ? s.previous : s.current),
            ],
            dimmed: previous,
          ),
        ),
      ),
    );

    final chart = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        column('Previous', prevTotal, true),
        column('Current', curTotal, false),
      ],
    );

    return ElectricityCard(
      title: 'Period vs period',
      subtitle: byPurpose ? 'by purpose' : 'by factory',
      accent: Ucs.chartFacB,
      expand: expand,
      trailing: ChangeBadge(changePct: data.total.changePct),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (expand)
            Expanded(child: chart)
          else
            SizedBox(height: _chartHeight, child: chart),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final s in segments)
                LegendDot(color: s.color, label: s.label),
            ],
          ),
        ],
      ),
    );
  }
}

class _StackedColumn extends StatelessWidget {
  final String caption;
  final double total;
  final double maxTotal;
  final List<(Color, double)> values;
  final bool dimmed;

  const _StackedColumn({
    required this.caption,
    required this.total,
    required this.maxTotal,
    required this.values,
    this.dimmed = false,
  });

  static const double _segmentGap = 2;

  @override
  Widget build(BuildContext context) {
    final parts = values.where((v) => v.$2 > 0).toList();

    // Cot cao nhat lap day phan con lai sau nhan tong + caption: khong tran
    // du font / text scale thay doi.
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              // Qua thap (man rat nho): chi ve thanh, bo nhan tong.
              if (box.maxHeight < 40) {
                final h = maxTotal > 0 ? box.maxHeight * total / maxTotal : 0.0;
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: _bar(parts, h),
                );
              }
              final barHeight = maxTotal > 0
                  ? (box.maxHeight - 24) * total / maxTotal
                  : 0.0;
              return Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    height: 18,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: fmtKwh(total),
                              style: Ucs.t13(
                                color: dimmed ? Ucs.muted : Ucs.text,
                                w: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: ' kWh', style: Ucs.t11()),
                          ],
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _bar(parts, barHeight),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Text(caption.toUpperCase(), maxLines: 1, style: electricityCaps()),
      ],
    );
  }

  Widget _bar(List<(Color, double)> parts, double barHeight) {
    return SizedBox(
      height: barHeight,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(6),
          bottom: Radius.circular(2),
        ),
        child: Column(
          children: [
            // Phan tu dau tien nam tren cung.
            for (final (i, part) in parts.reversed.indexed)
              Expanded(
                flex: math.max(1, (part.$2 * 1000 / total).round()),
                child: Padding(
                  // Khe mong giua cac doan -> doc ro tung khoi.
                  padding: EdgeInsets.only(
                    bottom: i == parts.length - 1 ? 0 : _segmentGap,
                  ),
                  child: Container(
                    width: double.infinity,
                    color: part.$1.withValues(alpha: dimmed ? .45 : .9),
                    alignment: Alignment.center,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        if (box.maxHeight < 16) return const SizedBox();
                        return Text(
                          fmtPct(part.$2 / total * 100),
                          maxLines: 1,
                          style: Ucs.t11(
                            color: Colors.white.withValues(
                              alpha: dimmed ? .75 : .95,
                            ),
                            w: FontWeight.w600,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// BY FACTORY
// ============================================================

class FactoryDonutCard extends StatelessWidget {
  final PowerUsageResponse data;

  const FactoryDonutCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final factories = data.byFactory;
    PowerFactoryUsage? largest;
    for (final f in factories) {
      if (largest == null || (f.sharePct ?? 0) > (largest.sharePct ?? 0)) {
        largest = f;
      }
    }

    return ElectricityCard(
      title: 'By factory',
      subtitle: 'share of total',
      accent: Ucs.chartFacA,
      // Donut co theo chieu rong card (72–112) -> phan danh sach luon du cho.
      child: LayoutBuilder(
        builder: (context, box) {
          final donut = (box.maxWidth * .3).clamp(72.0, 112.0);
          return _body(factories, largest, donut);
        },
      ),
    );
  }

  Widget _body(
    List<PowerFactoryUsage> factories,
    PowerFactoryUsage? largest,
    double donut,
  ) {
    return Row(
      children: [
        SizedBox(
          width: donut,
          height: donut,
          child: CustomPaint(
            painter: _DonutPainter([
              for (final f in factories)
                (ElectricityColors.factory(f.facId), f.sharePct ?? 0),
            ]),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fmtPct(largest?.sharePct),
                    style: donut < 96 ? Ucs.t15() : Ucs.t18(),
                  ),
                  if (largest != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      ElectricityColors.label(largest.facId),
                      style: Ucs.t11(
                        color: ElectricityColors.factory(largest.facId),
                        w: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, f) in factories.indexed) ...[
                if (i > 0)
                  const Divider(height: 1, color: ElectricityColors.cardBorder),
                _FactoryRow(factory: f),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// ```
/// ■ Fac_A            45.2%   ↑3.1%
///   12,345 kWh
/// ```
/// Ten + kWh co gian (ellipsis); % va badge co dinh, badge tu thu nho.
class _FactoryRow extends StatelessWidget {
  final PowerFactoryUsage factory;

  const _FactoryRow({required this.factory});

  @override
  Widget build(BuildContext context) {
    final f = factory;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: ElectricityColors.factory(f.facId),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ElectricityColors.label(f.facId),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Ucs.t13(w: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      fmtPct(f.sharePct),
                      style: Ucs.t13(w: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${fmtKwh(f.kwh)} kWh',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 72,
            child: Align(
              alignment: Alignment.centerRight,
              child: ChangeBadge(changePct: f.changePct, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<(Color, double)> slices;

  _DonutPainter(this.slices);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - stroke / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      paint..color = ElectricityColors.track,
    );

    final sum = slices.fold<double>(0, (s, e) => s + e.$2);
    if (sum <= 0) return;

    var start = -math.pi / 2;
    const gap = 0.04;
    for (final (color, value) in slices) {
      if (value <= 0) continue;
      final sweep = value / sum * math.pi * 2;
      canvas.drawArc(
        rect,
        start,
        math.max(0, sweep - gap),
        false,
        paint..color = color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) => true;
}

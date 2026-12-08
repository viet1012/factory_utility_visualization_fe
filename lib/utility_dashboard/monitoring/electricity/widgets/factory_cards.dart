import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import 'electricity_style.dart';

// ============================================================
// BY FACTORY (ky nay vs ky truoc)
// ============================================================

/// Moi nha may 1 khoi, cung kieu o "Energy used":
/// ```
/// ■ Fac A                                   40.1% of total
/// Dec 4  ██████████████████████████▌  12,853 kWh
/// Dec 3  █████████████████████████    12,394   +459  +3.7%
/// ```
/// Ca 3 nha may chung 1 thang do -> so sanh duoc giua cac nha may lan giua
/// 2 ky. kWh = grid + solar (khop o Energy used).
class FactoryCompareCard extends StatelessWidget {
  final PowerUsageResponse data;

  /// true: cac khoi gian deu theo chieu cao card (bo cuc 1 trang).
  final bool expand;

  /// true: cac nha may xep ngang thanh 1 dai (dat o cot trai rong, duoi
  /// Energy supply mix); false: xep doc.
  final bool horizontal;

  const FactoryCompareCard({
    super.key,
    required this.data,
    this.expand = false,
    this.horizontal = false,
  });

  /// Chieu cao toi thieu khi xep ngang (header card + 1 khoi nha may).
  static const double horizontalMinHeight = 140;

  /// Nhan ngan: 'Dec 4' neu vua, khong thi This / Prev (tuan / thang).
  static String _short(String range, String fallback) =>
      range != kMissingValue && range.length <= 8 ? range : fallback;

  @override
  Widget build(BuildContext context) {
    final factories = [...data.byFactory]
      ..sort((a, b) => (b.kwh ?? 0).compareTo(a.kwh ?? 0));
    final scale = factories.fold<double>(
      0,
      (m, f) => math.max(m, math.max(f.kwh ?? 0, f.prevKwh ?? 0)),
    );
    final curLabel = _short(formatPlantRange(data.from, data.to), 'This');
    final prevLabel = _short(
      formatPlantRange(data.prevFrom, data.prevTo),
      'Prev',
    );

    const divider = Divider(height: 1, color: ElectricityColors.cardBorder);

    return ElectricityCard(
      title: 'By factory',
      subtitle:
          '${formatPlantSpan(data.from, data.to)} vs '
          '${formatPlantSpan(data.prevFrom, data.prevTo)} · kWh incl. solar',
      accent: Ucs.chartFacA,
      expand: expand,
      trailing: ChangeBadge(changePct: data.total.changePct),
      child: factories.isEmpty
          ? Text('No factory data', style: Ucs.t13(color: Ucs.muted))
          : horizontal
          ? Align(
              alignment: Alignment.center,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, f) in factories.indexed) ...[
                      if (i > 0)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: VerticalDivider(
                            width: 1,
                            color: ElectricityColors.cardBorder,
                          ),
                        ),
                      Expanded(
                        child: _FactoryBlock(
                          factory: f,
                          scale: scale,
                          currentLabel: curLabel,
                          previousLabel: prevLabel,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              // 1 trang: cac khoi dan deu theo chieu cao, khong de khoang
              // trong don cuoi card.
              mainAxisAlignment: expand
                  ? MainAxisAlignment.spaceEvenly
                  : MainAxisAlignment.start,
              children: [
                for (final (i, f) in factories.indexed) ...[
                  if (i > 0)
                    expand
                        ? divider
                        : const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: divider,
                          ),
                  _FactoryBlock(
                    factory: f,
                    scale: scale,
                    currentLabel: curLabel,
                    previousLabel: prevLabel,
                  ),
                ],
              ],
            ),
    );
  }
}

class _FactoryBlock extends StatelessWidget {
  final PowerFactoryUsage factory;
  final double scale;
  final String currentLabel;
  final String previousLabel;

  const _FactoryBlock({
    required this.factory,
    required this.scale,
    required this.currentLabel,
    required this.previousLabel,
  });

  static const _tabular = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final f = factory;
    final color = ElectricityColors.factory(f.facId);
    final cur = f.kwh;
    final prev = f.prevKwh;
    final delta = cur != null && prev != null ? cur - prev : null;
    final deltaColor = delta == null || delta.abs() < .5
        ? Ucs.muted
        : delta > 0
        ? ElectricityColors.up
        : ElectricityColors.down;
    final pct = f.changePct;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ElectricityColors.label(f.facId),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t15(w: FontWeight.w600),
              ),
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: fmtPct(f.sharePct),
                    style: Ucs.t13(color: Ucs.text, w: FontWeight.w600),
                  ),
                  TextSpan(text: ' of total', style: Ucs.t11()),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _barRow(currentLabel, cur, color, current: true),
        const SizedBox(height: 4),
        _barRow(
          previousLabel,
          prev,
          Ucs.muted.withValues(alpha: .45),
          current: false,
          trailing: delta == null
              ? null
              : Text(
                  '${_sign(delta)}${fmtKwh(delta.abs())}'
                  '${pct == null ? '' : '  ${_sign(pct)}${pct.abs().toStringAsFixed(1)}%'}',
                  maxLines: 1,
                  style: Ucs.t13(
                    color: deltaColor,
                    w: FontWeight.w600,
                  ).copyWith(fontFeatures: _tabular),
                ),
        ),
      ],
    );
  }

  static String _sign(double v) => v > 0
      ? '+'
      : v < 0
      ? '−'
      : '±';

  Widget _barRow(
    String label,
    double? v,
    Color bar, {
    required bool current,
    Widget? trailing,
  }) {
    final frac = v == null || scale <= 0 ? 0.0 : (v / scale).clamp(0.0, 1.0);
    return SizedBox(
      height: 20,
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: Ucs.t11(color: current ? Ucs.text : Ucs.muted),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: current ? 10 : 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: ElectricityColors.track),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: frac,
                      child: ColoredBox(color: bar),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(
              fmtKwh(v),
              textAlign: TextAlign.right,
              maxLines: 1,
              style:
                  (current
                          ? Ucs.t15(w: FontWeight.w700)
                          : Ucs.t13(color: Ucs.muted))
                      .copyWith(fontFeatures: _tabular),
            ),
          ),
          SizedBox(
            width: 104,
            child: Align(
              alignment: Alignment.centerRight,
              child: trailing == null
                  ? null
                  : FittedBox(fit: BoxFit.scaleDown, child: trailing),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../shared/widgets/price_missing_icon.dart';
import '../../main_layout/ucs_tokens.dart';
import '../helpers/solar_detail_formatters.dart';
import '../models/solar_detail_data.dart';
import 'solar_detail_panel.dart';

/// So sanh chi phi dang thanh ngang (thay 3 o so trung voi hang KPI):
///   Without solar  ████████████████████  $1,240.87
///   With solar     ████████████████░░░░  $1,026.50
///                                  └ Saved $214.37 · 17%
/// Phan "░" (xanh, vien) chinh la khoan tiet kiem - nhin do dai la hieu.
class _CostCompare extends StatelessWidget {
  final SolarCostImpact cost;

  const _CostCompare({required this.cost});

  @override
  Widget build(BuildContext context) {
    final normal = cost.normalCostUsd;
    final solar = cost.solarCostUsd;

    if (normal == null || solar == null || normal <= 0) {
      return Center(
        child: Text('No tariff for this month', style: Ucs.t13(color: Ucs.muted)),
      );
    }

    final ratio = (solar / normal).clamp(0.0, 1.0);
    final saving = cost.savingUsd ?? (normal - solar);
    final pct = cost.savingPercent ?? (1 - ratio) * 100;

    Widget row({
      required String label,
      required String note,
      required double value,
      required Widget bar,
    }) {
      return Row(
        children: [
          SizedBox(
            width: 112,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: Ucs.t13(w: FontWeight.w600)),
                Text(note, style: Ucs.t11()),
              ],
            ),
          ),
          Expanded(child: SizedBox(height: 14, child: bar)),
          const SizedBox(width: 12),
          SizedBox(
            width: 96,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(SolarDetailFormatters.usd(value), style: Ucs.t15()),
                  ),
                ),
                PriceMissingIcon(visible: cost.priceMissing),
              ],
            ),
          ),
        ],
      );
    }

    BoxDecoration fill(Color c, {bool right = true}) => BoxDecoration(
      gradient: LinearGradient(colors: [c.withValues(alpha: .45), c]),
      borderRadius: BorderRadius.horizontal(
        left: const Radius.circular(4),
        right: right ? const Radius.circular(4) : Radius.zero,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        return Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(
              label: 'Without solar',
              note: 'EVN tariff × 100%',
              value: normal,
              bar: DecoratedBox(decoration: fill(SolarDetailColors.cyan)),
            ),
            row(
              label: 'With solar',
              note: 'EVN tariff × 83%',
              value: solar,
              bar: LayoutBuilder(
                builder: (context, c) => Row(
                  children: [
                    SizedBox(
                      width: c.maxWidth * ratio,
                      child: DecoratedBox(
                        decoration: fill(SolarDetailColors.yellow, right: false),
                      ),
                    ),
                    // Khoan tiet kiem: o rong vien xanh.
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Ucs.good.withValues(alpha: .14),
                          borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                          border: Border.all(color: Ucs.good.withValues(alpha: .7)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Nhan tiet kiem canh phai, ngay duoi phan xanh.
            Padding(
              padding: const EdgeInsets.only(left: 112, right: 108),
              child: Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.savings_rounded, size: 14, color: Ucs.good),
                    const SizedBox(width: 6),
                    Text('Saved ', style: Ucs.t13(color: Ucs.muted)),
                    Text(
                      SolarDetailFormatters.usd(saving),
                      style: Ucs.t15(color: Ucs.good),
                    ),
                    Text(
                      '  ·  ${pct.toStringAsFixed(0)}%',
                      style: Ucs.t13(color: Ucs.good, w: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Panel COST & ENVIRONMENT: chi phi, tiet kiem va tac dong moi truong.
class SolarImpactPanel extends StatelessWidget {
  final SolarDetailData data;

  /// yyyyMM, dung cho tieu de panel.
  final String month;

  const SolarImpactPanel({super.key, required this.data, required this.month});

  @override
  Widget build(BuildContext context) {
    final cost = data.costImpact;
    final env = data.environmentalImpact;

    return SolarDetailPanel(
      title:
          'COST & ENVIRONMENT • '
          '${SolarDetailFormatters.monthLabel(month).toUpperCase()}',
      titleColor: SolarDetailColors.green,
      child: Expanded(
        child: Column(
          children: [
            // =====================================================
            // COST
            // =====================================================
            Expanded(flex: 6, child: _CostCompare(cost: cost)),

            const SizedBox(height: 6),

            Divider(height: 1, color: Ucs.border),

            const SizedBox(height: 5),

            // =====================================================
            // ENVIRONMENT
            // =====================================================
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Expanded(
                    child: _impactEnvironment(
                      icon: Icons.eco_rounded,
                      title: 'CO₂ AVOIDED',
                      value: '${env.co2Ton.toStringAsFixed(2)} ton',
                    ),
                  ),

                  _verticalDivider(),

                  Expanded(
                    child: _impactEnvironment(
                      icon: Icons.park_rounded,
                      title: 'TREES',
                      value: SolarDetailFormatters.compact(env.equivalentTrees),
                    ),
                  ),

                  _verticalDivider(),

                  Expanded(
                    child: _impactEnvironment(
                      icon: Icons.science_outlined,
                      title: 'CO₂ FACTOR',
                      value: '${env.co2Factor}',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 4),

            Container(
              height: 25,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: SolarDetailColors.green.withValues(alpha: .05),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: SolarDetailColors.green.withValues(alpha: .13),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 22,
                    color: Ucs.chartRef,
                  ),

                  const SizedBox(width: 5),

                  const Expanded(
                    child: Text(
                      'Solar electricity rate = EVN tariff × 83%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Ucs.muted, fontSize: 13),
                    ),
                  ),

                  Text(
                    'SAVE ${SolarDetailFormatters.percent0(cost.savingPercent)}',
                    style: const TextStyle(
                      color: SolarDetailColors.green,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _impactEnvironment({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: SolarDetailColors.green, size: 22),

        const SizedBox(height: 2),

        Text(
          title,
          style: Ucs.t11(w: FontWeight.w600).copyWith(letterSpacing: .6),
        ),

        const SizedBox(height: 2),

        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              color: Ucs.text,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 40,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      color: Ucs.border,
    );
  }
}

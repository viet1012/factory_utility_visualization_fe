import 'package:flutter/material.dart';

import '../../../shared/widgets/price_missing_icon.dart';
import '../../main_layout/ucs_tokens.dart';
import '../helpers/solar_detail_formatters.dart';
import '../models/solar_detail_data.dart';
import 'solar_detail_panel.dart';

/// Hang KPI tren cung cua Solar Detail.
class SolarDetailKpiSection extends StatelessWidget {
  final SolarDetailData data;

  const SolarDetailKpiSection({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final s = data.summary;
    final cost = data.costImpact;
    final env = data.environmentalImpact;

    return Row(
      children: [
        Expanded(
          child: _SolarKpiTile(
            title: 'CURRENT POWER',
            value: '${SolarDetailFormatters.number(s.currentPowerKw)} kW',
            icon: Icons.wb_sunny_rounded,
            color: SolarDetailColors.yellow,
            note: 'LIVE',
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: _SolarKpiTile(
            title: 'SOLAR ENERGY',
            value: SolarDetailFormatters.energy(s.solarKwh),
            icon: Icons.solar_power_rounded,
            color: SolarDetailColors.yellow,
            note: 'MONTH',
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: _SolarKpiTile(
            title: 'GRID ENERGY',
            value: SolarDetailFormatters.energy(s.gridKwh),
            icon: Icons.electric_bolt_rounded,
            color: SolarDetailColors.cyan,
            note: 'MONTH',
          ),
        ),

        const SizedBox(width: 10),

        // =========================================================
        // NEW
        // =========================================================
        Expanded(
          child: _SolarKpiTile(
            title: 'TOTAL ENERGY',
            value: SolarDetailFormatters.energy(s.totalKwh),
            icon: Icons.energy_savings_leaf_rounded,
            color: Ucs.text,
            note: 'SOLAR + GRID',
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: _SolarKpiTile(
            title: 'SOLAR SHARE',
            value: '${s.solarSharePercent.toStringAsFixed(1)}%',
            icon: Icons.pie_chart_rounded,
            color: SolarDetailColors.yellow,
            note: 'SOLAR / TOTAL',
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: _SolarKpiTile(
            title: 'SOLAR COST',
            value: SolarDetailFormatters.usd(cost.solarCostUsd),
            icon: Icons.attach_money_rounded,
            color: SolarDetailColors.green,
            note: 'RATE × 83%',
            priceMissing: cost.priceMissing,
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: _SolarKpiTile(
            title: 'SAVING',
            value: SolarDetailFormatters.usd(cost.savingUsd),
            icon: Icons.savings_rounded,
            color: SolarDetailColors.green,
            note: SolarDetailFormatters.percent0(cost.savingPercent),
            priceMissing: cost.priceMissing,
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: _SolarKpiTile(
            title: 'CO₂ AVOIDED',
            value: '${env.co2Ton.toStringAsFixed(1)} ton',
            icon: Icons.eco_rounded,
            color: SolarDetailColors.green,
            note: '${SolarDetailFormatters.compact(env.equivalentTrees)} trees',
          ),
        ),
      ],
    );
  }
}

class _SolarKpiTile extends StatelessWidget {
  final String title;

  final String value;

  final IconData icon;

  final Color color;

  final String? note;

  final bool priceMissing;

  const _SolarKpiTile({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.note,
    this.priceMissing = false,
  });

  /// "12,345.6 kWh" -> ("12,345.6", "kWh"): so lon, don vi nho mau xam
  /// (giong KPI Overview). Tien te "$" giu nguyen trong so.
  static (String, String?) _split(String v) {
    final i = v.lastIndexOf(' ');
    if (i <= 0) return (v, null);
    return (v.substring(0, i), v.substring(i + 1));
  }

  @override
  Widget build(BuildContext context) {
    final (number, unit) = _split(value);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
      decoration: solarPanelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Nhan: icon mau + chu in hoa xam (mau chi lam diem nhan).
          Row(
            children: [
              Icon(icon, color: color, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(w: FontWeight.w600).copyWith(letterSpacing: .6),
                ),
              ),
            ],
          ),

          const Spacer(),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(number, maxLines: 1, style: Ucs.t24()),
                if (unit != null) ...[
                  const SizedBox(width: 4),
                  Text(unit, style: Ucs.t13(color: Ucs.muted)),
                ],
                PriceMissingIcon(visible: priceMissing),
              ],
            ),
          ),

          if (note != null) ...[
            const SizedBox(height: 4),
            Text(
              note!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t11(),
            ),
          ],
        ],
      ),
    );
  }
}

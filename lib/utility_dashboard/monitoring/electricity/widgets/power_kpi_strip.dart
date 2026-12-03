import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../shared/widgets/price_missing_icon.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import '../model/power_usage.dart';
import 'electricity_style.dart';

/// Hang KPI dau trang (giong hang KPI Overview): Energy | Cost | Month
/// forecast | Solar coverage. O nao khong co du lieu thi an, cac o con lai
/// dan deu het chieu rong.
class PowerKpiStrip extends StatelessWidget {
  final PowerUsageResponse data;

  const PowerKpiStrip({super.key, required this.data});

  /// Chieu cao co dinh moi o: so hero tu thu nho neu khong du cho.
  static const double tileHeight = 116;

  static const double _gap = Ucs.gap;
  static const double _minTileWidth = 200;

  @override
  Widget build(BuildContext context) {
    final total = data.total;
    final forecast = data.forecast;
    final solar = data.solarBand;

    final tiles = <Widget>[
      _EnergyTile(data: data),
      if (total.usd != null) _CostTile(total: total),
      if (forecast != null) _ForecastTile(forecast: forecast),
      if (solar != null) _SolarTile(band: solar, totalKwh: total.kwh),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= tiles.length * _minTileWidth) {
          return SizedBox(
            height: tileHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, tile) in tiles.indexed) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  Expanded(child: tile),
                ],
              ],
            ),
          );
        }
        final cols = box.maxWidth >= _minTileWidth * 2 + _gap ? 2 : 1;
        final width = (box.maxWidth - _gap * (cols - 1)) / cols;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final tile in tiles)
              SizedBox(width: width, height: tileHeight, child: tile),
          ],
        );
      },
    );
  }
}

// ============================================================
// TILES
// ============================================================

class _EnergyTile extends StatelessWidget {
  final PowerUsageResponse data;

  const _EnergyTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final total = data.total;
    final kwh = total.kwh;
    final prev = total.prevKwh;
    final delta = (kwh != null && prev != null) ? kwh - prev : null;
    final prevRange = formatPlantRange(data.prevFrom, data.prevTo);

    final deltaText = delta == null
        ? ''
        : '  ·  ${delta >= 0 ? '+' : '-'}${fmtKwh(delta.abs())}';

    final max = [kwh ?? 0, prev ?? 0].reduce((a, b) => a > b ? a : b);

    return _KpiTile(
      icon: UtilityKind.elec.icon,
      accent: Ucs.elec,
      label: 'Energy used',
      trailing: total.changePct == null
          ? null
          : ChangeBadge(changePct: total.changePct, fontSize: 13),
      value: fmtKwh(kwh),
      unit: 'kWh',
      footnote: 'vs $prevRange  ${fmtKwh(prev)} kWh$deltaText',
      bar: CompareBars(current: kwh, previous: prev, max: max, color: Ucs.elec),
    );
  }
}

class _CostTile extends StatelessWidget {
  final PowerUsageTotal total;

  const _CostTile({required this.total});

  @override
  Widget build(BuildContext context) {
    return _KpiTile(
      icon: Icons.payments_outlined,
      accent: Ucs.elec,
      label: 'Energy cost',
      trailing: PriceMissingIcon(visible: total.priceMissing, size: 15),
      value: formatValue(total.usd, decimals: 0),
      valueColor: Ucs.elec,
      unit: 'USD',
      footnote: 'Blended ${fmtRate(total.blendedRate)} / kWh',
    );
  }
}

class _ForecastTile extends StatelessWidget {
  final PowerUsageForecast forecast;

  const _ForecastTile({required this.forecast});

  @override
  Widget build(BuildContext context) {
    final days = forecast.daysInMonth;
    final day = forecast.dayOfMonth.clamp(0, days > 0 ? days : 0);
    final fraction = days > 0 ? day / days : 0.0;

    return _KpiTile(
      icon: Icons.insights_rounded,
      accent: Ucs.chartFacA,
      label: 'Month forecast',
      tooltip:
          'Projected month total at the current pace, '
          'compared with last month',
      trailing: forecast.changePctVsPrevMonth == null
          ? null
          : ChangeBadge(changePct: forecast.changePctVsPrevMonth, fontSize: 13),
      value: fmtKwh(forecast.projectedKwh),
      unit: 'kWh',
      footnote:
          'Day $day of $days  ·  ${fmtKwh(forecast.monthToDateKwh)} kWh so far',
      bar: _ProgressBar(
        fraction: fraction,
        color: Ucs.chartFacA,
        striped: true,
      ),
    );
  }
}

class _SolarTile extends StatelessWidget {
  final PowerSupplyBand band;
  final double? totalKwh;

  const _SolarTile({required this.band, required this.totalKwh});

  @override
  Widget build(BuildContext context) {
    final share = band.sharePct;

    return _KpiTile(
      icon: Icons.wb_sunny_outlined,
      accent: Ucs.solar,
      label: 'Solar coverage',
      tooltip: 'Share of total energy supplied by solar',
      value: formatValue(share, decimals: 1),
      valueColor: Ucs.solar,
      unit: '%',
      footnote: '${fmtMwh(band.kwh)} of ${fmtMwh(totalKwh)} MWh from solar',
      bar: _ProgressBar(
        fraction: ((share ?? 0) / 100).clamp(0.0, 1.0),
        gradient: Ucs.solarGradient,
      ),
    );
  }
}

// ============================================================
// FRAME
// ============================================================

/// O KPI: nhan chu hoa nho + icon mau utility, so hero t36 net manh, dong
/// ghi chu (so trang, chu xam) va mot thanh tien do / so sanh mong o day.
/// O khong co thanh van giu cho trong de cac o cung hang thang nhau.
class _KpiTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final Widget? trailing;
  final String value;
  final Color? valueColor;
  final String unit;
  final String footnote;
  final Widget? bar;
  final String? tooltip;

  const _KpiTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.unit,
    required this.footnote,
    this.trailing,
    this.valueColor,
    this.bar,
    this.tooltip,
  });

  /// Du cho CompareBars (6 + 3 + 3) va thanh tien do (6).
  static const double _barSlot = 12;

  @override
  Widget build(BuildContext context) {
    // Chieu cao do cha quyet dinh (PowerKpiStrip.tileHeight); so hero nam
    // trong Expanded + FittedBox -> chi thu nho, khong bao gio tran.
    final tile = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: Ucs.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 22,
            child: Row(
              children: [
                Icon(icon, size: 16, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: electricityCaps(),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    UcsFadeText(
                      value,
                      style: Ucs.t36(color: valueColor ?? Ucs.text),
                    ),
                    const SizedBox(width: 8),
                    Text(unit, style: Ucs.t13(color: Ucs.muted)),
                  ],
                ),
              ),
            ),
          ),
          Text.rich(
            TextSpan(children: emphasizeNumbers(footnote)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: _barSlot,
            child: Align(alignment: Alignment.topCenter, child: bar),
          ),
        ],
      ),
    );

    final message = tooltip;
    if (message == null) return tile;
    return Tooltip(
      message: message,
      waitDuration: const Duration(milliseconds: 400),
      child: tile,
    );
  }
}

/// Thanh tien do mong; [striped]: phan con lai soc cheo (thang chua het).
class _ProgressBar extends StatelessWidget {
  final double fraction;
  final Color? color;
  final List<Color>? gradient;
  final bool striped;

  const _ProgressBar({
    required this.fraction,
    this.color,
    this.gradient,
    this.striped = false,
  });

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: ElectricityColors.track,
              child: striped
                  ? CustomPaint(
                      painter: StripePainter(Ucs.border.withValues(alpha: .9)),
                    )
                  : null,
            ),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: f,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: gradient == null ? color : null,
                  gradient: gradient == null
                      ? null
                      : LinearGradient(colors: gradient!),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

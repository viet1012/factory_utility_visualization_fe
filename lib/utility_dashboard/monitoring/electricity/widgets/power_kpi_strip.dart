import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../shared/widgets/price_missing_icon.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import '../model/power_usage.dart';
import 'electricity_style.dart';
import 'supply_mix_card.dart' show supplyColor;

/// Hang KPI dau trang (giong hang KPI Overview): Energy | Cost | Month
/// forecast | Solar coverage. O nao khong co du lieu thi an, cac o con lai
/// dan deu het chieu rong.
class PowerKpiStrip extends StatelessWidget {
  final PowerUsageResponse data;

  const PowerKpiStrip({super.key, required this.data});

  /// Chieu cao co dinh moi o: so hero tu thu nho neu khong du cho.
  static const double tileHeight = 116;

  @override
  Widget build(BuildContext context) {
    final total = data.total;
    final forecast = data.forecast;
    final solar = data.solarBand;

    final tiles = <Widget>[
      _EnergyTile(data: data),
      if (total.usd != null) _CostTile(data: data),
      if (forecast != null) _ForecastTile(forecast: forecast),
      if (solar != null) _SolarTile(band: solar, totalKwh: total.kwh),
    ];

    return KpiTileRow(tiles: tiles);
  }
}

/// Hang o KPI cao [PowerKpiStrip.tileHeight]: du rong thi 1 hang dan deu,
/// hep thi 2 / 1 cot. Dung chung Live va Report.
class KpiTileRow extends StatelessWidget {
  final List<Widget> tiles;

  const KpiTileRow({super.key, required this.tiles});

  static const double _gap = Ucs.gap;
  static const double _minTileWidth = 200;
  static const double tileHeight = PowerKpiStrip.tileHeight;

  @override
  Widget build(BuildContext context) {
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

  /// Nhan ngan cho hang so sanh: 'Dec 4' neu vua, khong thi This / Prev.
  static String _short(String range, String fallback) =>
      range != kMissingValue && range.length <= 8 ? range : fallback;

  @override
  Widget build(BuildContext context) {
    final total = data.total;
    final kwh = total.kwh;
    final prev = total.prevKwh;
    final delta = (kwh != null && prev != null) ? kwh - prev : null;
    final prevRange = formatPlantRange(data.prevFrom, data.prevTo);

    return KpiTile(
      label: 'Energy used',
      tooltip: 'Compared with $prevRange over the same hours',
      trailing: total.changePct == null
          ? null
          : ChangeBadge(changePct: total.changePct, fontSize: 13),
      value: fmtKwh(kwh),
      unit: 'kWh',
      detail: _CompareRows(
        current: kwh,
        previous: prev,
        currentLabel: _short(formatPlantRange(data.from, data.to), 'This'),
        previousLabel: _short(prevRange, 'Prev'),
        delta: delta,
      ),
    );
  }
}

/// Hai thanh ngang cung thang do, co nhan + so o moi hang:
///   Dec 4  ██████████████████████  29,043
///   Dec 3  ██████████████████████  29,086  -43
/// Gan bang nhau thi hai thanh dai bang nhau - doc ngay ra "khong doi".
class _CompareRows extends StatelessWidget {
  final double? current;
  final double? previous;
  final String currentLabel;
  final String previousLabel;
  final double? delta;

  const _CompareRows({
    required this.current,
    required this.previous,
    required this.currentLabel,
    required this.previousLabel,
    required this.delta,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // O hep (tablet / 2 cot): bo cot chenh lech, badge % da the hien roi.
    builder: (context, box) => _rows(showDelta: box.maxWidth >= 240),
  );

  Widget _rows({required bool showDelta}) {
    final scale = _maxOf([current, previous]);
    final d = delta;
    final deltaColor = d == null || d == 0
        ? Ucs.muted
        : d > 0
        ? ElectricityColors.up
        : ElectricityColors.down;
    final deltaText = d == null
        ? ''
        : '${d > 0
              ? '+'
              : d < 0
              ? '−'
              : '±'}${fmtKwh(d.abs())}';

    Widget row(
      String label,
      double? v,
      Color bar,
      TextStyle valueStyle, {
      String? extra,
    }) {
      return SizedBox(
        height: 17,
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: Ucs.t11(color: Ucs.muted),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 8,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: ElectricityColors.track),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: _frac(v, scale),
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
                style: valueStyle.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (showDelta)
              SizedBox(
                width: 52,
                child: Text(
                  extra ?? '',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  style: Ucs.t11(color: deltaColor, w: FontWeight.w600)
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row(
          currentLabel,
          current,
          Ucs.elec,
          Ucs.t13(color: Ucs.text, w: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        row(
          previousLabel,
          previous,
          Ucs.muted.withValues(alpha: .55),
          Ucs.t13(color: Ucs.muted),
          extra: deltaText,
        ),
      ],
    );
  }
}

/// Tiền điện + cơ cấu theo khung giá (gộp Energy supply mix): thanh %
/// từng khung (kWh) và USD từng khung ngay dưới -> cộng lại = số tiền lớn.
class _CostTile extends StatelessWidget {
  final PowerUsageResponse data;

  const _CostTile({required this.data});

  static String _shortOf(PowerSupplyBand b) => switch (b.type) {
    PowerSupplyBandType.highPeak => 'High',
    PowerSupplyBandType.normal => 'Normal',
    PowerSupplyBandType.lowPeak => 'Low',
    PowerSupplyBandType.solar => 'Solar',
    _ => b.label,
  };

  @override
  Widget build(BuildContext context) {
    final total = data.total;
    final bands = data.supplyMix
        .where((b) => (b.sharePct ?? 0) > 0)
        .toList(growable: false);

    return KpiTile(
      label: 'Energy cost',
      tooltip:
          'Cost by time-of-use band (solar at 83% of tariff).\n'
          'Bar = share of kWh per band; hover a band for MWh and rate.',
      trailing: PriceMissingIcon(visible: total.priceMissing, size: 15),
      value: formatValue(total.usd, decimals: 0),
      valueColor: Ucs.elec,
      unit: 'USD  ·  ${fmtRate(total.blendedRate)} / kWh',
      footnote: bands.isEmpty
          ? 'Blended ${fmtRate(total.blendedRate)} / kWh'
          : null,
      detail: bands.isEmpty
          ? null
          : MixDetail(
              parts: [
                for (final b in bands)
                  MixPart(
                    short: _shortOf(b),
                    color: supplyColor(b.type),
                    pct: b.sharePct,
                    amount: fmtUsd(b.usd),
                    tooltip:
                        '${b.label}  ${fmtPct(b.sharePct)}\n'
                        '${fmtMwh(b.kwh)} MWh  @ ${fmtRate(b.rate)}  '
                        '= ${fmtUsd(b.usd)}',
                  ),
              ],
            ),
    );
  }
}

/// Một đoạn của [MixDetail]: nhãn ngắn, màu, % trên thanh, số tiền.
class MixPart {
  final String short;
  final Color color;
  final double? pct;
  final String amount;
  final String tooltip;

  const MixPart({
    required this.short,
    required this.color,
    required this.pct,
    required this.amount,
    required this.tooltip,
  });
}

/// Thanh tỷ trọng theo khung (% trong đoạn) + dòng tiền từng khung.
class MixDetail extends StatelessWidget {
  final List<MixPart> parts;

  const MixDetail({super.key, required this.parts});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 16,
            child: Row(
              children: [
                for (final (i, b) in parts.indexed)
                  Expanded(
                    flex: (((b.pct ?? 0) * 10).round()).clamp(5, 1000),
                    child: Tooltip(
                      message: b.tooltip,
                      waitDuration: const Duration(milliseconds: 200),
                      child: Container(
                        margin: EdgeInsets.only(
                          right: i == parts.length - 1 ? 0 : 2,
                        ),
                        color: b.color,
                        alignment: Alignment.center,
                        child: LayoutBuilder(
                          builder: (context, c) => c.maxWidth < 28
                              ? const SizedBox.shrink()
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    fmtPct(b.pct),
                                    style: Ucs.t11(
                                      color: Ucs.bg,
                                      w: FontWeight.w800,
                                    ).copyWith(height: 1),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              children: [
                for (final (i, b) in parts.indexed) ...[
                  if (i > 0)
                    TextSpan(
                      text: '  ·  ',
                      style: Ucs.t11(color: Ucs.chartRef),
                    ),
                  TextSpan(
                    text: '${b.short} ',
                    style: Ucs.t11(color: b.color, w: FontWeight.w700),
                  ),
                  TextSpan(
                    text: b.amount,
                    style: Ucs.t11(color: Ucs.text, w: FontWeight.w600)
                        .copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ],
              ],
            ),
            maxLines: 1,
          ),
        ),
      ],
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
    final mtd = forecast.monthToDateKwh;
    final projected = forecast.projectedKwh;
    final pct = forecast.changePctVsPrevMonth;
    // Tong thang truoc suy ra tu % thay doi (BE khong tra truc tiep).
    final prevMonth = (projected != null && pct != null && pct > -100)
        ? projected / (1 + pct / 100)
        : null;
    final scale = _maxOf([projected, prevMonth, mtd]);
    final mtdFrac = _frac(mtd, scale);

    return KpiTile(
      label: 'Month forecast',
      tooltip:
          'Projected month total at the current pace.\n'
          'Solid = used so far, light = projected rest, tick = last month',
      trailing: pct == null ? null : ChangeBadge(changePct: pct, fontSize: 13),
      value: fmtKwh(projected),
      unit: 'kWh',
      footnote: 'Day $day of $days  ·  ${fmtKwh(mtd)} kWh so far',
      bar: KpiBulletBar(
        segments: [
          (mtdFrac, Ucs.chartFacA),
          (
            (_frac(projected, scale) - mtdFrac).clamp(0.0, 1.0),
            Ucs.chartFacA.withValues(alpha: .35),
          ),
        ],
        marker: prevMonth == null ? null : _frac(prevMonth, scale),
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

    return KpiTile(
      label: 'Solar coverage',
      tooltip: 'Share of total energy supplied by solar',
      value: formatValue(share, decimals: 1),
      valueColor: Ucs.solar,
      unit: '%',
      footnote: '${fmtMwh(band.kwh)} of ${fmtMwh(totalKwh)} MWh from solar',
      bar: KpiBulletBar(
        segments: [(((share ?? 0) / 100).clamp(0.0, 1.0), Ucs.solar)],
      ),
    );
  }
}

double _maxOf(List<double?> values) =>
    values.whereType<double>().fold(0.0, (a, b) => b > a ? b : a);

double _frac(double? v, double scale) =>
    (v == null || scale <= 0) ? 0 : (v / scale).clamp(0.0, 1.0);

// ============================================================
// FRAME
// ============================================================

/// O KPI: nhan chu hoa nho (khong icon - icon dien da co o tab + tieu de),
/// so hero t36, dong ghi chu va mot bullet bar mong o day.
/// O khong co thanh van giu cho trong de cac o cung hang thang nhau.
class KpiTile extends StatelessWidget {
  final String label;
  final Widget? trailing;
  final String value;
  final Color? valueColor;
  final String unit;
  final String? footnote;
  final Widget? bar;

  /// Thay ca footnote + bar (cao [_detailHeight]).
  final Widget? detail;
  final String? tooltip;

  const KpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.footnote,
    this.detail,
    this.trailing,
    this.valueColor,
    this.bar,
    this.tooltip,
  });

  /// Du cho bullet bar (track 4 + vach marker 12).
  static const double _barSlot = 12;

  /// footnote (~18) + 8 + bar slot -> cac o cung hang van thang nhau.
  static const double _detailHeight = 38;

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
          if (detail case final d?)
            SizedBox(
              height: _detailHeight,
              child: Align(alignment: Alignment.bottomCenter, child: d),
            )
          else ...[
            Text.rich(
              TextSpan(children: emphasizeNumbers(footnote ?? '')),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: _barSlot,
              child: Align(alignment: Alignment.topCenter, child: bar),
            ),
          ],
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

/// Bullet bar kieu bao cao: track mong 4 px, cac doan [segments] noi tiep
/// tu trai (fraction 0..1 cua thang do), [marker] = vach dung moc so sanh
/// (ky truoc / thang truoc). Khong gradient, khong soc - doc nhanh tren TV.
class KpiBulletBar extends StatelessWidget {
  final List<(double, Color)> segments;
  final double? marker;

  const KpiBulletBar({super.key, required this.segments, this.marker});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 12,
      width: double.infinity,
      child: CustomPaint(
        painter: _BulletPainter(
          segments: segments,
          marker: marker,
          track: ElectricityColors.track,
          markerColor: Ucs.text.withValues(alpha: .85),
        ),
      ),
    );
  }
}

class _BulletPainter extends CustomPainter {
  final List<(double, Color)> segments;
  final double? marker;
  final Color track;
  final Color markerColor;

  _BulletPainter({
    required this.segments,
    required this.marker,
    required this.track,
    required this.markerColor,
  });

  static const double _barH = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final top = (size.height - _barH) / 2;
    final bar = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, top, size.width, _barH),
      const Radius.circular(_barH / 2),
    );
    canvas.drawRRect(bar, Paint()..color = track);

    canvas.save();
    canvas.clipRRect(bar);
    var x = 0.0;
    for (final (f, color) in segments) {
      final w = f.clamp(0.0, 1.0) * size.width;
      if (w <= 0) continue;
      canvas.drawRect(Rect.fromLTWH(x, top, w, _barH), Paint()..color = color);
      x += w;
    }
    canvas.restore();

    final m = marker;
    if (m != null && size.width > 2) {
      final mx = (m.clamp(0.0, 1.0) * size.width).clamp(1.0, size.width - 1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(mx, size.height / 2),
            width: 2,
            height: size.height,
          ),
          const Radius.circular(1),
        ),
        Paint()..color = markerColor,
      );
    }
  }

  @override
  bool shouldRepaint(_BulletPainter old) =>
      old.marker != marker ||
      old.track != track ||
      old.markerColor != markerColor ||
      !_sameSegments(old.segments, segments);

  static bool _sameSegments(List<(double, Color)> a, List<(double, Color)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

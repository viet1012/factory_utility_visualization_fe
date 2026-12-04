import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../models/utility_hourly_dashboard_response.dart'
    show HourlyTouBand, TouBand;
import '../../shared/widgets/glyph_spans.dart';
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'trend_card.dart' show kWaterSeriesColors;
import 'ucs_tokens.dart';
import 'ucs_widgets.dart';
import 'utility_limits_store.dart';

/// Chieu cao the TODAY duoi trend (trend lay phan con lai).
const double kTodayCardHeight = 214;

/// The TODAY bo sung cho trend (khong lap lai trend):
/// - Dien: "Hom nay theo gio" - cot hom nay + net dut hom qua, dinh tai gio
///   nao. An khi trend dang o Hourly (trung noi dung).
/// - Nuoc / khi: "Hom nay theo nha may" - moi fac 1 thanh: dai min-max hom
///   nay, cham = hien tai, vach do = nguong. Doc 1 lan biet fac nao sat nguong.
bool showTodayCard(UtilityKind utility, TrendRange range) =>
    !(utility == UtilityKind.elec && range == TrendRange.hourly);

Set<SeriesKey> todayKeys({
  required UtilityKind utility,
  required String site,
}) => utility == UtilityKind.elec
    ? {SeriesKey.hourly(site)}
    : {for (final f in FactoryId.values) SeriesKey.hourly(f.facId)};

class TodayCard extends StatelessWidget {
  final UtilityKind utility;

  /// Pham vi dien (KVH / fac dang chon).
  final String site;

  /// Nuoc / khi: fac dang chon noi len, fac khac mo.
  final FactoryId? selectedFactory;

  const TodayCard({
    super.key,
    required this.utility,
    required this.site,
    required this.selectedFactory,
  });

  @override
  Widget build(BuildContext context) {
    final keys = todayKeys(utility: utility, site: site);
    // Chi rebuild (ve lai chart) khi cac key cua the doi.
    context.select<OverviewSeriesStore, SeriesSnapshot>(
      (s) => s.snapshotOf(keys),
    );
    final store = context.read<OverviewSeriesStore>();
    final hasData = keys.any(store.hasData);
    final loading = !hasData && keys.any(store.isLoading);

    final Widget body = utility == UtilityKind.elec
        ? _ElecToday(store: store, site: site)
        : _SensorToday(
            store: store,
            utility: utility,
            selected: selectedFactory,
          );

    return Container(
      height: kTodayCardHeight,
      decoration: Ucs.card(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: UcsLoadSwitcher(
        loading: loading,
        skeleton: const _TodaySkeleton(),
        child: KeyedSubtree(key: ValueKey('today-$utility'), child: body),
      ),
    );
  }
}

/// Tieu de chung: "TODAY · by hour" + phan phai.
class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;

  const _Header({required this.title, required this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, style: Ucs.t15()),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t13(color: Ucs.muted),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

// ============================================================
// ELECTRICITY: TODAY BY HOUR
// ============================================================

class _ElecToday extends StatelessWidget {
  final OverviewSeriesStore store;
  final String site;

  const _ElecToday({required this.store, required this.site});

  @override
  Widget build(BuildContext context) {
    final rows = store.hourly(site)?.electricity ?? const [];
    final touRuns = touBandRuns(store.hourly(site)?.touBands ?? const []);
    final nowHour = DateTime.now().hour;
    // Gio tuong lai (BE co the tra 0) -> bo.
    final today = [
      for (final p in hourlyEnergySeries(rows))
        if (p.x.hour <= nowHour) p,
    ];
    final yesterday = hourlyEnergyYesterday(rows);
    final cmp = todayVsYesterday(today, yesterday, sum: true);

    TrendPoint? peak;
    for (final p in today) {
      if (peak == null || p.y > peak.y) peak = p;
    }

    final pct = cmp?.percent;
    final scope = FactoryId.tryParse(site)?.label ?? 'KVH';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          title: 'Today · by hour',
          subtitle: cmp == null
              ? '$scope · kWh per hour'
              : '$scope · ${formatNumber(cmp.current)} kWh so far',
          trailing: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (peak != null)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Peak ',
                        style: Ucs.t13(color: Ucs.muted),
                      ),
                      TextSpan(
                        text: DateFormat('HH:00').format(peak.x),
                        style: Ucs.t13(color: Ucs.elec, w: FontWeight.w600),
                      ),
                      TextSpan(
                        text: '  ${formatNumber(peak.y)} kWh',
                        style: Ucs.t13(w: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 2),
              if (pct != null && pct.isFinite)
                Tooltip(
                  message:
                      'Same ${cmp!.days} hours: today ${formatNumber(cmp.current)} '
                      'vs yesterday ${formatNumber(cmp.previous)} kWh',
                  child: Text.rich(
                    TextSpan(
                      children: [
                        arrowSpan(pct >= 0, pct > 0 ? Ucs.warn : Ucs.good, 13),
                        TextSpan(
                          text: '${pct.abs().toStringAsFixed(1)}%',
                          style: Ucs.t13(
                            color: pct > 0 ? Ucs.warn : Ucs.good,
                            w: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text: ' vs yesterday',
                          style: Ucs.t13(color: Ucs.muted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: today.isEmpty && yesterday.isEmpty
              ? Center(
                  child: Text(
                    'No data today',
                    style: Ucs.t13(color: Ucs.muted),
                  ),
                )
              : RepaintBoundary(
                  child: _HourChart(
                    today: today,
                    yesterday: yesterday,
                    peak: peak,
                    touRuns: touRuns,
                  ),
                ),
        ),
        if (touRuns.isNotEmpty) ...[
          const SizedBox(height: 4),
          _TouLegend(runs: touRuns),
        ],
      ],
    );
  }
}

// ============================================================
// KHUNG GIO DIEN (TOU): cao diem / thap diem
// ============================================================

/// Mau khung gio - giong man Electric consumption (ConsumptionColors).
Color touColor(TouBand band) => switch (band) {
  TouBand.highPeak => Ucs.chartFacC,
  TouBand.lowPeak => Ucs.chartFacB,
  TouBand.normal => Ucs.chartFacA,
};

/// Mot doan lien tuc cung khung, don vi gio trong ngay (vd 9.5 -> 11.5).
class TouRun {
  final TouBand band;
  final double start;
  final double end;

  const TouRun(this.band, this.start, this.end);

  String get label {
    String hm(double h) {
      final m = (h * 60).round();
      final hh = (m ~/ 60) % 24;
      final mm = m % 60;
      return mm == 0
          ? hh.toString().padLeft(2, '0')
          : '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
    }

    return '${hm(start)}–${hm(end)}';
  }
}

/// Gom cac gio lien tiep cung khung (chi cao diem / thap diem; binh thuong
/// khong to). Gio chuyen khung (fraction < 1): phan khung nam o CUOI gio dau
/// va DAU gio cuoi cua doan -> 09:00 (0.5) .. 11:00 (0.5) = 09:30–11:30.
List<TouRun> touBandRuns(List<HourlyTouBand> bands) {
  final byHour = {for (final b in bands) b.scaleHour: b};
  final runs = <TouRun>[];
  var h = 0;
  while (h < 24) {
    final first = byHour[h];
    if (first == null || first.band == TouBand.normal) {
      h++;
      continue;
    }
    var last = first;
    while (last.scaleHour + 1 < 24 &&
        byHour[last.scaleHour + 1]?.band == first.band) {
      last = byHour[last.scaleHour + 1]!;
    }
    final single = identical(first, last);
    final start =
        first.scaleHour + (single ? 0.0 : 1 - first.fraction.clamp(0.0, 1.0));
    final end = last.scaleHour + (single ? 1.0 : last.fraction.clamp(0.0, 1.0));
    runs.add(TouRun(first.band, start, end));
    h = last.scaleHour + 1;
  }
  return runs;
}

class _TouLegend extends StatelessWidget {
  final List<TouRun> runs;

  const _TouLegend({required this.runs});

  @override
  Widget build(BuildContext context) {
    Widget item(TouBand band) {
      final ranges = [
        for (final r in runs)
          if (r.band == band) r.label,
      ];
      if (ranges.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: touColor(band).withValues(alpha: .35),
                border: Border.all(color: touColor(band), width: 1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 5),
            Text(band.label, style: Ucs.t11(color: touColor(band))),
            const SizedBox(width: 4),
            Text(ranges.join(', '), style: Ucs.t11(color: Ucs.muted)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [item(TouBand.highPeak), item(TouBand.lowPeak)]),
    );
  }
}

class _HourChart extends StatelessWidget {
  final List<TrendPoint> today;
  final List<TrendPoint> yesterday;
  final TrendPoint? peak;
  final List<TouRun> touRuns;

  const _HourChart({
    required this.today,
    required this.yesterday,
    required this.peak,
    required this.touRuns,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final axisLabel = Ucs.t11();

    // Cot gio h dat tai h:00 (giua cot) -> moc t gio nam o x = t - 0.5h.
    DateTime xAt(double hours) =>
        day.add(Duration(minutes: ((hours - .5) * 60).round()));

    return SfCartesianChart(
      margin: EdgeInsets.zero,
      plotAreaBorderWidth: 0,
      enableAxisAnimation: false,
      tooltipBehavior: TooltipBehavior(
        enable: true,
        header: '',
        color: Ucs.bg,
        borderColor: Ucs.border,
        borderWidth: 1,
        decimalPlaces: 0,
        textStyle: Ucs.t13(),
        format: 'series.name  point.x : point.y kWh',
      ),
      primaryXAxis: DateTimeAxis(
        // Truc co dinh 0h..23h: thay ngay con bao nhieu gio, dinh roi vao luc nao.
        minimum: day.subtract(const Duration(minutes: 30)),
        maximum: day.add(const Duration(hours: 23, minutes: 30)),
        intervalType: DateTimeIntervalType.hours,
        interval: 3,
        dateFormat: DateFormat('HH'),
        labelStyle: axisLabel,
        // Nen khung gio: cao diem cam, thap diem xanh (binh thuong khong to).
        plotBands: <PlotBand>[
          for (final r in touRuns)
            PlotBand(
              start: xAt(r.start),
              end: xAt(r.end),
              color: touColor(r.band),
              opacity: .12,
              borderColor: touColor(r.band).withValues(alpha: .45),
              borderWidth: .8,
            ),
        ],
        majorGridLines: const MajorGridLines(width: 0),
        majorTickLines: const MajorTickLines(size: 0),
        axisLine: const AxisLine(color: Ucs.border),
      ),
      primaryYAxis: NumericAxis(
        minimum: 0,
        desiredIntervals: 3,
        axisLabelFormatter: (args) =>
            ChartAxisLabel(compactAxis(args.value.toDouble()), axisLabel),
        axisLine: const AxisLine(width: 0),
        majorTickLines: const MajorTickLines(size: 0),
        majorGridLines: MajorGridLines(
          width: 1,
          color: Ucs.border.withValues(alpha: .6),
        ),
      ),
      series: <CartesianSeries<TrendPoint, DateTime>>[
        ColumnSeries<TrendPoint, DateTime>(
          name: 'Today',
          dataSource: today,
          xValueMapper: (p, _) => p.x,
          yValueMapper: (p, _) => p.y,
          // Gio dinh: amber sang; gio khac: amber dam hon -> dinh noi len.
          pointColorMapper: (p, _) => identical(p, peak)
              ? Ucs.elec
              : Ucs.chartElec.withValues(alpha: .7),
          width: .72,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          animationDuration: 0,
        ),
        LineSeries<TrendPoint, DateTime>(
          name: 'Yesterday',
          dataSource: yesterday,
          xValueMapper: (p, _) => p.x,
          yValueMapper: (p, _) => p.y,
          color: Ucs.muted.withValues(alpha: .7),
          width: 1.5,
          dashArray: const <double>[5, 4],
          animationDuration: 0,
        ),
      ],
    );
  }
}

// ============================================================
// WATER / AIR: TODAY BY FACTORY (min-max vs limit)
// ============================================================

class _FacRange {
  final FactoryId fac;
  final double? min;
  final double? max;
  final double? now;

  const _FacRange(this.fac, this.min, this.max, this.now);

  bool get hasData => now != null;
}

class _SensorToday extends StatelessWidget {
  final OverviewSeriesStore store;
  final UtilityKind utility;
  final FactoryId? selected;

  const _SensorToday({
    required this.store,
    required this.utility,
    required this.selected,
  });

  String _fmt(double v) =>
      v.toStringAsFixed(utility == UtilityKind.air ? 2 : 1);

  @override
  Widget build(BuildContext context) {
    UtilityLimitsStore.watchOf(context);
    final water = utility == UtilityKind.water;
    // Header: nguong KVH; moi thanh: nguong rieng cua fac (BE), ca 2 phia.
    final kvhBounds = UtilityLimits.bounds(utility);
    LimitBounds boundsOf(FactoryId f) => UtilityLimits.bounds(utility, f.facId);

    final rows = [
      for (final f in FactoryId.values)
        () {
          final h = store.hourly(f.facId);
          final pts = hourlySensorSeries(
            (water ? h?.water : h?.air) ?? const [],
          );
          if (pts.isEmpty) return _FacRange(f, null, null, null);
          final ys = [for (final p in pts) p.y];
          return _FacRange(
            f,
            ys.reduce(math.min),
            ys.reduce(math.max),
            ys.last,
          );
        }(),
    ];

    // Thang chung cho 3 thanh (de so sanh), luon chua nguong.
    final values = [
      for (final r in rows)
        if (r.hasData) ...[r.min!, r.max!],
      ...kvhBounds.values,
      for (final f in FactoryId.values) ...boundsOf(f).values,
    ];
    final minSpan = water ? 4.0 : 1.0;
    var lo = values.isEmpty ? 0.0 : values.reduce(math.min);
    var hi = values.isEmpty ? 1.0 : values.reduce(math.max);
    if (hi - lo < minSpan) {
      final mid = (hi + lo) / 2;
      lo = mid - minSpan / 2;
      hi = mid + minSpan / 2;
    }
    final pad = (hi - lo) * .1;
    lo -= pad;
    hi += pad;

    // Fac sat nguong nhat (nuoc): nhan manh o goc phai.
    _FacRange? hottest;
    if (water) {
      for (final r in rows) {
        if (r.hasData && (hottest == null || r.now! > hottest.now!)) {
          hottest = r;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          title: 'Today · by factory',
          subtitle: water
              ? 'Cooling water now, and its lowest – highest today'
              : 'Air pressure now, and its lowest – highest today',
          trailing: kvhBounds.isEmpty
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(
                      size: const Size(2, 14),
                      painter: _DashPainter(),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      kvhBounds.label(utility.unit),
                      style: Ucs.t13(color: Ucs.limit, w: FontWeight.w600),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final list = [
                for (final r in rows)
                  _FacRow(
                    row: r,
                    utility: utility,
                    lo: lo,
                    hi: hi,
                    bounds: boundsOf(r.fac),
                    dimmed: selected != null && selected != r.fac,
                    flag: identical(r, hottest),
                    fmt: _fmt,
                  ),
              ];
              // Du cao: dan deu; man thap: thu nho ca khoi, khong tran.
              if (box.maxHeight >= rows.length * _FacRow.height) {
                return Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: list,
                );
              }
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: box.maxWidth,
                  child: Column(mainAxisSize: MainAxisSize.min, children: list),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        _RangeLegend(utility: utility, hasLimit: !kvhBounds.isEmpty),
      ],
    );
  }
}

class _FacRow extends StatelessWidget {
  /// Thanh (22) + so min / max ben duoi.
  static const double height = 36;

  final _FacRange row;
  final UtilityKind utility;
  final double lo;
  final double hi;

  /// Nguong 2 phia cua fac (BE).
  final LimitBounds bounds;
  final bool dimmed;
  final bool flag;
  final String Function(double) fmt;

  const _FacRow({
    required this.row,
    required this.utility,
    required this.lo,
    required this.hi,
    required this.bounds,
    required this.dimmed,
    required this.flag,
    required this.fmt,
  });

  @override
  Widget build(BuildContext context) {
    final water = utility == UtilityKind.water;
    final color = water ? kWaterSeriesColors[row.fac]! : Ucs.chartAir;
    final now = row.now;

    // Mau so hien tai theo nguong BE: vuot = do, gan nguong = cam.
    var valueColor = Ucs.text;
    if (now != null) {
      if (bounds.breached(now)) {
        valueColor = Ucs.limit;
      } else if (bounds.near(now)) {
        valueColor = Ucs.warn;
      }
    }

    return Opacity(
      opacity: dimmed ? .45 : 1,
      child: Tooltip(
        message: row.hasData
            ? '${row.fac.label} today: min ${fmt(row.min!)} · max ${fmt(row.max!)} · '
                  'now ${fmt(now!)} ${utility.unit}'
            : '${row.fac.label}: no data today',
        child: Row(
          children: [
            SizedBox(
              width: 56,
              child: Text(row.fac.label, style: Ucs.t13(w: FontWeight.w600)),
            ),
            Expanded(
              child: SizedBox(
                height: 34,
                child: CustomPaint(
                  painter: _RangeBarPainter(
                    lo: lo,
                    hi: hi,
                    min: row.min,
                    max: row.max,
                    now: now,
                    bounds: bounds,
                    color: color,
                    labelStyle: Ucs.t11(),
                    fmt: fmt,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: water ? 84 : 112,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: now == null ? '—' : fmt(now),
                              style: Ucs.t18(color: valueColor),
                            ),
                            TextSpan(
                              text: ' ${utility.unit}',
                              style: Ucs.t11(),
                            ),
                          ],
                        ),
                      ),
                      // Nuoc: xuong dang nong nhat (truoc la mui ten kho hieu).
                      if (flag)
                        Text(
                          'HOTTEST',
                          style: Ucs.t11(
                            color: valueColor == Ucs.text
                                ? Ucs.muted
                                : valueColor,
                            w: FontWeight.w700,
                          ).copyWith(fontSize: 9, letterSpacing: .6),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RangeBarPainter extends CustomPainter {
  final double lo;
  final double hi;
  final double? min;
  final double? max;
  final double? now;

  /// To vung gan nguong (cam) / vuot nguong (do) tren ray, ca 2 phia.
  final LimitBounds bounds;
  final Color color;

  /// Chu so min / max duoi 2 dau dai.
  final TextStyle labelStyle;
  final String Function(double) fmt;

  const _RangeBarPainter({
    required this.lo,
    required this.hi,
    required this.min,
    required this.max,
    required this.now,
    required this.bounds,
    required this.color,
    required this.labelStyle,
    required this.fmt,
  });

  /// Chieu cao phan thanh (tren); phan duoi cho so min / max.
  static const double _barArea = 22;

  @override
  void paint(Canvas canvas, Size size) {
    const dotR = 6.0;
    final left = dotR;
    final width = size.width - dotR * 2;
    double xOf(double v) =>
        left + width * ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    const cy = _barArea / 2;

    // Ray nen.
    const trackH = 6.0;
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, cy - trackH / 2, width, trackH),
      const Radius.circular(3),
    );
    canvas.drawRRect(track, Paint()..color = Ucs.border);

    final low = bounds.low;
    final high = bounds.high;
    final nearBand = bounds.nearBand;
    if (!bounds.isEmpty) {
      canvas.save();
      canvas.clipRRect(track);
      final warn = Paint()..color = Ucs.warn.withValues(alpha: .35);
      final over = Paint()..color = Ucs.limit.withValues(alpha: .35);
      Rect strip(double x0, double x1) =>
          Rect.fromLTRB(x0, cy - trackH / 2, x1, cy + trackH / 2);
      if (high != null) {
        if (nearBand > 0) {
          canvas.drawRect(strip(xOf(high - nearBand), xOf(high)), warn);
        }
        canvas.drawRect(strip(xOf(high), left + width), over);
      }
      if (low != null) {
        if (nearBand > 0) {
          canvas.drawRect(strip(xOf(low), xOf(low + nearBand)), warn);
        }
        canvas.drawRect(strip(left, xOf(low)), over);
      }
      canvas.restore();
    }

    // Dai min-max hom nay.
    final mn = min, mx = max;
    if (mn != null && mx != null) {
      final x0 = xOf(mn), x1 = math.max(xOf(mx), xOf(mn) + 4);
      final band = RRect.fromRectAndRadius(
        Rect.fromLTRB(x0, cy - 5, x1, cy + 5),
        const Radius.circular(5),
      );
      canvas.drawRRect(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: [color.withValues(alpha: .25), color.withValues(alpha: .6)],
          ).createShader(band.outerRect),
      );
      canvas.drawRRect(
        band,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color.withValues(alpha: .8),
      );
    }

    // Vach nguong (net dut doc), moi phia 1 vach.
    final dash = Paint()
      ..color = Ucs.limit
      ..strokeWidth = 1.5;
    for (final l in bounds.values) {
      final x = xOf(l);
      for (var y = 0.0; y < _barArea; y += 5) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + 3, _barArea)),
          dash,
        );
      }
    }

    // So min / max hom nay duoi 2 dau dai (sat nhau thi gop "min – max").
    if (mn != null && mx != null) {
      TextPainter tp(String t) => TextPainter(
        text: TextSpan(text: t, style: labelStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      const ty = _barArea + 1;
      final x0 = xOf(mn), x1 = xOf(mx);
      final a = tp(fmt(mn)), b = tp(fmt(mx));
      double clampX(double x, double w) =>
          x.clamp(0.0, math.max(0.0, size.width - w));
      final ax = clampX(x0 - a.width / 2, a.width);
      final bx = clampX(x1 - b.width / 2, b.width);
      if (ax + a.width + 6 <= bx) {
        a.paint(canvas, Offset(ax, ty));
        b.paint(canvas, Offset(bx, ty));
      } else {
        final both = tp('${fmt(mn)} – ${fmt(mx)}');
        both.paint(
          canvas,
          Offset(clampX((x0 + x1) / 2 - both.width / 2, both.width), ty),
        );
      }
    }

    // Cham hien tai.
    final n = now;
    if (n != null) {
      final c = Offset(xOf(n), cy);
      canvas.drawCircle(
        c,
        dotR + 3,
        Paint()..color = color.withValues(alpha: .25),
      );
      canvas.drawCircle(c, dotR, Paint()..color = color);
      canvas.drawCircle(
        c,
        dotR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RangeBarPainter old) =>
      old.lo != lo ||
      old.hi != hi ||
      old.min != min ||
      old.max != max ||
      old.now != now ||
      old.bounds != bounds ||
      old.color != color ||
      old.labelStyle != labelStyle;
}

/// Chu giai duoi o: `▬ lowest – highest today  ● now  ■ near limit  ┆ limit`.
class _RangeLegend extends StatelessWidget {
  final UtilityKind utility;
  final bool hasLimit;

  const _RangeLegend({required this.utility, required this.hasLimit});

  @override
  Widget build(BuildContext context) {
    Widget item(Widget mark, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 5),
        Text(text, style: Ucs.t11()),
      ],
    );
    Widget box(Color c, {double w = 14, double h = 6}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(3),
      ),
    );

    return Wrap(
      spacing: 14,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        item(box(Ucs.muted.withValues(alpha: .6)), 'lowest – highest today'),
        item(
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: Ucs.muted,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
          ),
          'now',
        ),
        if (hasLimit) ...[
          item(box(Ucs.warn.withValues(alpha: .55)), 'near limit'),
          item(box(Ucs.limit.withValues(alpha: .55)), 'over limit'),
        ],
      ],
    );
  }
}

/// Mau nho "net dut do" canh chu Limit.
class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Ucs.limit
      ..strokeWidth = size.width;
    for (var y = 0.0; y < size.height; y += 5) {
      canvas.drawLine(
        Offset(size.width / 2, y),
        Offset(size.width / 2, math.min(y + 3, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) => false;
}

class _TodaySkeleton extends StatelessWidget {
  const _TodaySkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UcsSkeleton(width: 140, height: 14),
        SizedBox(height: 6),
        UcsSkeleton(width: 220, height: 10),
        SizedBox(height: 18),
        UcsSkeleton(height: 18, radius: 9),
        SizedBox(height: 18),
        UcsSkeleton(height: 18, radius: 9),
        SizedBox(height: 18),
        UcsSkeleton(height: 18, radius: 9),
      ],
    );
  }
}

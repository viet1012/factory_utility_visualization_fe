import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import 'main_header.dart' show UcsSegmented;
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'ucs_tokens.dart';
import 'ucs_widgets.dart';

/// Mau 3 series nuoc (FAC A/B/C): cung sac do nuoc, khac do sang.
const Map<FactoryId, Color> kWaterSeriesColors = {
  FactoryId.a: Color(0xFF9ADCFB),
  FactoryId.b: Ucs.water,
  FactoryId.c: Color(0xFF1B86C2),
};

class TrendSeries {
  final String name;
  final Color color;
  final List<TrendPoint> points;
  final bool emphasized;

  const TrendSeries({
    required this.name,
    required this.color,
    required this.points,
    this.emphasized = true,
  });
}

/// Cac key store ma trend card can cho (utility, range, site, thang).
Set<SeriesKey> trendKeys({
  required UtilityKind utility,
  required TrendRange range,
  required String site,
  required String monthKey,
}) {
  final water = utility == UtilityKind.water;
  switch (range) {
    case TrendRange.minutely:
      return {SeriesKey.minute(water ? 'KVH' : site)};
    case TrendRange.hourly:
      return water
          ? {for (final f in FactoryId.values) SeriesKey.hourly(f.facId)}
          : {SeriesKey.hourly(site)};
    case TrendRange.daily:
      return water
          ? {for (final f in FactoryId.values) SeriesKey.daily(f.facId, monthKey)}
          : {SeriesKey.daily(site, monthKey)};
  }
}

/// Dinh dang so theo utility: dien day du (12,345; so nho 31.9), nuoc 1 so
/// le, khi 2 so le.
String _value(double v, UtilityKind utility) => switch (utility) {
  UtilityKind.elec => formatNumber(v, smallDigits: v.abs() < 100 ? 1 : 0),
  UtilityKind.water => v.toStringAsFixed(1),
  UtilityKind.air => v.toStringAsFixed(2),
};

/// Trend card: tieu de = utility + range, segmented Minutely/Hourly/Daily,
/// Max + thoi diem ben phai. Line (minutely/hourly), cot (daily). Duong
/// nguong do net dut co nhan. Nuoc: 3 series FAC A/B/C + legend. Dien
/// daily: cot chong Grid + Solar (nhu chart DAILY cu).
class TrendCard extends StatelessWidget {
  final UtilityKind utility;
  final TrendRange range;
  final ValueChanged<TrendRange> onRangeChanged;

  /// Pham vi du lieu dien / khi: toa nha dang chon tren ban do, chua chon
  /// thi site cua header (KVH / Fac_X).
  final String site;
  final String monthKey;

  /// null (KVH): 3 series nuoc dam nhu nhau.
  final FactoryId? selectedFactory;

  const TrendCard({
    super.key,
    required this.utility,
    required this.range,
    required this.onRangeChanged,
    required this.site,
    required this.monthKey,
    required this.selectedFactory,
  });

  /// Dien daily: Grid + Solar chong len nhau.
  bool get _stacked => utility == UtilityKind.elec && range == TrendRange.daily;

  /// Dien / khi tung phut: 1 duong duy nhat + tom tat Now / Avg / Max.
  bool get _minuteStats => range == TrendRange.minutely && utility != UtilityKind.water;

  /// Dien / khi theo gio: Hom nay (dam) + Hom qua (xam) chong len nhau.
  /// Nuoc da co 3 duong FAC A/B/C nen khong them hom qua.
  bool get _hourlyCompare => range == TrendRange.hourly && utility != UtilityKind.water;

  List<TrendSeries> _series(OverviewSeriesStore store) {
    final name = site == 'KVH' ? 'KVH' : site.replaceAll('_', ' ').toUpperCase();

    if (utility == UtilityKind.water) {
      List<TrendPoint> pointsOf(FactoryId f) => switch (range) {
        TrendRange.minutely => minuteSeriesByFactory(
          store.minute('KVH')?.water ?? const [],
        )[f] ?? const [],
        TrendRange.hourly => hourlySensorSeries(store.hourly(f.facId)?.water ?? const []),
        TrendRange.daily => dailySensorSeries(store.daily(f.facId, monthKey)?.water ?? const []),
      };

      return [
        for (final f in FactoryId.values)
          TrendSeries(
            name: f.label,
            color: kWaterSeriesColors[f]!,
            points: pointsOf(f),
            emphasized: selectedFactory == null || f == selectedFactory,
          ),
      ];
    }

    if (_stacked) {
      final rows = store.daily(site, monthKey)?.electricity ?? const [];
      return [
        TrendSeries(name: 'Grid', color: Ucs.elec, points: dailyGridSeries(rows)),
        TrendSeries(name: 'Solar', color: Ucs.solar, points: dailySolarSeries(rows)),
      ];
    }

    final elec = utility == UtilityKind.elec;

    if (_hourlyCompare) {
      final h = store.hourly(site);
      final today = elec
          ? hourlyEnergySeries(h?.electricity ?? const [])
          : hourlySensorSeries(h?.air ?? const []);
      final yesterday = elec
          ? hourlyEnergyYesterday(h?.electricity ?? const [])
          : hourlySensorYesterday(h?.air ?? const []);
      // Thu tu quan trong: [0] = hom nay, [1] = hom qua.
      return [
        TrendSeries(name: 'Today', color: utility.color, points: today),
        TrendSeries(
          name: 'Yesterday',
          color: Ucs.muted.withValues(alpha: .75),
          points: yesterday,
          emphasized: false,
        ),
      ];
    }

    final points = switch (range) {
      TrendRange.minutely => minuteSeries(
        (elec ? store.minute(site)?.electricity : store.minute(site)?.air) ?? const [],
      ),
      TrendRange.hourly => elec
          ? hourlyEnergySeries(store.hourly(site)?.electricity ?? const [])
          : hourlySensorSeries(store.hourly(site)?.air ?? const []),
      TrendRange.daily => dailySensorSeries(store.daily(site, monthKey)?.air ?? const []),
    };
    return [TrendSeries(name: name, color: utility.color, points: points)];
  }

  /// "KVH" / "FAC B" - pham vi dang ve (theo toa nha dang chon tren ban do).
  String get _scopeLabel =>
      FactoryId.tryParse(site)?.label ?? (site == 'KVH' ? 'KVH' : site.toUpperCase());

  /// Mot dong giai thich bieu do dang ve gi (doc duoc tren TV khong can hoi).
  String get _subtitle {
    final period = switch (range) {
      TrendRange.minutely => 'Last 60 minutes',
      TrendRange.hourly =>
        utility == UtilityKind.water ? 'Today, by hour' : 'Today vs yesterday, by hour',
      TrendRange.daily => '${monthShortLabel(monthKey)}, by day',
    };
    final what = switch (utility) {
      UtilityKind.elec => switch (range) {
        TrendRange.minutely => 'electricity used each minute (kWh)',
        TrendRange.hourly => 'kWh per hour',
        TrendRange.daily => 'kWh per day (Grid + Solar)',
      },
      UtilityKind.water => 'cooling water temperature, °C',
      UtilityKind.air => 'compressed air pressure, kg/cm²',
    };
    // Pham vi da o tieu de, range da o thanh chon -> dong phu chi noi "ve gi".
    return '$period · $what';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<OverviewSeriesStore>();
    final series = _series(store);
    final keys = trendKeys(utility: utility, range: range, site: site, monthKey: monthKey);

    final hasPoints = series.any((s) => s.points.isNotEmpty);
    final loading = !hasPoints && keys.any(store.isLoading);
    final failed = !hasPoints && !loading && keys.any((k) => store.errorOf(k) != null);

    final limit = UtilityLimits.of(utility, range);

    return Container(
      decoration: Ucs.card(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  // Nuoc luon ve ca 3 fac (doi chieu 3 khung tren ban do).
                  utility == UtilityKind.water
                      ? '${utility.label} · FAC A / B / C'
                      : '${utility.label} · $_scopeLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t18(),
                ),
              ),
              if (_minuteStats)
                _NowAvgMax(points: series.first.points, utility: utility)
              else if (_hourlyCompare)
                _TodayVsYesterday(
                  today: series[0].points,
                  yesterday: series[1].points,
                  utility: utility,
                )
              else
                _MaxLabel(series: series, range: range, utility: utility, stacked: _stacked),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t11(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              UcsSegmented<TrendRange>(
                items: [for (final r in TrendRange.values) (r, r.label)],
                value: range,
                onChanged: onRangeChanged,
              ),
              const Spacer(),
              if (series.length > 1) _Legend(series: series),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: hasPoints
                ? RepaintBoundary(
                    child: _TrendChart(
                      series: series,
                      range: range,
                      utility: utility,
                      limit: limit,
                      stacked: _stacked,
                      zeroBased: utility == UtilityKind.elec || range == TrendRange.daily,
                      month: monthOfKey(monthKey),
                    ),
                  )
                : Center(
                    child: loading
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Ucs.muted),
                          )
                        : Text(
                            failed ? 'Cannot load data' : 'No data for this range',
                            style: Ucs.t13(color: Ucs.muted),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

String _formatX(DateTime x, TrendRange range) => switch (range) {
  TrendRange.minutely => DateFormat('HH:mm').format(x),
  TrendRange.hourly => DateFormat('HH:00').format(x),
  TrendRange.daily => DateFormat('d MMM').format(x),
};

/// Cot chong: tong theo ngay; con lai: tung diem.
List<TrendPoint> _totals(List<TrendSeries> series) {
  final byX = <DateTime, double>{};
  for (final s in series) {
    for (final p in s.points) {
      byX[p.x] = (byX[p.x] ?? 0) + p.y;
    }
  }
  return [for (final e in byX.entries) TrendPoint(e.key, e.value)];
}

class _MaxLabel extends StatelessWidget {
  final List<TrendSeries> series;
  final TrendRange range;
  final UtilityKind utility;
  final bool stacked;

  const _MaxLabel({
    required this.series,
    required this.range,
    required this.utility,
    required this.stacked,
  });

  @override
  Widget build(BuildContext context) {
    TrendPoint? best;
    String? bestName;

    if (stacked) {
      for (final p in _totals(series)) {
        if (best == null || p.y > best.y) best = p;
      }
    } else {
      for (final s in series) {
        for (final p in s.points) {
          if (best == null || p.y > best.y) {
            best = p;
            bestName = s.name;
          }
        }
      }
    }

    if (best == null) return Text('Max —', style: Ucs.t13(color: Ucs.muted));

    final who = !stacked && series.length > 1 ? '  ·  $bestName' : '';

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('Max ', style: Ucs.t13(color: Ucs.muted)),
        Text(
          '${_value(best.y, utility)} ${utility.unit}',
          style: Ucs.t13(w: FontWeight.w600),
        ),
        Text('  ·  ${_formatX(best.x, range)}$who', style: Ucs.t13(color: Ucs.muted)),
      ],
    );
  }
}

/// Minutely: "Now 32.1 · Avg 35.4 · Max 45.6 (10:13) kWh" - doc mot lan la
/// biet hien tai, binh thuong va dinh trong 60 phut.
class _NowAvgMax extends StatelessWidget {
  final List<TrendPoint> points;
  final UtilityKind utility;

  const _NowAvgMax({required this.points, required this.utility});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return Text('—', style: Ucs.t13(color: Ucs.muted));

    final now = points.last.y;
    final avg = points.fold<double>(0, (s, p) => s + p.y) / points.length;
    var max = points.first;
    for (final p in points) {
      if (p.y > max.y) max = p;
    }

    Widget stat(String label, String value, {Color color = Ucs.text}) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('$label ', style: Ucs.t11()),
        Text(value, style: Ucs.t13(color: color, w: FontWeight.w600)),
      ],
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        stat('Now', _value(now, utility), color: utility.color),
        const SizedBox(width: 12),
        stat('Avg', _value(avg, utility)),
        const SizedBox(width: 12),
        stat('Max', _value(max.y, utility)),
        Text(
          ' ${DateFormat('HH:mm').format(max.x)}  ${utility.unit}',
          style: Ucs.t11(),
        ),
      ],
    );
  }
}

/// Hourly: "Today 21,450 kWh · ▲ 4.2% vs yesterday (same 11 h)" - mot cau tra
/// loi "hom nay co bat thuong khong?". Dien: tong; khi: trung binh.
class _TodayVsYesterday extends StatelessWidget {
  final List<TrendPoint> today;
  final List<TrendPoint> yesterday;
  final UtilityKind utility;

  const _TodayVsYesterday({
    required this.today,
    required this.yesterday,
    required this.utility,
  });

  @override
  Widget build(BuildContext context) {
    final elec = utility == UtilityKind.elec;
    final cmp = todayVsYesterday(today, yesterday, sum: elec);
    if (cmp == null) return Text('—', style: Ucs.t13(color: Ucs.muted));

    final pct = cmp.percent;
    // Dien tang = cam, giam = xanh; khi: trung tinh.
    final color = pct == null || !elec ? Ucs.text : (pct > 0 ? Ucs.warn : Ucs.good);

    return Tooltip(
      message: 'Same ${cmp.days} hours: today ${_value(cmp.current, utility)} '
          'vs yesterday ${_value(cmp.previous, utility)} ${utility.unit}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(elec ? 'Today ' : 'Today avg ', style: Ucs.t11()),
          Text(
            '${_value(cmp.current, utility)} ${utility.unit}',
            style: Ucs.t13(color: utility.color, w: FontWeight.w600),
          ),
          if (pct != null) ...[
            const SizedBox(width: 10),
            Text(
              '${pct >= 0 ? '▲' : '▼'} ${pct.abs().toStringAsFixed(1)}%',
              style: Ucs.t13(color: color, w: FontWeight.w600),
            ),
            Text(' vs yesterday', style: Ucs.t11()),
          ],
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final List<TrendSeries> series;

  const _Legend({required this.series});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in series) ...[
          Container(width: 10, height: 2, color: s.color),
          const SizedBox(width: 6),
          Text(
            s.name,
            style: Ucs.t11(
              color: s.emphasized ? Ucs.text : Ucs.muted,
              w: s.emphasized ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          const SizedBox(width: 12),
        ],
      ],
    );
  }
}

class _TrendChart extends StatelessWidget {
  final List<TrendSeries> series;
  final TrendRange range;
  final UtilityKind utility;
  final double? limit;
  final bool stacked;
  final bool zeroBased;

  /// Thang dang xem (truc Daily trai du ngay 1 .. cuoi thang).
  final DateTime month;

  const _TrendChart({
    required this.series,
    required this.range,
    required this.utility,
    required this.limit,
    required this.stacked,
    required this.zeroBased,
    required this.month,
  });

  /// Buoc "dep" 1/2/2.5/5 × 10^n (vd 10, 20, 250...).
  static double _niceStep(double raw) {
    if (raw <= 0 || !raw.isFinite) return 1;
    final exp = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final f = raw / exp;
    final nice = f <= 1 ? 1 : f <= 2 ? 2 : f <= 2.5 ? 2.5 : f <= 5 ? 5 : 10;
    return nice * exp;
  }

  /// Truc tron so: min / max la boi so cua buoc, ~4 khoang.
  ({double min, double max, double interval}) _niceRange() {
    final r = _yRange();
    final step = _niceStep((r.max - r.min) / 4);
    final lo = (r.min / step).floorToDouble() * step;
    final hi = (r.max / step).ceilToDouble() * step;
    return (min: zeroBased ? math.max(0, lo) : lo, max: hi, interval: step);
  }

  ({double min, double max}) _yRange() {
    final values = stacked
        ? [for (final p in _totals(series)) p.y]
        : [for (final s in series) for (final p in s.points) p.y];
    var lo = values.reduce(math.min);
    var hi = values.reduce(math.max);
    final l = limit;
    if (l != null) {
      lo = math.min(lo, l);
      hi = math.max(hi, l);
    }
    if (zeroBased) lo = math.min(0, lo);

    final span = (hi - lo).abs();
    final pad = span == 0 ? math.max(hi.abs() * .1, .5) : span * .12;
    return (min: zeroBased ? lo : lo - pad, max: hi + pad);
  }

  @override
  Widget build(BuildContext context) {
    final y = _niceRange();
    final axisLabel = Ucs.t11();
    final grid = MajorGridLines(width: 1, color: Ucs.border.withValues(alpha: .6));
    final l = limit;
    final unit = utility.unit;

    // Truc dien gon (12K, 1.5M); nuoc / khi giu so le.
    String axisText(num v) => utility == UtilityKind.elec
        ? compactAxis(v.toDouble())
        : v.toDouble().toStringAsFixed(utility == UtilityKind.air ? 2 : 1);

    final yAxis = NumericAxis(
      minimum: y.min,
      maximum: y.max,
      interval: y.interval,
      axisLabelFormatter: (args) => ChartAxisLabel(axisText(args.value), axisLabel),
      labelStyle: axisLabel,
      axisLine: const AxisLine(width: 0),
      majorTickLines: const MajorTickLines(size: 0),
      majorGridLines: grid,
      plotBands: [
        if (l != null)
          PlotBand(
            start: l,
            end: l,
            borderWidth: 1,
            borderColor: Ucs.limit,
            dashArray: const <double>[6, 4],
            shouldRenderAboveSeries: true,
            text: 'Limit ${_value(l, utility)} $unit',
            textStyle: Ucs.t11(color: Ucs.limit, w: FontWeight.w600),
            horizontalTextAlignment: TextAnchor.end,
            verticalTextAlignment: TextAnchor.end,
          ),
      ],
    );

    final tooltip = TooltipBehavior(
      enable: true,
      header: '',
      color: Ucs.bg,
      borderColor: Ucs.border,
      borderWidth: 1,
      decimalPlaces: switch (utility) {
        UtilityKind.elec => 0,
        UtilityKind.water => 1,
        UtilityKind.air => 2,
      },
      textStyle: Ucs.t11(color: Ucs.text),
      format: series.length > 1
          ? 'series.name  point.x : point.y $unit'
          : 'point.x : point.y $unit',
    );

    if (range == TrendRange.daily) {
      final xAxis = DateTimeAxis(
        // Luon hien du ca thang (ngay 1 .. ngay cuoi) nhu chart DAILY cu,
        // ke ca ngay chua co du lieu.
        minimum: DateTime(month.year, month.month, 1).subtract(const Duration(hours: 12)),
        maximum: DateTime(month.year, month.month + 1, 0).add(const Duration(hours: 12)),
        intervalType: DateTimeIntervalType.days,
        interval: 1,
        dateFormat: DateFormat('d'),
        labelStyle: axisLabel,
        majorGridLines: const MajorGridLines(width: 0),
        majorTickLines: const MajorTickLines(size: 0),
        axisLine: const AxisLine(color: Ucs.border),
        labelIntersectAction: AxisLabelIntersectAction.hide,
      );

      return SfCartesianChart(
        margin: EdgeInsets.zero,
        plotAreaBorderWidth: 0,
        enableAxisAnimation: false,
        tooltipBehavior: tooltip,
        primaryXAxis: xAxis,
        primaryYAxis: yAxis,
        series: <CartesianSeries<TrendPoint, DateTime>>[
          for (var i = 0; i < series.length; i++)
            if (stacked)
              StackedColumnSeries<TrendPoint, DateTime>(
                name: series[i].name,
                dataSource: series[i].points,
                xValueMapper: (p, _) => p.x,
                yValueMapper: (p, _) => p.y,
                color: series[i].color,
                width: .7,
                // Bo goc chi o khoi tren cung (Solar).
                borderRadius: i == series.length - 1
                    ? const BorderRadius.vertical(top: Radius.circular(2))
                    : BorderRadius.zero,
                animationDuration: 0,
              )
            else
              ColumnSeries<TrendPoint, DateTime>(
                name: series[i].name,
                dataSource: series[i].points,
                xValueMapper: (p, _) => p.x,
                yValueMapper: (p, _) => p.y,
                color: series[i].emphasized
                    ? series[i].color
                    : series[i].color.withValues(alpha: .7),
                width: series.length > 1 ? .8 : .6,
                spacing: .1,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                animationDuration: 0,
              ),
        ],
      );
    }

    return SfCartesianChart(
      margin: EdgeInsets.zero,
      plotAreaBorderWidth: 0,
      enableAxisAnimation: false,
      tooltipBehavior: tooltip,
      primaryXAxis: DateTimeAxis(
        dateFormat: DateFormat(range == TrendRange.hourly ? 'HH' : 'HH:mm'),
        intervalType: range == TrendRange.hourly
            ? DateTimeIntervalType.hours
            : DateTimeIntervalType.minutes,
        labelStyle: axisLabel,
        majorGridLines: const MajorGridLines(width: 0),
        majorTickLines: const MajorTickLines(size: 0),
        axisLine: const AxisLine(color: Ucs.border),
      ),
      primaryYAxis: yAxis,
      series: <CartesianSeries<TrendPoint, DateTime>>[
        for (final s in series)
          // Monotonic: muot nhung khong vuot dinh / day that cua du lieu.
          SplineSeries<TrendPoint, DateTime>(
            splineType: SplineType.monotonic,
            name: s.name,
            dataSource: s.points,
            xValueMapper: (p, _) => p.x,
            yValueMapper: (p, _) => p.y,
            color: s.color,
            width: s.emphasized ? 2 : 1.4,
            markerSettings: const MarkerSettings(isVisible: false),
            animationDuration: 0,
          ),
      ],
    );
  }
}

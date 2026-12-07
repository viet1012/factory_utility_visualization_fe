import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import 'main_header.dart' show UcsSegmented;
import '../../shared/widgets/glyph_spans.dart';
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'ucs_tokens.dart';
import 'ucs_widgets.dart';
import 'utility_limits_store.dart';

/// Mau 3 series nuoc (FAC A/B/C): 3 sac khac nhau (da validate all-pairs,
/// ke ca mu mau). Truoc day la 3 bac cung mau xanh - A/B gan nhu trung nhau.
const Map<FactoryId, Color> kWaterSeriesColors = {
  FactoryId.a: Ucs.chartFacA,
  FactoryId.b: Ucs.chartFacB,
  FactoryId.c: Ucs.chartFacC,
};

/// Mau series theo utility cho bieu do (bac dam hon mau utility goc).
Color chartColorOf(UtilityKind kind) => switch (kind) {
  UtilityKind.elec => Ucs.chartElec,
  UtilityKind.water => Ucs.chartFacA,
  UtilityKind.air => Ucs.chartAir,
};

class TrendSeries {
  final String name;
  final Color color;
  final List<TrendPoint> points;
  final bool emphasized;

  /// Duong tham chieu (Hom qua): net dut - dau hieu phu ngoai mau.
  final bool dashed;

  const TrendSeries({
    required this.name,
    required this.color,
    required this.points,
    this.emphasized = true,
    this.dashed = false,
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
          ? {
              for (final f in FactoryId.values)
                SeriesKey.daily(f.facId, monthKey),
            }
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
/// Max + thoi diem ben phai. Duong nguong do net dut co nhan. Dien daily:
/// cot chong Grid + Solar (nhu chart DAILY cu); con lai la duong.
/// Nuoc / khi: duong + vung nen theo nguong (cam = gan nguong, do = vuot),
/// 1 duong chinh thi to gradient; nuoc 3 series FAC A/B/C + legend kem gia
/// tri moi nhat.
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
  bool get _minuteStats =>
      range == TrendRange.minutely && utility != UtilityKind.water;

  /// Dien / khi theo gio: Hom nay (dam) + Hom qua (xam) chong len nhau.
  /// Nuoc da co 3 duong FAC A/B/C nen khong them hom qua.
  bool get _hourlyCompare =>
      range == TrendRange.hourly && utility != UtilityKind.water;

  List<TrendSeries> _series(OverviewSeriesStore store) {
    final name = site == 'KVH'
        ? 'KVH'
        : site.replaceAll('_', ' ').toUpperCase();

    if (utility == UtilityKind.water) {
      List<TrendPoint> pointsOf(FactoryId f) => switch (range) {
        TrendRange.minutely =>
          minuteSeriesByFactory(store.minute('KVH')?.water ?? const [])[f] ??
              const [],
        TrendRange.hourly => hourlySensorSeries(
          store.hourly(f.facId)?.water ?? const [],
        ),
        TrendRange.daily => dailySensorSeries(
          store.daily(f.facId, monthKey)?.water ?? const [],
        ),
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
        TrendSeries(
          name: 'Grid',
          color: Ucs.chartElec,
          points: dailyGridSeries(rows),
        ),
        TrendSeries(
          name: 'Solar',
          color: Ucs.chartSolar,
          points: dailySolarSeries(rows),
        ),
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
        TrendSeries(name: 'Today', color: chartColorOf(utility), points: today),
        TrendSeries(
          name: 'Yesterday',
          color: Ucs.chartRef,
          points: yesterday,
          emphasized: false,
          dashed: true,
        ),
      ];
    }

    final points = switch (range) {
      TrendRange.minutely => minuteSeries(
        (elec ? store.minute(site)?.electricity : store.minute(site)?.air) ??
            const [],
      ),
      TrendRange.hourly =>
        elec
            ? hourlyEnergySeries(store.hourly(site)?.electricity ?? const [])
            : hourlySensorSeries(store.hourly(site)?.air ?? const []),
      TrendRange.daily => dailySensorSeries(
        store.daily(site, monthKey)?.air ?? const [],
      ),
    };
    return [
      TrendSeries(name: name, color: chartColorOf(utility), points: points),
    ];
  }

  /// "KVH" / "FAC B" - pham vi dang ve (theo toa nha dang chon tren ban do).
  String get _scopeLabel =>
      FactoryId.tryParse(site)?.label ??
      (site == 'KVH' ? 'KVH' : site.toUpperCase());

  /// Mot dong giai thich bieu do dang ve gi (doc duoc tren TV khong can hoi).
  String get _subtitle {
    final period = switch (range) {
      TrendRange.minutely => 'Last 60 minutes',
      TrendRange.hourly =>
        utility == UtilityKind.water
            ? 'Today, by hour'
            : 'Today vs yesterday, by hour',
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
    final keys = trendKeys(
      utility: utility,
      range: range,
      site: site,
      monthKey: monthKey,
    );
    // Chi rebuild (ve lai chart) khi cac key cua trend doi.
    context.select<OverviewSeriesStore, SeriesSnapshot>(
      (s) => s.snapshotOf(keys),
    );
    final store = context.read<OverviewSeriesStore>();
    final series = _series(store);

    final hasPoints = series.any((s) => s.points.isNotEmpty);
    final loading = !hasPoints && keys.any(store.isLoading);
    final failed =
        !hasPoints && !loading && keys.any((k) => store.errorOf(k) != null);

    UtilityLimitsStore.watchOf(context);
    // Khi theo 1 fac: nguong rieng cua fac (BE); nuoc ve ca 3 fac -> KVH.
    final limitFac = utility == UtilityKind.air
        ? FactoryId.tryParse(site)?.facId
        : null;
    // Dien: khong co nguong (rong). Khi: ca low + high neu BE co.
    final bounds = UtilityLimits.bounds(utility, limitFac);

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
                _MaxLabel(
                  series: series,
                  range: range,
                  utility: utility,
                  stacked: _stacked,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t13(color: Ucs.muted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              UcsSegmented<TrendRange>(
                items: [for (final r in TrendRange.values) (r, r.label)],
                value: range,
                onChanged: onRangeChanged,
              ),
              const SizedBox(width: 12),
              // Card hep: legend thu nho thay vi day tran hang.
              Expanded(
                child: series.length > 1
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: _Legend(
                            series: series,
                            utility: utility,
                            // Nuoc: legend kem gia tri moi nhat tung fac (doc khong can hover).
                            showLast: utility == UtilityKind.water,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            // Skeleton -> chart: cross-fade 400 ms (khong nhay khung trong).
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeIn,
              child: hasPoints
                  ? RepaintBoundary(
                      key: ValueKey('chart-$utility-$range'),
                      child: _TrendChart(
                        series: series,
                        range: range,
                        utility: utility,
                        bounds: bounds,
                        stacked: _stacked,
                        // Nhiet do / ap suat khong bat dau tu 0 (cot 0..30 °C
                        // cao nhu nhau, khong doc duoc chenh lech).
                        zeroBased: utility == UtilityKind.elec,
                        month: monthOfKey(monthKey),
                      ),
                    )
                  : loading
                  ? UcsShimmer(
                      key: ValueKey('skeleton-$range'),
                      child: _ChartSkeleton(columns: range == TrendRange.daily),
                    )
                  : Center(
                      key: const ValueKey('empty'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            failed
                                ? Icons.cloud_off_rounded
                                : Icons.insights_rounded,
                            size: 28,
                            color: Ucs.muted.withValues(alpha: .6),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            failed
                                ? 'Cannot load data'
                                : 'No data for this range',
                            style: Ucs.t13(color: Ucs.muted),
                          ),
                        ],
                      ),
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
        Text(
          '  ·  ${_formatX(best.x, range)}$who',
          style: Ucs.t13(color: Ucs.muted),
        ),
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
        Text('$label ', style: Ucs.t13(color: Ucs.muted)),
        Text(
          value,
          style: Ucs.t13(color: color, w: FontWeight.w600),
        ),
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
          style: Ucs.t13(color: Ucs.muted),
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
    final color = pct == null || !elec
        ? Ucs.text
        : (pct > 0 ? Ucs.warn : Ucs.good);

    return Tooltip(
      message:
          'Same ${cmp.days} hours: today ${_value(cmp.current, utility)} '
          'vs yesterday ${_value(cmp.previous, utility)} ${utility.unit}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            elec ? 'Today ' : 'Today avg ',
            style: Ucs.t13(color: Ucs.muted),
          ),
          Text(
            '${_value(cmp.current, utility)} ${utility.unit}',
            style: Ucs.t13(color: utility.color, w: FontWeight.w600),
          ),
          if (pct != null) ...[
            const SizedBox(width: 10),
            Text.rich(
              TextSpan(
                children: [
                  arrowSpan(pct >= 0, color, 13),
                  TextSpan(text: '${pct.abs().toStringAsFixed(1)}%'),
                ],
              ),
              style: Ucs.t13(color: color, w: FontWeight.w600),
            ),
            Text(' vs yesterday', style: Ucs.t13(color: Ucs.muted)),
          ],
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final List<TrendSeries> series;
  final UtilityKind utility;

  /// Hien gia tri diem cuoi cung canh ten series ("FAC A 29.1").
  final bool showLast;

  const _Legend({
    required this.series,
    required this.utility,
    this.showLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in series) ...[
          // Mau: net dut cho duong tham chieu (Hom qua), gach lien cho con lai.
          if (s.dashed)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 4, height: 2, color: s.color),
                const SizedBox(width: 2),
                Container(width: 4, height: 2, color: s.color),
              ],
            )
          else
            Container(width: 10, height: 2, color: s.color),
          const SizedBox(width: 6),
          Text(
            s.name,
            style: Ucs.t13(
              color: s.emphasized ? Ucs.text : Ucs.muted,
              w: s.emphasized ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          if (showLast && s.points.isNotEmpty)
            Text(
              ' ${_value(s.points.last.y, utility)}',
              style: Ucs.t13(
                color: s.emphasized ? s.color : Ucs.muted,
                w: FontWeight.w600,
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

  /// Nguong 2 phia (BE); rong = khong ve.
  final LimitBounds bounds;
  final bool stacked;
  final bool zeroBased;

  /// Thang dang xem (truc Daily trai du ngay 1 .. cuoi thang).
  final DateTime month;

  const _TrendChart({
    required this.series,
    required this.range,
    required this.utility,
    required this.bounds,
    required this.stacked,
    required this.zeroBased,
    required this.month,
  });

  /// Gradient doc cho cot chong: Solar lime -> emerald (nhu chart cu),
  /// Grid amber sang -> amber mo.
  static LinearGradient _columnGradient(Color c) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: c == Ucs.chartSolar
        ? [
            Ucs.chartSolar.withValues(alpha: .9),
            Ucs.chartSolarDeep.withValues(alpha: .45),
          ]
        : [c, c.withValues(alpha: .4)],
  );

  /// Buoc "dep" 1/2/2.5/5 × 10^n (vd 10, 20, 250...).
  static double _niceStep(double raw) {
    if (raw <= 0 || !raw.isFinite) return 1;
    final exp = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final f = raw / exp;
    final nice = f <= 1
        ? 1
        : f <= 2
        ? 2
        : f <= 2.5
        ? 2.5
        : f <= 5
        ? 5
        : 10;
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
        : [
            for (final s in series)
              for (final p in s.points) p.y,
          ];
    var lo = values.reduce(math.min);
    var hi = values.reduce(math.max);
    for (final l in bounds.values) {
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
    final axisLabel = Ucs.t13(color: Ucs.muted);
    final grid = MajorGridLines(
      width: 1,
      color: Ucs.border.withValues(alpha: .6),
    );
    final low = bounds.low;
    final high = bounds.high;
    final near = bounds.nearBand;
    final unit = utility.unit;
    final sensor = utility != UtilityKind.elec;
    final daily = range == TrendRange.daily;

    // Truc dien gon (12K, 1.5M); nuoc / khi giu so le.
    String axisText(num v) => utility == UtilityKind.elec
        ? compactAxis(v.toDouble())
        : v.toDouble().toStringAsFixed(utility == UtilityKind.air ? 2 : 1);

    final yAxis = NumericAxis(
      minimum: y.min,
      maximum: y.max,
      interval: y.interval,
      axisLabelFormatter: (args) =>
          ChartAxisLabel(axisText(args.value), axisLabel),
      labelStyle: axisLabel,
      axisLine: const AxisLine(width: 0),
      majorTickLines: const MajorTickLines(size: 0),
      majorGridLines: grid,
      plotBands: [
        // Nuoc / khi: to vung nen theo nguong - nhin mau la biet dang o dau,
        // khong can doc so. Ve duoi series.
        // Vung vuot nguong (do) + gan nguong (cam) o ca 2 phia theo BE.
        if (high != null && sensor) ...[
          if (near > 0 && high - near < y.max)
            PlotBand(
              start: math.max(y.min, high - near),
              end: math.min(high, y.max),
              color: Ucs.warn,
              opacity: .07,
            ),
          if (high < y.max)
            PlotBand(start: high, end: y.max, color: Ucs.limit, opacity: .09),
        ],
        if (low != null && sensor) ...[
          if (near > 0 && low + near > y.min)
            PlotBand(
              start: math.max(low, y.min),
              end: math.min(low + near, y.max),
              color: Ucs.warn,
              opacity: .07,
            ),
          if (low > y.min)
            PlotBand(start: y.min, end: low, color: Ucs.limit, opacity: .09),
        ],
        // Vach nguong: "Max" tren vach (chu nam trong vung an toan phia duoi),
        // "Min" duoi vach; chi 1 phia thi ghi "Limit".
        if (high != null)
          PlotBand(
            start: high,
            end: high,
            borderWidth: 1,
            borderColor: Ucs.limit,
            dashArray: const <double>[6, 4],
            shouldRenderAboveSeries: true,
            text:
                '${low != null ? 'Max' : 'Limit'} ${_value(high, utility)} $unit',
            textStyle: Ucs.t13(color: Ucs.limit, w: FontWeight.w600),
            horizontalTextAlignment: TextAnchor.end,
            verticalTextAlignment: TextAnchor.start,
          ),
        if (low != null)
          PlotBand(
            start: low,
            end: low,
            borderWidth: 1,
            borderColor: Ucs.limit,
            dashArray: const <double>[6, 4],
            shouldRenderAboveSeries: true,
            text:
                '${high != null ? 'Min' : 'Limit'} ${_value(low, utility)} $unit',
            textStyle: Ucs.t13(color: Ucs.limit, w: FontWeight.w600),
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
      textStyle: Ucs.t13(color: Ucs.text),
      format: series.length > 1
          ? 'series.name  point.x : point.y $unit'
          : 'point.x : point.y $unit',
    );

    final xAxis = daily
        ? DateTimeAxis(
            // Luon hien du ca thang (ngay 1 .. ngay cuoi) nhu chart DAILY cu,
            // ke ca ngay chua co du lieu.
            minimum: DateTime(
              month.year,
              month.month,
              1,
            ).subtract(const Duration(hours: 12)),
            maximum: DateTime(
              month.year,
              month.month + 1,
              0,
            ).add(const Duration(hours: 12)),
            intervalType: DateTimeIntervalType.days,
            interval: 1,
            dateFormat: DateFormat('d'),
            labelStyle: axisLabel,
            majorGridLines: const MajorGridLines(width: 0),
            majorTickLines: const MajorTickLines(size: 0),
            axisLine: const AxisLine(color: Ucs.border),
            labelIntersectAction: AxisLabelIntersectAction.hide,
          )
        : DateTimeAxis(
            dateFormat: DateFormat(range == TrendRange.hourly ? 'HH' : 'HH:mm'),
            intervalType: range == TrendRange.hourly
                ? DateTimeIntervalType.hours
                : DateTimeIntervalType.minutes,
            labelStyle: axisLabel,
            majorGridLines: const MajorGridLines(width: 0),
            majorTickLines: const MajorTickLines(size: 0),
            axisLine: const AxisLine(color: Ucs.border),
          );

    // Dien daily: cot chong Grid + Solar.
    if (stacked) {
      return SfCartesianChart(
        margin: EdgeInsets.zero,
        plotAreaBorderWidth: 0,
        enableAxisAnimation: false,
        tooltipBehavior: tooltip,
        primaryXAxis: xAxis,
        primaryYAxis: yAxis,
        series: <CartesianSeries<TrendPoint, DateTime>>[
          for (var i = 0; i < series.length; i++)
            StackedColumnSeries<TrendPoint, DateTime>(
              name: series[i].name,
              dataSource: series[i].points,
              xValueMapper: (p, _) => p.x,
              yValueMapper: (p, _) => p.y,
              color: series[i].color,
              // Gradient doc nhu chart DAILY cu: dinh sang, chan dam / mo dan.
              gradient: _columnGradient(series[i].color),
              width: .7,
              // Vien cung mau o dinh khoi (net sac, khong bi nhoe vao nen).
              borderColor: series[i].color.withValues(alpha: .95),
              borderWidth: 1,
              // Bo 4px chi o dau tren cung (Solar), chan cot vuong.
              borderRadius: i == series.length - 1
                  ? const BorderRadius.vertical(top: Radius.circular(4))
                  : BorderRadius.zero,
              animationDuration: 0,
            ),
        ],
      );
    }

    // Con lai: duong. Duong mo / tham chieu ve truoc, duong chinh ve sau
    // (nam tren cung).
    bool isMain(TrendSeries s) => s.emphasized && !s.dashed;
    final mains = series.where(isMain).toList();
    final ordered = [...series.where((s) => !isMain(s)), ...mains];

    // Nuoc / khi co dung 1 duong chinh (khi; nuoc dang chon 1 fac): to vung
    // gradient duoi duong. 3 fac cung dam -> chi ve duong (vung chong len
    // nhau se bi duc mau).
    final fill = sensor && mains.length == 1;

    CartesianSeries<TrendPoint, DateTime> lineOf(TrendSeries s) {
      final main = isMain(s);
      // Daily: cham tron rong tai tung ngay (diem du lieu that, cach nhau xa).
      final markers = daily && main && sensor
          ? MarkerSettings(
              isVisible: true,
              width: 6,
              height: 6,
              color: Ucs.surface,
              borderColor: s.color,
              borderWidth: 1.5,
            )
          : const MarkerSettings(isVisible: false);

      if (fill && main) {
        return SplineAreaSeries<TrendPoint, DateTime>(
          splineType: SplineType.monotonic,
          name: s.name,
          dataSource: s.points,
          xValueMapper: (p, _) => p.x,
          yValueMapper: (p, _) => p.y,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              s.color.withValues(alpha: .30),
              s.color.withValues(alpha: 0),
            ],
          ),
          borderColor: s.color,
          borderWidth: 2,
          borderDrawMode: BorderDrawMode.top,
          markerSettings: markers,
          animationDuration: 0,
        );
      }

      // Monotonic: muot nhung khong vuot dinh / day that cua du lieu.
      return SplineSeries<TrendPoint, DateTime>(
        splineType: SplineType.monotonic,
        name: s.name,
        dataSource: s.points,
        xValueMapper: (p, _) => p.x,
        yValueMapper: (p, _) => p.y,
        // Nuoc khong chon: lam mo de nha may dang chon noi len.
        color: main || s.dashed ? s.color : s.color.withValues(alpha: .4),
        width: main ? 2 : (s.dashed ? 1.5 : 1.2),
        dashArray: s.dashed ? const <double>[5, 4] : null,
        markerSettings: markers,
        animationDuration: 0,
      );
    }

    return SfCartesianChart(
      margin: EdgeInsets.zero,
      plotAreaBorderWidth: 0,
      enableAxisAnimation: false,
      tooltipBehavior: tooltip,
      primaryXAxis: xAxis,
      primaryYAxis: yAxis,
      series: <CartesianSeries<TrendPoint, DateTime>>[
        for (final s in ordered) lineOf(s),
        // Nuoc / khi minutely / hourly: cham "hien tai" o diem cuoi duong chinh.
        if (sensor && !daily)
          for (final s in mains)
            if (s.points.isNotEmpty)
              ScatterSeries<TrendPoint, DateTime>(
                name: s.name,
                dataSource: [s.points.last],
                xValueMapper: (p, _) => p.x,
                yValueMapper: (p, _) => p.y,
                color: s.color,
                borderColor: Ucs.surface,
                borderWidth: 2,
                markerSettings: const MarkerSettings(width: 9, height: 9),
                enableTooltip: false,
                animationDuration: 0,
              ),
      ],
    );
  }
}

/// Khung bieu do gia khi dang tai: vach luoi + cot (daily) hoac vung song
/// (minutely / hourly), mau border -> [UcsShimmer] quet sang qua.
/// Giu dung bo cuc chart that nen khi data ve khong bi "nhay" layout.
class _ChartSkeleton extends StatelessWidget {
  final bool columns;

  const _ChartSkeleton({required this.columns});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ChartSkeletonPainter(columns: columns),
    size: Size.infinite,
  );
}

class _ChartSkeletonPainter extends CustomPainter {
  final bool columns;

  const _ChartSkeletonPainter({required this.columns});

  // Do cao co dinh (khong random) -> skeleton dung yen, chi anh sang chay.
  static const List<double> _bars = [
    .55, .62, .48, .70, .66, .58, .74, .69, .52, .61, .78, .72, .60, .67, //
    .57, .73, .64, .50, .68, .76, .63, .59, .71, .54, .66, .62, .75, .58,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const left = 36.0; // cho truc Y
    const bottom = 20.0; // cho truc X
    final plot = Rect.fromLTRB(left, 4, size.width, size.height - bottom);
    final fill = Paint()..color = Ucs.border;

    // Nhan truc Y gia + vach luoi.
    for (var i = 0; i <= 4; i++) {
      final y = plot.top + plot.height * i / 4;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(4, y - 4, 24, 8),
          const Radius.circular(3),
        ),
        fill,
      );
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = Ucs.border.withValues(alpha: .6)
          ..strokeWidth = 1,
      );
    }

    if (columns) {
      final n = _bars.length;
      final slot = plot.width / n;
      for (var i = 0; i < n; i++) {
        final h = plot.height * _bars[i];
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(
              plot.left + slot * i + slot * .18,
              plot.bottom - h,
              slot * .64,
              h,
            ),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          fill,
        );
      }
    } else {
      // Vung song mem (2 nhip sin) - goi y "duong theo thoi gian".
      final path = Path()..moveTo(plot.left, plot.bottom);
      const steps = 60;
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final y =
            plot.top +
            plot.height *
                (.45 +
                    .18 * math.sin(t * math.pi * 3.2) +
                    .06 * math.sin(t * math.pi * 9));
        path.lineTo(plot.left + plot.width * t, y);
      }
      path
        ..lineTo(plot.right, plot.bottom)
        ..close();
      canvas.drawPath(path, Paint()..color = Ucs.border.withValues(alpha: .7));
    }

    // Nhan truc X gia.
    for (var i = 0; i < 6; i++) {
      final x = plot.left + plot.width * (i + .5) / 6 - 12;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - 12, 24, 8),
          const Radius.circular(3),
        ),
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChartSkeletonPainter old) =>
      old.columns != columns;
}

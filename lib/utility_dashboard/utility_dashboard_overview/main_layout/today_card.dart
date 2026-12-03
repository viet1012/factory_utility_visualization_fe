import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'trend_card.dart' show kWaterSeriesColors;
import 'ucs_tokens.dart';
import 'ucs_widgets.dart';

/// Chieu cao the TODAY duoi trend (trend lay phan con lai).
const double kTodayCardHeight = 214;

/// The TODAY bo sung cho trend (khong lap lai trend):
/// - Dien: "Hom nay theo gio" - cot hom nay + net dut hom qua, dinh tai gio
///   nao. An khi trend dang o Hourly (trung noi dung).
/// - Nuoc / khi: "Hom nay theo nha may" - moi fac 1 thanh: dai min-max hom
///   nay, cham = hien tai, vach do = nguong. Doc 1 lan biet fac nao sat nguong.
bool showTodayCard(UtilityKind utility, TrendRange range) =>
    !(utility == UtilityKind.elec && range == TrendRange.hourly);

Set<SeriesKey> todayKeys({required UtilityKind utility, required String site}) =>
    utility == UtilityKind.elec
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
    final store = context.watch<OverviewSeriesStore>();
    final keys = todayKeys(utility: utility, site: site);
    final hasData = keys.any(store.hasData);
    final loading = !hasData && keys.any(store.isLoading);

    final Widget body = utility == UtilityKind.elec
        ? _ElecToday(store: store, site: site)
        : _SensorToday(store: store, utility: utility, selected: selectedFactory);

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
                      TextSpan(text: 'Peak ', style: Ucs.t13(color: Ucs.muted)),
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
                  message: 'Same ${cmp!.days} hours: today ${formatNumber(cmp.current)} '
                      'vs yesterday ${formatNumber(cmp.previous)} kWh',
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${pct >= 0 ? '▲' : '▼'} ${pct.abs().toStringAsFixed(1)}%',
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
              ? Center(child: Text('No data today', style: Ucs.t13(color: Ucs.muted)))
              : RepaintBoundary(
                  child: _HourChart(today: today, yesterday: yesterday, peak: peak),
                ),
        ),
      ],
    );
  }
}

class _HourChart extends StatelessWidget {
  final List<TrendPoint> today;
  final List<TrendPoint> yesterday;
  final TrendPoint? peak;

  const _HourChart({required this.today, required this.yesterday, required this.peak});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final axisLabel = Ucs.t11();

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
        majorGridLines: MajorGridLines(width: 1, color: Ucs.border.withValues(alpha: .6)),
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

  const _SensorToday({required this.store, required this.utility, required this.selected});

  String _fmt(double v) => v.toStringAsFixed(utility == UtilityKind.air ? 2 : 1);

  @override
  Widget build(BuildContext context) {
    final water = utility == UtilityKind.water;
    final limit = UtilityLimits.of(utility, TrendRange.hourly);

    final rows = [
      for (final f in FactoryId.values)
        () {
          final h = store.hourly(f.facId);
          final pts = hourlySensorSeries((water ? h?.water : h?.air) ?? const []);
          if (pts.isEmpty) return _FacRange(f, null, null, null);
          final ys = [for (final p in pts) p.y];
          return _FacRange(f, ys.reduce(math.min), ys.reduce(math.max), ys.last);
        }(),
    ];

    // Thang chung cho 3 thanh (de so sanh), luon chua nguong.
    final values = [
      for (final r in rows)
        if (r.hasData) ...[r.min!, r.max!],
      ?limit,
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
        if (r.hasData && (hottest == null || r.now! > hottest.now!)) hottest = r;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          title: 'Today · by factory',
          subtitle: 'Bar = today min–max  ·  dot = now',
          trailing: limit == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(size: const Size(2, 14), painter: _DashPainter()),
                    const SizedBox(width: 6),
                    Text(
                      'Limit ${_fmt(limit)} ${utility.unit}',
                      style: Ucs.t13(color: Ucs.limit, w: FontWeight.w600),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final r in rows)
                _FacRow(
                  row: r,
                  utility: utility,
                  lo: lo,
                  hi: hi,
                  limit: limit,
                  dimmed: selected != null && selected != r.fac,
                  flag: identical(r, hottest),
                  fmt: _fmt,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FacRow extends StatelessWidget {
  final _FacRange row;
  final UtilityKind utility;
  final double lo;
  final double hi;
  final double? limit;
  final bool dimmed;
  final bool flag;
  final String Function(double) fmt;

  const _FacRow({
    required this.row,
    required this.utility,
    required this.lo,
    required this.hi,
    required this.limit,
    required this.dimmed,
    required this.flag,
    required this.fmt,
  });

  @override
  Widget build(BuildContext context) {
    final water = utility == UtilityKind.water;
    final color = water ? kWaterSeriesColors[row.fac]! : Ucs.chartAir;
    final now = row.now;
    final l = limit;

    // Mau so hien tai: nuoc theo nguong (do / cam); khi trung tinh vi chua
    // ro nguong la min hay max.
    var valueColor = Ucs.text;
    if (water && now != null && l != null) {
      if (now >= l) {
        valueColor = Ucs.limit;
      } else if (now >= l - UtilityLimits.waterNearBand) {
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
                height: 22,
                child: CustomPaint(
                  painter: _RangeBarPainter(
                    lo: lo,
                    hi: hi,
                    min: row.min,
                    max: row.max,
                    now: now,
                    limit: l,
                    color: color,
                    zones: water,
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
                  if (flag)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(Icons.arrow_upward_rounded, size: 13, color: valueColor),
                    ),
                  Text(
                    now == null ? '—' : fmt(now),
                    style: Ucs.t18(color: valueColor),
                  ),
                  const SizedBox(width: 3),
                  Text(utility.unit, style: Ucs.t11()),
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
  final double? limit;
  final Color color;

  /// Nuoc: to vung gan nguong (cam) / vuot nguong (do) tren ray.
  final bool zones;

  const _RangeBarPainter({
    required this.lo,
    required this.hi,
    required this.min,
    required this.max,
    required this.now,
    required this.limit,
    required this.color,
    required this.zones,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const dotR = 6.0;
    final left = dotR;
    final width = size.width - dotR * 2;
    double xOf(double v) => left + width * ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    final cy = size.height / 2;

    // Ray nen.
    const trackH = 6.0;
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, cy - trackH / 2, width, trackH),
      const Radius.circular(3),
    );
    canvas.drawRRect(track, Paint()..color = Ucs.border);

    final l = limit;
    if (zones && l != null) {
      canvas.save();
      canvas.clipRRect(track);
      final near = xOf(l - UtilityLimits.waterNearBand);
      final at = xOf(l);
      canvas.drawRect(
        Rect.fromLTRB(near, cy - trackH / 2, at, cy + trackH / 2),
        Paint()..color = Ucs.warn.withValues(alpha: .35),
      );
      canvas.drawRect(
        Rect.fromLTRB(at, cy - trackH / 2, left + width, cy + trackH / 2),
        Paint()..color = Ucs.limit.withValues(alpha: .35),
      );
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

    // Vach nguong (net dut doc).
    if (l != null) {
      final x = xOf(l);
      final paint = Paint()
        ..color = Ucs.limit
        ..strokeWidth = 1.5;
      for (var y = 0.0; y < size.height; y += 5) {
        canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 3, size.height)), paint);
      }
    }

    // Cham hien tai.
    final n = now;
    if (n != null) {
      final c = Offset(xOf(n), cy);
      canvas.drawCircle(c, dotR + 3, Paint()..color = color.withValues(alpha: .25));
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
      old.limit != limit ||
      old.color != color;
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

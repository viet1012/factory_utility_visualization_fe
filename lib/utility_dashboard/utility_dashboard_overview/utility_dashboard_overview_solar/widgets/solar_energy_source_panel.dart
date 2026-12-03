import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../main_layout/ucs_tokens.dart';
import '../helpers/solar_detail_formatters.dart';
import '../models/solar_detail_data.dart';
import 'solar_detail_panel.dart';

/// Panel ENERGY SOURCE:
/// - tren: doughnut Solar / Grid gon + bang gia tri;
/// - duoi: "Daily solar output" - vung lime theo ngay ca thang, net dut =
///   trung binh / ngay, cham = ngay tot nhat; 3 chi so Avg / Best / Du bao.
///
/// Avg / Best / Du bao chi tinh NGAY DA TRON (bo hom nay dang chay).
class SolarEnergySourcePanel extends StatelessWidget {
  final SolarDetailData data;

  /// yyyyMM - khung truc ca thang + du bao cuoi thang.
  final String month;

  const SolarEnergySourcePanel({super.key, required this.data, required this.month});

  DateTime _monthStart() {
    final v = month.trim();
    final y = v.length == 6 ? int.tryParse(v.substring(0, 4)) : null;
    final m = v.length == 6 ? int.tryParse(v.substring(4, 6)) : null;
    if (y != null && m != null && m >= 1 && m <= 12) return DateTime(y, m);
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final s = data.summary;

    final pie = [
      _PieData('Solar', s.solarKwh, SolarDetailColors.yellow),
      _PieData('Grid', s.gridKwh, SolarDetailColors.cyan),
    ];

    return SolarDetailPanel(
      title: 'ENERGY SOURCE',
      titleColor: SolarDetailColors.yellow,
      child: Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---------------------------------------------- mix
            Expanded(
              flex: 5,
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: SfCircularChart(
                      margin: EdgeInsets.zero,
                      series: <CircularSeries<_PieData, String>>[
                        DoughnutSeries<_PieData, String>(
                          dataSource: pie,
                          xValueMapper: (e, _) => e.name,
                          yValueMapper: (e, _) => e.value,
                          pointColorMapper: (e, _) => e.color,
                          innerRadius: '76%',
                          radius: '92%',
                          strokeColor: Ucs.surface,
                          strokeWidth: 2,
                          animationDuration: 0,
                        ),
                      ],
                      annotations: [
                        CircularChartAnnotation(
                          widget: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${s.solarSharePercent.toStringAsFixed(1)}%',
                                style: Ucs.t24(color: SolarDetailColors.yellow),
                              ),
                              Text('SOLAR', style: Ucs.t11().copyWith(letterSpacing: .6)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _row('Solar', SolarDetailFormatters.energy(s.solarKwh),
                            SolarDetailColors.yellow),
                        const SizedBox(height: 10),
                        _row('Grid', SolarDetailFormatters.energy(s.gridKwh),
                            SolarDetailColors.cyan),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1, color: Ucs.border),
                        ),
                        _row('Total', SolarDetailFormatters.energy(s.totalKwh), Ucs.muted,
                            strong: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),
            const Divider(height: 1, color: Ucs.border),
            const SizedBox(height: 10),

            // ---------------------------------------------- daily output
            Expanded(
              flex: 6,
              child: _DailyOutput(trend: data.dailyTrend, monthStart: _monthStart()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, Color color, {bool strong = false}) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: Ucs.t13(color: Ucs.muted))),
        Text(value, style: strong ? Ucs.t15() : Ucs.t15(w: FontWeight.w500)),
      ],
    );
  }
}

class _DailyOutput extends StatelessWidget {
  final List<SolarDailyTrend> trend;
  final DateTime monthStart;

  const _DailyOutput({required this.trend, required this.monthStart});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthEnd = DateTime(monthStart.year, monthStart.month + 1, 0);
    DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

    final points = [...trend]..sort((a, b) => a.date.compareTo(b.date));
    // Ngay da tron (khong tinh hom nay dang chay) va co san luong.
    final done = [
      for (final p in points)
        if (dayOf(p.date).isBefore(today) && p.solarKwh > 0) p,
    ];

    final avg = done.isEmpty
        ? null
        : done.fold<double>(0, (a, p) => a + p.solarKwh) / done.length;
    SolarDailyTrend? best;
    for (final p in done) {
      if (best == null || p.solarKwh > best.solarKwh) best = p;
    }

    final currentMonth = !today.isBefore(monthStart) && !today.isAfter(monthEnd);
    // Du bao cuoi thang = cac ngay da tron + hom nay (it nhat bang so da co,
    // uoc bang avg) + avg × so ngay con lai.
    double? projection;
    if (currentMonth && avg != null) {
      final doneKwh = points
          .where((p) => dayOf(p.date).isBefore(today))
          .fold<double>(0, (a, p) => a + p.solarKwh);
      final todayKwh = points
          .where((p) => dayOf(p.date) == today)
          .fold<double>(0, (a, p) => a + p.solarKwh);
      final remaining = monthEnd.day - today.day;
      projection = doneKwh + math.max(todayKwh, avg) + avg * remaining;
    }

    final useMwh = points.any((p) => p.solarKwh >= 1000);
    final scale = useMwh ? 1000.0 : 1.0;
    final unit = useMwh ? 'MWh' : 'kWh';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Daily solar output', style: Ucs.t13(w: FontWeight.w600)),
            const Spacer(),
            Container(width: 5, height: 1.5, color: Ucs.muted),
            const SizedBox(width: 2),
            Container(width: 5, height: 1.5, color: Ucs.muted),
            const SizedBox(width: 6),
            Text('avg / day', style: Ucs.t13(color: Ucs.muted)),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: points.isEmpty
              ? Center(child: Text('No data', style: Ucs.t13(color: Ucs.muted)))
              : SfCartesianChart(
                  margin: EdgeInsets.zero,
                  plotAreaBorderWidth: 0,
                  enableAxisAnimation: false,
                  tooltipBehavior: TooltipBehavior(
                    enable: true,
                    header: '',
                    color: Ucs.bg,
                    borderColor: Ucs.border,
                    borderWidth: 1,
                    textStyle: Ucs.t13(),
                    format: 'point.x : point.y $unit',
                    decimalPlaces: useMwh ? 2 : 0,
                  ),
                  primaryXAxis: DateTimeAxis(
                    minimum: monthStart.subtract(const Duration(hours: 12)),
                    maximum: monthEnd.add(const Duration(hours: 12)),
                    intervalType: DateTimeIntervalType.days,
                    interval: 7,
                    dateFormat: DateFormat('d MMM'),
                    labelStyle: Ucs.t11(),
                    majorGridLines: const MajorGridLines(width: 0),
                    majorTickLines: const MajorTickLines(size: 0),
                    axisLine: const AxisLine(color: Ucs.border),
                  ),
                  primaryYAxis: NumericAxis(
                    minimum: 0,
                    isVisible: false,
                    plotBands: [
                      if (avg != null)
                        PlotBand(
                          start: avg / scale,
                          end: avg / scale,
                          borderWidth: 1,
                          borderColor: Ucs.muted,
                          dashArray: const <double>[4, 4],
                          shouldRenderAboveSeries: true,
                        ),
                    ],
                  ),
                  series: <CartesianSeries<SolarDailyTrend, DateTime>>[
                    SplineAreaSeries<SolarDailyTrend, DateTime>(
                      name: 'Solar',
                      dataSource: points,
                      splineType: SplineType.monotonic,
                      xValueMapper: (p, _) => p.date,
                      yValueMapper: (p, _) => p.solarKwh / scale,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Ucs.solar.withValues(alpha: .35),
                          Ucs.solarDeep.withValues(alpha: 0),
                        ],
                      ),
                      borderColor: Ucs.solar,
                      borderWidth: 2,
                      borderDrawMode: BorderDrawMode.top,
                      animationDuration: 0,
                    ),
                    // Ngay tot nhat: cham lime vien trang.
                    if (best != null)
                      ScatterSeries<SolarDailyTrend, DateTime>(
                        name: 'Best day',
                        dataSource: [best],
                        xValueMapper: (p, _) => p.date,
                        yValueMapper: (p, _) => p.solarKwh / scale,
                        color: Ucs.solar,
                        borderColor: Colors.white,
                        borderWidth: 2,
                        markerSettings: const MarkerSettings(width: 10, height: 10),
                        animationDuration: 0,
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _Stat(
                label: 'AVG / DAY',
                value: avg == null ? '—' : SolarDetailFormatters.energy(avg),
              ),
            ),
            Expanded(
              child: _Stat(
                label: 'BEST DAY',
                value: best == null ? '—' : SolarDetailFormatters.energy(best.solarKwh),
                note: best == null ? null : DateFormat('d MMM').format(best.date),
              ),
            ),
            Expanded(
              child: currentMonth
                  ? Tooltip(
                      message: 'Estimate: completed days + today + average per day '
                          'for the remaining days of the month',
                      child: _Stat(
                        label: 'MONTH-END EST.',
                        value: projection == null
                            ? '—'
                            : '≈ ${SolarDetailFormatters.energy(projection)}',
                        color: Ucs.solar,
                      ),
                    )
                  : _Stat(
                      label: 'DAYS PRODUCING',
                      value: '${done.length}',
                      note: 'of ${monthEnd.day}',
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String? note;
  final Color color;

  const _Stat({required this.label, required this.value, this.note, this.color = Ucs.text});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, maxLines: 1, style: Ucs.t11(w: FontWeight.w600).copyWith(letterSpacing: .6)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: Ucs.t15(color: color)),
              if (note != null) ...[
                const SizedBox(width: 6),
                Text(note!, style: Ucs.t11()),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PieData {
  final String name;

  final double value;

  final Color color;

  const _PieData(this.name, this.value, this.color);
}

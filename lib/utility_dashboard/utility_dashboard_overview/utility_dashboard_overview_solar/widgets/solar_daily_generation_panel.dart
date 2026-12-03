import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../shared/charts/chart_hover_style.dart';
import '../../../shared/charts/value_format.dart';
import '../../main_layout/ucs_tokens.dart';
import '../helpers/solar_detail_formatters.dart';
import '../models/solar_detail_data.dart';
import 'solar_detail_panel.dart';

/// Bieu do MONTHLY ENERGY TREND - cung kieu cot Grid + Solar cua Overview:
/// - truc X luon du ca thang (ngay 1 .. ngay cuoi), ke ca ngay chua co so;
/// - cot chong gradient (Grid amber, Solar lime -> emerald), cot manh;
/// - duong Solar % net dut trang tren truc Y phu ben phai;
/// - hom nay (chua het ngay): dai nen mo + ghi chu trong tooltip.
class SolarDailyGenerationPanel extends StatelessWidget {
  static const String _shareAxis = 'solarShare';

  final SolarDetailData data;

  /// yyyyMM, dung cho tieu de panel + khung truc X ca thang.
  final String month;

  /// Bam cot ngay: chuyen chart Hourly sang ngay do.
  final ValueChanged<DateTime>? onDaySelected;

  const SolarDailyGenerationPanel({
    super.key,
    required this.data,
    required this.month,
    this.onDaySelected,
  });

  void _onPointTap(ChartPointDetails details) {
    final index = details.pointIndex;
    final callback = onDaySelected;

    if (callback == null || index == null) return;
    if (index < 0 || index >= data.dailyTrend.length) return;

    callback(data.dailyTrend[index].date);
  }

  /// yyyyMM -> ngay 1 cua thang; sai dinh dang -> thang cua du lieu / hien tai.
  DateTime _monthStart() {
    final v = month.trim();
    final y = v.length == 6 ? int.tryParse(v.substring(0, 4)) : null;
    final m = v.length == 6 ? int.tryParse(v.substring(4, 6)) : null;
    if (y != null && m != null && m >= 1 && m <= 12) return DateTime(y, m);

    final first = data.dailyTrend.isEmpty ? DateTime.now() : data.dailyTrend.first.date;
    return DateTime(first.year, first.month);
  }

  /// Gradient doc giong Overview (_TrendChart._columnGradient).
  static LinearGradient _gradient(Color c) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: c == Ucs.solar
        ? [Ucs.solar.withValues(alpha: .9), Ucs.solarDeep.withValues(alpha: .45)]
        : [c, c.withValues(alpha: .4)],
  );

  @override
  Widget build(BuildContext context) {
    final trend = data.dailyTrend;

    // Truc trai: MWh khi ngay lon nhat >= 1000 kWh, nguoc lai kWh.
    final maxTotal = trend.fold<double>(0, (acc, e) => math.max(acc, e.totalKwh));
    final useMwh = maxTotal >= 1000;
    final unit = useMwh ? 'MWh' : 'kWh';
    final scale = useMwh ? 1000.0 : 1.0;
    final decimals = useMwh ? 1 : 0;

    double toUnit(double kwh) => kwh / scale;

    // Truc phai: 0 -> max(20%, boi so 5 lam tron len cua gia tri lon nhat).
    final maxShare = trend.fold<double>(
      0,
      (acc, e) => math.max(acc, e.solarSharePercent ?? 0),
    );
    final shareMax = math.max(20.0, (maxShare / 5).ceil() * 5.0);
    final shareInterval = 5.0 * (shareMax / 25).ceil();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    bool isToday(SolarDailyTrend e) =>
        e.date.year == now.year && e.date.month == now.month && e.date.day == now.day;

    final start = _monthStart();
    final end = DateTime(start.year, start.month + 1, 0);
    final todayInMonth = !today.isBefore(start) && !today.isAfter(end);

    final axisLabel = Ucs.t13(color: Ucs.muted);

    return SolarDetailPanel(
      title:
          'MONTHLY ENERGY TREND • '
          '${SolarDetailFormatters.monthLabel(month).toUpperCase()}',
      titleColor: SolarDetailColors.yellow,
      trailing: const _Legend(),
      child: Expanded(
        child: SfCartesianChart(
          margin: EdgeInsets.zero,
          plotAreaBorderWidth: 0,
          enableAxisAnimation: false,

          tooltipBehavior: TooltipBehavior(
            enable: true,
            builder: (point, _, _, _, _) {
              final e = point as SolarDailyTrend;
              final share = e.solarSharePercent;

              return ChartHoverCard(
                title:
                    DateFormat('dd MMM yyyy').format(e.date) +
                    (isToday(e) ? ' (today, partial)' : ''),
                rows: [
                  ('Grid', formatWithUnit(toUnit(e.gridKwh), unit)),
                  ('Solar', formatWithUnit(toUnit(e.solarKwh), unit)),
                  (
                    'Solar share',
                    share == null ? kMissingValue : '${formatValue(share, decimals: 1)}%',
                  ),
                ],
                swatches: const [
                  SolarDetailColors.cyan,
                  SolarDetailColors.yellow,
                  SolarDetailColors.share,
                ],
              );
            },
          ),

          // Ca thang: ngay 1 .. ngay cuoi (nhu chart Daily cua Overview).
          primaryXAxis: DateTimeAxis(
            minimum: start.subtract(const Duration(hours: 12)),
            maximum: end.add(const Duration(hours: 12)),
            intervalType: DateTimeIntervalType.days,
            interval: 1,
            dateFormat: DateFormat('d'),
            labelStyle: axisLabel,
            labelIntersectAction: AxisLabelIntersectAction.hide,
            majorGridLines: const MajorGridLines(width: 0),
            majorTickLines: const MajorTickLines(size: 0),
            axisLine: const AxisLine(color: Ucs.border),
            plotBands: [
              // Hom nay chua het ngay: dai nen mo (cot thap khong phai sut san luong).
              if (todayInMonth)
                PlotBand(
                  start: today.subtract(const Duration(hours: 12)),
                  end: today.add(const Duration(hours: 12)),
                  color: Ucs.text,
                  opacity: .05,
                ),
            ],
          ),

          primaryYAxis: NumericAxis(
            minimum: 0,
            desiredIntervals: 4,
            title: AxisTitle(text: unit, textStyle: axisLabel),
            axisLabelFormatter: (details) => ChartAxisLabel(
              formatValue(details.value, decimals: decimals),
              axisLabel,
            ),
            majorGridLines: MajorGridLines(color: Ucs.border.withValues(alpha: .6), width: 1),
            axisLine: const AxisLine(width: 0),
            majorTickLines: const MajorTickLines(size: 0),
            labelStyle: axisLabel,
          ),

          axes: <ChartAxis>[
            NumericAxis(
              name: _shareAxis,
              opposedPosition: true,
              minimum: 0,
              maximum: shareMax,
              interval: shareInterval,
              axisLabelFormatter: (details) => ChartAxisLabel(
                '${formatValue(details.value, decimals: 0)}%',
                axisLabel,
              ),
              majorGridLines: const MajorGridLines(width: 0),
              axisLine: const AxisLine(width: 0),
              majorTickLines: const MajorTickLines(size: 0),
              labelStyle: axisLabel,
            ),
          ],

          series: <CartesianSeries<SolarDailyTrend, DateTime>>[
            // GRID - phan duoi.
            StackedColumnSeries<SolarDailyTrend, DateTime>(
              name: 'Grid',
              dataSource: trend,
              xValueMapper: (e, _) => e.date,
              yValueMapper: (e, _) => toUnit(e.gridKwh),
              color: SolarDetailColors.cyan,
              gradient: _gradient(SolarDetailColors.cyan),
              borderColor: SolarDetailColors.cyan.withValues(alpha: .95),
              borderWidth: 1,
              width: .6,
              animationDuration: 0,
              onPointTap: _onPointTap,
            ),

            // SOLAR - phan tren, bo goc tren.
            StackedColumnSeries<SolarDailyTrend, DateTime>(
              name: 'Solar',
              dataSource: trend,
              xValueMapper: (e, _) => e.date,
              yValueMapper: (e, _) => toUnit(e.solarKwh),
              color: SolarDetailColors.yellow,
              gradient: _gradient(SolarDetailColors.yellow),
              borderColor: SolarDetailColors.yellow.withValues(alpha: .95),
              borderWidth: 1,
              width: .6,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              animationDuration: 0,
              onPointTap: _onPointTap,
            ),

            // SOLAR % - net dut trang, truc phai.
            LineSeries<SolarDailyTrend, DateTime>(
              name: 'Solar %',
              dataSource: trend,
              yAxisName: _shareAxis,
              xValueMapper: (e, _) => e.date,
              yValueMapper: (e, _) => e.solarSharePercent,
              color: SolarDetailColors.share.withValues(alpha: .85),
              width: 1.5,
              dashArray: const <double>[5, 4],
              markerSettings: const MarkerSettings(
                isVisible: true,
                width: 6,
                height: 6,
                shape: DataMarkerType.circle,
                color: Ucs.surface,
                borderColor: SolarDetailColors.share,
                borderWidth: 1.5,
              ),
              animationDuration: 0,
              onPointTap: _onPointTap,
            ),
          ],
        ),
      ),
    );
  }
}

/// Legend gon tren dong tieu de (giong legend trend Overview): o mau / net dut.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget swatch(Color c) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
    );

    Widget item(Widget mark, String label) => Padding(
      padding: const EdgeInsets.only(left: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [mark, const SizedBox(width: 6), Text(label, style: Ucs.t13(color: Ucs.muted))],
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        item(swatch(SolarDetailColors.cyan), 'Grid'),
        item(swatch(SolarDetailColors.yellow), 'Solar'),
        item(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 5, height: 2, color: SolarDetailColors.share),
              const SizedBox(width: 2),
              Container(width: 5, height: 2, color: SolarDetailColors.share),
            ],
          ),
          'Solar %',
        ),
      ],
    );
  }
}

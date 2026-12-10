import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../shared/charts/chart_hover_style.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import '../api/utility_period_api.dart';
import '../models/period/utility_period_dashboard.dart';

/// Mau / nhan / icon theo utility - dong bo voi Overview (Ucs).
class _UtilityLook {
  final String label;
  final Color accent;
  final Color chart;

  const _UtilityLook(this.label, this.accent, this.chart);

  static _UtilityLook of(String type) {
    final v = type.trim().toUpperCase();
    if (v.contains('WATER')) {
      return const _UtilityLook('Water', Ucs.water, Ucs.water);
    }
    if (v.contains('AIR') || v.contains('COMPRESSED')) {
      return const _UtilityLook('Compressed air', Ucs.air, Ucs.chartAir);
    }
    return const _UtilityLook('Electricity', Ucs.elec, Ucs.chartElec);
  }
}

/// So lieu tong hop tu dashboard (tinh 1 lan / build).
class _PeriodStats {
  final double average;
  final int activeDays;
  final UtilityPeriodTrend? peak;
  final List<UtilityPeriodBox> ranked;
  final double boxSum;

  const _PeriodStats({
    required this.average,
    required this.activeDays,
    required this.peak,
    required this.ranked,
    required this.boxSum,
  });

  factory _PeriodStats.of(UtilityPeriodDashboard data) {
    final points = data.trend
        .where((t) => t.value.isFinite && t.value > 0)
        .toList(growable: false);

    UtilityPeriodTrend? peak;
    var sum = 0.0;
    for (final p in points) {
      sum += p.value;
      if (peak == null || p.value > peak.value) peak = p;
    }

    final ranked =
        data.byBox
            .where((b) => b.boxId.trim().isNotEmpty && b.total > 0)
            .toList()
          ..sort((a, b) => b.total.compareTo(a.total));

    return _PeriodStats(
      average: points.isEmpty ? 0 : sum / points.length,
      activeDays: points.length,
      peak: peak,
      ranked: ranked,
      boxSum: ranked.fold<double>(0, (acc, b) => acc + b.total),
    );
  }

  UtilityPeriodBox? get top => ranked.isEmpty ? null : ranked.first;

  double shareOf(double value) => boxSum <= 0 ? 0 : value / boxSum * 100;
}

class UtilityPeriodOverviewPanel extends StatefulWidget {
  final String facId;
  final UtilityPeriodApi api;
  final String utilityType;
  final ValueChanged<UtilityPeriodDashboard?>? onDataChanged;

  /// Goi moi lan tai xong (thanh cong hoac loi) - de man cha biet da co ket qua.
  final VoidCallback? onSettled;

  /// Box đang chọn trên map (upper-case) -> tô sáng hàng tương ứng.
  final String? selectedBoxId;

  /// Click panel (By panel / heatmap / Top panel) -> hiện box trên map.
  final ValueChanged<String>? onPanelTap;

  const UtilityPeriodOverviewPanel({
    super.key,
    required this.facId,
    required this.api,
    required this.utilityType,
    this.onDataChanged,
    this.onSettled,
    this.selectedBoxId,
    this.onPanelTap,
  });

  @override
  State<UtilityPeriodOverviewPanel> createState() =>
      _UtilityPeriodOverviewPanelState();
}

class _UtilityPeriodOverviewPanelState
    extends State<UtilityPeriodOverviewPanel> {
  // ============================================================
  // CONSTANTS
  // ============================================================

  static const String _week = 'WEEK';
  static const String _month = 'MONTH';

  // ============================================================
  // STATE
  // ============================================================

  String _period = _week;

  bool _isSelected(String boxId) =>
      widget.selectedBoxId != null &&
      widget.selectedBoxId == boxId.trim().toUpperCase();

  VoidCallback? _tapOf(String boxId) {
    final cb = widget.onPanelTap;
    if (cb == null || boxId.trim().isEmpty) return null;
    return () => cb(boxId.trim());
  }

  DateTime _selectedDate = DateTime.now();

  UtilityPeriodDashboard? _data;

  bool _loading = true;
  bool _refreshing = false;

  String? _error;

  int _requestToken = 0;

  bool get _isMonth => _period == _month;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    unawaited(_load(mainLoading: true));
  }

  @override
  void didUpdateWidget(covariant UtilityPeriodOverviewPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.facId != widget.facId) {
      unawaited(_load(mainLoading: true));
      return;
    }

    // reload khi FacDetailBody doi utilityType
    if (oldWidget.utilityType != widget.utilityType) {
      unawaited(_load());
    }
  }

  // ============================================================
  // API
  // ============================================================

  Future<void> _load({bool mainLoading = false}) async {
    final int requestToken = ++_requestToken;
    _beginLoading(mainLoading: mainLoading);

    try {
      final UtilityPeriodDashboard result = await widget.api.getDashboard(
        facId: widget.facId,
        type: widget.utilityType,
        period: _period,
        date: _selectedDate,
      );

      if (!_isRequestValid(requestToken)) return;

      setState(() {
        _data = result;
        _loading = false;
        _refreshing = false;
        _error = null;
      });

      // Day dung dashboard dang hien thi len parent (rank tren ban do).
      widget.onDataChanged?.call(result);
      widget.onSettled?.call();
    } catch (error, stackTrace) {
      debugPrint('[UTILITY PERIOD] load failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!_isRequestValid(requestToken)) return;

      setState(() {
        _loading = false;
        _refreshing = false;
        if (_data == null) _error = error.toString();
      });
      widget.onSettled?.call();
    }
  }

  void _beginLoading({required bool mainLoading}) {
    if (!mounted) return;

    setState(() {
      _error = null;

      if (_data == null || mainLoading) {
        _loading = true;
        _refreshing = false;
      } else {
        _refreshing = true;
      }
    });
  }

  bool _isRequestValid(int token) => mounted && token == _requestToken;

  // ============================================================
  // PERIOD
  // ============================================================

  void _setPeriod(String value) {
    if (_period == value) return;

    setState(() => _period = value);

    unawaited(_load());
  }

  void _changePeriodDate(int direction) {
    setState(() {
      if (_isMonth) {
        _selectedDate = DateTime(
          _selectedDate.year,
          _selectedDate.month + direction,
          1,
        );
      } else {
        _selectedDate = _selectedDate.add(Duration(days: 7 * direction));
      }
    });

    unawaited(_load());
  }

  bool get _canGoNext {
    final now = DateTime.now();

    if (_isMonth) {
      return _selectedDate.year < now.year ||
          (_selectedDate.year == now.year && _selectedDate.month < now.month);
    }

    final today = DateTime(now.year, now.month, now.day);
    final selected = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );

    return selected.isBefore(today);
  }

  String _periodLabel() {
    final data = _data;
    final from =
        data?.fromDate ??
        (_isMonth
            ? DateTime(_selectedDate.year, _selectedDate.month)
            : _selectedDate.subtract(const Duration(days: 6)));
    final to = data?.toDate ?? _selectedDate;

    if (_isMonth) return DateFormat('MMMM yyyy').format(from);

    return '${DateFormat('dd MMM').format(from)} – '
        '${DateFormat('dd MMM').format(to)}';
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final look = _UtilityLook.of(widget.utilityType);

    return Column(
      children: [
        _buildToolbar(look),
        const SizedBox(height: Ucs.gap),
        Expanded(child: _buildBody(look)),
      ],
    );
  }

  // ============================================================
  // TOOLBAR
  // ============================================================

  Widget _buildToolbar(_UtilityLook look) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: Ucs.card(),
      child: Row(
        children: [
          _AccentBar(color: look.accent),
          const SizedBox(width: 10),
          Text('Consumption report', style: Ucs.t15()),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '· ${look.label}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t13(color: Ucs.muted),
            ),
          ),
          const Spacer(),
          _Segmented(
            accent: look.accent,
            selected: _period,
            options: const [(_week, '7 days'), (_month, 'Month')],
            onChanged: _setPeriod,
          ),
          const SizedBox(width: 10),
          _PeriodNavigator(
            label: _periodLabel(),
            onPrevious: () => _changePeriodDate(-1),
            onNext: _canGoNext ? () => _changePeriodDate(1) : null,
          ),
          const SizedBox(width: 6),
          SizedBox.square(
            dimension: 32,
            child: _refreshing
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: look.accent,
                    ),
                  )
                : IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Refresh',
                    onPressed: () => _load(),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: Ucs.muted,
                      size: 18,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody(_UtilityLook look) {
    final data = _data;

    if (_loading && data == null) return const _ReportSkeleton();

    if (_error != null && data == null) return _buildError();

    if (data == null) return const SizedBox.shrink();

    final stats = _PeriodStats.of(data);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: _refreshing ? .55 : 1,
      child: Column(
        children: [
          SizedBox(height: 100, child: _buildKpis(data, stats, look)),
          const SizedBox(height: Ucs.gap),
          Expanded(
            flex: 4,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: _buildByPanel(data, stats, look)),
                const SizedBox(width: Ucs.gap),
                Expanded(flex: 6, child: _buildTrend(data, stats, look)),
              ],
            ),
          ),
          const SizedBox(height: Ucs.gap),
          Expanded(flex: 5, child: _buildHeatmap(data, look)),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Container(
      decoration: Ucs.card(),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, color: Ucs.limit, size: 30),
          const SizedBox(height: 10),
          Text('Unable to load consumption data', style: Ucs.t15()),
          const SizedBox(height: 4),
          Text(
            _error ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Ucs.t11(),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => _load(mainLoading: true),
            style: OutlinedButton.styleFrom(
              foregroundColor: Ucs.text,
              side: const BorderSide(color: Ucs.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Ucs.radiusControl),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text('Retry', style: Ucs.t13()),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // KPI
  // ============================================================

  Widget _buildKpis(
    UtilityPeriodDashboard data,
    _PeriodStats stats,
    _UtilityLook look,
  ) {
    final unit = data.unit;
    final peak = stats.peak;
    final top = stats.top;

    final peakVsAvg = peak == null || stats.average <= 0
        ? null
        : (peak.value / stats.average - 1) * 100;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _KpiTile(
            label: _isMonth ? 'Total · month' : 'Total · 7 days',
            labelTooltip: data.isOfficial
                ? 'Grid electricity (official) - same number as Overview:\n'
                      'EVN if imported, else measured grid\n'
                      '= hourly max(load - solar, 0), outliers removed.'
                : null,
            accent: look.accent,
            value: formatNumber(data.total),
            unit: unit,
            footer: Tooltip(
              message: 'Compared with the same progress of the previous period',
              child: UcsDeltaPill(
                percent: data.changePercent,
                suffix: ' vs prev.',
              ),
            ),
          ),
        ),
        const SizedBox(width: Ucs.gap),
        Expanded(
          child: _KpiTile(
            label: 'Daily average',
            value: formatNumber(stats.average),
            unit: unit,
            footer: Text(
              '${stats.activeDays} day${stats.activeDays == 1 ? '' : 's'} with data',
              style: Ucs.t11(),
            ),
          ),
        ),
        const SizedBox(width: Ucs.gap),
        Expanded(
          child: _KpiTile(
            label: 'Peak day',
            value: peak == null ? '—' : formatNumber(peak.value),
            unit: peak == null ? '' : unit,
            footer: Text(
              peak == null
                  ? 'No data'
                  : '${DateFormat('EEE dd/MM').format(peak.date)}'
                        '${peakVsAvg == null ? '' : ' · +${peakVsAvg.toStringAsFixed(0)}% vs avg'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t11(),
            ),
          ),
        ),
        const SizedBox(width: Ucs.gap),
        Expanded(
          child: _KpiTile(
            onTap: top == null ? null : _tapOf(top.boxId),
            label: 'Top panel',
            value: top?.boxId.trim() ?? '—',
            valueStyle: Ucs.t18(),
            unit: '',
            footer: Text(
              top == null
                  ? 'No data'
                  : '${stats.shareOf(top.total).toStringAsFixed(1)}% of total · '
                        '${formatNumber(top.total)} $unit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t11(),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // BY PANEL (ranked bars)
  // ============================================================

  Widget _buildByPanel(
    UtilityPeriodDashboard data,
    _PeriodStats stats,
    _UtilityLook look,
  ) {
    final ranked = stats.ranked;
    final max = ranked.isEmpty ? 0.0 : ranked.first.total;

    final panelTotal = data.panelTotal;
    final showGap = data.isOfficial && panelTotal != null && panelTotal > 0;
    final gap = showGap ? data.total - panelTotal : 0.0;

    return _Section(
      title: 'By panel',
      subtitle: showGap
          ? '${ranked.length} panels · measured ${formatNumber(panelTotal)} ${data.unit}'
          : '${ranked.length} panels · ${data.unit}',
      trailing: showGap
          ? Tooltip(
              message:
                  'By panel = kWh measured by each panel meter.\n'
                  'Total (grid, official) = ${formatNumber(data.total)} ${data.unit}\n'
                  'Sum of panels = ${formatNumber(panelTotal)} ${data.unit}\n'
                  'Difference = ${gap >= 0 ? '+' : '−'}${formatNumber(gap.abs())} ${data.unit} '
                  '(solar, losses, outliers, unmetered loads).',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Δ vs total ${gap >= 0 ? '+' : '−'}${formatNumber(gap.abs())}',
                    style: Ucs.t11(),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 13,
                    color: Ucs.muted,
                  ),
                ],
              ),
            )
          : null,
      accent: look.accent,
      child: ranked.isEmpty
          ? const _EmptyNote('No panel consumption in this period')
          : ListView.builder(
              itemCount: ranked.length,
              itemExtent: 30,
              itemBuilder: (context, index) {
                final box = ranked[index];
                return _RankRow(
                  rank: index + 1,
                  name: box.boxId.trim(),
                  value: box.total,
                  ratio: max <= 0 ? 0 : box.total / max,
                  share: stats.shareOf(box.total),
                  unit: data.unit,
                  color: look.chart,
                  accent: look.accent,
                  selected: _isSelected(box.boxId),
                  onTap: _tapOf(box.boxId),
                );
              },
            ),
    );
  }

  // ============================================================
  // DAILY TREND
  // ============================================================

  Widget _buildTrend(
    UtilityPeriodDashboard data,
    _PeriodStats stats,
    _UtilityLook look,
  ) {
    final unit = data.unit;
    final average = stats.average;
    final peak = stats.peak;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    bool isToday(DateTime d) =>
        d.year == now.year && d.month == now.month && d.day == now.day;

    final from = DateTime(
      data.fromDate.year,
      data.fromDate.month,
      data.fromDate.day,
    );
    final to = DateTime(data.toDate.year, data.toDate.month, data.toDate.day);
    final todayInRange = !today.isBefore(from) && !today.isAfter(to);

    final axisLabel = Ucs.t11();

    LinearGradient gradient(Color c, {double low = .4}) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        c,
        c.withValues(alpha: low),
      ],
    );

    return _Section(
      title: 'Daily consumption',
      subtitle: unit,
      accent: look.accent,
      trailing: _TrendLegend(color: look.chart, peakColor: look.accent),
      child: SfCartesianChart(
        margin: EdgeInsets.zero,
        plotAreaBorderWidth: 0,
        enableAxisAnimation: false,
        enableSideBySideSeriesPlacement: false,

        tooltipBehavior: TooltipBehavior(
          enable: true,
          builder: (point, _, _, _, _) {
            final e = point as UtilityPeriodTrend;
            final vsAvg = average <= 0 ? null : (e.value / average - 1) * 100;

            return ChartHoverCard(
              title:
                  DateFormat('EEE dd MMM yyyy').format(e.date) +
                  (isToday(e.date) ? ' (today, partial)' : ''),
              rows: [
                ('Consumption', '${formatNumber(e.value)} $unit'),
                if (vsAvg != null)
                  (
                    'vs average',
                    '${vsAvg >= 0 ? '+' : '−'}${vsAvg.abs().toStringAsFixed(1)}%',
                  ),
              ],
              swatches: [look.chart, null],
            );
          },
        ),

        primaryXAxis: DateTimeAxis(
          minimum: from.subtract(const Duration(hours: 12)),
          maximum: to.add(const Duration(hours: 12)),
          intervalType: DateTimeIntervalType.days,
          interval: 1,
          dateFormat: DateFormat(_isMonth ? 'd' : 'EEE d'),
          labelStyle: axisLabel,
          labelIntersectAction: AxisLabelIntersectAction.hide,
          majorGridLines: const MajorGridLines(width: 0),
          majorTickLines: const MajorTickLines(size: 0),
          axisLine: const AxisLine(color: Ucs.border),
          plotBands: [
            if (todayInRange)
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
          axisLabelFormatter: (details) =>
              ChartAxisLabel(compactAxis(details.value.toDouble()), axisLabel),
          labelStyle: axisLabel,
          majorGridLines: MajorGridLines(
            color: Ucs.border.withValues(alpha: .6),
            width: 1,
          ),
          axisLine: const AxisLine(width: 0),
          majorTickLines: const MajorTickLines(size: 0),
          plotBands: [
            if (average > 0)
              PlotBand(
                start: average,
                end: average,
                borderWidth: 1.2,
                borderColor: Ucs.text.withValues(alpha: .55),
                dashArray: const <double>[5, 4],
                shouldRenderAboveSeries: true,
              ),
          ],
        ),

        series: <CartesianSeries<UtilityPeriodTrend, DateTime>>[
          ColumnSeries<UtilityPeriodTrend, DateTime>(
            name: 'Daily',
            dataSource: data.trend,
            xValueMapper: (e, _) => e.date,
            yValueMapper: (e, _) => e.value,
            gradient: gradient(look.chart),
            borderColor: look.chart.withValues(alpha: .95),
            borderWidth: 1,
            width: _isMonth ? .62 : .5,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
            animationDuration: 0,
          ),

          // Ngay cao nhat: phu len cung vi tri, mau accent + nhan gia tri.
          if (peak != null)
            ColumnSeries<UtilityPeriodTrend, DateTime>(
              name: 'Peak',
              dataSource: [peak],
              xValueMapper: (e, _) => e.date,
              yValueMapper: (e, _) => e.value,
              gradient: gradient(look.accent, low: .55),
              borderColor: look.accent,
              borderWidth: 1,
              width: _isMonth ? .62 : .5,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(3),
              ),
              animationDuration: 0,
              dataLabelMapper: (e, _) => compactAxis(e.value),
              dataLabelSettings: DataLabelSettings(
                isVisible: true,
                labelAlignment: ChartDataLabelAlignment.outer,
                textStyle: Ucs.t11(color: Ucs.text, w: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // HEATMAP
  // ============================================================

  Widget _buildHeatmap(UtilityPeriodDashboard data, _UtilityLook look) {
    var max = 0.0;
    for (final row in data.boxTrend) {
      for (final v in row.values) {
        if (v.isFinite && v > max) max = v;
      }
    }

    return _Section(
      title: 'Panel × day heatmap',
      subtitle: data.unit,
      accent: look.accent,
      trailing: _HeatLegend(color: look.chart),
      child: data.boxTrend.isEmpty
          ? const _EmptyNote('No panel data in this period')
          : LayoutBuilder(
              builder: (context, constraints) {
                const nameW = 112.0;
                const totalW = 76.0;
                final cols = math.max(1, data.columns.length);
                final cellW = (constraints.maxWidth - nameW - totalW) / cols;
                final showValues = cellW >= 40;

                return Column(
                  children: [
                    _HeatHeader(
                      columns: data.columns,
                      nameWidth: nameW,
                      totalWidth: totalW,
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: data.boxTrend.length,
                        itemExtent: 32,
                        itemBuilder: (context, index) {
                          final row = data.boxTrend[index];
                          return _HeatRow(
                            row: row,
                            columns: data.columns,
                            max: max,
                            color: look.chart,
                            unit: data.unit,
                            showValues: showValues,
                            nameWidth: nameW,
                            totalWidth: totalW,
                            selected: _isSelected(row.boxId),
                            onTap: _tapOf(row.boxId),
                          );
                        },
                      ),
                    ),
                    _HeatTotalRow(
                      totals: data.columnTotals,
                      columns: data.columns,
                      grandTotal: data.grandTotal,
                      unit: data.unit,
                      accent: look.accent,
                      showValues: showValues,
                      nameWidth: nameW,
                      totalWidth: totalW,
                    ),
                  ],
                );
              },
            ),
    );
  }
}

// ============================================================
// BUILDING BLOCKS
// ============================================================

class _AccentBar extends StatelessWidget {
  final Color color;

  const _AccentBar({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: 16,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// Khung section: tieu de + mo ta muted + phan bo tro ben phai, noi dung
/// chiem phan con lai.
class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color accent;
  final Widget? trailing;
  final Widget child;

  const _Section({
    required this.title,
    required this.accent,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final sub = subtitle?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: Ucs.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 24,
            child: Row(
              children: [
                _AccentBar(color: accent),
                const SizedBox(width: 10),
                Text(title, style: Ucs.t15()),
                if (sub.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '· $sub',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t13(color: Ucs.muted),
                    ),
                  ),
                ],
                const Spacer(),
                ?trailing,
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Widget footer;
  final Color? accent;
  final TextStyle? valueStyle;
  final VoidCallback? onTap;
  final String? labelTooltip;

  const _KpiTile({
    this.labelTooltip,
    required this.label,
    required this.value,
    required this.unit,
    required this.footer,
    this.accent,
    this.valueStyle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tile = _buildTile();
    if (onTap == null) return tile;

    return Tooltip(
      message: 'Show on map',
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(onTap: onTap, child: tile),
      ),
    );
  }

  Widget _buildTile() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: Ucs.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              if (accent != null) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(
                    w: FontWeight.w600,
                  ).copyWith(letterSpacing: .6),
                ),
              ),
              if (labelTooltip != null) ...[
                const SizedBox(width: 4),
                Tooltip(
                  message: labelTooltip!,
                  child: const Icon(
                    Icons.info_outline_rounded,
                    size: 13,
                    color: Ucs.muted,
                  ),
                ),
              ],
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: valueStyle ?? Ucs.t24()),
                if (unit.trim().isNotEmpty) ...[
                  const SizedBox(width: 5),
                  Text(unit, style: Ucs.t13(color: Ucs.muted)),
                ],
              ],
            ),
          ),
          footer,
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  final Color accent;
  final String selected;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;

  const _Segmented({
    required this.accent,
    required this.selected,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (value, label) in options)
            _SegmentItem(
              label: label,
              selected: value == selected,
              accent: accent,
              onTap: () => onChanged(value),
            ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _SegmentItem({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: selected ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: .14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(Ucs.radiusControl - 2),
          ),
          child: Text(
            label,
            style: Ucs.t13(
              color: selected ? accent : Ucs.muted,
              w: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodNavigator extends StatelessWidget {
  final String label;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  const _PeriodNavigator({
    required this.label,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, VoidCallback? onTap, String tip) => Tooltip(
      message: tip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        child: SizedBox(
          width: 28,
          height: 30,
          child: Icon(
            icon,
            size: 18,
            color: onTap == null ? Ucs.border : Ucs.muted,
          ),
        ),
      ),
    );

    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          arrow(Icons.chevron_left_rounded, onPrevious, 'Previous'),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 116),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Ucs.t13(w: FontWeight.w600),
            ),
          ),
          arrow(Icons.chevron_right_rounded, onNext, 'Next'),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  final int rank;
  final String name;
  final double value;
  final double ratio;
  final double share;
  final String unit;
  final Color color;
  final Color accent;
  final bool selected;
  final VoidCallback? onTap;

  const _RankRow({
    required this.rank,
    required this.name,
    required this.value,
    required this.ratio,
    required this.share,
    required this.unit,
    required this.color,
    required this.accent,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final first = rank == 1;

    return Tooltip(
      message:
          '#$rank $name\n${formatNumber(value)} $unit · '
          '${share.toStringAsFixed(1)}% of total'
          '${onTap == null ? '' : '\nClick to show on map'}',
      waitDuration: const Duration(milliseconds: 400),
      child: _SelectableRow(
        selected: selected,
        accent: accent,
        onTap: onTap,
        child: _rankRowContent(first),
      ),
    );
  }

  Widget _rankRowContent(bool first) {
    return Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            '$rank',
            style: Ucs.t11(
              color: rank <= 3 ? accent : Ucs.muted,
              w: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(
          width: 92,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t13(w: first ? FontWeight.w600 : FontWeight.w500),
          ),
        ),
        Expanded(
          child: Container(
            height: 8,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: Ucs.border.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(4),
            ),
            child: FractionallySizedBox(
              widthFactor: ratio.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: LinearGradient(
                    colors: first
                        ? [accent.withValues(alpha: .55), accent]
                        : [
                            color.withValues(alpha: .3),
                            color.withValues(alpha: .8),
                          ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 72,
          child: Text(
            formatNumber(value),
            textAlign: TextAlign.right,
            style: Ucs.t13(w: FontWeight.w600),
          ),
        ),
        SizedBox(
          width: 50,
          child: Text(
            '${share.toStringAsFixed(1)}%',
            textAlign: TextAlign.right,
            style: Ucs.t11(),
          ),
        ),
      ],
    );
  }
}

/// Hàng bấm được: nền + vạch trái màu accent khi đang chọn.
class _SelectableRow extends StatelessWidget {
  final bool selected;
  final Color accent;
  final VoidCallback? onTap;
  final Widget child;

  const _SelectableRow({
    required this.selected,
    required this.accent,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    // foregroundDecoration: viền không chiếm chỗ -> cột vẫn thẳng header.
    final body = Container(
      decoration: BoxDecoration(
        color: selected ? accent.withValues(alpha: .14) : null,
        borderRadius: BorderRadius.circular(4),
      ),
      foregroundDecoration: selected
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: accent.withValues(alpha: .9)),
            )
          : null,
      child: child,
    );

    if (onTap == null) return body;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: body,
    );
  }
}

class _TrendLegend extends StatelessWidget {
  final Color color;
  final Color peakColor;

  const _TrendLegend({required this.color, required this.peakColor});

  @override
  Widget build(BuildContext context) {
    Widget swatch(Color c) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(2),
      ),
    );

    Widget item(Widget mark, String label) => Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          const SizedBox(width: 6),
          Text(label, style: Ucs.t11()),
        ],
      ),
    );

    final dash = Ucs.text.withValues(alpha: .6);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        item(swatch(color), 'Daily'),
        item(swatch(peakColor), 'Peak'),
        item(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 5, height: 1.5, color: dash),
              const SizedBox(width: 2),
              Container(width: 5, height: 1.5, color: dash),
            ],
          ),
          'Average',
        ),
      ],
    );
  }
}

// ============================================================
// HEATMAP PARTS
// ============================================================

/// 1 tong mau theo utility: dam dan theo gia tri / max (0 -> trong).
Color _heatColor(double value, double max, Color color) {
  if (!value.isFinite || value <= 0 || max <= 0) return Colors.transparent;
  final r = (value / max).clamp(0.0, 1.0);
  return Color.alphaBlend(color.withValues(alpha: .10 + .75 * r), Ucs.surface);
}

class _HeatLegend extends StatelessWidget {
  final Color color;

  const _HeatLegend({required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Low', style: Ucs.t11()),
        const SizedBox(width: 6),
        Container(
          width: 90,
          height: 8,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            gradient: LinearGradient(
              colors: [_heatColor(1, 100, color), _heatColor(1, 1, color)],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text('High', style: Ucs.t11()),
      ],
    );
  }
}

class _HeatHeader extends StatelessWidget {
  final List<String> columns;
  final double nameWidth;
  final double totalWidth;

  const _HeatHeader({
    required this.columns,
    required this.nameWidth,
    required this.totalWidth,
  });

  @override
  Widget build(BuildContext context) {
    final style = Ucs.t11(w: FontWeight.w600).copyWith(letterSpacing: .4);

    return Container(
      height: 28,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Ucs.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: nameWidth,
            child: Text('PANEL', style: style),
          ),
          for (final c in columns)
            Expanded(
              child: Text(
                c,
                maxLines: 1,
                overflow: TextOverflow.clip,
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
          SizedBox(
            width: totalWidth,
            child: Text('TOTAL', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

class _HeatRow extends StatelessWidget {
  final UtilityPeriodBoxTrend row;
  final List<String> columns;
  final double max;
  final Color color;
  final String unit;
  final bool showValues;
  final double nameWidth;
  final double totalWidth;
  final bool selected;
  final VoidCallback? onTap;

  const _HeatRow({
    required this.row,
    required this.columns,
    required this.max,
    required this.color,
    required this.unit,
    required this.showValues,
    required this.nameWidth,
    required this.totalWidth,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _SelectableRow(
      selected: selected,
      accent: color,
      onTap: onTap,
      child: _content(),
    );
  }

  Widget _content() {
    final name = row.boxId.trim();

    return Row(
      children: [
        SizedBox(
          width: nameWidth,
          child: Tooltip(
            message: name,
            waitDuration: const Duration(milliseconds: 400),
            child: Text(
              name.isEmpty ? '--' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t13(),
            ),
          ),
        ),
        for (var i = 0; i < row.values.length; i++)
          Expanded(child: _cell(row.values[i], i)),
        SizedBox(
          width: totalWidth,
          child: Text(
            formatNumber(row.total),
            textAlign: TextAlign.right,
            style: Ucs.t13(w: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _cell(double value, int index) {
    final empty = !value.isFinite || value <= 0;
    final ratio = max <= 0 ? 0.0 : value / max;
    final column = index < columns.length ? columns[index] : '';

    return Tooltip(
      message: empty
          ? '${row.boxId.trim()} · $column\nNo consumption'
          : '${row.boxId.trim()} · $column\n${formatNumber(value)} $unit',
      waitDuration: const Duration(milliseconds: 250),
      child: Container(
        margin: const EdgeInsets.all(1.5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _heatColor(value, max, color),
          borderRadius: BorderRadius.circular(4),
          border: empty
              ? Border.all(color: Ucs.border.withValues(alpha: .6))
              : null,
        ),
        child: showValues
            ? Text(
                empty ? '–' : compactAxis(value),
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: Ucs.t11(
                  color: empty
                      ? Ucs.muted.withValues(alpha: .5)
                      : ratio > .6
                      ? Ucs.bg
                      : Ucs.text,
                  w: FontWeight.w600,
                ),
              )
            : null,
      ),
    );
  }
}

class _HeatTotalRow extends StatelessWidget {
  final List<double> totals;
  final List<String> columns;
  final double grandTotal;
  final String unit;
  final Color accent;
  final bool showValues;
  final double nameWidth;
  final double totalWidth;

  const _HeatTotalRow({
    required this.totals,
    required this.columns,
    required this.grandTotal,
    required this.unit,
    required this.accent,
    required this.showValues,
    required this.nameWidth,
    required this.totalWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Ucs.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: nameWidth,
            child: Text('Total', style: Ucs.t13(w: FontWeight.w600)),
          ),
          for (var i = 0; i < totals.length; i++)
            Expanded(
              child: Tooltip(
                message:
                    '${i < columns.length ? columns[i] : ''}\n'
                    '${formatNumber(totals[i])} $unit',
                child: Text(
                  showValues ? compactAxis(totals[i]) : '',
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  textAlign: TextAlign.center,
                  style: Ucs.t11(color: Ucs.text, w: FontWeight.w600),
                ),
              ),
            ),
          SizedBox(
            width: totalWidth,
            child: Text(
              formatNumber(grandTotal),
              textAlign: TextAlign.right,
              style: Ucs.t13(color: accent, w: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  final String text;

  const _EmptyNote(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(text, style: Ucs.t13(color: Ucs.muted)),
    );
  }
}

class _ReportSkeleton extends StatelessWidget {
  const _ReportSkeleton();

  @override
  Widget build(BuildContext context) {
    const block = UcsSkeleton(height: double.infinity, radius: Ucs.radiusCard);

    return UcsShimmer(
      child: Column(
        children: [
          SizedBox(
            height: 100,
            child: Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: Ucs.gap),
                  const Expanded(child: block),
                ],
              ],
            ),
          ),
          const SizedBox(height: Ucs.gap),
          const Expanded(
            flex: 4,
            child: Row(
              children: [
                Expanded(flex: 5, child: block),
                SizedBox(width: Ucs.gap),
                Expanded(flex: 6, child: block),
              ],
            ),
          ),
          const SizedBox(height: Ucs.gap),
          const Expanded(flex: 5, child: block),
        ],
      ),
    );
  }
}

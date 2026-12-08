import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../utility_api/dio_client.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../electric_consumption/api/electric_consumption_api.dart';
import '../electric_consumption/model/electric_consumption.dart';
import '../electricity/model/purpose_catalog.dart';
import '../electricity/widgets/electricity_style.dart';
import '../electricity/widgets/purpose_table_card.dart' show purposeColor;
import 'api/category_report_api.dart';

/// MONITORING › Electricity › Report: trang báo cáo kiểu slide
/// "Electric consumption visualized – SPC all":
///
/// 1. Theo EVN / khung giờ: bảng Normal / High-peak / Low-peak (MWh, K$),
///    chart theo ngày của kỳ và theo tháng.
/// 2. Theo công tơ / hạng mục: bảng share %, trung bình / ngày (kWh, K$)
///    và biểu đồ tròn.
///
/// Số liệu khung giờ = API Bill period (scope KVH, official); hạng mục =
/// `/power-usage/category-report` trong cùng kỳ hoá đơn.
class ElectricReportScreen extends StatefulWidget {
  const ElectricReportScreen({super.key});

  @override
  State<ElectricReportScreen> createState() => _ElectricReportScreenState();
}

class _ElectricReportScreenState extends State<ElectricReportScreen> {
  static const int _historyMonths = 24;

  final _consumptionApi = ElectricConsumptionApi(dio: DioClient.dio);
  final _categoryApi = CategoryReportApi(dio: DioClient.dio);

  /// null = kỳ hiện tại.
  DateTime? _month;

  ElectricConsumptionResponse? _consumption;
  CategoryReport? _category;
  String? _consumptionError;
  String? _categoryError;
  bool _loading = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime get _currentBillMonth => billMonthOf(DateTime.now());

  DateTime get _shownMonth => _month ?? _currentBillMonth;

  bool get _isCurrent =>
      formatBillMonth(_shownMonth) == formatBillMonth(_currentBillMonth);

  void _shiftMonth(int delta) {
    final m = _shownMonth;
    final next = DateTime(m.year, m.month + delta);
    if (next.isAfter(_currentBillMonth)) return;
    setState(() => _month = next);
    _load();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _consumptionError = null;
      _categoryError = null;
    });

    ElectricConsumptionResponse? consumption;
    try {
      consumption = await _consumptionApi.fetch(
        month: _month == null ? null : formatBillMonth(_month!),
        months: _historyMonths,
      );
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _consumptionError = e.toString();
        _loading = false;
      });
      return;
    }
    if (!mounted || seq != _seq) return;
    setState(() => _consumption = consumption);

    // Hạng mục: đúng kỳ hoá đơn của bảng khung giờ ([from, to) -> to - 1).
    final period = consumption.billPeriod;
    final from = DateTime.tryParse(period.from);
    final toExclusive = DateTime.tryParse(period.to);
    if (from == null || toExclusive == null) {
      setState(() => _loading = false);
      return;
    }
    final today = DateTime.now();
    var to = toExclusive.subtract(const Duration(days: 1));
    if (to.isAfter(today)) to = DateTime(today.year, today.month, today.day);

    try {
      final category = await _categoryApi.fetch(
        from: _ymd(from),
        to: _ymd(to.isBefore(from) ? from : to),
      );
      if (!mounted || seq != _seq) return;
      setState(() => _category = category);
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() => _categoryError = e.toString());
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  ConsumptionScope? get _scope {
    final scopes = _consumption?.scopes ?? const <ConsumptionScope>[];
    for (final s in scopes) {
      if (s.code.toUpperCase() == 'KVH') return s;
    }
    return scopes.isEmpty ? null : scopes.first;
  }

  @override
  Widget build(BuildContext context) {
    final consumption = _consumption;
    final scope = _scope;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          period: consumption?.billPeriod,
          loading: _loading,
          canNext: !_isCurrent,
          onPrev: () => _shiftMonth(-1),
          onNext: () => _shiftMonth(1),
          onRefresh: _load,
        ),
        const SizedBox(height: 10),
        Expanded(
          child: consumption == null || scope == null
              ? _Placeholder(error: _consumptionError, onRetry: _load)
              : AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: _loading ? .6 : 1,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final section1 = _TimeBandSection(
                        response: consumption,
                        scope: scope,
                      );
                      final section2 = _CategorySection(
                        report: _category,
                        error: _categoryError,
                        loading: _loading && _category == null,
                      );
                      // Màn đủ cao: 2 phần chia đôi, không cuộn.
                      if (c.maxHeight >= 720) {
                        return Column(
                          children: [
                            Expanded(flex: 11, child: section1),
                            const SizedBox(height: 10),
                            Expanded(flex: 9, child: section2),
                          ],
                        );
                      }
                      return ListView(
                        children: [
                          SizedBox(height: 420, child: section1),
                          const SizedBox(height: 10),
                          SizedBox(height: 360, child: section2),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

// ============================================================
// HEADER
// ============================================================

class _Header extends StatelessWidget {
  final BillPeriod? period;
  final bool loading;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onRefresh;

  const _Header({
    required this.period,
    required this.loading,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final label = period?.label ?? '…';
    return Row(
      children: [
        Text(
          'Electric consumption report',
          style: Ucs.t18().copyWith(fontSize: 20),
        ),
        const SizedBox(width: 10),
        Text('SPC all · bill period', style: Ucs.t13(color: Ucs.muted)),
        const Spacer(),
        if (loading)
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Ucs.elec),
            ),
          ),
        Container(
          height: 34,
          decoration: BoxDecoration(
            color: ElectricityColors.track,
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
            border: Border.all(color: Ucs.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _IconBtn(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Previous bill period',
                onTap: loading ? null : onPrev,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 170),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Ucs.t13(w: FontWeight.w700),
                ),
              ),
              _IconBtn(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next bill period',
                onTap: loading || !canNext ? null : onNext,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _IconBtn(
          icon: Icons.refresh_rounded,
          tooltip: 'Reload',
          onTap: loading ? null : onRefresh,
        ),
      ],
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _IconBtn({required this.icon, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 20,
            color: onTap == null ? Ucs.chartRef : Ucs.text,
          ),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final String? error;
  final VoidCallback onRetry;

  const _Placeholder({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final err = error;
    if (err == null) {
      return const Center(
        child: CircularProgressIndicator(strokeWidth: 2, color: Ucs.elec),
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(err, style: Ucs.t13(color: Ucs.muted)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

// ============================================================
// 1. TIME BAND (EVN)
// ============================================================

enum _Band {
  normal('Normal time', ElectricityColors.normal),
  highPeak('High-peak time', ElectricityColors.highPeak),
  lowPeak('Low-peak time', ElectricityColors.lowPeak),
  solar('Solar', ElectricityColors.solar);

  const _Band(this.label, this.color);

  final String label;
  final Color color;

  double? of(EnergyValues? v) => switch (this) {
    normal => v?.normal,
    highPeak => v?.highPeak,
    lowPeak => v?.lowPeak,
    solar => v?.solar,
  };

  static const grid = [normal, highPeak, lowPeak];
}

class _TimeBandSection extends StatelessWidget {
  final ElectricConsumptionResponse response;
  final ConsumptionScope scope;

  const _TimeBandSection({required this.response, required this.scope});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 9,
          child: ElectricityCard(
            title: 'By time band',
            subtitle: 'EVN grid · ${response.billPeriod.label}',
            expand: true,
            child: _TimeBandTable(scope: scope),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 10,
          child: ElectricityCard(
            title: 'Daily',
            subtitle: 'MWh · ${response.billPeriod.label}',
            expand: true,
            child: _DailyChart(scope: scope),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 12,
          child: ElectricityCard(
            title: 'Monthly',
            subtitle: 'MWh / bill period · latest = to date',
            expand: true,
            child: _MonthlyChart(response: response, scope: scope),
          ),
        ),
      ],
    );
  }
}

class _TimeBandTable extends StatelessWidget {
  final ConsumptionScope scope;

  const _TimeBandTable({required this.scope});

  @override
  Widget build(BuildContext context) {
    final mwh = scope.dailyTotalMwh;
    final kusd = scope.dailyTotalKusd;

    double sum(EnergyValues? v) =>
        _Band.grid.fold(0.0, (a, b) => a + (b.of(v) ?? 0));
    final totalMwh = sum(mwh);
    final totalKusd = sum(kusd);
    final hasCost = totalKusd > 0;

    double? share(double? part, double total) =>
        part == null || total <= 0 ? null : part / total * 100;

    // Insight: khung giờ có tỷ trọng tiền vượt tỷ trọng điện nhiều nhất.
    _Band? gapBand;
    var gap = 0.0;
    if (hasCost) {
      for (final b in _Band.grid) {
        final d =
            (share(b.of(kusd), totalKusd) ?? 0) -
            (share(b.of(mwh), totalMwh) ?? 0);
        if (d > gap) {
          gap = d;
          gapBand = b;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TableHead(
          cells: const ['Timing', 'Share %', 'MWh', 'Share %', 'K\$'],
          groups: const [(1, 2, 'BY MWH'), (3, 2, 'BY AMOUNT')],
        ),
        for (final b in _Band.grid)
          _TableRow(
            color: b.color,
            highlight: b == gapBand,
            cells: [
              b.label,
              fmtPct(share(b.of(mwh), totalMwh)),
              _num(b.of(mwh), 1),
              hasCost ? fmtPct(share(b.of(kusd), totalKusd)) : '–',
              hasCost ? _num(b.of(kusd), 1) : '–',
            ],
          ),
        _TableRow(
          total: true,
          cells: [
            'Total',
            '100%',
            _num(totalMwh, 1),
            hasCost ? '100%' : '–',
            hasCost ? _num(totalKusd, 1) : '–',
          ],
        ),
        if (scope.includesSolar && (mwh?.solar ?? 0) > 0) ...[
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: emphasizeNumbers(
                '+ Solar ${_num(mwh?.solar, 1)} MWh'
                '${hasCost ? ' · ${_num(kusd?.solar, 1)} K\$' : ''}'
                ' (not in the grid total)',
                size: 12,
              ),
            ),
          ),
        ],
        Expanded(
          child: hasCost
              ? _ShareCompare(
                  rows: [
                    (
                      'Consumption',
                      [
                        for (final b in _Band.grid)
                          (b, share(b.of(mwh), totalMwh)),
                      ],
                    ),
                    (
                      'Amount',
                      [
                        for (final b in _Band.grid)
                          (b, share(b.of(kusd), totalKusd)),
                      ],
                    ),
                  ],
                  focus: gapBand,
                )
              : const SizedBox(),
        ),
        if (gapBand != null)
          _Insight(
            color: gapBand.color,
            text:
                '${gapBand.label}: ${fmtPct(share(gapBand.of(mwh), totalMwh))} '
                'of MWh but ${fmtPct(share(gapBand.of(kusd), totalKusd))} '
                'of the bill. Moving load out of this band cuts cost most.',
          ),
      ],
    );
  }
}

class _DailyChart extends StatelessWidget {
  final ConsumptionScope scope;

  const _DailyChart({required this.scope});

  @override
  Widget build(BuildContext context) {
    final points = scope.daily;
    final solar = scope.includesSolar;
    final bands = [..._Band.grid, if (solar) _Band.solar];

    String x(ConsumptionPoint p) {
      final d = DateTime.tryParse(p.key);
      return d == null ? p.label : '${d.day}';
    }

    return _StackedChart<ConsumptionPoint>(
      data: points,
      x: x,
      bands: bands,
      value: (p, b) => p.valuesOf(ConsumptionUnit.mwh) == null
          ? null
          : b.of(p.valuesOf(ConsumptionUnit.mwh)),
      tooltipTitle: (p) => p.key,
    );
  }
}

class _MonthlyPoint {
  final String label;
  final EnergyValues? values;
  final bool partial;

  const _MonthlyPoint(this.label, this.values, {this.partial = false});
}

class _MonthlyChart extends StatelessWidget {
  final ElectricConsumptionResponse response;
  final ConsumptionScope scope;

  const _MonthlyChart({required this.response, required this.scope});

  /// monthly[] = trung bình / ngày -> × số ngày của kỳ = MWh / tháng.
  static EnergyValues? _times(EnergyValues? v, int days) {
    if (v == null) return null;
    double? m(double? x) => x == null ? null : x * days;
    return EnergyValues(
      normal: m(v.normal),
      highPeak: m(v.highPeak),
      lowPeak: m(v.lowPeak),
      solar: m(v.solar),
      totalElectricity: m(v.totalElectricity),
      total: m(v.total),
    );
  }

  static String _short(String key, String fallback) {
    final m = parseBillMonth(key);
    if (m == null) return fallback;
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return "${names[m.month - 1]}-${(m.year % 100).toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    final points = <_MonthlyPoint>[
      for (final p in scope.monthly)
        _MonthlyPoint(
          _short(p.key, p.label),
          p.hasData
              ? _times(p.valuesOf(ConsumptionUnit.mwh), p.days ?? 0)
              : null,
        ),
      // Kỳ đang xem: tổng thực tế tới nay.
      _MonthlyPoint(
        _short(response.month, response.billPeriod.label),
        scope.dailyTotalMwh,
        partial: scope.elapsedDays < response.billPeriod.days,
      ),
    ];

    // Bỏ các kỳ đầu chưa có dữ liệu (trước khi hệ thống chạy).
    final first = points.indexWhere(
      (p) => p.values != null && !p.values!.isBlank,
    );
    final shown = first <= 0 ? points : points.sublist(first);

    final bands = [..._Band.grid, if (scope.includesSolar) _Band.solar];
    return _StackedChart<_MonthlyPoint>(
      data: shown,
      x: (p) => p.label,
      bands: bands,
      value: (p, b) => b.of(p.values),
      tooltipTitle: (p) => p.partial ? '${p.label} (to date)' : p.label,
      dimmed: (p) => p.partial,
      decimals: 0,
    );
  }
}

/// Cột chồng theo khung giờ + đường Total (giống chart Excel của báo cáo).
class _StackedChart<T> extends StatelessWidget {
  final List<T> data;
  final String Function(T) x;
  final List<_Band> bands;
  final double? Function(T, _Band) value;
  final String Function(T) tooltipTitle;
  final bool Function(T)? dimmed;
  final int decimals;

  const _StackedChart({
    required this.data,
    required this.x,
    required this.bands,
    required this.value,
    required this.tooltipTitle,
    this.dimmed,
    this.decimals = 1,
  });

  double? _total(T p) {
    double? sum;
    for (final b in bands) {
      final v = value(p, b);
      if (v != null) sum = (sum ?? 0) + v;
    }
    return sum;
  }

  @override
  Widget build(BuildContext context) {
    final axisText = Ucs.t11(color: Ucs.muted).copyWith(fontSize: 10.5);
    return Column(
      children: [
        Expanded(
          child: SfCartesianChart(
            margin: EdgeInsets.zero,
            plotAreaBorderWidth: 0,
            primaryXAxis: CategoryAxis(
              labelStyle: axisText,
              majorGridLines: const MajorGridLines(width: 0),
              axisLine: const AxisLine(color: Ucs.border),
              majorTickLines: const MajorTickLines(size: 0),
              labelIntersectAction: AxisLabelIntersectAction.hide,
            ),
            primaryYAxis: NumericAxis(
              labelStyle: axisText,
              axisLine: const AxisLine(width: 0),
              majorTickLines: const MajorTickLines(size: 0),
              majorGridLines: MajorGridLines(
                width: 1,
                color: Ucs.border.withValues(alpha: .6),
              ),
            ),
            tooltipBehavior: TooltipBehavior(
              enable: true,
              shared: true,
              color: Ucs.bg,
              textStyle: Ucs.t11(color: Ucs.text),
              header: '',
              format: 'series.name: point.y',
              decimalPlaces: decimals,
            ),
            series: <CartesianSeries<T, String>>[
              for (final b in bands)
                StackedColumnSeries<T, String>(
                  name: b.label,
                  dataSource: data,
                  xValueMapper: (p, _) => x(p),
                  yValueMapper: (p, _) => value(p, b),
                  pointColorMapper: (p, _) => (dimmed?.call(p) ?? false)
                      ? b.color.withValues(alpha: .45)
                      : b.color,
                  width: .72,
                  spacing: 0,
                  animationDuration: 0,
                ),
              LineSeries<T, String>(
                name: 'Total',
                dataSource: data,
                xValueMapper: (p, _) => x(p),
                yValueMapper: (p, _) => _total(p),
                color: Ucs.text.withValues(alpha: .85),
                width: 1.4,
                markerSettings: const MarkerSettings(
                  isVisible: true,
                  height: 3.5,
                  width: 3.5,
                  borderWidth: 0,
                  color: Ucs.text,
                ),
                animationDuration: 0,
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          children: [
            for (final b in bands)
              _LegendSwatch(color: b.color, label: b.label),
            const _LegendSwatch(color: Ucs.text, label: 'Total', line: true),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// 2. BY CATEGORY (electric counter)
// ============================================================

class _CategorySection extends StatelessWidget {
  final CategoryReport? report;
  final String? error;
  final bool loading;

  const _CategorySection({
    required this.report,
    required this.error,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final r = report;
    final term = r == null ? null : '${_dm(r.from)} – ${_dm(r.to)}';

    Widget body;
    if (r == null) {
      body = Center(
        child: error != null
            ? Text(error!, style: Ucs.t13(color: Ucs.muted))
            : const CircularProgressIndicator(strokeWidth: 2, color: Ucs.elec),
      );
    } else {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 11, child: _CategoryTable(report: r)),
          const SizedBox(width: 16),
          Expanded(flex: 8, child: _CategoryPie(report: r)),
        ],
      );
    }

    return ElectricityCard(
      title: 'By category',
      subtitle: term == null
          ? 'electric counters'
          : 'electric counters · data term $term'
                '${r!.daysWithData < r.days ? ' · ${r.daysWithData}/${r.days} days with data' : ''}',
      expand: true,
      child: body,
    );
  }

  static String _dm(String ymd) {
    final d = DateTime.tryParse(ymd);
    if (d == null) return ymd;
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${names[d.month - 1]} ${d.day}';
  }
}

PurposeSlot _slotOf(CategoryUsage c) {
  final code = c.code.toUpperCase();
  final name = c.name.toUpperCase();
  for (final slot in PurposeSlot.values) {
    if (slot == PurposeSlot.other) continue;
    if (slot.tokens.any((t) => code.contains(t) || name.contains(t))) {
      return slot;
    }
  }
  return PurposeSlot.other;
}

class _CategoryTable extends StatelessWidget {
  final CategoryReport report;

  const _CategoryTable({required this.report});

  @override
  Widget build(BuildContext context) {
    final rows = [...report.categories]
      ..sort((a, b) => (b.kwh ?? 0).compareTo(a.kwh ?? 0));
    final hasCost = report.usd != null;

    // Insight: hạng mục lớn nhất ngoài máy sản xuất (thường là điều hoà).
    CategoryUsage? focus;
    for (final c in rows) {
      final slot = _slotOf(c);
      if (slot == PurposeSlot.machining || slot == PurposeSlot.other) continue;
      if ((c.sharePct ?? 0) > 0) {
        focus = c;
        break;
      }
    }

    String k(double? usd) => usd == null ? '–' : _num(usd / 1000, 2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TableHead(
          cells: const [
            'Category',
            'Share %',
            'Ave/day kWh',
            'Ave/day K\$',
            'Cost %',
          ],
        ),
        for (final c in rows)
          _TableRow(
            color: purposeColor(_slotOf(c)),
            highlight: identical(c, focus),
            bar: (c.sharePct ?? 0) / 100,
            cells: [
              c.name,
              fmtPct(c.sharePct),
              fmtKwh(c.avgDayKwh),
              hasCost ? k(c.avgDayUsd) : '–',
              hasCost ? fmtPct(c.usdSharePct) : '–',
            ],
          ),
        _TableRow(
          total: true,
          cells: [
            'Total',
            '100%',
            fmtKwh(report.avgDayKwh),
            hasCost ? k(report.avgDayUsd) : '–',
            hasCost ? '100%' : '–',
          ],
        ),
        const Spacer(),
        if (report.priceMissing)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Some hours have no tariff: K\$ covers the priced hours only.',
              style: Ucs.t11(color: Ucs.muted),
            ),
          ),
        if (!report.configured)
          const _Insight(
            color: Ucs.muted,
            text:
                'No meter category file (ElectricBoxUse) loaded: '
                'every meter counts as Other.',
          )
        else if (focus != null)
          _Insight(
            color: purposeColor(_slotOf(focus)),
            text:
                '${focus.name} takes ${fmtPct(focus.sharePct)} of grid '
                'consumption (≈${fmtKwh(focus.avgDayKwh)} kWh/day) – '
                'the biggest share outside machining.',
          ),
      ],
    );
  }
}

class _CategoryPie extends StatelessWidget {
  final CategoryReport report;

  const _CategoryPie({required this.report});

  @override
  Widget build(BuildContext context) {
    final data = [
      for (final c in report.categories)
        if ((c.kwh ?? 0) > 0) c,
    ];
    if (data.isEmpty) {
      return Center(
        child: Text('No data', style: Ucs.t13(color: Ucs.muted)),
      );
    }
    final hasCost = report.avgDayUsd != null;
    return Stack(
      alignment: Alignment.center,
      children: [
        SfCircularChart(
          margin: EdgeInsets.zero,
          tooltipBehavior: TooltipBehavior(
            enable: true,
            color: Ucs.bg,
            textStyle: Ucs.t11(color: Ucs.text),
            format: 'point.x: point.y%',
          ),
          series: <CircularSeries<CategoryUsage, String>>[
            DoughnutSeries<CategoryUsage, String>(
              dataSource: data,
              xValueMapper: (c, _) => c.name,
              yValueMapper: (c, _) => c.sharePct ?? 0,
              pointColorMapper: (c, _) => purposeColor(_slotOf(c)),
              innerRadius: '64%',
              radius: '78%',
              strokeColor: Ucs.surface,
              strokeWidth: 2,
              cornerStyle: CornerStyle.bothFlat,
              animationDuration: 0,
              // Lát < 2% không ghi nhãn (tránh chồng chữ), xem ở bảng.
              dataLabelMapper: (c, _) => (c.sharePct ?? 0) < 2
                  ? ''
                  : '${_shortName(c)}  ${fmtPct(c.sharePct)}',
              dataLabelSettings: DataLabelSettings(
                isVisible: true,
                labelPosition: ChartDataLabelPosition.outside,
                connectorLineSettings: const ConnectorLineSettings(
                  type: ConnectorType.curve,
                  length: '10%',
                  color: Ucs.chartRef,
                ),
                textStyle: Ucs.t11(color: Ucs.text, w: FontWeight.w600),
                labelIntersectAction: LabelIntersectAction.shift,
              ),
            ),
          ],
        ),
        IgnorePointer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('AVE / DAY', style: electricityCaps()),
              const SizedBox(height: 4),
              Text(
                fmtKwh(report.avgDayKwh),
                style: Ucs.t18().copyWith(fontSize: 24),
              ),
              Text('kWh', style: Ucs.t11(color: Ucs.muted)),
              if (hasCost) ...[
                const SizedBox(height: 6),
                Text(
                  '${_num((report.avgDayUsd ?? 0) / 1000, 2)} K\$',
                  style: Ucs.t13(color: Ucs.moneyDark, w: FontWeight.w700),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _shortName(CategoryUsage c) => switch (_slotOf(c)) {
    PurposeSlot.machining => 'Machine',
    PurposeSlot.heatFurnace => 'HT',
    PurposeSlot.airConditioning => 'Air cond',
    PurposeSlot.compressedAir => 'Air comp.',
    PurposeSlot.lighting => 'Light-Fan',
    PurposeSlot.other => 'Other',
  };
}

// ============================================================
// SHARED PIECES
// ============================================================

String _num(double? v, int decimals) => _formatValueOrDash(v, decimals);

String _formatValueOrDash(double? v, int decimals) {
  if (v == null || !v.isFinite) return '–';
  final fixed = v.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
}

const List<int> _flex = [16, 9, 10, 9, 9];

class _TableHead extends StatelessWidget {
  final List<String> cells;

  /// (cột bắt đầu, số cột, nhãn) cho hàng nhóm phía trên.
  final List<(int, int, String)> groups;

  const _TableHead({required this.cells, this.groups = const []});

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> children) => Row(children: children);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (groups.isNotEmpty)
          row([
            Expanded(flex: _flex[0], child: const SizedBox()),
            for (final (start, span, label) in groups)
              Expanded(
                flex: [
                  for (var i = start; i < start + span; i++) _flex[i],
                ].fold(0, (a, b) => a + b),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.only(bottom: 3),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Ucs.border)),
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: electricityCaps(),
                  ),
                ),
              ),
          ]),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: BoxDecoration(
            color: ElectricityColors.track,
            borderRadius: BorderRadius.circular(6),
          ),
          child: row([
            for (var i = 0; i < cells.length; i++)
              Expanded(
                flex: _flex[i],
                child: Text(
                  cells[i].toUpperCase(),
                  textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                  style: electricityCaps(),
                ),
              ),
          ]),
        ),
      ],
    );
  }
}

class _TableRow extends StatelessWidget {
  final List<String> cells;
  final Color? color;
  final bool highlight;
  final bool total;

  /// 0..1: thanh tỷ trọng mảnh dưới tên (màu [color]).
  final double? bar;

  const _TableRow({
    required this.cells,
    this.color,
    this.highlight = false,
    this.total = false,
    this.bar,
  });

  @override
  Widget build(BuildContext context) {
    final style = total
        ? Ucs.t13(w: FontWeight.w800).copyWith(fontSize: 14)
        : Ucs.t13(w: FontWeight.w600).copyWith(fontSize: 14);

    return Container(
      height: bar == null ? 34 : 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: highlight ? Ucs.elec.withValues(alpha: .07) : null,
        border: Border(
          left: BorderSide(
            color: highlight ? Ucs.elec : Colors.transparent,
            width: 2,
          ),
          top: total ? const BorderSide(color: Ucs.border) : BorderSide.none,
          bottom: total
              ? BorderSide.none
              : BorderSide(color: Ucs.border.withValues(alpha: .5)),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: _flex[i],
              child: i == 0
                  ? Row(
                      children: [
                        if (color != null) ...[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: bar == null
                              ? Text(
                                  cells[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: style,
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cells[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: style,
                                    ),
                                    const SizedBox(height: 4),
                                    _ThinBar(
                                      fraction: bar!,
                                      color: color ?? Ucs.muted,
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(width: 12),
                      ],
                    )
                  : Text(
                      cells[i],
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: style.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _Insight extends StatelessWidget {
  final Color color;
  final String text;

  const _Insight({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(6),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: emphasizeNumbers(text, size: 12.5)),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendSwatch extends StatelessWidget {
  final Color color;
  final String label;
  final bool line;

  const _LegendSwatch({
    required this.color,
    required this.label,
    this.line = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: line ? 14 : 9,
          height: line ? 2 : 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(line ? 1 : 2),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Ucs.t11(color: Ucs.muted)),
      ],
    );
  }
}

class _ThinBar extends StatelessWidget {
  final double fraction;
  final Color color;

  const _ThinBar({required this.fraction, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(2),
      ),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: fraction.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            color: color.withValues(alpha: .85),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// Hai thanh 100% chồng (MWh vs tiền) để thấy ngay khung giờ nào
/// "đắt" hơn tỷ trọng điện của nó.
class _ShareCompare extends StatelessWidget {
  final List<(String, List<(_Band, double?)>)> rows;
  final _Band? focus;

  const _ShareCompare({required this.rows, this.focus});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('SHARE · CONSUMPTION VS AMOUNT', style: electricityCaps()),
          const SizedBox(height: 10),
          for (final (label, parts) in rows) ...[
            Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(label, style: Ucs.t13(color: Ucs.muted)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      height: 26,
                      child: Row(
                        children: [
                          for (final (band, pct) in parts)
                            if ((pct ?? 0) > 0)
                              Expanded(
                                flex: ((pct ?? 0) * 10).round().clamp(1, 1000),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 1),
                                  color: band.color.withValues(
                                    alpha: focus == null || band == focus
                                        ? .9
                                        : .55,
                                  ),
                                  alignment: Alignment.center,
                                  child: (pct ?? 0) < 8
                                      ? null
                                      : Text(
                                          fmtPct(pct),
                                          maxLines: 1,
                                          style: Ucs.t11(
                                            color: Colors.white,
                                            w: FontWeight.w700,
                                          ),
                                        ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 2),
          Wrap(
            spacing: 14,
            children: [
              for (final b in _Band.grid)
                _LegendSwatch(color: b.color, label: b.label),
            ],
          ),
        ],
      ),
    );
  }
}

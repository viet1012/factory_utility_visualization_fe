import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../utility_api/dio_client.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../electric_consumption/api/electric_consumption_api.dart';
import '../electric_consumption/model/electric_consumption.dart';
import '../electricity/model/purpose_catalog.dart';
import '../electricity/widgets/electricity_style.dart';
import '../electricity/widgets/power_kpi_strip.dart';
import '../electricity/widgets/power_usage_header.dart' show SegmentToggle;
import '../electricity/widgets/purpose_table_card.dart'
    show PurposeIcon, purposeColor;
import 'api/category_report_api.dart';

/// MONITORING › Bill period › Report: trang báo cáo tháng, cùng style Live.
///
/// ```
/// [ Energy ] [ Cost (mix khung giờ) ] [ Avg / day ] [ Solar ]
/// [ By time band ] [ Daily  MWh|K$ ] [ Monthly  MWh|K$ ]
/// [ By category (icon, kWh, K$)     |  donut Energy|Cost ]
/// ```
///
/// Số liệu khung giờ = API Bill period (scope KVH, official); hạng mục =
/// `/power-usage/category-report` trong cùng kỳ hoá đơn. Kỳ do màn Bill
/// period chọn ([month], null = kỳ hiện tại).
class ElectricReportScreen extends StatefulWidget {
  final DateTime? month;

  const ElectricReportScreen({super.key, this.month});

  @override
  State<ElectricReportScreen> createState() => _ElectricReportScreenState();
}

class _ElectricReportScreenState extends State<ElectricReportScreen> {
  static const int _historyMonths = 24;

  /// Dưới chiều cao này: cuộn, mỗi phần giữ chiều cao tối thiểu.
  static const double _minFitHeight = 760;
  static const double _gap = Ucs.gap;

  final _consumptionApi = ElectricConsumptionApi(dio: DioClient.dio);
  final _categoryApi = CategoryReportApi(dio: DioClient.dio);

  ElectricConsumptionResponse? _consumption;
  CategoryReport? _category;
  String? _consumptionError;
  String? _categoryError;
  bool _loading = false;
  int _seq = 0;

  /// Chart Daily / Monthly: MWh hoặc K$ (chung một nút).
  ConsumptionUnit _unit = ConsumptionUnit.mwh;

  /// Donut hạng mục: theo điện hay theo tiền.
  bool _pieByCost = false;

  DateTime? get _month => widget.month;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ElectricReportScreen old) {
    super.didUpdateWidget(old);
    String key(DateTime? m) => m == null ? '' : formatBillMonth(m);
    if (key(old.month) != key(widget.month)) _load();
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
    if (consumption == null || scope == null) {
      return _Placeholder(error: _consumptionError, onRetry: _load);
    }

    final unitToggle = SegmentToggle<ConsumptionUnit>(
      values: const [ConsumptionUnit.mwh, ConsumptionUnit.kusd],
      selected: _unit,
      labelOf: (u) => u == ConsumptionUnit.mwh ? 'MWh' : 'K\$',
      onChanged: (u) => setState(() => _unit = u),
    );
    final unitText = _unit == ConsumptionUnit.mwh ? 'MWh' : 'K\$';

    final kpis = _ReportKpis(response: consumption, scope: scope);
    final bandCard = ElectricityCard(
      title: 'By time band',
      subtitle: 'EVN · ${consumption.billPeriod.label}',
      expand: true,
      child: _TimeBandTable(scope: scope),
    );
    final dailyCard = ElectricityCard(
      title: 'Daily',
      subtitle: unitText,
      trailing: unitToggle,
      expand: true,
      child: _DailyChart(
        scope: scope,
        unit: _unit,
        partialDate: consumption.partialDate,
      ),
    );
    final monthlyCard = ElectricityCard(
      title: 'Monthly',
      subtitle: '$unitText / bill period',
      trailing: unitToggle,
      expand: true,
      child: _MonthlyChart(response: consumption, scope: scope, unit: _unit),
    );
    final categoryCard = _CategorySection(
      report: _category,
      error: _categoryError,
      loading: _loading && _category == null,
      byCost: _pieByCost,
      onByCost: (v) => setState(() => _pieByCost = v),
    );

    Widget topRow() => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 10, child: bandCard),
        const SizedBox(width: _gap),
        Expanded(flex: 10, child: dailyCard),
        const SizedBox(width: _gap),
        Expanded(flex: 11, child: monthlyCard),
      ],
    );

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: _loading ? .6 : 1,
      child: LayoutBuilder(
        builder: (context, c) {
          // Màn đủ cao: vừa 1 trang, không cuộn.
          if (c.maxHeight >= _minFitHeight) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                kpis,
                const SizedBox(height: _gap),
                Expanded(flex: 11, child: topRow()),
                const SizedBox(height: _gap),
                Expanded(flex: 9, child: categoryCard),
              ],
            );
          }
          return ListView(
            children: [
              kpis,
              const SizedBox(height: _gap),
              SizedBox(height: 400, child: topRow()),
              const SizedBox(height: _gap),
              SizedBox(height: 380, child: categoryCard),
            ],
          );
        },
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
// BANDS
// ============================================================

/// Khung giờ: màu chung Live (ElectricityColors) + icon.
enum _Band {
  highPeak(
    'High-peak',
    'High',
    ElectricityColors.highPeak,
    Icons.trending_up_rounded,
  ),
  normal('Normal', 'Normal', ElectricityColors.normal, Icons.wb_sunny_outlined),
  lowPeak(
    'Low-peak',
    'Low',
    ElectricityColors.lowPeak,
    Icons.nightlight_outlined,
  ),
  solar('Solar', 'Solar', ElectricityColors.solar, Icons.solar_power_outlined);

  const _Band(this.label, this.short, this.color, this.icon);

  final String label;
  final String short;
  final Color color;
  final IconData icon;

  double? of(EnergyValues? v) => switch (this) {
    normal => v?.normal,
    highPeak => v?.highPeak,
    lowPeak => v?.lowPeak,
    solar => v?.solar,
  };

  /// Thứ tự báo cáo: khung đắt nhất trước.
  static const grid = [highPeak, normal, lowPeak];

  /// Thứ tự trên chart chồng: Normal ở đáy (lớn nhất).
  static const stack = [normal, highPeak, lowPeak];
}

/// Ô icon vuông nhỏ, cùng kiểu [PurposeIcon].
class _BandIcon extends StatelessWidget {
  final _Band band;

  const _BandIcon({required this.band});

  static const double size = 22;

  @override
  Widget build(BuildContext context) {
    final color = band.color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Icon(band.icon, size: size * .62, color: color),
    );
  }
}

// ============================================================
// KPI
// ============================================================

class _ReportKpis extends StatelessWidget {
  final ElectricConsumptionResponse response;
  final ConsumptionScope scope;

  const _ReportKpis({required this.response, required this.scope});

  /// Kỳ trước gần nhất có dữ liệu (monthly = trung bình / ngày).
  ConsumptionPoint? get _previous {
    for (final p in scope.monthly.reversed) {
      if (p.hasData) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final mwh = scope.dailyTotalMwh;
    final kusd = scope.dailyTotalKusd;
    final totalMwh = scope.headlineOf(mwh);
    final totalKusd = scope.headlineOf(kusd);
    final days = response.billPeriod.days;
    final elapsed = scope.elapsedDays.clamp(0, days > 0 ? days : 0);
    final solar = scope.includesSolar ? mwh?.solar : null;

    // ---- Energy
    final energy = KpiTile(
      label: 'Energy · period to date',
      tooltip: scope.includesSolar
          ? 'Grid + solar, ${response.billPeriod.label}'
          : 'Grid energy, ${response.billPeriod.label}',
      value: _num(totalMwh, 1),
      unit: 'MWh',
      footnote: scope.includesSolar
          ? 'Day $elapsed of $days  ·  grid ${_num(mwh?.totalElectricity, 1)}'
                ' + solar ${_num(solar, 1)}'
          : 'Day $elapsed of $days',
      bar: KpiBulletBar(segments: [(days > 0 ? elapsed / days : 0, Ucs.elec)]),
    );

    // ---- Cost + cơ cấu khung giờ (giống ô Energy cost của Live)
    final bands = [..._Band.grid, if ((solar ?? 0) > 0) _Band.solar];
    final bandMwhSum = bands.fold(0.0, (a, b) => a + (b.of(mwh) ?? 0));
    final rate = _rate(totalKusd, totalMwh);
    final cost = KpiTile(
      label: 'Energy cost',
      tooltip:
          'Cost by time-of-use band.\n'
          'Bar = share of MWh per band; hover a band for MWh, K\$ and rate.',
      value: _num(totalKusd, 1),
      valueColor: Ucs.elec,
      unit: 'K\$  ·  ${fmtRate(rate)} / kWh',
      footnote: bandMwhSum <= 0 ? 'Blended ${fmtRate(rate)} / kWh' : null,
      detail: bandMwhSum <= 0
          ? null
          : MixDetail(
              parts: [
                for (final b in bands)
                  MixPart(
                    short: b.short,
                    color: b.color,
                    pct: (b.of(mwh) ?? 0) / bandMwhSum * 100,
                    amount: '\$${_num(b.of(kusd), 1)}k',
                    tooltip:
                        '${b.label}  '
                        '${fmtPct((b.of(mwh) ?? 0) / bandMwhSum * 100)}\n'
                        '${_num(b.of(mwh), 1)} MWh · ${_num(b.of(kusd), 1)} K\$'
                        '  @ ${fmtRate(_rate(b.of(kusd), b.of(mwh)))} / kWh',
                  ),
              ],
            ),
    );

    // ---- Avg / day so với kỳ trước
    final partial = response.partialDate;
    final avg = scope.fullDayAverage(ConsumptionUnit.mwh, partial);
    final avgK = scope.fullDayAverage(ConsumptionUnit.kusd, partial);
    final prev = _previous;
    final prevAvg = scope.headlineOf(prev?.valuesOf(ConsumptionUnit.mwh));
    final change = avg == null || prevAvg == null || prevAvg == 0
        ? null
        : (avg - prevAvg) / prevAvg * 100;
    final prevName = _monthShort(prev?.key, 'prev');
    final scale = math.max(avg ?? 0, prevAvg ?? 0);
    final average = KpiTile(
      label: 'Average / day',
      tooltip: 'Complete days only.\nTick = $prevName average per day',
      trailing: change == null
          ? null
          : ChangeBadge(
              changePct: change,
              suffix: 'vs $prevName',
              fontSize: 13,
            ),
      value: _num(avg, 1),
      unit: 'MWh',
      footnote:
          '${_num(avgK, 2)} K\$ / day  ·  $prevName ${_num(prevAvg, 1)} MWh',
      bar: KpiBulletBar(
        segments: [(scale > 0 ? (avg ?? 0) / scale : 0, Ucs.chartFacA)],
        marker: scale > 0 && prevAvg != null ? prevAvg / scale : null,
      ),
    );

    // ---- Solar
    final solarShare = (solar ?? 0) > 0 && (totalMwh ?? 0) > 0
        ? solar! / totalMwh! * 100
        : null;
    final solarTile = solarShare == null
        ? null
        : KpiTile(
            label: 'Solar coverage',
            tooltip: 'Share of total energy supplied by solar',
            value: _num(solarShare, 1),
            valueColor: Ucs.solar,
            unit: '%',
            footnote:
                '${_num(solar, 1)} of ${_num(totalMwh, 1)} MWh  ·  '
                '≈ ${_num(kusd?.solar, 1)} K\$',
            bar: KpiBulletBar(
              segments: [((solarShare / 100).clamp(0.0, 1.0), Ucs.solar)],
            ),
          );

    return KpiTileRow(tiles: [energy, cost, average, ?solarTile]);
  }
}

// ============================================================
// TABLE FRAME (cùng kiểu bảng By purpose của Live)
// ============================================================

TextStyle _headStyle({Color color = Ucs.text}) => Ucs.t11(
  color: color,
  w: FontWeight.w700,
).copyWith(fontSize: 12, letterSpacing: .8);

TextStyle _cellStyle({bool total = false, Color color = Ucs.text}) => Ucs.t13(
  color: color,
  w: total ? FontWeight.w800 : FontWeight.w600,
).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

/// Header ô vuông nền vàng nhạt + gạch dưới đậm (giống Live).
class _Head extends StatelessWidget {
  final List<String> cells;
  final List<int> flex;

  const _Head({required this.cells, required this.flex});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Ucs.elec.withValues(alpha: .10),
        border: Border(
          bottom: BorderSide(color: Ucs.elec.withValues(alpha: .55), width: 2),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: flex[i],
              child: Text(
                cells[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                style: _headStyle(),
              ),
            ),
        ],
      ),
    );
  }
}

/// Một dòng bảng: [lead] (icon + tên) rồi các ô số / widget canh phải.
class _Row extends StatelessWidget {
  final Widget lead;
  final List<Widget> cells;
  final List<int> flex;
  final bool total;
  final bool highlight;
  final double height;

  const _Row({
    required this.lead,
    required this.cells,
    required this.flex,
    this.total = false,
    this.highlight = false,
    this.height = 34,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: total
            ? Ucs.elec.withValues(alpha: .05)
            : highlight
            ? Ucs.elec.withValues(alpha: .07)
            : null,
        border: Border(
          left: BorderSide(
            color: highlight ? Ucs.elec : Colors.transparent,
            width: 2,
          ),
          top: total
              ? BorderSide(color: Ucs.elec.withValues(alpha: .35))
              : BorderSide.none,
          bottom: total
              ? BorderSide.none
              : BorderSide(color: Ucs.border.withValues(alpha: .6)),
        ),
      ),
      child: Row(
        children: [
          Expanded(flex: flex[0], child: lead),
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: flex[i + 1],
              child: Align(alignment: Alignment.centerRight, child: cells[i]),
            ),
        ],
      ),
    );
  }
}

Widget _lead(Widget? icon, String text, {bool total = false}) => Row(
  children: [
    if (icon != null) ...[icon, const SizedBox(width: 8)],
    Flexible(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _cellStyle(total: total),
      ),
    ),
  ],
);

Widget _numCell(String text, {bool total = false, Color? color}) => Text(
  text,
  maxLines: 1,
  style: _cellStyle(total: total, color: color ?? Ucs.text),
);

/// Thanh tỷ trọng ngắn + % bên phải.
class _ShareCell extends StatelessWidget {
  final double? pct;
  final Color color;

  const _ShareCell({required this.pct, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 8,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: ElectricityColors.track),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: ((pct ?? 0) / 100).clamp(0.0, 1.0),
                        child: ColoredBox(color: color),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 50,
          child: Text(
            fmtPct(pct),
            textAlign: TextAlign.right,
            maxLines: 1,
            style: _cellStyle(),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// 1. TIME BAND
// ============================================================

class _TimeBandTable extends StatelessWidget {
  final ConsumptionScope scope;

  const _TimeBandTable({required this.scope});

  static const _flex = [15, 9, 14, 8, 9, 10];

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

    // Khung có tỷ trọng tiền vượt tỷ trọng điện nhiều nhất.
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

    final solar = scope.includesSolar ? mwh?.solar : null;
    final hasSolar = (solar ?? 0) > 0;

    // What-if cho báo cáo: dời 10% điện high-peak sang low-peak.
    final rHigh = _rate(kusd?.highPeak, mwh?.highPeak);
    final rLow = _rate(kusd?.lowPeak, mwh?.lowPeak);
    final saving = rHigh == null || rLow == null || rHigh <= rLow
        ? null
        : .1 * (mwh?.highPeak ?? 0) * (rHigh - rLow);

    final compare = _ShareCompare(
      rows: [
        ('MWh', [for (final b in _Band.grid) (b, share(b.of(mwh), totalMwh))]),
        (
          'Cost',
          [for (final b in _Band.grid) (b, share(b.of(kusd), totalKusd))],
        ),
      ],
      focus: gapBand,
    );

    final insight = gapBand == null
        ? null
        : _Insight(
            color: gapBand.color,
            text:
                '${gapBand.label}: ${fmtPct(share(gapBand.of(mwh), totalMwh))} '
                'of MWh but ${fmtPct(share(gapBand.of(kusd), totalKusd))} '
                'of the bill.'
                '${saving == null ? '' : ' Moving 10% of high-peak load to '
                          'low-peak saves ≈ ${_num(saving, 2)} K\$ this period.'}',
          );

    // Dòng cao giãn theo chỗ trống (30–44) -> không còn khoảng trống giữa
    // bảng và ghi chú; thấp quá thì ẩn 2 thanh so sánh.
    return LayoutBuilder(
      builder: (context, c) {
        final rowCount = 4 + (hasSolar ? 1 : 0);
        const head = 30.0;
        const compareH = 12.0 + 50;
        final insightH = insight == null ? 0.0 : 52.0;
        final showCompare =
            hasCost &&
            c.maxHeight >= head + compareH + insightH + rowCount * 30;
        final free =
            c.maxHeight - head - insightH - (showCompare ? compareH : 0);
        final rowH = (free / rowCount).clamp(30.0, 44.0);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Head(
              cells: const ['BAND', 'MWH', 'SHARE', 'K\$', 'COST %', '\$/KWH'],
              flex: _flex,
            ),
            for (final b in _Band.grid)
              _Row(
                flex: _flex,
                height: rowH,
                highlight: b == gapBand,
                lead: _lead(_BandIcon(band: b), b.label),
                cells: [
                  _numCell(_num(b.of(mwh), 1)),
                  _ShareCell(pct: share(b.of(mwh), totalMwh), color: b.color),
                  _numCell(hasCost ? _num(b.of(kusd), 1) : '–'),
                  _numCell(
                    hasCost ? fmtPct(share(b.of(kusd), totalKusd)) : '–',
                    color: b == gapBand ? b.color : null,
                  ),
                  _numCell(
                    fmtRate(_rate(b.of(kusd), b.of(mwh))),
                    color: Ucs.muted,
                  ),
                ],
              ),
            _Row(
              flex: _flex,
              height: rowH,
              total: true,
              lead: _lead(null, 'Grid total', total: true),
              cells: [
                _numCell(_num(totalMwh, 1), total: true),
                _numCell('100%', total: true),
                _numCell(hasCost ? _num(totalKusd, 1) : '–', total: true),
                _numCell(hasCost ? '100%' : '–', total: true),
                _numCell(fmtRate(_rate(totalKusd, totalMwh)), total: true),
              ],
            ),
            if (hasSolar)
              Tooltip(
                message: 'Solar is not part of the grid total above',
                child: _Row(
                  flex: _flex,
                  height: rowH,
                  lead: _lead(const _BandIcon(band: _Band.solar), 'Solar'),
                  cells: [
                    _numCell(_num(solar, 1), color: _Band.solar.color),
                    _numCell('+ extra', color: Ucs.muted),
                    _numCell(_num(kusd?.solar, 1), color: _Band.solar.color),
                    const SizedBox(),
                    _numCell(
                      fmtRate(_rate(kusd?.solar, solar)),
                      color: Ucs.muted,
                    ),
                  ],
                ),
              ),
            if (showCompare) ...[const SizedBox(height: 12), compare],
            const Spacer(),
            ?insight,
          ],
        );
      },
    );
  }
}

/// Hai thanh 100% chồng (MWh vs tiền).
class _ShareCompare extends StatelessWidget {
  final List<(String, List<(_Band, double?)>)> rows;
  final _Band? focus;

  const _ShareCompare({required this.rows, this.focus});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (label, parts)) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: 6),
          Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(label.toUpperCase(), style: electricityCaps()),
              ),
              Expanded(
                child: SizedBox(
                  height: 22,
                  child: Row(
                    children: [
                      for (final (band, pct) in parts)
                        if ((pct ?? 0) > 0)
                          Expanded(
                            flex: ((pct ?? 0) * 10).round().clamp(1, 1000),
                            child: Container(
                              margin: const EdgeInsets.only(right: 2),
                              color: band.color.withValues(
                                alpha: focus == null || band == focus
                                    ? .95
                                    : .55,
                              ),
                              alignment: Alignment.center,
                              child: (pct ?? 0) < 8
                                  ? null
                                  : Text(
                                      fmtPct(pct),
                                      maxLines: 1,
                                      style: Ucs.t11(
                                        color: Ucs.bg,
                                        w: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ============================================================
// CHARTS
// ============================================================

class _DailyChart extends StatelessWidget {
  final ConsumptionScope scope;
  final ConsumptionUnit unit;
  final String? partialDate;

  const _DailyChart({
    required this.scope,
    required this.unit,
    required this.partialDate,
  });

  @override
  Widget build(BuildContext context) {
    final bands = [..._Band.stack, if (scope.includesSolar) _Band.solar];

    String x(ConsumptionPoint p) {
      final d = DateTime.tryParse(p.key);
      return d == null ? p.label : '${d.day}';
    }

    // Chỉ các ngày đã có số (không chừa trống các ngày chưa tới).
    final days = [
      for (final p in scope.daily)
        if (p.hasData) p,
    ];
    final decimals = unit == ConsumptionUnit.mwh ? 1 : 2;
    final avg = scope.fullDayAverage(unit, partialDate);

    return _StackedChart<ConsumptionPoint>(
      data: days,
      x: x,
      bands: bands,
      value: (p, b) => b.of(p.valuesOf(unit)),
      dimmed: (p) => p.isPartial(partialDate),
      decimals: decimals,
      avgLine: avg,
      avgLabel: 'avg ${_num(avg, decimals)} / day',
    );
  }
}

class _MonthlyPoint {
  final String label;
  final EnergyValues? values;
  final bool partial;

  /// Kỳ đang chạy: ước tính cả kỳ = trung bình / ngày × số ngày.
  final double? projected;

  const _MonthlyPoint(
    this.label,
    this.values, {
    this.partial = false,
    this.projected,
  });
}

class _MonthlyChart extends StatelessWidget {
  final ElectricConsumptionResponse response;
  final ConsumptionScope scope;
  final ConsumptionUnit unit;

  const _MonthlyChart({
    required this.response,
    required this.scope,
    required this.unit,
  });

  /// monthly[] = trung bình / ngày -> × số ngày của kỳ = tổng kỳ.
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

  @override
  Widget build(BuildContext context) {
    final current = unit == ConsumptionUnit.mwh
        ? scope.dailyTotalMwh
        : scope.dailyTotalKusd;
    final days = response.billPeriod.days;
    final partial = scope.elapsedDays < days;
    final avg = scope.fullDayAverage(unit, response.partialDate);

    final points = <_MonthlyPoint>[
      for (final p in scope.monthly)
        _MonthlyPoint(
          _monthShort(p.key, p.label),
          p.hasData ? _times(p.valuesOf(unit), p.days ?? 0) : null,
        ),
      // Kỳ đang xem: tổng thực tế tới nay (+ ước tính cả kỳ).
      _MonthlyPoint(
        _monthShort(response.month, response.billPeriod.label),
        current,
        partial: partial,
        projected: partial && avg != null ? avg * days : null,
      ),
    ];

    // Bỏ các kỳ đầu chưa có dữ liệu (trước khi hệ thống chạy).
    final first = points.indexWhere(
      (p) => p.values != null && !p.values!.isBlank,
    );
    final shown = first <= 0 ? points : points.sublist(first);

    final bands = [..._Band.stack, if (scope.includesSolar) _Band.solar];
    return _StackedChart<_MonthlyPoint>(
      data: shown,
      x: (p) => p.label,
      bands: bands,
      value: (p, b) => b.of(p.values),
      dimmed: (p) => p.partial,
      decimals: unit == ConsumptionUnit.mwh ? 0 : 1,
      // Ít cột -> ghi tổng trên đầu mỗi cột cho báo cáo.
      totalLabels: shown.length <= 14,
      projected: (p) => p.projected,
    );
  }
}

/// Cột chồng theo khung giờ + đường Total (+ đường trung bình, mốc dự báo).
class _StackedChart<T> extends StatelessWidget {
  final List<T> data;
  final String Function(T) x;
  final List<_Band> bands;
  final double? Function(T, _Band) value;
  final bool Function(T)? dimmed;
  final int decimals;
  final bool totalLabels;

  /// Đường ngang nét đứt (trung bình / ngày).
  final double? avgLine;
  final String avgLabel;

  /// Vạch ước tính cả kỳ cho cột đang chạy.
  final double? Function(T)? projected;

  const _StackedChart({
    required this.data,
    required this.x,
    required this.bands,
    required this.value,
    this.dimmed,
    this.decimals = 1,
    this.totalLabels = false,
    this.avgLine,
    this.avgLabel = '',
    this.projected,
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

    // Trục từ 0, đỉnh chừa chỗ cho nhãn tổng / vạch dự báo (không âm).
    var top = avgLine ?? 0;
    for (final p in data) {
      top = math.max(top, _total(p) ?? 0);
      top = math.max(top, projected?.call(p) ?? 0);
    }
    final hasProjection = data.any((p) => projected?.call(p) != null);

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
              minimum: 0,
              maximum: top > 0 ? top * (totalLabels ? 1.14 : 1.06) : null,
              plotBands: [
                if (avgLine case final avg?)
                  PlotBand(
                    start: avg,
                    end: avg,
                    borderWidth: 1.2,
                    borderColor: Ucs.text.withValues(alpha: .75),
                    dashArray: const [5, 4],
                    text: avgLabel,
                    textStyle: Ucs.t11(color: Ucs.text, w: FontWeight.w700),
                    horizontalTextAlignment: TextAnchor.end,
                    verticalTextAlignment: TextAnchor.end,
                    shouldRenderAboveSeries: true,
                  ),
              ],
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
                dataLabelMapper: totalLabels
                    ? (p, _) => _num(_total(p), decimals)
                    : null,
                dataLabelSettings: DataLabelSettings(
                  isVisible: totalLabels,
                  labelAlignment: ChartDataLabelAlignment.top,
                  textStyle: Ucs.t11(color: Ucs.text, w: FontWeight.w700),
                ),
                animationDuration: 0,
              ),
              if (hasProjection)
                ScatterSeries<T, String>(
                  name: 'Projected',
                  dataSource: data,
                  xValueMapper: (p, _) => x(p),
                  yValueMapper: (p, _) => projected!(p),
                  color: Ucs.elec,
                  markerSettings: const MarkerSettings(
                    isVisible: true,
                    shape: DataMarkerType.horizontalLine,
                    width: 34,
                    height: 2,
                    borderWidth: 2.5,
                    borderColor: Ucs.elec,
                  ),
                  dataLabelMapper: (p, _) =>
                      '≈ ${_num(projected!(p), decimals)}',
                  dataLabelSettings: DataLabelSettings(
                    isVisible: true,
                    labelAlignment: ChartDataLabelAlignment.top,
                    textStyle: Ucs.t11(color: Ucs.elec, w: FontWeight.w700),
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
            if (avgLine != null)
              const _LegendSwatch(
                color: Ucs.text,
                label: 'Average',
                line: true,
              ),
            if (hasProjection)
              const _LegendSwatch(
                color: Ucs.elec,
                label: 'Projected period',
                line: true,
              ),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// 2. BY CATEGORY
// ============================================================

class _CategorySection extends StatelessWidget {
  final CategoryReport? report;
  final String? error;
  final bool loading;
  final bool byCost;
  final ValueChanged<bool> onByCost;

  const _CategorySection({
    required this.report,
    required this.error,
    required this.loading,
    required this.byCost,
    required this.onByCost,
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
          Expanded(flex: 13, child: _CategoryTable(report: r)),
          const SizedBox(width: 16),
          Expanded(
            flex: 7,
            child: _CategoryPie(report: r, byCost: byCost),
          ),
        ],
      );
    }

    final hasCost = r?.usd != null;
    return ElectricityCard(
      title: 'By category',
      subtitle: term == null
          ? 'electric counters'
          : 'electric counters · $term'
                '${r!.daysWithData < r.days ? ' · ${r.daysWithData}/${r.days} days with data' : ''}',
      trailing: hasCost
          ? SegmentToggle<bool>(
              values: const [false, true],
              selected: byCost,
              labelOf: (v) => v ? 'Cost' : 'Energy',
              onChanged: onByCost,
            )
          : null,
      expand: true,
      child: body,
    );
  }

  static String _dm(String ymd) {
    final d = DateTime.tryParse(ymd);
    if (d == null) return ymd;
    return '${_monthNames[d.month - 1]} ${d.day}';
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

  static const _flex = [17, 9, 14, 9, 13, 7];

  @override
  Widget build(BuildContext context) {
    final rows = [...report.categories]
      ..sort((a, b) => (b.kwh ?? 0).compareTo(a.kwh ?? 0));
    final hasCost = report.usd != null;

    // Hạng mục lớn nhất ngoài máy sản xuất (thường là điều hoà).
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

    // Dòng cao giãn theo chỗ trống (30–46): không còn khoảng trống giữa
    // dòng cuối và Total; thấp quá thì danh sách cuộn.
    return LayoutBuilder(
      builder: (context, c) {
        final rowH = ((c.maxHeight - 30 - 6 - 40) / (rows.length + 1)).clamp(
          30.0,
          46.0,
        );
        return _table(rows, focus, hasCost, k, rowH);
      },
    );
  }

  Widget _table(
    List<CategoryUsage> rows,
    CategoryUsage? focus,
    bool hasCost,
    String Function(double?) k,
    double rowH,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(
          cells: const [
            'CATEGORY',
            'KWH / DAY',
            'SHARE',
            'K\$ / DAY',
            'COST SHARE',
            'METERS',
          ],
          flex: _flex,
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              for (final c in rows)
                _Row(
                  flex: _flex,
                  height: rowH,
                  highlight: identical(c, focus),
                  lead: _lead(PurposeIcon(slot: _slotOf(c), size: 22), c.name),
                  cells: [
                    _numCell(fmtKwh(c.avgDayKwh)),
                    _ShareCell(
                      pct: c.sharePct,
                      color: purposeColor(_slotOf(c)),
                    ),
                    _numCell(hasCost ? k(c.avgDayUsd) : '–'),
                    hasCost
                        ? _ShareCell(
                            pct: c.usdSharePct,
                            color: Ucs.elec.withValues(alpha: .8),
                          )
                        : _numCell('–'),
                    _numCell(
                      c.meters > 0 ? '${c.meters}' : '–',
                      color: Ucs.muted,
                    ),
                  ],
                ),
            ],
          ),
        ),
        _Row(
          flex: _flex,
          height: rowH,
          total: true,
          lead: _lead(null, 'Total', total: true),
          cells: [
            _numCell(fmtKwh(report.avgDayKwh), total: true),
            _numCell('100%', total: true),
            _numCell(hasCost ? k(report.avgDayUsd) : '–', total: true),
            _numCell(hasCost ? '100%' : '–', total: true),
            _numCell(
              '${report.categories.fold(0, (a, c) => a + c.meters)}',
              total: true,
              color: Ucs.muted,
            ),
          ],
        ),
        const SizedBox(height: 6),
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
                '${focus.name} takes ${fmtPct(focus.sharePct)} of grid energy '
                '(≈${fmtKwh(focus.avgDayKwh)} kWh/day'
                '${hasCost ? ', ${k(focus.avgDayUsd)} K\$/day' : ''}) – '
                'the biggest share outside machining.'
                '${report.priceMissing ? ' Some hours have no tariff: K\$ covers priced hours only.' : ''}',
          ),
      ],
    );
  }
}

class _CategoryPie extends StatelessWidget {
  final CategoryReport report;
  final bool byCost;

  const _CategoryPie({required this.report, required this.byCost});

  double? _value(CategoryUsage c) => byCost ? c.usdSharePct : c.sharePct;

  @override
  Widget build(BuildContext context) {
    final data = [
      for (final c in report.categories)
        if ((_value(c) ?? 0) > 0) c,
    ];
    if (data.isEmpty) {
      return Center(
        child: Text('No data', style: Ucs.t13(color: Ucs.muted)),
      );
    }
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
              yValueMapper: (c, _) => _value(c) ?? 0,
              pointColorMapper: (c, _) => purposeColor(_slotOf(c)),
              innerRadius: '64%',
              radius: '74%',
              strokeColor: Ucs.surface,
              strokeWidth: 2,
              animationDuration: 0,
              // Lát < 2% không ghi nhãn (tránh chồng chữ), xem ở bảng.
              dataLabelMapper: (c, _) => (_value(c) ?? 0) < 2
                  ? ''
                  : '${_shortName(c)}  ${fmtPct(_value(c))}',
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
              Text(
                byCost ? 'COST / DAY' : 'ENERGY / DAY',
                style: electricityCaps(),
              ),
              const SizedBox(height: 4),
              Text(
                byCost
                    ? _num((report.avgDayUsd ?? 0) / 1000, 2)
                    : fmtKwh(report.avgDayKwh),
                style: Ucs.t24(color: byCost ? Ucs.elec : Ucs.text),
              ),
              Text(byCost ? 'K\$' : 'kWh', style: Ucs.t11(color: Ucs.muted)),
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

const List<String> _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `2026-12` -> `Dec-26`.
String _monthShort(String? key, String fallback) {
  final m = parseBillMonth(key);
  if (m == null) return fallback;
  return "${_monthNames[m.month - 1]}-${(m.year % 100).toString().padLeft(2, '0')}";
}

/// K$ / MWh = $ / kWh.
double? _rate(double? kusd, double? mwh) =>
    kusd == null || mwh == null || mwh <= 0 ? null : kusd / mwh;

String _num(double? v, int decimals) {
  if (v == null || !v.isFinite) return '–';
  final fixed = v.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
}

class _Insight extends StatelessWidget {
  final Color color;
  final String text;

  const _Insight({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .06),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: emphasizeNumbers(text, size: 12.5)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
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

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../shared/charts/value_format.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'power_usage_header.dart' show SegmentToggle;
import 'purpose_table_card.dart'
    show OpenMeterCallback, PurposeIcon, purposeColor;
import 'tou_bar.dart';

/// Mở bảng phân tích 1 xưởng (bấm tiêu đề FAC A / B / C ở bảng By purpose).
Future<void> showFactoryAnalysis(
  BuildContext context, {
  required PowerUsageResponse data,
  required String facId,
  required (String, String) labels,
  OpenMeterCallback? onOpenMeter,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (_) => _FactoryAnalysisDialog(
      data: data,
      facId: normalizeFacId(facId),
      labels: labels,
      onOpenMeter: onOpenMeter,
    ),
  );
}

bool _sameFac(String a, String b) =>
    normalizeFacId(a).toUpperCase() == normalizeFacId(b).toUpperCase();

/// 1 hạng mục của xưởng.
class _Slice {
  final PurposeSlot slot;
  final PowerPurposeFactory pf;

  const _Slice(this.slot, this.pf);

  double get kwh => pf.kwh ?? 0;
}

class _Meter {
  final PurposeSlot slot;
  final PowerPurposeMeter meter;

  const _Meter(this.slot, this.meter);
}

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

class _FactoryAnalysisDialog extends StatelessWidget {
  final PowerUsageResponse data;
  final String facId;
  final (String, String) labels;
  final OpenMeterCallback? onOpenMeter;

  const _FactoryAnalysisDialog({
    required this.data,
    required this.facId,
    required this.labels,
    this.onOpenMeter,
  });

  @override
  Widget build(BuildContext context) {
    final facLabel = ElectricityColors.label(facId);

    final slices = <_Slice>[];
    final meters = <_Meter>[];
    final hours = List<double>.filled(24, 0);
    var hasHours = false;
    for (final row in resolvePurposeRows(data.byPurpose)) {
      final p = row.purpose;
      if (p == null) continue;
      for (final pf in p.byFactory) {
        if (!_sameFac(pf.facId, facId)) continue;
        if ((pf.kwh ?? 0) > 0) slices.add(_Slice(row.slot, pf));
        for (final m in pf.meters) {
          meters.add(_Meter(row.slot, m));
        }
        for (var h = 0; h < math.min(24, pf.hourOfDay.length); h++) {
          final v = pf.hourOfDay[h];
          if (v != null) {
            hours[h] += v;
            hasHours = true;
          }
        }
      }
    }
    slices.sort((a, b) => b.kwh.compareTo(a.kwh));
    meters.sort((a, b) => (b.meter.kwh ?? 0).compareTo(a.meter.kwh ?? 0));

    final now = slices.fold<double>(0, (s, e) => s + e.kwh);
    final prev = slices.fold<double>(0, (s, e) => s + (e.pf.prevKwh ?? 0));
    final change = prev > 0 ? (now - prev) / prev * 100 : null;
    final facBands = sumBands(slices.map((s) => s.pf.bands));
    final hasBands = facBands != null && facBands.total > 0;

    PowerFactoryUsage? facTotal;
    for (final f in data.byFactory) {
      if (_sameFac(f.facId, facId)) facTotal = f;
    }
    final allFacs = data.byFactory.fold<double>(0, (s, f) => s + (f.kwh ?? 0));
    final facShare =
        facTotal?.sharePct ??
        (allFacs > 0 && facTotal?.kwh != null
            ? facTotal!.kwh! / allFacs * 100
            : null);

    // Hạng mục tăng nhiều nhất (kWh tuyệt đối) -> 1 dòng nhận xét.
    _Slice? biggestRise;
    for (final s in slices) {
      final d = s.kwh - (s.pf.prevKwh ?? s.kwh);
      final best = biggestRise == null
          ? 0.0
          : biggestRise.kwh - (biggestRise.pf.prevKwh ?? biggestRise.kwh);
      if (d > best) biggestRise = s;
    }

    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Ucs.surface,
      insetPadding: const EdgeInsets.all(12),
      shape: const RoundedRectangleBorder(),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(1280, size.width - 24),
          maxHeight: size.height - 24,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _TitleBar(
                title: '$facLabel analysis',
                subtitle:
                    '${formatPlantSpan(data.from, data.to)}  vs  '
                    '${formatPlantSpan(data.prevFrom, data.prevTo)}',
              ),
              const SizedBox(height: 8),
              _KpiRow(
                items: [
                  _Kpi(
                    'ENERGY USED',
                    fmtKwh(now),
                    'kWh',
                    badge: change,
                    accent: true,
                  ),
                  _Kpi(labels.$2.toUpperCase(), fmtKwh(prev), 'kWh'),
                  if (hasBands)
                    _Kpi(
                      'HIGH PEAK  ${fmtPct(highPeakPct(facBands))}',
                      fmtKwh(facBands.highPeak),
                      'kWh',
                      color: ElectricityColors.highPeak,
                    )
                  else
                    _Kpi(
                      'DIFFERENCE',
                      '${now - prev >= 0 ? '+' : '−'}${fmtKwh((now - prev).abs())}',
                      'kWh',
                    ),
                  _Kpi('SHARE OF ALL FACTORIES', fmtPct(facShare), ''),
                  _Kpi('METERS', '${meters.length}', ''),
                ],
              ),
              if (biggestRise != null) ...[
                const SizedBox(height: 10),
                _Insight(
                  text:
                      '${biggestRise.slot.label} rose the most: '
                      '+${fmtKwh(biggestRise.kwh - (biggestRise.pf.prevKwh ?? 0))} kWh '
                      '(${fmtPct(biggestRise.pf.changePct)}) vs ${labels.$2}.',
                ),
              ],
              const SizedBox(height: 10),
              if (slices.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No purpose data for $facLabel',
                      style: Ucs.t13(color: Ucs.muted),
                    ),
                  ),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 290,
                      child: _DonutSection(
                        slices: slices,
                        total: now,
                        bands: hasBands ? facBands : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Section(
                        title: 'Purpose breakdown · time of use',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TouWindowsNote(data: data),
                            const SizedBox(height: 10),
                            _PurposeTable(
                              slices: slices,
                              total: now,
                              labels: labels,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 55,
                    child: _Section(
                      title: 'kWh by hour · ${labels.$1}',
                      child: hasHours
                          ? _HourBars(hours: hours)
                          : SizedBox(
                              height: 140,
                              child: Center(
                                child: Text(
                                  'No hourly data',
                                  style: Ucs.t13(color: Ucs.muted),
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 45,
                    child: _Section(
                      title: 'Top meters',
                      child: _TopMeters(
                        meters: meters.take(6).toList(),
                        onOpen: onOpenMeter == null
                            ? null
                            : (id) {
                                Navigator.of(context).pop();
                                onOpenMeter!(facId, id);
                              },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleBar extends StatelessWidget {
  final String title;
  final String subtitle;

  const _TitleBar({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 4, height: 20, color: Ucs.elec),
        const SizedBox(width: 10),
        Text(title, style: Ucs.t18()),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t13(color: Ucs.muted),
          ),
        ),
        IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, color: Ucs.muted),
        ),
      ],
    );
  }
}

class _Kpi {
  final String label;
  final String value;
  final String unit;
  final double? badge;
  final bool accent;
  final Color? color;

  const _Kpi(
    this.label,
    this.value,
    this.unit, {
    this.badge,
    this.accent = false,
    this.color,
  });
}

class _KpiRow extends StatelessWidget {
  final List<_Kpi> items;

  const _KpiRow({required this.items});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              color: items[i].accent ? Ucs.elec.withValues(alpha: .12) : Ucs.bg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: electricityCaps(),
                        ),
                      ),
                      if (items[i].badge != null)
                        ChangeBadge(changePct: items[i].badge, fontSize: 11),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: items[i].value,
                          style:
                              Ucs.t18(
                                color:
                                    items[i].color ??
                                    (items[i].accent ? Ucs.elec : Ucs.text),
                              ).copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                fontFeatures: _tabular,
                              ),
                        ),
                        if (items[i].unit.isNotEmpty)
                          TextSpan(
                            text: '  ${items[i].unit}',
                            style: Ucs.t11(color: Ucs.muted),
                          ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Insight extends StatelessWidget {
  final String text;

  const _Insight({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ElectricityColors.up.withValues(alpha: .08),
        border: const Border(
          left: BorderSide(color: ElectricityColors.up, width: 3),
        ),
      ),
      child: Text(text, style: Ucs.t13()),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _Section({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Ucs.bg.withValues(alpha: .5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: Ucs.elec.withValues(alpha: .10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: Ucs.t11(
                      w: FontWeight.w700,
                    ).copyWith(fontSize: 12, letterSpacing: .8),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(8), child: child),
        ],
      ),
    );
  }
}

enum _DonutMode { purpose, tou }

/// Biểu đồ tròn: theo hạng mục hoặc theo khung giờ (cao / bình thường / thấp).
class _DonutSection extends StatefulWidget {
  final List<_Slice> slices;
  final double total;
  final PowerBandKwh? bands;

  const _DonutSection({
    required this.slices,
    required this.total,
    required this.bands,
  });

  @override
  State<_DonutSection> createState() => _DonutSectionState();
}

class _DonutSectionState extends State<_DonutSection> {
  _DonutMode _mode = _DonutMode.purpose;

  @override
  Widget build(BuildContext context) {
    final bands = widget.bands;
    final mode = bands == null ? _DonutMode.purpose : _mode;
    final points = mode == _DonutMode.purpose
        ? [
            for (final s in widget.slices)
              _Point(s.slot.label, purposeColor(s.slot), s.kwh),
          ]
        : [
            for (final t in touParts(bands!))
              if (t.kwh > 0) _Point(t.label, t.color, t.kwh),
          ];
    final total = points.fold<double>(0, (a, p) => a + p.kwh);

    return _Section(
      title: mode == _DonutMode.purpose ? 'By purpose' : 'By time of use',
      trailing: bands == null
          ? null
          : SegmentToggle<_DonutMode>(
              values: _DonutMode.values,
              selected: mode,
              labelOf: (m) =>
                  m == _DonutMode.purpose ? 'Purpose' : 'Peak hours',
              onChanged: (m) => setState(() => _mode = m),
            ),
      child: Column(
        children: [
          SizedBox(
            height: 270,
            child: _Donut(points: points, total: total),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final p in points)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 10, height: 10, color: p.color),
                    const SizedBox(width: 5),
                    Text('${p.label} ${fmtKwh(p.kwh)}', style: Ucs.t11()),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Point {
  final String label;
  final Color color;
  final double kwh;

  const _Point(this.label, this.color, this.kwh);
}

class _Donut extends StatelessWidget {
  final List<_Point> points;
  final double total;

  const _Donut({required this.points, required this.total});

  @override
  Widget build(BuildContext context) {
    double pct(_Point p) => total <= 0 ? 0 : p.kwh / total * 100;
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
          series: <CircularSeries<_Point, String>>[
            DoughnutSeries<_Point, String>(
              dataSource: points,
              xValueMapper: (p, _) => p.label,
              yValueMapper: (p, _) => double.parse(pct(p).toStringAsFixed(1)),
              pointColorMapper: (p, _) => p.color,
              innerRadius: '62%',
              radius: '66%',
              strokeColor: Ucs.surface,
              strokeWidth: 2,
              animationDuration: 500,
              dataLabelMapper: (p, _) => pct(p) < 3 ? '' : fmtPct(pct(p)),
              dataLabelSettings: DataLabelSettings(
                isVisible: true,
                labelPosition: ChartDataLabelPosition.outside,
                connectorLineSettings: const ConnectorLineSettings(
                  type: ConnectorType.curve,
                  length: '10%',
                  color: Ucs.chartRef,
                ),
                textStyle: Ucs.t11(color: Ucs.text, w: FontWeight.w700),
                labelIntersectAction: LabelIntersectAction.shift,
              ),
            ),
          ],
        ),
        IgnorePointer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('TOTAL', style: electricityCaps()),
              const SizedBox(height: 2),
              Text(
                fmtKwh(total),
                style: Ucs.t18().copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: _tabular,
                ),
              ),
              Text('kWh', style: Ucs.t11(color: Ucs.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Hạng mục của xưởng: nay / trước / % + kWh theo khung giờ (cao điểm,
/// bình thường, thấp điểm; số nhỏ = % của hạng mục) + tỉ trọng trong xưởng.
class _PurposeTable extends StatelessWidget {
  final List<_Slice> slices;
  final double total;
  final (String, String) labels;

  const _PurposeTable({
    required this.slices,
    required this.total,
    required this.labels,
  });

  /// Độ rộng gốc các cột số; bảng rộng hơn -> nhân đều, cột tên chỉ lấy
  /// ~26% (170–240px) để số không bị đẩy xa khỏi tên.
  static const double _baseNum = 60;
  static const double _baseChange = 70;
  static const double _baseBand = 60;
  static const double _baseShare = 48;
  static const double _baseSum =
      _baseNum * 2 + _baseChange + _baseBand * 4 + _baseShare;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        // trừ padding dòng (12) + 3 vạch ngăn (9 mỗi vạch)
        final avail = c.maxWidth - 12 - 27;
        final purposeW = (avail * .26).clamp(170.0, 240.0);
        final k = math.max(1.0, (avail - purposeW) / _baseSum);
        return _table(
          _baseNum * k,
          _baseChange * k,
          _baseBand * k,
          _baseShare * k,
        );
      },
    );
  }

  Widget _table(double wNum, double wChange, double wBand, double wShare) {
    final head = Ucs.t11(
      w: FontWeight.w700,
    ).copyWith(fontSize: 11, letterSpacing: .5);
    final tou = touParts(const PowerBandKwh());

    Widget row(List<Widget> cells, {double height = 46, Color? color}) =>
        Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: color,
            border: const Border(
              bottom: BorderSide(color: ElectricityColors.cardBorder),
            ),
          ),
          child: Row(children: cells),
        );

    // Chữ dài (HIGH PEAK) thu nhỏ vừa cột thay vì bị cắt "…".
    Widget headCell(String t, double w, {Color? color}) => SizedBox(
      width: w,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(t, maxLines: 1, style: head.copyWith(color: color)),
      ),
    );

    Widget num(double? v, {bool bold = false}) => SizedBox(
      width: wNum,
      child: Text(
        fmtKwh(v),
        textAlign: TextAlign.right,
        style: (bold ? Ucs.t13(w: FontWeight.w700) : Ucs.t13(color: Ucs.muted))
            .copyWith(fontFeatures: _tabular),
      ),
    );

    // kWh khung giờ + % của hàng (số nhỏ).
    Widget band(
      double? v,
      double? rowTotal,
      Color color, {
      bool bold = false,
    }) => SizedBox(
      width: wBand,
      child: v == null
          ? Text(
              kMissingValue,
              textAlign: TextAlign.right,
              style: Ucs.t13(color: Ucs.chartRef),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  fmtKwh(v),
                  style: Ucs.t13(
                    color: bold ? color : Ucs.text,
                    w: bold ? FontWeight.w700 : FontWeight.w600,
                  ).copyWith(height: 1.1, fontFeatures: _tabular),
                ),
                if (rowTotal != null && rowTotal > 0)
                  Text(
                    fmtPct(v / rowTotal * 100),
                    style: Ucs.t11(
                      color: Ucs.muted,
                    ).copyWith(fontSize: 10.5, height: 1.1),
                  ),
              ],
            ),
    );

    Widget bands(PowerBandKwh? b) {
      final t = b?.total;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          band(b?.highPeak, t, ElectricityColors.highPeak, bold: true),
          band(b?.normal, t, ElectricityColors.normal),
          band(b?.lowPeak, t, ElectricityColors.lowPeak),
          band(b?.solar, t, ElectricityColors.solar),
        ],
      );
    }

    final totalBands = sumBands(slices.map((s) => s.pf.bands));
    final prevTotal = slices.fold<double>(0, (a, s) => a + (s.pf.prevKwh ?? 0));

    // Ngăn nhóm: purpose | so sánh | khung giờ | share.
    // Vạch ngăn màu điện nhạt -> thấy rõ nhóm cột.
    Widget sep() => Container(
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      color: Ucs.elec.withValues(alpha: .45),
    );

    Widget group(String t, double w, {Color? color}) => Container(
      width: w,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.only(bottom: 3),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: color ?? Ucs.border, width: 2),
        ),
      ),
      child: Text(
        t,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: head.copyWith(color: color ?? Ucs.muted, fontSize: 10.5),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tiêu đề 2 tầng trong 1 khối: PURPOSE / SHARE canh giữa theo chiều
        // cao, nhóm COMPARE / TIME OF USE nằm ngay trên các cột của nhóm.
        row(
          [
            Expanded(child: Text('PURPOSE', style: head)),
            sep(),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                group('COMPARE', wNum * 2 + wChange - 8),
                const SizedBox(height: 5),
                Row(
                  children: [
                    headCell(labels.$1.toUpperCase(), wNum, color: Ucs.elec),
                    headCell(labels.$2.toUpperCase(), wNum, color: Ucs.muted),
                    SizedBox(
                      width: wChange,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text('CHANGE', style: head),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            sep(),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                group(
                  'TIME OF USE  ·  kWh / % of purpose',
                  wBand * 4 - 8,
                  color: Ucs.elec,
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    for (final t in tou)
                      headCell(t.label.toUpperCase(), wBand, color: t.color),
                  ],
                ),
              ],
            ),
            sep(),
            headCell('SHARE', wShare),
          ],
          height: 52,
          color: Ucs.elec.withValues(alpha: .08),
        ),
        for (final s in slices)
          row([
            Expanded(
              child: Row(
                children: [
                  PurposeIcon(slot: s.slot, size: 20),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      s.slot.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t13(w: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            sep(),
            num(s.kwh, bold: true),
            num(s.pf.prevKwh),
            SizedBox(
              width: wChange,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ChangeBadge(changePct: s.pf.changePct, fontSize: 11),
                ),
              ),
            ),
            sep(),
            bands(s.pf.bands),
            sep(),
            SizedBox(
              width: wShare,
              child: Text(
                fmtPct(total <= 0 ? null : s.kwh / total * 100),
                textAlign: TextAlign.right,
                style: Ucs.t13(w: FontWeight.w600),
              ),
            ),
          ]),
        row([
          Expanded(child: Text('TOTAL', style: head.copyWith(fontSize: 12))),
          sep(),
          num(total, bold: true),
          num(prevTotal),
          SizedBox(
            width: wChange,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ChangeBadge(
                  changePct: prevTotal > 0
                      ? (total - prevTotal) / prevTotal * 100
                      : null,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          sep(),
          bands(totalBands),
          sep(),
          SizedBox(
            width: wShare,
            child: Text(
              '100%',
              textAlign: TextAlign.right,
              style: Ucs.t13(color: Ucs.muted),
            ),
          ),
        ], color: Ucs.bg.withValues(alpha: .6)),
      ],
    );
  }
}

/// Cột kWh theo giờ của xưởng (màu điện; giờ cao nhất đậm hơn).
class _HourBars extends StatelessWidget {
  final List<double> hours;

  const _HourBars({required this.hours});

  @override
  Widget build(BuildContext context) {
    final maxV = hours.fold<double>(0, math.max);
    final peak = hours.indexOf(maxV);
    return SizedBox(
      height: 170,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var h = 0; h < 24; h++)
                  Expanded(
                    child: Tooltip(
                      message:
                          '${h.toString().padLeft(2, '0')}:00  '
                          '${fmtKwh(hours[h])} kWh',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: FractionallySizedBox(
                          heightFactor: maxV <= 0
                              ? 0
                              : math.max(
                                  hours[h] / maxV,
                                  hours[h] > 0 ? .02 : 0,
                                ),
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            color: Ucs.elec.withValues(
                              alpha: h == peak ? 1 : .55,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(height: 1, color: Ucs.border),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var h = 0; h < 24; h++)
                Expanded(
                  child: Text(
                    h % 3 == 0 ? '$h' : '',
                    textAlign: TextAlign.center,
                    style: Ucs.t11(color: Ucs.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              maxV > 0
                  ? 'Busiest hour: ${peak.toString().padLeft(2, '0')}:00 · '
                        '${fmtKwh(maxV)} kWh'
                  : '',
              style: Ucs.t11(color: Ucs.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopMeters extends StatelessWidget {
  final List<_Meter> meters;
  final ValueChanged<String>? onOpen;

  const _TopMeters({required this.meters, this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (meters.isEmpty) {
      return SizedBox(
        height: 140,
        child: Center(
          child: Text('No meter data', style: Ucs.t13(color: Ucs.muted)),
        ),
      );
    }
    final maxV = meters.fold<double>(
      0,
      (m, e) => math.max(m, e.meter.kwh ?? 0),
    );
    return Column(
      children: [
        for (var i = 0; i < meters.length; i++)
          InkWell(
            onTap: onOpen == null
                ? null
                : () => onOpen!(meters[i].meter.boxDeviceId),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    child: Text(
                      '${i + 1}',
                      style: Ucs.t11(color: Ucs.muted, w: FontWeight.w700),
                    ),
                  ),
                  SizedBox(
                    width: 120,
                    child: Text(
                      meters[i].meter.label.isEmpty
                          ? meters[i].meter.boxDeviceId
                          : meters[i].meter.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t13(w: FontWeight.w600),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 6,
                      color: ElectricityColors.track,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: maxV <= 0
                            ? 0
                            : ((meters[i].meter.kwh ?? 0) / maxV).clamp(
                                0.0,
                                1.0,
                              ),
                        child: Container(color: purposeColor(meters[i].slot)),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      fmtKwh(meters[i].meter.kwh),
                      textAlign: TextAlign.right,
                      style: Ucs.t13(
                        w: FontWeight.w700,
                      ).copyWith(fontFeatures: _tabular),
                    ),
                  ),
                  SizedBox(
                    width: 70,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ChangeBadge(
                        changePct: meters[i].meter.changePct,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../utility_api/dio_client.dart';
import '../../shared/network/request_retry.dart';
import '../../shared/polling/dashboard_polling_intervals.dart';
import '../../shared/polling/polling_coordinator.dart';
import '../../shared/polling/polling_scope.dart';
import '../../shared/polling/polling_task_ids.dart';
import '../models/energy_monthly_summary.dart';
import '../providers/monthly_summary_store.dart';
import '../utility_dashboard_overview_solar/api/solar_api.dart';
import '../utility_dashboard_overview_solar/models/solar_dashboard_data.dart';
import '../utility_dashboard_overview_solar/solar_detail_screen.dart';
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'ucs_tokens.dart';
import 'ucs_widgets.dart';

String _fixed(double? v, int digits) =>
    v == null || !v.isFinite ? '—' : v.toStringAsFixed(digits);

/// 4 card KPI bang nhau. 3 card dau la bo chon utility (tap -> selectedUtility),
/// card dang chon co vien 1px mau utility + thanh tien do tu xoay (TV).
class KpiRow extends StatelessWidget {
  static const double height = 124;

  final bool isActive;
  final String site;
  final String monthKey;
  final UtilityKind selected;
  final ValueChanged<UtilityKind> onSelected;

  /// 0..1 tien do tu chuyen utility; null = dang tam dung (nguoi dung vua
  /// thao tac).
  final Animation<double>? autoProgress;

  const KpiRow({
    super.key,
    required this.isActive,
    required this.site,
    required this.monthKey,
    required this.selected,
    required this.onSelected,
    this.autoProgress,
  });

  @override
  Widget build(BuildContext context) {
    final summaries = context.watch<MonthlySummaryStore>();
    final series = context.watch<OverviewSeriesStore>();

    final rows = summaries.rowsOf(site, monthKey);
    final loading = rows.isEmpty && summaries.isLoading(site, monthKey);

    final daily = series.daily(site, monthKey);
    final prevDaily = series.daily(site, prevMonthKey(monthKey));

    final elecCmp = sameDaysComparison(
      current: dailyGridValues(daily),
      previous: dailyGridValues(prevDaily),
      month: monthKey,
      sum: true,
    );
    final waterCmp = sameDaysComparison(
      current: dailySensorValues(daily?.water),
      previous: dailySensorValues(prevDaily?.water),
      month: monthKey,
      sum: false,
    );
    final airCmp = sameDaysComparison(
      current: dailySensorValues(daily?.air),
      previous: dailySensorValues(prevDaily?.air),
      month: monthKey,
      sum: false,
    );

    Widget card(UtilityKind kind, Widget child) => Expanded(
      child: _KpiCard(
        selected: selected == kind,
        accent: kind.color,
        progress: selected == kind ? autoProgress : null,
        onTap: () => onSelected(kind),
        child: child,
      ),
    );

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card(
            UtilityKind.elec,
            _ElectricityBody(
              item: summaryOf(rows, UtilityKind.elec),
              cmp: elecCmp,
              loading: loading,
              monthKey: monthKey,
            ),
          ),
          const SizedBox(width: Ucs.gapLg),
          card(
            UtilityKind.water,
            _AvgBody(
              kind: UtilityKind.water,
              item: summaryOf(rows, UtilityKind.water),
              cmp: waterCmp,
              loading: loading,
              monthKey: monthKey,
            ),
          ),
          const SizedBox(width: Ucs.gapLg),
          card(
            UtilityKind.air,
            _AvgBody(
              kind: UtilityKind.air,
              item: summaryOf(rows, UtilityKind.air),
              cmp: airCmp,
              loading: loading,
              monthKey: monthKey,
            ),
          ),
          const SizedBox(width: Ucs.gapLg),
          Expanded(
            child: _SolarKpiCard(isActive: isActive, site: site, monthKey: monthKey),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// CARD FRAME
// ============================================================

class _KpiCard extends StatelessWidget {
  final bool selected;
  final Color accent;
  final Animation<double>? progress;
  final VoidCallback? onTap;
  final Widget child;

  const _KpiCard({
    required this.selected,
    required this.accent,
    required this.onTap,
    required this.child,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final p = progress;

    return Material(
      color: Ucs.surface,
      borderRadius: BorderRadius.circular(Ucs.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Ucs.radiusCard),
                  border: Border.all(color: selected ? accent : Ucs.border),
                ),
                child: child,
              ),
            ),
            // Tien do tu chuyen sang utility ke tiep (chi card dang chon).
            if (p != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 2,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: p,
                    builder: (_, __) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: p.value.clamp(0.0, 1.0),
                      child: ColoredBox(color: accent.withValues(alpha: .7)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final Widget? trailing;

  const _CardTitle({
    required this.icon,
    required this.color,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t11(color: Ucs.muted, w: FontWeight.w600)
                  .copyWith(letterSpacing: 0.8),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Bo cuc chung cua card: tieu de tren cung, khoi so (hero + footnote) can
/// day. Khoi so co dinh chieu rong = card (footnote van cat "…"), chi thu
/// nho theo chieu doc khi khong du cao -> khong bao gio overflow.
class _CardLayout extends StatelessWidget {
  final Widget title;
  final Widget value;
  final Widget footnote;

  const _CardLayout({required this.title, required this.value, required this.footnote});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        const SizedBox(height: 4),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: SizedBox(
                  width: box.maxWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [value, const SizedBox(height: 6), footnote],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroValue extends StatelessWidget {
  final String value;
  final String unit;

  const _HeroValue({required this.value, required this.unit});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          UcsFadeText(value, style: Ucs.t36()),
          const SizedBox(width: 8),
          Text(unit, style: Ucs.t13(color: Ucs.muted)),
        ],
      ),
    );
  }
}

class _Footnote extends StatelessWidget {
  final String text;

  const _Footnote(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: Ucs.t13(color: Ucs.muted),
  );
}

// ============================================================
// ELECTRICITY
// ============================================================

class _ElectricityBody extends StatelessWidget {
  final EnergyMonthlySummary? item;
  final SameDaysComparison? cmp;
  final bool loading;
  final String monthKey;

  const _ElectricityBody({
    required this.item,
    required this.cmp,
    required this.loading,
    required this.monthKey,
  });

  /// Co so cung ky: "vs Nov 1–16: 15.2K kWh"; chua co (vd ngay 1): tong thang
  /// truoc "Nov total 8,286 kWh · 552 USD".
  String _footnote() {
    final prevName = monthNameShort(prevMonthKey(monthKey));
    final c = cmp;
    if (c != null) {
      return 'vs $prevName 1–${c.days}: ${formatNumber(c.previous)} kWh';
    }
    final prev = item?.prevValue;
    if (prev == null) return 'No previous month data';
    return '$prevName total ${formatNumber(prev)} kWh'
        '  ·  ${formatNumber(item?.prevUsdCost)} USD';
  }

  @override
  Widget build(BuildContext context) {
    final kwh = item?.value;
    final usd = item?.usdCost;
    final placeholder = loading ? '…' : '—';

    return _CardLayout(
      title: _CardTitle(
        icon: UtilityKind.elec.icon,
        color: UtilityKind.elec.color,
        title: 'Electricity MTD',
        trailing: UcsDeltaPill(percent: cmp?.percent),
      ),
      // kWh va tien dien cung hang, tien dien noi bat ngang kWh.
      value: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            UcsFadeText(kwh == null ? placeholder : formatNumber(kwh), style: Ucs.t36()),
            const SizedBox(width: 6),
            Text('kWh', style: Ucs.t13(color: Ucs.muted)),
            const SizedBox(width: 20),
            UcsFadeText(
              usd == null ? placeholder : formatNumber(usd),
              style: Ucs.t36(color: UtilityKind.elec.color),
            ),
            const SizedBox(width: 6),
            Text('USD', style: Ucs.t13(color: Ucs.muted)),
            if (item?.priceMissing == true) ...[
              const SizedBox(width: 4),
              const Tooltip(
                message: 'Some hours have no price table — cost is partial',
                child: Icon(Icons.info_outline_rounded, size: 13, color: Ucs.warn),
              ),
            ],
          ],
        ),
      ),
      footnote: _Footnote(_footnote()),
    );
  }
}

// ============================================================
// WATER / AIR AVG
// ============================================================

class _AvgBody extends StatelessWidget {
  final UtilityKind kind;
  final EnergyMonthlySummary? item;
  final SameDaysComparison? cmp;
  final bool loading;
  final String monthKey;

  const _AvgBody({
    required this.kind,
    required this.item,
    required this.cmp,
    required this.loading,
    required this.monthKey,
  });

  @override
  Widget build(BuildContext context) {
    final digits = kind == UtilityKind.air ? 2 : 1;
    final avg = item?.avgValue;

    return _CardLayout(
      title: _CardTitle(
        icon: kind.icon,
        color: kind.color,
        title: '${kind.label} avg',
        // Nhiet do nuoc tang = xau; ap suat khi: trung tinh.
        trailing: UcsDeltaPill(
          percent: cmp?.percent,
          upIsBad: kind == UtilityKind.water ? true : null,
        ),
      ),
      value: _HeroValue(
        value: avg == null ? (loading ? '…' : '—') : _fixed(avg, digits),
        unit: kind.unit,
      ),
      footnote: _Footnote(
        'min ${_fixed(item?.minValue, digits)}  ·  max ${_fixed(item?.maxValue, digits)}',
      ),
    );
  }
}

// ============================================================
// SOLAR
// ============================================================

class _SolarKpiCard extends StatefulWidget {
  final bool isActive;
  final String site;
  final String monthKey;

  const _SolarKpiCard({
    required this.isActive,
    required this.site,
    required this.monthKey,
  });

  @override
  State<_SolarKpiCard> createState() => _SolarKpiCardState();
}

class _SolarKpiCardState extends State<_SolarKpiCard> {
  /// Song qua viec doi site / thang (giong SolarSummaryCard cu).
  static final Map<String, SolarDashboardData> _cache = {};

  late final SolarApi _api = SolarApi(DioClient.dio);
  late final PollingCoordinator _polling;

  String get _key => '${widget.site}|${widget.monthKey}';

  int _version = 0;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _polling = context.read<PollingCoordinator>();
    _polling.register(
      id: PollingTaskIds.mapSolarMonthly,
      scope: PollingScope.map,
      interval: DashboardPollingIntervals.mapSolarMonthly,
      action: _load,
      runImmediately: true,
    );
    _polling.start(PollingTaskIds.mapSolarMonthly);
  }

  @override
  void didUpdateWidget(covariant _SolarKpiCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.site != widget.site || oldWidget.monthKey != widget.monthKey) {
      // Loi da hien qua _error; chi polling can nhan exception.
      _load().catchError((Object _) {});
    }
  }

  Future<void> _load() async {
    if (!mounted || !widget.isActive) return;

    final version = ++_version;
    final site = widget.site;
    final month = widget.monthKey;

    try {
      final data = await RequestRetry.run(
        (cancelToken) => _api.getMonthly(facId: site, month: month, cancelToken: cancelToken),
        tag: 'solar/monthly $site $month',
        policy: RequestPolicy.solarMonthly,
        gate: RequestGate.overview,
      );
      _cache['$site|$month'] = data;
      if (!mounted || version != _version) return;
      setState(() => _error = false);
    } catch (_) {
      if (!mounted || version != _version) return;
      setState(() => _error = true);
      rethrow;
    }
  }

  @override
  void dispose() {
    _version++;
    _polling.stop(PollingTaskIds.mapSolarMonthly);
    _polling.unregister(PollingTaskIds.mapSolarMonthly);
    super.dispose();
  }

  void _openDetail() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SolarDetailScreen(
          facId: widget.site,
          month: widget.monthKey,
          pollingCoordinator: _polling,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _cache[_key];
    final share = data?.solarSharePercent;

    return _KpiCard(
      selected: false,
      accent: Ucs.solar,
      onTap: _openDetail,
      child: _CardLayout(
        title: _CardTitle(
          icon: Icons.wb_sunny_outlined,
          color: Ucs.solar,
          title: 'Solar MTD',
          trailing: _error && data != null
              ? const Icon(Icons.error_outline_rounded, size: 14, color: Ucs.warn)
              : null,
        ),
        // Donut 40px: cao ngang so hero, khong lam card cao hon.
        value: Row(
          children: [
            Expanded(
              child: _HeroValue(value: formatNumber(data?.solarKwh), unit: 'kWh'),
            ),
            const SizedBox(width: 10),
            SizedBox.square(
              dimension: 40,
              child: CustomPaint(
                painter: _DonutPainter(percent: share ?? 0),
                child: Center(
                  child: Text(
                    share == null ? '—' : '${share.toStringAsFixed(0)}%',
                    style: Ucs.t11(color: Ucs.text, w: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
        footnote: _SolarFootnote(data: data, site: widget.site, monthKey: widget.monthKey),
      ),
    );
  }
}

/// "≈ 1,850 USD saved · CO₂ 1.7 t · 81 trees": tien tiet kiem nho Solar uoc
/// tinh = kWh solar × don gia TB thang cua dien luoi (USD / kWh, cung site).
class _SolarFootnote extends StatelessWidget {
  final SolarDashboardData? data;
  final String site;
  final String monthKey;

  const _SolarFootnote({required this.data, required this.site, required this.monthKey});

  @override
  Widget build(BuildContext context) {
    final elec = summaryOf(
      context.watch<MonthlySummaryStore>().rowsOf(site, monthKey),
      UtilityKind.elec,
    );
    final saved = solarSavingsUsd(solarKwh: data?.solarKwh, elec: elec);
    final rest =
        'CO₂ ${_fixed(data?.todayCo2Ton, 1)} t  ·  '
        '${formatNumber(data?.todayEquivalentTrees)} trees';

    if (saved == null) return _Footnote(rest);

    final price = elec!.usdCost! / elec.value!;

    return Tooltip(
      message: 'Estimate: ${formatNumber(data!.solarKwh)} kWh solar × '
          '${price.toStringAsFixed(3)} USD/kWh (avg grid price this month)'
          '${elec.priceMissing ? ' · some hours have no price' : ''}',
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '≈ ${formatNumber(saved)} USD saved',
              style: Ucs.t13(color: Ucs.solar, w: FontWeight.w600),
            ),
            TextSpan(text: '  ·  $rest', style: Ucs.t13(color: Ucs.muted)),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double percent;

  const _DonutPainter({required this.percent});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 5.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: math.min(size.width, size.height) / 2 - stroke / 2,
    );

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = Ucs.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    final sweep = math.pi * 2 * (percent.clamp(0, 100) / 100);
    if (sweep <= 0) return;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = Ucs.solar
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.percent != percent;
}

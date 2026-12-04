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
import 'utility_limits_store.dart';
import '../../shared/state/list_snapshot.dart';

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

  /// true (man hep): luoi 2x2 thay vi 4 o 1 hang.
  final bool compact;

  const KpiRow({
    super.key,
    required this.isActive,
    required this.site,
    required this.monthKey,
    required this.selected,
    required this.onSelected,
    this.autoProgress,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    // Chi rebuild 4 the KPI khi daily (thang nay / truoc) hoac summary cua
    // site doi - khong phai moi lan minute / hourly cua key khac cap nhat.
    final dailyKeys = [
      SeriesKey.daily(site, monthKey),
      SeriesKey.daily(site, prevMonthKey(monthKey)),
    ];
    context.select<OverviewSeriesStore, ListSnapshot>(
      (s) => s.snapshotOf(dailyKeys),
    );
    context.select<MonthlySummaryStore, ListSnapshot>(
      (s) => s.snapshotOf([(site, monthKey)]),
    );
    final summaries = context.read<MonthlySummaryStore>();
    final series = context.read<OverviewSeriesStore>();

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

    Widget card(UtilityKind kind, Widget child) => _KpiCard(
      selected: selected == kind,
      accent: kind.color,
      progress: selected == kind ? autoProgress : null,
      onTap: () => onSelected(kind),
      child: child,
    );

    final tiles = <Widget>[
      card(
        UtilityKind.elec,
        _ElectricityBody(
          item: summaryOf(rows, UtilityKind.elec),
          cmp: elecCmp,
          loading: loading,
          monthKey: monthKey,
        ),
      ),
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
      _SolarKpiCard(isActive: isActive, site: site, monthKey: monthKey),
    ];

    Widget rowOf(List<Widget> items) => SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) const SizedBox(width: Ucs.gapLg),
            Expanded(child: item),
          ],
        ],
      ),
    );

    // Man hep (tablet): 4 o 1 hang qua chat -> luoi 2x2.
    if (!compact) return rowOf(tiles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rowOf(tiles.sublist(0, 2)),
        const SizedBox(height: Ucs.gap),
        rowOf(tiles.sublist(2)),
      ],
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
            // Vach mau loai tren dinh: CHI o dang chon (dang hien tren ban
            // do), cac o khac de vien trung tinh.
            if (selected)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 2,
                child: ColoredBox(color: accent),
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
              style: Ucs.t11(
                color: Ucs.muted,
                w: FontWeight.w600,
              ).copyWith(letterSpacing: 0.8),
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

  /// Hinh minh hoa ben phai khoi so (nhiet ke, dong ho...), cao bang khoi so.
  final Widget? visual;

  /// Dang tai lan dau (chua co so): khoi so -> skeleton shimmer, cross-fade
  /// sang so that khi co data.
  final bool loading;

  /// So khoi skeleton tren dong hero (dien: kWh + USD = 2).
  final int heroBlocks;

  const _CardLayout({
    required this.title,
    required this.value,
    required this.footnote,
    this.visual,
    this.loading = false,
    this.heroBlocks = 1,
  });

  static Widget _skeleton(int heroBlocks) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < heroBlocks; i++) ...[
            if (i > 0) const SizedBox(width: 20),
            UcsSkeleton(width: i == 0 ? 150 : 110, height: 34, radius: 8),
          ],
        ],
      ),
      const SizedBox(height: 10),
      const UcsSkeleton(width: 200, height: 12, radius: 4),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final numbers = LayoutBuilder(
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
              children: [
                UcsLoadSwitcher(
                  loading: loading,
                  skeleton: _skeleton(heroBlocks),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [value, const SizedBox(height: 6), footnote],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final v = visual;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        const SizedBox(height: 4),
        Expanded(
          child: v == null
              ? numbers
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: numbers),
                    const SizedBox(width: 12),
                    v,
                  ],
                ),
        ),
      ],
    );
  }
}

class _HeroValue extends StatelessWidget {
  final String value;
  final String unit;

  /// Mau so: trang thai (gan / vuot nguong), mac dinh chu chinh.
  final Color? color;

  /// Mau don vi = mau loai (nhan dien nhe, khong lam so kem tuong phan).
  final Color? unitColor;

  const _HeroValue({
    required this.value,
    required this.unit,
    this.color,
    this.unitColor,
  });

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          UcsFadeText(value, style: Ucs.t36(color: color ?? Ucs.text)),
          const SizedBox(width: 8),
          Text(
            unit,
            style: Ucs.t13(color: unitColor ?? Ucs.muted, w: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Dong phu duoi so hero. Chu = xam (muted), SO = trang dam -> mat bat
/// ngay vao gia tri, nhan chi la ngu canh ("min 24.8 · max 39.3").
class _Footnote extends StatelessWidget {
  final String text;

  const _Footnote(this.text);

  /// Chi nhan manh SO LIEU (89,803 / 24.8 / 432), khong nhan manh so ngay
  /// trong "Dec 1–2".
  static final _number = RegExp(
    r'[−-]?\d{1,3}(?:,\d{3})+(?:\.\d+)?|[−-]?\d+\.\d+|\d{3,}',
  );

  static List<InlineSpan> spans(String text) {
    final label = Ucs.t13(color: Ucs.muted);
    final value = Ucs.t13(color: Ucs.text, w: FontWeight.w600);
    final out = <InlineSpan>[];
    var i = 0;
    for (final m in _number.allMatches(text)) {
      if (m.start > i) {
        out.add(TextSpan(text: text.substring(i, m.start), style: label));
      }
      out.add(TextSpan(text: m.group(0), style: value));
      i = m.end;
    }
    if (i < text.length) {
      out.add(TextSpan(text: text.substring(i), style: label));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(children: spans(text)),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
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

  /// Co so cung ky: ghi RO CA 2 VE de khop voi pill %:
  /// "Dec 1–2: 86,750 vs Nov 1–2: 89,803 kWh". So hero (MTD) con gom ca hom
  /// nay dang chay do nen khong dung de so sanh truc tiep.
  /// Chua co (vd ngay 1): tong thang truoc "Nov total 8,286 kWh · 552 USD".
  String _footnote() {
    final prevName = monthNameShort(prevMonthKey(monthKey));
    final c = cmp;
    if (c != null) {
      final curName = monthNameShort(monthKey);
      final range = c.days == 1 ? '1' : '1–${c.days}';
      return '$curName $range: ${formatNumber(c.current)}'
          '  vs  $prevName $range: ${formatNumber(c.previous)} kWh';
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
      loading: loading && kwh == null,
      heroBlocks: 2,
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
            UcsFadeText(
              kwh == null ? placeholder : formatNumber(kwh),
              style: Ucs.t36(),
            ),
            const SizedBox(width: 6),
            Text(
              'kWh',
              style: Ucs.t13(color: UtilityKind.elec.color, w: FontWeight.w600),
            ),
            const SizedBox(width: 20),
            UcsMoney(
              builder: (c) => UcsFadeText(
                usd == null ? placeholder : formatNumber(usd),
                style: Ucs.t36(color: c),
              ),
            ),
            const SizedBox(width: 6),
            Text('USD', style: Ucs.t13(color: Ucs.muted)),
            if (item?.priceMissing == true) ...[
              const SizedBox(width: 4),
              const Tooltip(
                message: 'Some hours have no price table — cost is partial',
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 13,
                  color: Ucs.warn,
                ),
              ),
            ],
          ],
        ),
      ),
      footnote: Tooltip(
        message: cmp == null
            ? 'Previous month total'
            : 'Change % compares the same completed days of both months '
                  '(today is excluded because it is still running).',
        child: _Footnote(_footnote()),
      ),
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
    UtilityLimitsStore.watchOf(context);
    final digits = kind == UtilityKind.air ? 2 : 1;
    final avg = item?.avgValue;
    final water = kind == UtilityKind.water;

    // Hinh minh hoa ben phai: nuoc = nhiet ke, khi = dong ho ap suat.
    final visual = water
        ? _Thermometer(avg: avg, min: item?.minValue, max: item?.maxValue)
        : _PressureGauge(avg: avg, min: item?.minValue, max: item?.maxValue);

    return _CardLayout(
      loading: loading && avg == null,
      title: _CardTitle(
        icon: kind.icon,
        color: kind.color,
        title: '${kind.label} avg',
        // Nhiet do nuoc tang = xau; ap suat khi: trung tinh.
        trailing: UcsDeltaPill(
          percent: cmp?.percent,
          upIsBad: water ? true : null,
        ),
      ),
      visual: visual,
      value: _HeroValue(
        value: avg == null ? (loading ? '…' : '—') : _fixed(avg, digits),
        unit: kind.unit,
        color: UtilityLimits.valueColor(kind, avg),
        unitColor: kind.color,
      ),
      footnote: _Footnote(
        'min ${_fixed(item?.minValue, digits)}  ·  max ${_fixed(item?.maxValue, digits)}',
      ),
    );
  }
}

// ============================================================
// NHIET KE (nuoc)
// ============================================================

/// Nhiet ke dung, thang 20–40 °C:
/// - Ong kinh: nen = gradient vung (xanh -> cam -> do) rat mo -> doc duoc
///   "vung nao la xau" ngay ca khi chua co so.
/// - Chat long: cung gradient, dam, dang len toi nhiet do TB.
/// - Nguong 31 °C: vach do net dut + nhan "31°".
/// - Min / max thang: 2 tam giac nho ben trai ong.
class _Thermometer extends StatelessWidget {
  final double? avg;
  final double? min;
  final double? max;

  const _Thermometer({required this.avg, required this.min, required this.max});

  @override
  Widget build(BuildContext context) {
    UtilityLimitsStore.watchOf(context);
    return Tooltip(
      message:
          'Avg ${_fixed(avg, 1)} °C · min ${_fixed(min, 1)} · max ${_fixed(max, 1)}'
          ' · limit ${UtilityLimits.text(UtilityLimits.waterTemp)} °C',
      child: SizedBox(
        width: 64,
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            begin: _ThermometerPainter.lo,
            end: avg ?? _ThermometerPainter.lo,
          ),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(
            painter: _ThermometerPainter(
              avg: avg == null ? null : v,
              min: min,
              max: max,
              label: Ucs.t11(),
              limitsVersion: UtilityLimits.version,
            ),
          ),
        ),
      ),
    );
  }
}

class _ThermometerPainter extends CustomPainter {
  static const double lo = 20;
  static const double hi = 40;

  final double? avg;
  final double? min;
  final double? max;
  final TextStyle label;

  /// UtilityLimits.version: nguong doi -> ve lai.
  final int limitsVersion;

  const _ThermometerPainter({
    required this.avg,
    required this.min,
    required this.max,
    required this.label,
    required this.limitsVersion,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const tubeW = 12.0;
    const bulbR = 11.0;
    final cx = size.width / 2 - 4;
    final bulbC = Offset(cx, size.height - bulbR - 1);
    const top = 3.0;
    final bottom = bulbC.dy - bulbR + 3;
    final h = bottom - top;

    double yOf(double v) => bottom - ((v - lo) / (hi - lo)).clamp(0.0, 1.0) * h;

    final limitY = yOf(UtilityLimits.waterTemp);
    final nearY = yOf(UtilityLimits.waterTemp - UtilityLimits.waterNearBand);

    // Gradient vung theo chieu doc (dung chung cho nen + chat long).
    Shader zone(double alpha) => LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [
        Ucs.water.withValues(alpha: alpha),
        Ucs.water.withValues(alpha: alpha),
        Ucs.warn.withValues(alpha: alpha),
        Ucs.limit.withValues(alpha: alpha),
      ],
      stops: [
        0,
        ((size.height - nearY) / size.height).clamp(0.0, 1.0),
        ((size.height - limitY) / size.height).clamp(0.0, 1.0),
        1,
      ],
    ).createShader(Offset.zero & size);

    final tubeRect = Rect.fromLTRB(
      cx - tubeW / 2,
      top,
      cx + tubeW / 2,
      bulbC.dy,
    );
    final tube = RRect.fromRectAndRadius(
      tubeRect,
      const Radius.circular(tubeW / 2),
    );

    // Vo kinh: nen toi + vien mảnh.
    final glass = Path()
      ..addRRect(tube)
      ..addOval(Rect.fromCircle(center: bulbC, radius: bulbR));
    canvas.drawPath(glass, Paint()..color = const Color(0xFF0F141A));
    canvas.drawPath(
      glass,
      Paint()
        ..color = Ucs.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Nen vung mo trong ong.
    final inner = RRect.fromRectAndRadius(
      tubeRect.deflate(3),
      const Radius.circular(3),
    );
    canvas.drawRRect(inner, Paint()..shader = zone(.16));

    // Chat long.
    final a = avg;
    final liquid = Paint()..shader = zone(1);
    canvas.drawCircle(bulbC, bulbR - 3, liquid);
    if (a != null && a.isFinite) {
      final y = yOf(a);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(inner.left, y, inner.right, bulbC.dy),
          const Radius.circular(3),
        ),
        liquid,
      );
    }
    // Phan quang kinh.
    canvas.drawLine(
      Offset(cx - tubeW / 2 + 3.5, top + 6),
      Offset(cx - tubeW / 2 + 3.5, bulbC.dy - 8),
      Paint()
        ..color = Colors.white.withValues(alpha: .10)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );

    // Nguong: net dut do cat ngang + nhan.
    final dash = Paint()
      ..color = Ucs.limit
      ..strokeWidth = 1.5;
    for (var x = cx - tubeW / 2 - 4; x < cx + tubeW / 2 + 4; x += 4) {
      canvas.drawLine(Offset(x, limitY), Offset(x + 2.5, limitY), dash);
    }
    _text(
      canvas,
      '${UtilityLimits.text(UtilityLimits.waterTemp)}°',
      Offset(cx + tubeW / 2 + 6, limitY),
      label.copyWith(color: Ucs.limit, fontWeight: FontWeight.w700),
    );

    // Min / max: tam giac nho ben trai, chi vao ong.
    void marker(double v) {
      final y = yOf(v);
      final x = cx - tubeW / 2 - 3;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..lineTo(x - 5, y - 3.5)
          ..lineTo(x - 5, y + 3.5)
          ..close(),
        Paint()..color = Ucs.muted.withValues(alpha: .8),
      );
    }

    final mn = min, mx = max;
    if (mn != null && mn.isFinite) marker(mn);
    if (mx != null && mx.isFinite) marker(mx);
  }

  @override
  bool shouldRepaint(covariant _ThermometerPainter old) =>
      old.avg != avg ||
      old.min != min ||
      old.max != max ||
      old.limitsVersion != limitsVersion;
}

/// Ve chu canh giua theo truc doc tai [at] (canh trai).
void _text(
  Canvas canvas,
  String s,
  Offset at,
  TextStyle style, {
  bool alignRight = false,
}) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(
    canvas,
    Offset(alignRight ? at.dx - tp.width : at.dx, at.dy - tp.height / 2),
  );
}

// ============================================================
// DONG HO AP SUAT (khi)
// ============================================================

/// Dong ho 240° thang 3–8 kg/cm²:
/// - Cung nen mảnh + cung tien do (gradient tim) tu 3 den gia tri TB.
/// - Cham sang o dau cung = vi tri TB (thay kim - gon, hien dai hon).
/// - Vach do = nguong 5; 2 vach nho = min / max thang.
class _PressureGauge extends StatelessWidget {
  final double? avg;
  final double? min;
  final double? max;

  const _PressureGauge({
    required this.avg,
    required this.min,
    required this.max,
  });

  @override
  Widget build(BuildContext context) {
    UtilityLimitsStore.watchOf(context);
    return Tooltip(
      message:
          'Avg ${_fixed(avg, 2)} kg/cm² · min ${_fixed(min, 2)} · max ${_fixed(max, 2)}'
          ' · limit ${UtilityLimits.text(UtilityLimits.now(UtilityKind.air))}',
      child: AspectRatio(
        aspectRatio: 1.15,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: _GaugePainter.lo, end: avg ?? _GaugePainter.lo),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(
            painter: _GaugePainter(
              avg: avg == null ? null : v,
              min: min,
              max: max,
              label: Ucs.t11(),
              limitsVersion: UtilityLimits.version,
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  static const double lo = 3;
  static const double hi = 8;

  /// Cung 240°, mo phia duoi.
  static const double _start = math.pi * 5 / 6;
  static const double _sweep = math.pi * 4 / 3;

  final double? avg;
  final double? min;
  final double? max;
  final TextStyle label;

  /// UtilityLimits.version: nguong doi -> ve lai.
  final int limitsVersion;

  const _GaugePainter({
    required this.avg,
    required this.min,
    required this.max,
    required this.label,
    required this.limitsVersion,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final r = math.min(size.width, size.height * 1.15) / 2 - stroke;
    final c = Offset(size.width / 2, size.height / 2 + 2);
    final rect = Rect.fromCircle(center: c, radius: r);

    double angleOf(double v) =>
        _start + ((v - lo) / (hi - lo)).clamp(0.0, 1.0) * _sweep;
    Offset at(double angle, double radius) =>
        c + Offset(math.cos(angle), math.sin(angle)) * radius;

    Paint arc(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;

    // Nen cung.
    canvas.drawArc(
      rect,
      _start,
      _sweep,
      false,
      arc(stroke)..color = Ucs.border,
    );

    // Tien do 3 -> TB.
    final v = avg;
    if (v != null && v.isFinite) {
      final end = angleOf(v);
      canvas.drawArc(
        rect,
        _start,
        end - _start,
        false,
        arc(stroke)
          ..shader = SweepGradient(
            startAngle: _start,
            endAngle: _start + _sweep,
            colors: [Ucs.air.withValues(alpha: .35), Ucs.air],
            tileMode: TileMode.clamp,
          ).createShader(rect),
      );

      // Cham dau cung + quang sang.
      final p = at(end, r);
      canvas.drawCircle(
        p,
        7,
        Paint()
          ..color = Ucs.air.withValues(alpha: .35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 3, Paint()..color = Ucs.air);
    }

    // Min / max: vach mảnh phia ngoai cung.
    final tick = Paint()
      ..color = Ucs.muted.withValues(alpha: .8)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final m in [min, max]) {
      if (m == null || !m.isFinite) continue;
      final a = angleOf(m);
      canvas.drawLine(
        at(a, r + stroke / 2 + 1),
        at(a, r + stroke / 2 + 5),
        tick,
      );
    }

    // Nguong: vach do cat ngang cung.
    final limit = UtilityLimits.now(UtilityKind.air);
    if (limit != null) {
      final a = angleOf(limit);
      canvas.drawLine(
        at(a, r - stroke / 2 - 2),
        at(a, r + stroke / 2 + 2),
        Paint()
          ..color = Ucs.limit
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    // Nhan 2 dau + don vi o giua day.
    _text(
      canvas,
      lo.toStringAsFixed(0),
      at(_start, r) + const Offset(-2, 9),
      label,
    );
    _text(
      canvas,
      hi.toStringAsFixed(0),
      at(_start + _sweep, r) + const Offset(2, 9),
      label,
      alignRight: true,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.avg != avg ||
      old.min != min ||
      old.max != max ||
      old.limitsVersion != limitsVersion;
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
  /// Id polling theo instance (xem PollingTaskIds.solarMonthly).
  late final String _pollTaskId = PollingTaskIds.solarMonthly(this);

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
      id: _pollTaskId,
      scope: PollingScope.map,
      interval: DashboardPollingIntervals.mapSolarMonthly,
      action: _load,
      runImmediately: true,
    );
    _polling.start(_pollTaskId);
  }

  @override
  void didUpdateWidget(covariant _SolarKpiCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.site != widget.site ||
        oldWidget.monthKey != widget.monthKey) {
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
        (cancelToken) => _api.getMonthly(
          facId: site,
          month: month,
          cancelToken: cancelToken,
        ),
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
    _polling.stop(_pollTaskId);
    _polling.unregister(_pollTaskId);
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
        // Lan dau chua co data (va chua loi) -> skeleton.
        loading: data == null && !_error,
        title: _CardTitle(
          icon: Icons.wb_sunny_outlined,
          color: Ucs.solar,
          title: 'Solar MTD',
          trailing: _error && data != null
              ? const Icon(
                  Icons.error_outline_rounded,
                  size: 14,
                  color: Ucs.warn,
                )
              : null,
        ),
        // Vong "mat troi" ben phai: % solar tren tong tieu thu, gradient
        // emerald -> lime (cung gradient voi cot Solar / bang xep hang).
        visual: Tooltip(
          message: 'Solar share of total usage this month',
          child: AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(
              painter: _DonutPainter(percent: share ?? 0),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      share == null ? '—' : '${share.toStringAsFixed(0)}%',
                      style: Ucs.t15(color: Ucs.solar),
                    ),
                    Text('solar', style: Ucs.t11()),
                  ],
                ),
              ),
            ),
          ),
        ),
        value: _HeroValue(
          value: formatNumber(data?.solarKwh),
          unit: 'kWh',
          unitColor: Ucs.solar,
        ),
        footnote: _SolarFootnote(
          data: data,
          site: widget.site,
          monthKey: widget.monthKey,
        ),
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

  const _SolarFootnote({
    required this.data,
    required this.site,
    required this.monthKey,
  });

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
      message:
          'Estimate: ${formatNumber(data!.solarKwh)} kWh solar × '
          '${price.toStringAsFixed(3)} USD/kWh (avg grid price this month)'
          '${elec.priceMissing ? ' · some hours have no price' : ''}',
      // Tien tiet kiem la diem nhan: icon la xanh + so trang dam (khong to
      // ca cum chu mau neon - kho doc, kem chuyen nghiep).
      child: Text.rich(
        TextSpan(
          children: [
            const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.only(right: 5),
                child: Icon(Icons.savings_outlined, size: 14, color: Ucs.solar),
              ),
            ),
            TextSpan(
              text: formatNumber(saved),
              style: Ucs.t13(w: FontWeight.w700),
            ),
            TextSpan(
              text: ' USD saved',
              style: Ucs.t13(color: Ucs.muted),
            ),
            TextSpan(
              text: '   ·   ',
              style: Ucs.t13(color: Ucs.border),
            ),
            ..._Footnote.spans(rest),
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
    const stroke = 6.0;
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
        // Gradient chay theo cung (bat dau o dinh -pi/2).
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: sweep,
          colors: Ucs.solarGradient,
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.percent != percent;
}

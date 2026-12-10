import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../shared/holiday/vn_holiday.dart';
import '../shared/network/request_retry.dart';
import 'main_layout/executive_summary_strip.dart';
import 'main_layout/factory_map_panel.dart';
import 'main_layout/kpi_row.dart';
import 'main_layout/main_header.dart';
import 'main_layout/overview_metrics.dart';
import 'main_layout/overview_series_store.dart';
import 'main_layout/today_card.dart';
import 'main_layout/trend_card.dart';
import 'main_layout/ucs_tokens.dart';
import 'providers/monthly_summary_store.dart';

/// Man MAIN (Utility Control System), vua 1440×820 khong cuon:
///
/// header | KPI x4 | [ban do (flex 3) | trend + system health (flex 2)]
///
/// Nguon state duy nhat: [_utility] (elec | water | air), [_factory]
/// (A | B | C, mac dinh B), [_range] (minutely | hourly | daily). Ban do va
/// trend cung doc [_utility]. [_site] (header) la pham vi KPI + trend dien /
/// khi.
class UtilityDashboardOverview extends StatefulWidget {
  final bool isActive;
  final String mainImageUrl;
  final String nightImageUrl;

  /// O NG register / badge -> tab ALARMS.
  final VoidCallback onOpenAlarms;

  const UtilityDashboardOverview({
    super.key,
    required this.isActive,
    required this.mainImageUrl,
    required this.nightImageUrl,
    required this.onOpenAlarms,
  });

  @override
  State<UtilityDashboardOverview> createState() =>
      _UtilityDashboardOverviewState();
}

class _UtilityDashboardOverviewState extends State<UtilityDashboardOverview>
    with SingleTickerProviderStateMixin {
  /// TV treo tuong: tu chuyen Electricity -> Water -> Air. Dien la trong tam
  /// nen dung lau hon nuoc / khi nen.
  static const Duration _rotateElec = Duration(minutes: 1);
  static const Duration _rotateOther = Duration(seconds: 20);

  static Duration _rotateFor(UtilityKind kind) =>
      kind == UtilityKind.elec ? _rotateElec : _rotateOther;

  /// Co nguoi cham / bam: dung tu chuyen, chay lai sau khoang nay.
  static const Duration _resumeAfter = Duration(seconds: 60);

  late final AnimationController _rotation =
      AnimationController(vsync: this, duration: _rotateFor(_utility))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _rotateNext();
        });

  bool _autoPaused = false;
  Timer? _resumeTimer;

  String _site = SiteOption.kvh.facId;
  DateTime _month = _currentMonth();
  bool _followCurrentMonth = true;

  UtilityKind _utility = UtilityKind.elec;
  /// null = KVH (mac dinh): 3 khung nhu nhau, dock hien so toan khu.
  FactoryId? _factory;
  /// Mac dinh Daily: cung nhip "theo thang" voi KPI / ban do / dock.
  TrendRange _range = TrendRange.daily;

  /// Pham vi trend: nha may dang chon tren ban do, chua chon thi site header.
  String get _trendScope => _factory?.facId ?? _site;

  final ValueNotifier<WeatherSnapshot> _weather = ValueNotifier(
    (weather: null, unavailable: false),
  );

  Timer? _monthWatcher;

  /// Ngay le hom nay (Noel, Tet...): trang tri header / ban do / mascot.
  /// Cap nhat cung nhip [_monthWatcher] (qua nua dem tu doi).
  VnHoliday? _holiday = VnHolidayCalendar.current();

  late final OverviewSeriesStore _series;
  late final MonthlySummaryStore _summaries;

  /// Key monthly-summary dang watch (facId|month).
  Set<(String, String)> _summaryKeys = const {};
  // Bo key monthly-summary da goi get (null = chua / vua inactive).
  String? _summaryGetSig;

  static DateTime _currentMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  String get _monthKey => monthKeyOf(_month);

  // ============================================================
  // LIFECYCLE
  // ============================================================

  @override
  void initState() {
    super.initState();

    _series = context.read<OverviewSeriesStore>();
    _summaries = context.read<MonthlySummaryStore>();

    _monthWatcher = Timer.periodic(const Duration(minutes: 1), (_) {
      _followMonth();
      _followHoliday();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _series.setActive(widget.isActive);
      _syncData();
      _syncRotation();
    });
  }

  @override
  void didUpdateWidget(covariant UtilityDashboardOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _series.setActive(widget.isActive);
      if (widget.isActive) _syncData();
      _syncRotation();
    }
  }

  @override
  void dispose() {
    _rotation.dispose();
    _resumeTimer?.cancel();
    _monthWatcher?.cancel();
    for (final (fac, month) in _summaryKeys) {
      _summaries.unwatch(fac, month);
    }
    _weather.dispose();
    super.dispose();
  }

  /// Dang xem thang hien tai: sang thang moi thi tu chuyen.
  void _followMonth() {
    if (!mounted || !_followCurrentMonth) return;
    final current = _currentMonth();
    if (current == _month) return;
    _update(() => _month = current);
  }

  void _followHoliday() {
    if (!mounted) return;
    final holiday = VnHolidayCalendar.current();
    if (holiday != _holiday) setState(() => _holiday = holiday);
  }

  // ============================================================
  // AUTO ROTATION (TV)
  // ============================================================

  /// Chay khi tab MAIN dang hien va khong bi tam dung.
  void _syncRotation() {
    if (widget.isActive && !_autoPaused) {
      if (!_rotation.isAnimating) {
        _rotation
          ..duration = _rotateFor(_utility)
          ..forward(from: 0);
      }
    } else {
      _rotation.stop();
    }
  }

  void _rotateNext() {
    if (!mounted || !widget.isActive || _autoPaused) return;
    const order = UtilityKind.values;
    _update(() => _utility = order[(order.indexOf(_utility) + 1) % order.length]);
    _rotation
      ..duration = _rotateFor(_utility)
      ..forward(from: 0);
  }

  /// Moi lan cham / bam: dung tu chuyen, [_resumeAfter] sau khong thao tac
  /// thi chay lai.
  void _onUserInteraction() {
    _resumeTimer?.cancel();
    _resumeTimer = Timer(_resumeAfter, () {
      if (!mounted) return;
      setState(() => _autoPaused = false);
      _syncRotation();
    });

    if (_autoPaused) return;
    setState(() => _autoPaused = true);
    _rotation
      ..stop()
      ..value = 0;
  }

  // ============================================================
  // DATA
  // ============================================================

  void _update(VoidCallback change) {
    setState(change);
    _syncData();
  }

  /// Khai bao du lieu man hinh dang can (store cache + dedupe, polling map
  /// lam moi key dang xem).
  void _syncData() {
    final month = _monthKey;
    final prev = prevMonthKey(month);

    // ---- energy-daily / minute / hourly ----
    final keys = <SeriesKey>{
      // KPI ?%: cung so ngay thang truoc.
      SeriesKey.daily(_site, month),
      SeriesKey.daily(_site, prev),
      // Dock: water / air now; chip nuoc / khi.
      const SeriesKey.minute('KVH'),
      if (_utility == UtilityKind.elec)
        for (final f in FactoryId.values) ...[
          SeriesKey.daily(f.facId, month),
          SeriesKey.daily(f.facId, prev),
        ],
      ...trendKeys(utility: _utility, range: _range, site: _trendScope, monthKey: month),
      if (showTodayCard(_utility, _range))
        ...todayKeys(utility: _utility, site: _trendScope),
    };
    _series.require(keys);

    // ---- monthly-summary: site (KPI), KVH (ty trong), 3 fac (chip + dock) ----
    final summaryKeys = <(String, String)>{
      for (final fac in {_site, 'KVH', for (final f in FactoryId.values) f.facId})
        (fac, month),
    };
    for (final key in _summaryKeys.difference(summaryKeys)) {
      _summaries.unwatch(key.$1, key.$2);
    }
    for (final key in summaryKeys.difference(_summaryKeys)) {
      _summaries.watch(key.$1, key.$2);
    }
    _summaryKeys = summaryKeys;

    if (!widget.isActive) {
      _summaryGetSig = null;
      return;
    }
    // Monthly-summary chi phu thuoc site / thang (khong theo utility dang
    // xoay): moi 20s xoay KPI khong goi lai 5 request (polling
    // mapMonthlySummary lo lam moi). Goi lai khi key doi hoac vua active.
    final sig = summaryKeys.map((k) => '${k.$1}|${k.$2}').join(',');
    if (sig == _summaryGetSig) return;
    _summaryGetSig = sig;
    for (final (fac, m) in summaryKeys) {
      unawaited(
        _summaries.get(
          fac,
          m,
          maxAge: MonthlySummaryStore.revalidateAfter,
          priority: fac == _site ? RequestPriority.high : RequestPriority.normal,
        ),
      );
    }
  }

  // ============================================================
  // EVENTS
  // ============================================================

  void _selectSite(String site) {
    if (site == _site) return;
    _update(() {
      _site = site;
      // Chon FAC tren header -> ban do chon cung toa nha; KVH -> bo chon.
      _factory = FactoryId.tryParse(site);
    });
  }

  void _selectMonth(DateTime m) {
    final month = DateTime(m.year, m.month, 1);
    _update(() {
      _month = month;
      _followCurrentMonth = month == _currentMonth();
    });
  }

  void _selectUtility(UtilityKind kind) {
    if (kind == _utility) return;
    _update(() => _utility = kind);
  }

  void _selectRange(TrendRange range) {
    if (range == _range) return;
    _update(() => _range = range);
  }

  /// Bam toa nha: chon; bam lai toa dang chon: bo chon (ve KVH, tru khi
  /// header dang loc dung FAC do).
  void _selectFactory(FactoryId id) {
    // _update: trend doi pham vi theo toa nha -> can tai key moi.
    _update(() {
      _factory = id == _factory && _site == SiteOption.kvh.facId ? null : id;
    });
  }

  /// TODO(assistant): chua co tro ly trong app; nut mascot mo hop thoai
  /// placeholder, thay bang man hinh tro ly khi co.
  void _openAssistant() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Ucs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Ucs.radiusCard),
          side: const BorderSide(color: Ucs.border),
        ),
        title: Text('Assistant', style: Ucs.t18()),
        content: Text(
          'The utility assistant is not available yet.',
          style: Ucs.t13(color: Ucs.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Close', style: Ucs.t13()),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  /// Duoi chieu rong nay (tablet): ban do va trend xep chong, trang cuon.
  static const double _stackBelow = 1100;

  @override
  Widget build(BuildContext context) {
    final month = _monthKey;

    final map = FactoryMapPanel(
      isActive: widget.isActive,
      mainImageUrl: widget.mainImageUrl,
      nightImageUrl: widget.nightImageUrl,
      monthKey: month,
      utility: _utility,
      selectedFactory: _factory,
      onFactorySelected: _selectFactory,
      onWeatherChanged: (weather, unavailable) =>
          _weather.value = (weather: weather, unavailable: unavailable),
      onOpenAssistant: _openAssistant,
      onOpenAlarms: widget.onOpenAlarms,
      holiday: _holiday,
    );
    final trend = TrendCard(
      utility: _utility,
      range: _range,
      onRangeChanged: _selectRange,
      site: _trendScope,
      monthKey: month,
      selectedFactory: _factory,
    );
    // TODAY: bo sung cho trend (dien theo gio / nuoc-khi theo nha may), an khi
    // trend da la dien Hourly.
    final today = showTodayCard(_utility, _range)
        ? TodayCard(utility: _utility, site: _trendScope, selectedFactory: _factory)
        : null;

    List<Widget> top({required bool compact}) => [
      MainHeader(
        isActive: widget.isActive,
        site: _site,
        onSiteChanged: _selectSite,
        month: _month,
        onMonthChanged: _selectMonth,
        weather: _weather,
        holiday: _holiday,
      ),
      const SizedBox(height: 10),
      ExecutiveSummaryStrip(
        site: _site,
        monthKey: month,
        onOpenAlarms: widget.onOpenAlarms,
      ),
      const SizedBox(height: 10),
      KpiRow(
        isActive: widget.isActive,
        site: _site,
        monthKey: month,
        selected: _utility,
        onSelected: _selectUtility,
        autoProgress: _autoPaused ? null : _rotation,
        compact: compact,
      ),
      const SizedBox(height: Ucs.gapLg),
    ];

    return Listener(
      // Bat moi cham / bam (ke ca trong dialog con) de tam dung tu chuyen.
      onPointerDown: (_) => _onUserInteraction(),
      child: ColoredBox(
        color: Ucs.bg,
        child: LayoutBuilder(
          builder: (context, box) {
            // ---- Tablet: xep chong, cuon doc ----
            if (box.maxWidth < _stackBelow) {
              final w = box.maxWidth - 32;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...top(compact: true),
                    // Ban do ty le ~16:10, gioi han de con thay trend.
                    SizedBox(height: (w * .62).clamp(420.0, 620.0), child: map),
                    const SizedBox(height: Ucs.gapLg),
                    SizedBox(height: 420, child: trend),
                    if (today != null) ...[
                      const SizedBox(height: Ucs.gap),
                      today,
                    ],
                  ],
                ),
              );
            }

            // ---- Desktop / TV: 1 trang khong cuon ----
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...top(compact: false),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 3, child: map),
                        const SizedBox(width: Ucs.gapLg),
                        // System health (Facility / Box / Register / NG) da bo
                        // khoi MAIN: NG nam o dong canh bao + badge thanh ben;
                        // trend duoc toan bo chieu cao.
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: trend),
                              if (today != null) ...[
                                const SizedBox(height: Ucs.gap),
                                today,
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

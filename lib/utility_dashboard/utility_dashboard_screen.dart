import 'dart:async';

import 'package:dio/dio.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_all_factory_chart/utility_chart_screen.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_all_factory_chart/api/utility_chart_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/api/api_signal_history_repository.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/api/signal_history_repository.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/api/utility_latest_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/providers/latest_provider.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/utility_catalog_tabs_screen.dart';
import 'package:factory_utility_visualization/utility_dashboard/signal_health/api/signal_health_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/signal_health/controllers/signal_health_matrix_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/signal_health/screens/signal_health_matrix_screen.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/api/utility_dashboard_overview_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/providers/utility_daily_dashboard_provider.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/providers/utility_hourly_dashboard_provider.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/providers/utility_minute_dashboard_provider.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/providers/monthly_summary_store.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/providers/utility_monthly_summary_provider.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/navigation/fade_indexed_stack.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/navigation/utility_icon_sidebar.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/main_layout/overview_series_store.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/main_layout/ucs_tokens.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/main_layout/utility_limits_store.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/polling/dashboard_polling_intervals.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/polling/polling_coordinator.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/polling/polling_scope.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/polling/polling_task_ids.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_setting/utility_dashboard_setting_screens/utility_setting_screen.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_setting/channel/api/utility_scada_channel_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_setting/para/api/utility_para_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_setting/scada/api/utility_scada_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../utility_api/api_config.dart';
import '../utility_api/dio_client.dart';
import 'utility_dashboard_fac_details/api/utility_facade_service.dart';
import 'monitoring/electric_report/electric_report_screen.dart';
import 'monitoring/electric_consumption/api/electric_consumption_api.dart';
import 'monitoring/electric_consumption/controller/electric_consumption_controller.dart';
import 'monitoring/electric_consumption/electric_consumption_screen.dart';
import 'monitoring/electricity/api/power_usage_api.dart';
import 'monitoring/electricity/controller/power_usage_controller.dart';
import 'monitoring/electricity/electricity_screen.dart';
import 'monitoring/monitoring_screen.dart';
import 'shared/visibility/app_visibility.dart';
import 'utility_all_factory_chart/tabs/utility_chart_view.dart';
import 'utility_all_factory_chart/controllers/utility_chart_catalog_controller.dart';
import 'utility_all_factory_chart/controllers/utility_chart_controller.dart';
import 'utility_all_factory_chart/controllers/utility_daily_chart_controller.dart';
import 'utility_all_factory_chart/controllers/utility_hourly_chart_controller.dart';
import 'utility_all_factory_chart/controllers/utility_minute_chart_controller.dart';
import 'utility_dashboard_overview/utility_dashboard_overview.dart';
import 'water_check/api/water_check_api.dart';
import 'water_check/controllers/water_check_controller.dart';
import 'water_check/water_check_screen.dart';
import 'water_check/water_fullscreen.dart';
import 'water_check/widgets/water_signal_chart_dialog.dart';

class UtilityDashboardScreen extends StatefulWidget {
  const UtilityDashboardScreen({super.key});

  @override
  State<UtilityDashboardScreen> createState() => _UtilityDashboardScreenState();
}

class _UtilityDashboardScreenState extends State<UtilityDashboardScreen>
    with SingleTickerProviderStateMixin, RouteAware {
  static const int _tabCount = 6;

  static const int _mapTab = 0;
  static const int _chartsTab = 1;
  static const int _waterCheckTab = 2;
  static const int _scadaTableTab = 3;
  static const int _alarmsTab = 4;
  static const int _settingTab = 5;

  /// Icon + tooltip theo thu tu tab; ALARMS co badge NG register.
  static const List<(IconData, String)> _tabs = [
    (Icons.map_outlined, 'Main'),
    (Icons.show_chart, 'Charts'),
    (Icons.monitor_outlined, 'Monitoring'),
    (Icons.table_view_outlined, 'SCADA table'),
    (Icons.notifications_none_rounded, 'Alarms'),
    (Icons.settings_outlined, 'Setting'),
  ];

  final String mainImageUrl = 'assets/images/SPC2_AM.png';
  final String nightImageUrl = 'assets/images/SPC2_AM_night.png';

  late final Dio dio;

  late final UtilityChartApi chartApi;
  late final UtilityLatestApi latestApi;
  late final UtilityDashboardOverviewApi overviewApi;
  late final SignalHealthApi signalHealthApi;
  late final UtilityFacadeService facade;

  late final UtilityScadaChannelApi scadaChannelApi;
  late final UtilityScadaApi scadaApi;
  late final UtilityParaApi paraApi;

  /// Lich su signal dung chung (cache + dedupe) cho CHARTS (Minutes / Hourly /
  /// Daily) va SCADA TABLE.
  late final SignalHistoryRepository signalHistoryRepository;

  late final UtilityMinuteChartController minuteSeriesProvider;
  late final UtilityChartCatalogController chartCatalogProvider;
  late final LatestProvider latestProvider;
  late final PollingCoordinator pollingCoordinator;

  late final SignalHealthMatrixController signalHealthController;

  late final WaterCheckApi waterCheckApi;
  late final WaterCheckController waterCheckController;

  late final PowerUsageApi powerUsageApi;
  late final PowerUsageController powerUsageController;

  late final ElectricConsumptionApi electricConsumptionApi;
  late final ElectricConsumptionController electricConsumptionController;

  /// Sub-tab dang chon trong MONITORING (Electricity | Elec. consumption |
  /// Water check).
  MonitoringSubTab _monitoringSubTab = MonitoringSubTab.electricity;

  /// WATER CHECK › Open in Charts: CHARTS nghe va chon dung fac / box / device.
  final ValueNotifier<ChartFocusRequest?> _chartFocusRequest =
      ValueNotifier<ChartFocusRequest?>(null);

  late final UtilityMinuteDashboardProvider minuteDashboardProvider;
  late final UtilityHourlyDashboardProvider hourlyDashboardProvider;
  late final UtilityDailyDashboardProvider dailyDashboardProvider;

  /// Cache GET /monthly-summary dung chung giua panel SUMMARY va o Fac_A/B/C.
  late final MonthlySummaryStore monthlySummaryStore;
  late final UtilityMonthlySummaryProvider monthlySummaryProvider;

  /// MAIN: minute / hourly / energy-daily nhieu key (trend, chip, KPI ?%).
  late final OverviewSeriesStore overviewSeriesStore;

  /// MAIN: nguong nuoc / khi tu BE (GET /api/utility/overview-limits).
  late final UtilityLimitsStore utilityLimitsStore;

  late final UtilityDailyChartController dailySignalProvider;
  late final UtilityHourlyChartController hourlyChartProvider;

  late final TabController _tabController;

  int _tabIndex = 0;

  /// WATER CHECK › Full screen: an thanh tab chinh + fullscreen trinh duyet.
  bool _waterFullScreen = false;
  VoidCallback? _cancelFullscreenListener;

  @override
  void initState() {
    super.initState();

    _initializeNetwork();
    _initializeApis();
    _initializeProviders();
    _initializeTabController();

    AppVisibility.instance.addListener(_syncVisibility);
    _syncVisibility();

    _cancelFullscreenListener = BrowserFullscreen.listen(
      _handleBrowserFullscreenChanged,
    );
    HardwareKeyboard.instance.addHandler(_handleEscape);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncInitialTopLevelPollingScopes();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) {
      appRouteObserver.subscribe(this, route);
    }
  }

  // ============================================================
  // VISIBILITY
  // ============================================================

  /// Facility detail / Solar detail duoc push len tren dashboard.
  @override
  void didPushNext() {
    AppVisibility.instance.setDashboardCovered(true);
  }

  /// Route che dashboard da dong.
  @override
  void didPopNext() {
    AppVisibility.instance.setDashboardCovered(false);
  }

  /// Tab trinh duyet an: dung moi polling. Dashboard bi che: dung scope cua
  /// dashboard (MAP, CHARTS, SCADA TABLE, ALARMS), scope cua route chi tiet
  /// van chay. Hien lai: PollingCoordinator chay ngay mot luot cho scope dang
  /// hien (task chu ky dai chi chay khi da qua han).
  void _syncVisibility() {
    final visibility = AppVisibility.instance;

    pollingCoordinator.setPaused(!visibility.pageVisible);
    pollingCoordinator.setSuppressed(
      PollingScope.dashboardScopes,
      visibility.dashboardCovered,
    );
  }

  // ============================================================
  // INITIALIZATION
  // ============================================================

  void _initializeNetwork() {
    if (!DioClient.isInitialized) {
      DioClient.init(
        baseUrl: apiBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 90),
        sendTimeout: const Duration(seconds: 30),
      );
    }

    dio = DioClient.dio;
  }

  void _initializeApis() {
    chartApi = UtilityChartApi(dio: dio);

    latestApi = UtilityLatestApi(dio: dio);

    overviewApi = UtilityDashboardOverviewApi();
    signalHealthApi = SignalHealthApi();
    waterCheckApi = WaterCheckApi(dio: dio);
    powerUsageApi = PowerUsageApi(dio: dio);
    electricConsumptionApi = ElectricConsumptionApi(dio: dio);

    facade = UtilityFacadeService(dio);

    // Setting: cung Dio dung chung, timeout 30s rieng cho tung request.
    scadaChannelApi = UtilityScadaChannelApi(dio: dio);

    scadaApi = UtilityScadaApi(dio: dio);

    paraApi = UtilityParaApi(dio: dio);
  }

  void _initializeProviders() {
    latestProvider = LatestProvider(api: latestApi);

    signalHistoryRepository = ApiSignalHistoryRepository(
      api: chartApi,
      source: () => latestProvider.items,
      sourceVersion: () => latestProvider.dataVersion,
    );

    minuteSeriesProvider = UtilityMinuteChartController(
      repository: signalHistoryRepository,
      window: const Duration(minutes: 60),
      requestTimeout: const Duration(seconds: 15),
    );

    dailySignalProvider = UtilityDailyChartController(
      repository: signalHistoryRepository,
    );

    hourlyChartProvider = UtilityHourlyChartController(
      repository: signalHistoryRepository,
    );

    chartCatalogProvider = UtilityChartCatalogController(chartApi);

    signalHealthController = SignalHealthMatrixController(signalHealthApi);

    waterCheckController = WaterCheckController(api: waterCheckApi);

    powerUsageController = PowerUsageController(api: powerUsageApi);
    // Tai truoc (sau khi Overview tai xong dot dau) -> mo tab Electricity
    // co so ngay, BE cung kip lam nong cache.
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) powerUsageController.prefetch();
    });
    // Bill period (+ bang FY) tai sau them chut, khong tranh bang thong.
    Future.delayed(const Duration(seconds: 7), () {
      if (mounted) electricConsumptionController.prefetch();
    });

    electricConsumptionController = ElectricConsumptionController(
      api: electricConsumptionApi,
    );

    minuteDashboardProvider = UtilityMinuteDashboardProvider(overviewApi);

    hourlyDashboardProvider = UtilityHourlyDashboardProvider(overviewApi);

    dailyDashboardProvider = UtilityDailyDashboardProvider(overviewApi);

    monthlySummaryStore = MonthlySummaryStore(overviewApi);

    monthlySummaryProvider = UtilityMonthlySummaryProvider(
      overviewApi,
      monthlySummaryStore,
    );

    overviewSeriesStore = OverviewSeriesStore(overviewApi);

    utilityLimitsStore = UtilityLimitsStore(overviewApi);

    pollingCoordinator = PollingCoordinator()
      // Nguong nuoc / khi tu F2_Utility_Alert_Master (it doi).
      ..register(
        id: PollingTaskIds.mapOverviewLimits,
        scope: PollingScope.map,
        interval: DashboardPollingIntervals.mapOverviewLimits,
        action: utilityLimitsStore.refresh,
        runImmediately: true,
      )
      ..register(
        id: PollingTaskIds.scadaLatestTree,
        scope: PollingScope.scadaTable,
        interval: DashboardPollingIntervals.scadaLatestTree,
        action: _refreshLatestFullTree,
        runImmediately: true,
      )
      ..register(
        id: PollingTaskIds.mapMinuteDashboard,
        scope: PollingScope.mapMinutely,
        interval: DashboardPollingIntervals.mapMinuteDashboard,
        action: minuteDashboardProvider.refresh,
        runImmediately: true,
      )
      ..register(
        id: PollingTaskIds.mapHourlyDashboard,
        scope: PollingScope.mapHourly,
        interval: DashboardPollingIntervals.mapHourlyDashboard,
        action: hourlyDashboardProvider.refresh,
        runImmediately: true,
      )
      ..register(
        id: PollingTaskIds.signalHealthMap,
        scope: PollingScope.map,
        interval: DashboardPollingIntervals.signalHealthMap,
        action: signalHealthController.refresh,
        runImmediately: true,
      )
      ..register(
        id: PollingTaskIds.signalHealthAlarms,
        scope: PollingScope.alarms,
        interval: DashboardPollingIntervals.signalHealthAlarms,
        action: signalHealthController.refresh,
        runImmediately: true,
      )
      ..register(
        id: PollingTaskIds.mapDailyDashboard,
        scope: PollingScope.map,
        interval: DashboardPollingIntervals.mapDailyDashboard,
        action: () => _refreshReportingErrors(
          dailyDashboardProvider.refresh,
          () => dailyDashboardProvider.error,
        ),
        runImmediately: true,
      )
      // Mot task cho ca panel SUMMARY va 3 o Fac: lam moi cac key dang hien
      // thi. Lan tai dau do widget goi store (cache + dedupe).
      ..register(
        id: PollingTaskIds.mapMonthlySummary,
        scope: PollingScope.map,
        interval: DashboardPollingIntervals.mapMonthlySummary,
        action: monthlySummaryStore.refreshWatched,
      )
      ..register(
        id: PollingTaskIds.mapOverviewSeries,
        scope: PollingScope.map,
        interval: DashboardPollingIntervals.mapOverviewSeries,
        action: overviewSeriesStore.refreshWatched,
      )
      ..register(
        id: PollingTaskIds.chartsMinuteSeries,
        scope: PollingScope.chartsMinutes,
        interval: DashboardPollingIntervals.chartsMinuteSeries,
        action: minuteSeriesProvider.poll,
        runImmediately: true,
      )
      // Tab Hourly tu tai khi mo (co cache 60s), polling chi lam moi dinh ky.
      ..register(
        id: PollingTaskIds.chartsHourlySeries,
        scope: PollingScope.chartsHourly,
        interval: DashboardPollingIntervals.chartsHourlySeries,
        action: hourlyChartProvider.poll,
      )
      // WATER CHECK: chi chay khi tab dang hien (scope rieng).
      ..register(
        id: PollingTaskIds.waterCheck,
        scope: PollingScope.waterCheck,
        interval: DashboardPollingIntervals.waterCheck,
        action: waterCheckController.refresh,
        runImmediately: true,
      )
      // MONITORING › Electricity: scope rieng, chi lam moi khi xem hom nay.
      ..register(
        id: PollingTaskIds.electricityPowerUsage,
        scope: PollingScope.electricity,
        interval: DashboardPollingIntervals.electricityPowerUsage,
        action: powerUsageController.poll,
        runImmediately: true,
      )
      // MONITORING › Elec. consumption: chi lam moi khi xem ky hien tai.
      ..register(
        id: PollingTaskIds.electricConsumption,
        scope: PollingScope.electricConsumption,
        interval: DashboardPollingIntervals.electricConsumption,
        action: electricConsumptionController.poll,
        runImmediately: true,
      )
      ..start(PollingTaskIds.mapOverviewLimits)
      ..start(PollingTaskIds.mapMonthlySummary)
      ..start(PollingTaskIds.mapOverviewSeries)
      ..start(PollingTaskIds.signalHealthMap)
      ..start(PollingTaskIds.signalHealthAlarms)
      ..start(PollingTaskIds.chartsMinuteSeries)
      ..start(PollingTaskIds.chartsHourlySeries)
      ..start(PollingTaskIds.waterCheck)
      ..start(PollingTaskIds.electricityPowerUsage)
      ..start(PollingTaskIds.electricConsumption);
  }

  void _initializeTabController() {
    _tabController = TabController(length: _tabCount, vsync: this);

    _tabController.addListener(_handleTabChanged);
  }

  // ============================================================
  // TAB EVENTS
  // ============================================================

  void _handleTabChanged() {
    // Khong cho het animateTo (~300ms) cua TabController: doi noi dung ngay
    // khi index doi. Lan bao thu 2 (ket thuc animation) bi bo qua o duoi.
    final nextIndex = _tabController.index;

    if (_tabIndex == nextIndex) {
      return;
    }

    final wasMapTab = _tabIndex == _mapTab;
    final isMapTab = nextIndex == _mapTab;
    final wasChartsTab = _tabIndex == _chartsTab;
    final isChartsTab = nextIndex == _chartsTab;
    final wasScadaTableTab = _tabIndex == _scadaTableTab;
    final isScadaTableTab = nextIndex == _scadaTableTab;
    final wasAlarmsTab = _tabIndex == _alarmsTab;
    final isAlarmsTab = nextIndex == _alarmsTab;

    setState(() {
      _tabIndex = nextIndex;
    });

    if (wasMapTab && !isMapTab) {
      pollingCoordinator.deactivateScope(PollingScope.map);
    }
    if (wasChartsTab && !isChartsTab) {
      pollingCoordinator.deactivateScope(PollingScope.charts);
    }
    if (wasAlarmsTab && !isAlarmsTab) {
      pollingCoordinator.deactivateScope(PollingScope.alarms);
    }
    _syncMonitoringScopes();

    if (isMapTab) {
      pollingCoordinator.activateScope(PollingScope.map);
    }

    if (isChartsTab) {
      pollingCoordinator.activateScope(PollingScope.charts);
    }

    if (isAlarmsTab) {
      pollingCoordinator.activateScope(PollingScope.alarms);
    }

    if (isScadaTableTab) {
      pollingCoordinator.activateScope(PollingScope.scadaTable);
      pollingCoordinator.start(PollingTaskIds.scadaLatestTree);
    } else if (wasScadaTableTab) {
      pollingCoordinator.deactivateScope(PollingScope.scadaTable);
    }
  }

  /// Provider tu bat loi va giu data cu; nem lai loi de PollingCoordinator
  /// khong tinh la lan chay thanh cong. Task chu ky >= 1h dua vao lan thanh
  /// cong gan nhat de quyet dinh co tai ngay khi quay lai MAP hay khong.
  Future<void> _refreshReportingErrors(
    Future<void> Function() refresh,
    Object? Function() readError,
  ) async {
    await refresh();

    final error = readError();
    if (error != null) throw error;
  }

  Future<void> _refreshLatestFullTree() async {
    if (latestProvider.hasData) {
      await latestProvider.refreshAll();
    } else {
      await latestProvider.loadInitial();
    }
  }

  void _syncInitialTopLevelPollingScopes() {
    if (_tabIndex == _mapTab) {
      pollingCoordinator.deactivateScope(PollingScope.alarms);
      pollingCoordinator.activateScope(PollingScope.map);
    } else if (_tabIndex == _alarmsTab) {
      pollingCoordinator.deactivateScope(PollingScope.map);
      pollingCoordinator.activateScope(PollingScope.alarms);
    } else if (_tabIndex == _chartsTab) {
      pollingCoordinator.activateScope(PollingScope.charts);
    }
    _syncMonitoringScopes();
  }

  // ============================================================
  // MONITORING (Electricity | Water check)
  // ============================================================

  /// Moi sub-tab mot scope: chi sub-tab dang hien trong MONITORING polling.
  void _syncMonitoringScopes() {
    final onMonitoring = _tabIndex == _waterCheckTab;

    void sync(PollingScope scope, bool active) => active
        ? pollingCoordinator.activateScope(scope)
        : pollingCoordinator.deactivateScope(scope);

    sync(
      PollingScope.waterCheck,
      onMonitoring && _monitoringSubTab == MonitoringSubTab.waterCheck,
    );
    sync(
      PollingScope.electricity,
      onMonitoring && _monitoringSubTab == MonitoringSubTab.electricity,
    );
    sync(
      PollingScope.electricConsumption,
      onMonitoring && _monitoringSubTab == MonitoringSubTab.electricConsumption,
    );
  }

  void _selectMonitoringSubTab(MonitoringSubTab tab) {
    if (_monitoringSubTab == tab) return;
    setState(() => _monitoringSubTab = tab);
    _syncMonitoringScopes();
  }

  /// Electricity › Compressed air › meter: mo CHARTS › Hourly cua box.
  void _openMeterInCharts(String facId, String boxDeviceId) {
    _chartFocusRequest.value = ChartFocusRequest(
      facId: facId,
      cate: 'Electricity',
      boxDeviceId: boxDeviceId,
      plcAddress: '',
      view: UtilityChartView.hours,
    );
    _tabController.animateTo(_chartsTab);
  }

  // ============================================================
  // WATER CHECK FULL SCREEN
  // ============================================================

  void _toggleWaterFullScreen() {
    _setWaterFullScreen(!_waterFullScreen);
  }

  void _setWaterFullScreen(bool value) {
    if (_waterFullScreen == value) return;

    setState(() => _waterFullScreen = value);
    if (value) {
      BrowserFullscreen.enter();
    } else {
      BrowserFullscreen.exit();
    }
  }

  /// Trinh duyet thoat fullscreen (Esc / F11): hien lai thanh tab.
  void _handleBrowserFullscreenChanged() {
    if (!mounted) return;
    if (_waterFullScreen && !BrowserFullscreen.isActive) {
      setState(() => _waterFullScreen = false);
    }
  }

  /// Esc khi fullscreen trinh duyet bi tu choi (chi an thanh tab).
  bool _handleEscape(KeyEvent event) {
    if (!_waterFullScreen ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }

    _setWaterFullScreen(false);
    return true;
  }

  /// WATER CHECK › Open in Charts: chuyen sang CHARTS › Minutes tai signal.
  void _openInCharts(WaterSignalRef signal) {
    _setWaterFullScreen(false);
    _chartFocusRequest.value = ChartFocusRequest(
      facId: signal.facId,
      cate: 'Water',
      boxDeviceId: signal.boxDeviceId,
      plcAddress: signal.plcAddress,
    );
    _tabController.animateTo(_chartsTab);
  }

  void _openAlarms() {
    if (_tabController.index != _alarmsTab) _tabController.index = _alarmsTab;
  }

  Widget _buildSidebar() {
    // Chi rebuild sidebar khi so NG / trang thai ket noi doi (khong phai moi
    // lan signal-health notify, vd. co dang tai).
    return _NgStatusBuilder(
      controller: signalHealthController,
      builder: (context, ng, connected) {
        return UtilityIconSidebar(
          controller: _tabController,
          connected: connected,
          connectionTooltip: connected ? 'Connected' : 'Connection issue',
          items: [
            for (var i = 0; i < _tabs.length; i++)
              UtilitySidebarItem(
                icon: _tabs[i].$1,
                tooltip: i == _alarmsTab && ng > 0
                    ? '${_tabs[i].$2} · $ng NG register${ng == 1 ? '' : 's'}'
                    : _tabs[i].$2,
                badgeCount: i == _alarmsTab ? ng : null,
              ),
          ],
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<Dio>.value(value: dio),

        Provider<UtilityDashboardOverviewApi>.value(value: overviewApi),

        Provider<UtilityFacadeService>.value(value: facade),

        Provider<SignalHistoryRepository>.value(value: signalHistoryRepository),

        ChangeNotifierProvider<UtilityMinuteChartController>.value(
          value: minuteSeriesProvider,
        ),

        ChangeNotifierProvider<UtilityDailyChartController>.value(
          value: dailySignalProvider,
        ),

        ChangeNotifierProvider<UtilityHourlyChartController>.value(
          value: hourlyChartProvider,
        ),

        ChangeNotifierProvider<UtilityChartCatalogController>.value(
          value: chartCatalogProvider,
        ),

        ChangeNotifierProvider<LatestProvider>.value(value: latestProvider),

        Provider<PollingCoordinator>.value(value: pollingCoordinator),

        ChangeNotifierProvider<SignalHealthMatrixController>.value(
          value: signalHealthController,
        ),

        ChangeNotifierProvider<UtilityMinuteDashboardProvider>.value(
          value: minuteDashboardProvider,
        ),

        ChangeNotifierProvider<UtilityHourlyDashboardProvider>.value(
          value: hourlyDashboardProvider,
        ),

        ChangeNotifierProvider<UtilityDailyDashboardProvider>.value(
          value: dailyDashboardProvider,
        ),

        ChangeNotifierProvider<MonthlySummaryStore>.value(
          value: monthlySummaryStore,
        ),

        ChangeNotifierProvider<UtilityMonthlySummaryProvider>.value(
          value: monthlySummaryProvider,
        ),

        ChangeNotifierProvider<OverviewSeriesStore>.value(
          value: overviewSeriesStore,
        ),

        ChangeNotifierProvider<UtilityLimitsStore?>.value(
          value: utilityLimitsStore,
        ),
      ],
      child: Scaffold(
        backgroundColor: Ucs.bg,
        body: Container(
          decoration: _buildBackgroundDecoration(),
          child: SafeArea(
            child: Row(
              children: [
                if (!_waterFullScreen) _buildSidebar(),
                Expanded(
                  child: FadeIndexedStack(
                    index: _tabIndex,
                    children: [
                      _buildOverviewTab(),
                      _buildChartsTab(),
                      _buildMonitoringTab(),
                      _buildCatalogTab(),
                      _buildAlarmTab(),
                      _buildSettingTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Nen phang (khong glow / gradient) theo style token cua MAIN.
  BoxDecoration _buildBackgroundDecoration() {
    return const BoxDecoration(color: Ucs.bg);
  }

  // ============================================================
  // TAB CONTENT
  // ============================================================

  Widget _buildOverviewTab() {
    return UtilityDashboardOverview(
      isActive: _tabIndex == _mapTab,
      mainImageUrl: mainImageUrl,
      nightImageUrl: nightImageUrl,
      onOpenAlarms: _openAlarms,
    );
  }

  Widget _buildChartsTab() {
    return RepaintBoundary(
      child: UtilityChartScreen(
        isCurrentScreen: _tabIndex == _chartsTab,
        focusRequest: _chartFocusRequest,
      ),
    );
  }

  Widget _buildMonitoringTab() {
    // IndexedStack khong tat ticker cua tab an: song nuoc cua bon chua dung
    // khi tab khong hien.
    return TickerMode(
      enabled: _tabIndex == _waterCheckTab,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: MonitoringScreen(
          selected: _monitoringSubTab,
          onChanged: _selectMonitoringSubTab,
          hideSubTabBar: _waterFullScreen,
          electricity: ElectricityScreen(
            controller: powerUsageController,
            onOpenMeter: _openMeterInCharts,
          ),
          electricConsumption: ElectricConsumptionScreen(
            controller: electricConsumptionController,
          ),
          electricReport: const ElectricReportScreen(),
          waterCheckBuilder: (subTabs) => WaterCheckScreen(
            controller: waterCheckController,
            onOpenInCharts: _openInCharts,
            fullScreen: _waterFullScreen,
            onToggleFullScreen: _toggleWaterFullScreen,
            subTabs: subTabs,
          ),
        ),
      ),
    );
  }

  Widget _buildCatalogTab() {
    return const Padding(
      padding: EdgeInsets.all(8),
      child: UtilityCatalogTabsScreen(),
    );
  }

  Widget _buildAlarmTab() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: SignalHealthMatrixScreen(isActive: _tabIndex == _alarmsTab),
    );
  }

  Widget _buildSettingTab() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: UtilityScadaSettingScreen(
        isActive: _tabIndex == _settingTab,
        scadaApi: scadaApi,
        channelApi: scadaChannelApi,
        paraApi: paraApi,
      ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _cancelFullscreenListener?.call();
    HardwareKeyboard.instance.removeHandler(_handleEscape);
    BrowserFullscreen.exit();
    AppVisibility.instance.removeListener(_syncVisibility);
    AppVisibility.instance.setDashboardCovered(false);

    _tabController.removeListener(_handleTabChanged);

    _tabController.dispose();

    minuteSeriesProvider.dispose();
    chartCatalogProvider.dispose();
    pollingCoordinator.dispose();
    latestProvider.dispose();
    dailySignalProvider.dispose();
    hourlyChartProvider.dispose();

    signalHealthController.dispose();
    waterCheckController.dispose();
    powerUsageController.dispose();
    electricConsumptionController.dispose();
    _chartFocusRequest.dispose();

    minuteDashboardProvider.dispose();
    hourlyDashboardProvider.dispose();
    dailyDashboardProvider.dispose();
    monthlySummaryProvider.dispose();
    monthlySummaryStore.dispose();
    overviewSeriesStore.dispose();
    utilityLimitsStore.dispose();

    super.dispose();
  }
}

/// Rebuild [builder] chi khi (so NG register, ket noi OK) doi.
class _NgStatusBuilder extends StatefulWidget {
  final SignalHealthMatrixController controller;
  final Widget Function(BuildContext context, int ng, bool connected) builder;

  const _NgStatusBuilder({required this.controller, required this.builder});

  @override
  State<_NgStatusBuilder> createState() => _NgStatusBuilderState();
}

class _NgStatusBuilderState extends State<_NgStatusBuilder> {
  late (int, bool) _value = _read();

  (int, bool) _read() =>
      (widget.controller.totalNgRegister, widget.controller.error == null);

  void _onChanged() {
    final next = _read();
    if (next != _value) setState(() => _value = next);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant _NgStatusBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
      _value = _read();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _value.$1, _value.$2);
}

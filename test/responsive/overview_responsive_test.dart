// MAIN (Overview) khong tran layout o cac kich thuoc TV / desktop / laptop /
// tablet. API that khong chay trong test (HttpClient tra 400) -> cac store
// ve trang thai rong / skeleton; chi ghi nhan loi TRAN LAYOUT.
import 'package:dio/dio.dart';
import 'package:factory_utility_visualization/utility_api/dio_client.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/polling/polling_coordinator.dart';
import 'package:factory_utility_visualization/utility_dashboard/signal_health/api/signal_health_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/signal_health/controllers/signal_health_matrix_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/api/utility_latest_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/providers/latest_provider.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_fac_details/api/utility_facade_service.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/api/utility_dashboard_overview_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/main_layout/overview_series_store.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/providers/monthly_summary_store.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/utility_dashboard_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'responsive_harness.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    if (!DioClient.isInitialized) {
      DioClient.init(
        baseUrl: 'http://127.0.0.1:1',
        connectTimeout: const Duration(milliseconds: 50),
        receiveTimeout: const Duration(milliseconds: 50),
        enableLogging: false,
      );
    }
  });

  for (final entry in responsiveSizes.entries) {
    testWidgets('overview no overflow - ${entry.key}', (tester) async {
      setTestSize(tester, entry.value);
      final catcher = OverflowCatcher()..start();

      final overviewApi = UtilityDashboardOverviewApi();
      final polling = PollingCoordinator();

      try {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<UtilityFacadeService>.value(value: UtilityFacadeService(Dio())),
              Provider<PollingCoordinator>.value(value: polling),
              ChangeNotifierProvider(create: (_) => LatestProvider(api: UtilityLatestApi(dio: Dio()))),
              ChangeNotifierProvider(create: (_) => SignalHealthMatrixController(SignalHealthApi())),
              ChangeNotifierProvider(create: (_) => MonthlySummaryStore(overviewApi)),
              ChangeNotifierProvider(create: (_) => OverviewSeriesStore(overviewApi)),
            ],
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: UtilityDashboardOverview(
                  isActive: true,
                  mainImageUrl: '',
                  nightImageUrl: '',
                  onOpenAlarms: () {},
                ),
              ),
            ),
          ),
        );
        // Animation lap (tu chuyen, shimmer) -> khong pumpAndSettle.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        catcher.stop();
        polling.dispose();
      }

      expect(catcher.overflows, isEmpty, reason: catcher.report);
    });
  }
}

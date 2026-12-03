// MONITORING › Electric consumption khong tran layout o TV / desktop / laptop /
// tablet, voi du lieu mau (3 pham vi, 4 ky, 11 ngay).
import 'package:dio/dio.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/api/electric_consumption_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/controller/electric_consumption_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/electric_consumption_screen.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/model/electric_consumption.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'responsive_harness.dart';

Map<String, dynamic> _values(double base) => {
  'normal': base * .55,
  'highPeak': base * .2,
  'lowPeak': base * .25,
  'solar': 5.4,
  'totalElectricity': base,
  'total': base + 5.4,
};

Map<String, dynamic> _scope(String code, String name, double k) => {
  'code': code,
  'name': name,
  'completeDays': 19,
  'monthly': [
    for (final m in ['2026-07', '2026-08', '2026-09', '2026-10'])
      {
        'month': m,
        'label': 'Jul (Jun21 ~ Jul20]',
        'days': 30,
        'completeDays': 18,
        'excludedMwh': 3466.313 * k,
        'perDayMwh': _values(46 * k),
        'perDayKusd': _values(3.5 * k),
      },
  ],
  'daily': [
    for (var d = 21; d <= 31; d++)
      {
        'date': '2026-10-$d',
        'weekday': 'Wed',
        'coveragePct': 92.7,
        'partial': d == 25,
        'mwh': _values(48 * k),
        'kusd': _values(3.9 * k),
      },
  ],
  'dailyTotalMwh': _values(500 * k),
  'dailyTotalKusd': _values(40 * k),
  'dailyAverageMwh': _values(48 * k),
  'dailyAverageKusd': _values(3.9 * k),
};

final _response = ElectricConsumptionResponse.fromJson({
  'month': '2026-11',
  'billPeriod': {
    'label': 'Nov (Oct21 ~ Nov20]',
    'from': '2026-10-21',
    'to': '2026-11-21',
    'days': 31,
  },
  'dataUntil': '2026-11-12T10:00:00+07:00',
  'tariffAvailable': true,
  'prices': {
    'gridNormal': 0.0712,
    'gridHighPeak': 0.1311,
    'gridLowPeak': 0.0465,
    'solarNormal': 0.0641,
    'solarHighPeak': 0.118,
    'solarLowPeak': 0,
  },
  'scopes': [
    _scope('KVH', 'TTL KVH: A&B + C', 1),
    _scope('AB', 'Fac A&B', .62),
    _scope('C', 'Fac C', .38),
  ],
});

class _FakeApi extends ElectricConsumptionApi {
  _FakeApi() : super(dio: Dio());

  @override
  Future<ElectricConsumptionResponse> fetch({
    String? month,
    int months = 12,
    CancelToken? cancelToken,
  }) async => _response;
}

void main() {
  setUpAll(loadAppFonts);

  for (final entry in responsiveSizes.entries) {
    testWidgets('electric consumption no overflow - ${entry.key}', (tester) async {
      setTestSize(tester, entry.value);
      final catcher = OverflowCatcher()..start();
      final controller = ElectricConsumptionController(api: _FakeApi());

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(body: ElectricConsumptionScreen(controller: controller)),
          ),
        );
        await controller.load();
        await tester.pumpAndSettle();
        // Dam bao dang ve DU LIEU (khong phai man trong / loi).
        expect(find.textContaining('KVH', findRichText: true), findsWidgets);

        // Che do bang chi tiet cung khong duoc tran.
        final detail = find.text('Detail');
        if (detail.evaluate().isNotEmpty) {
          await tester.tap(detail.first);
          await tester.pumpAndSettle();
        }
      } finally {
        await tester.pumpWidget(const SizedBox());
        catcher.stop();
      }

      expect(catcher.overflows, isEmpty, reason: catcher.report);
    });
  }
}

// MONITORING › Water check khong tran layout o TV / desktop / laptop / tablet,
// voi du lieu mau: 3 fac x 3 nhom (nhiet do / ap suat / muc nuoc), du trang
// thai, co danh sach su co.
import 'package:dio/dio.dart';
import 'package:factory_utility_visualization/utility_dashboard/water_check/api/water_check_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/water_check/controllers/water_check_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/water_check/models/water_check_models.dart';
import 'package:factory_utility_visualization/utility_dashboard/water_check/water_check_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'responsive_harness.dart';

const _statuses = ['OK', 'OK', 'NEAR', 'OVER', 'STALE', 'OK', 'STOPPED', 'SENSOR_FAULT'];

Map<String, dynamic> _signal(String fac, String box, int i, double value, String status) => {
  'boxDeviceId': '${fac}_$box',
  'deviceName': 'Cooling Tower $box',
  'plcAddress': 'D${100 + i}',
  'name': 'Cooling tank $i temperature sensor',
  'label': 'Tank $i',
  'value': value,
  'rawValue': value,
  'recordedAt': '2026-12-03T14:20:00+07:00',
  'status': status,
  'distance': 1.2,
  'since': '2026-12-03T13:50:00+07:00',
};

Map<String, dynamic> _group(String fac, String code, String name, String unit, double base, int n) => {
  'code': code,
  'name': name,
  'unit': unit,
  'thresholds': [
    {'level': 3, 'low': null, 'high': base * 1.2, 'trivial': false},
    {'level': 2, 'low': base * .5, 'high': base * 1.1, 'trivial': false},
  ],
  'signals': [
    for (var i = 1; i <= n; i++)
      _signal(fac, code, i, base + i * .37, _statuses[(i + code.length) % _statuses.length]),
  ],
};

final _response = WaterCheckResponse.fromJson({
  'generatedAt': '2026-12-03T14:24:30+07:00',
  'config': {'levelMedianMinutes': 10, 'statusConfirmMinutes': 3},
  'summary': {
    'ok': 31, 'near': 4, 'over': 3, 'stale': 2,
    'noThreshold': 1, 'stopped': 2, 'sensorFault': 1,
  },
  'facilities': [
    for (final fac in ['Fac_A', 'Fac_B', 'Fac_C'])
      {
        'facId': fac,
        'groups': [
          _group(fac, 'W_COOL', 'Cooling water temperature', '°C', 29, 6),
          _group(fac, 'W_PRES', 'Pipeline pressure', 'kg/cm²', 2.5, 4),
          _group(fac, 'W_LevCool', 'Cooling tank level', 'm', 1.8, 3),
        ],
      },
  ],
  'issues': [
    for (final (i, status) in ['OVER', 'OVER', 'NEAR', 'SENSOR_FAULT', 'STALE'].indexed)
      {
        'facId': ['Fac_A', 'Fac_B', 'Fac_C'][i % 3],
        'boxDeviceId': 'Fac_B_W_COOL',
        'plcAddress': 'D10$i',
        'name': 'Cooling tank $i temperature sensor (long name for wrapping)',
        'unit': '°C',
        'value': 35.4 + i,
        'rawValue': 35.4 + i,
        'recordedAt': '2026-12-03T14:20:00+07:00',
        'status': status,
        'thresholdText': '≤ 35 °C',
        'since': '2026-12-03T12:10:00+07:00',
      },
  ],
});

class _FakeApi extends WaterCheckApi {
  _FakeApi() : super(dio: Dio());

  @override
  Future<WaterCheckResponse> fetch({CancelToken? cancelToken}) async => _response;
}

void main() {
  setUpAll(loadAppFonts);

  for (final entry in responsiveSizes.entries) {
    testWidgets('water check no overflow - ${entry.key}', (tester) async {
      setTestSize(tester, entry.value);
      final catcher = OverflowCatcher()..start();
      final controller = WaterCheckController(api: _FakeApi());

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: WaterCheckScreen(controller: controller, onOpenInCharts: (_) {}),
            ),
          ),
        );
        await controller.refresh();
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 400));
        }
        // Dam bao dang ve DU LIEU (khong phai man trong / loi).
        expect(controller.data, isNotNull);
        expect(find.textContaining('Tank', findRichText: true), findsWidgets);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        catcher.stop();
      }

      expect(catcher.overflows, isEmpty, reason: catcher.report);
    });
  }
}

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electricity/api/power_usage_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electricity/controller/power_usage_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electricity/electricity_screen.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electricity/model/power_usage.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electricity/widgets/purpose_table_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// MONITORING > Electricity (Live): khong duoc tran (overflow) o moi kich
/// thuoc man thuong gap; man desktop du cao thi khong co thanh cuon trang.
class _FakeApi extends PowerUsageApi {
  final PowerUsageResponse response;

  _FakeApi(this.response) : super(dio: Dio());

  @override
  Future<PowerUsageResponse> fetch({
    required DateTime date,
    required PowerPeriod period,
    CancelToken? cancelToken,
  }) async => response;
}

PowerUsageResponse _sample() {
  List<double> last7(double base) => [
    for (var i = 0; i < 7; i++) base * (0.85 + i * 0.04),
  ];

  Map<String, dynamic> purpose(
    String code,
    String name,
    double kwh,
    double prev, {
    String? description,
  }) => {
    'code': code,
    'name': name,
    'description': description,
    'kwh': kwh,
    'prevKwh': prev,
    'changePct': (kwh - prev) / prev * 100,
    'last7': last7(kwh),
  };

  return PowerUsageResponse.fromJson({
    'period': 'day',
    'from': '2026-12-03T00:00:00+07:00',
    'to': '2026-12-03T14:00:00+07:00',
    'prevFrom': '2026-12-02T00:00:00+07:00',
    'prevTo': '2026-12-02T14:00:00+07:00',
    'total': {
      'kwh': 128456.7,
      'prevKwh': 119873.2,
      'changePct': 7.16,
      'usd': 10234.56,
      'blendedRate': 0.0797,
    },
    'priceMissing': true,
    'forecast': {
      'monthToDateKwh': 356789.0,
      'projectedKwh': 3687654.0,
      'dayOfMonth': 3,
      'daysInMonth': 31,
      'changePctVsPrevMonth': -2.4,
    },
    'byFactory': [
      for (final (id, k, p) in [
        ('Fac_A', 45210.0, 43002.0),
        ('Fac_B', 52011.0, 47110.0),
        ('Fac_C', 31235.0, 29761.0),
      ])
        {
          'facId': id,
          'kwh': k,
          'prevKwh': p,
          'sharePct': k / 128456.0 * 100,
          'changePct': (k - p) / p * 100,
        },
    ],
    'purposeConfigured': true,
    'byPurpose': [
      purpose('MACHINING', 'Machining equipment', 52345, 49876),
      purpose('HEAT_FURNACE', 'Heat furnace', 21456, 19020),
      purpose('AIR_COND', 'Air conditioning', 18234, 18890),
      purpose(
        'COMPRESSED_AIR_B_ACP1',
        'ACP1',
        6234,
        5980,
        description: 'Fac_B',
      ),
      purpose(
        'COMPRESSED_AIR_B_ACP2',
        'ACP2',
        5120,
        5410,
        description: 'Fac_B',
      ),
      purpose(
        'COMPRESSED_AIR_C_DB_COMP',
        'DB-COMP main compressor',
        7345,
        6890,
        description: 'Fac_C',
      ),
      purpose('LIGHTING', 'Lighting', 4567, 4498),
      purpose('OTHER', 'Other', 13155, 12309),
    ],
    'supplyMix': [
      {
        'band': 'HIGH_PEAK',
        'kwh': 23456,
        'sharePct': 18.3,
        'rate': 0.1234,
        'usd': 2894.47,
      },
      {
        'band': 'NORMAL',
        'kwh': 61234,
        'sharePct': 47.7,
        'rate': 0.0756,
        'usd': 4629.29,
      },
      {
        'band': 'LOW_PEAK',
        'kwh': 28765,
        'sharePct': 22.4,
        'rate': 0.0489,
        'usd': 1406.61,
      },
      {
        'band': 'SOLAR',
        'kwh': 15001,
        'sharePct': 11.6,
        'rate': 0.0627,
        'usd': 940.56,
      },
      {'band': 'UNPRICED', 'kwh': 1200, 'sharePct': 0.9},
    ],
  });
}

Future<void> _loadRoboto() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT'] ?? r'D:\flutter'}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final f in ['roboto-regular', 'roboto-medium', 'roboto-bold']) {
    final file = File('$dir/$f.ttf');
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  setUpAll(_loadRoboto);

  Future<PowerUsageController> pumpScreen(
    WidgetTester tester,
    Size size,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final controller = PowerUsageController(api: _FakeApi(_sample()));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(8),
            child: ElectricityScreen(controller: controller),
          ),
        ),
      ),
    );
    await controller.load();
    await tester.pumpAndSettle();
    return controller;
  }

  // Vung noi dung cua tab MONITORING (da tru app bar + thanh tab con).
  const sizes = {
    'TV / 1080p': Size(1904, 900),
    'laptop 1366x768': Size(1366, 640),
    'small laptop 1280x720': Size(1280, 590),
    'narrow 1000': Size(1000, 760),
    'tablet portrait': Size(820, 1000),
  };

  for (final entry in sizes.entries) {
    testWidgets('no overflow - ${entry.key}', (tester) async {
      await pumpScreen(tester, entry.value);
      expect(tester.takeException(), isNull);
      expect(find.text('ACP1'), findsNothing); // mac dinh dong

      // Mo chi tiet Compressed air: van khong tran.
      final row = find.text('Compressed air').first;
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('ACP1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('desktop fits on one page (no page scroll)', (tester) async {
    await pumpScreen(tester, const Size(1904, 900));
    // Cuon NOI BO bang purpose (khi mo chi tiet dai) khong phai cuon trang.
    final innerScrolls = find
        .descendant(
          of: find.byType(PurposeTableCard),
          matching: find.byType(SingleChildScrollView),
        )
        .evaluate()
        .map((e) => e.widget)
        .toSet();
    final pageScrolls = find.descendant(
      of: find.byType(ElectricityScreen),
      matching: find.byWidgetPredicate(
        (w) =>
            w is SingleChildScrollView &&
            w.child is! ConstrainedBox &&
            !innerScrolls.contains(w),
      ),
    );
    expect(pageScrolls, findsNothing);
    expect(find.textContaining('Energy supply mix'), findsOneWidget);
    expect(
      find.textContaining('By factory', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Period vs period'), findsNothing);
  });
}

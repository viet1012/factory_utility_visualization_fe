// MONITORING › Electric consumption khong tran layout o TV / desktop / laptop /
// tablet, voi du lieu mau (3 pham vi, 4 ky, 11 ngay).
import 'package:dio/dio.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/api/electric_consumption_api.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/controller/electric_consumption_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/electric_consumption_screen.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/model/electric_consumption.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/model/fy_monthly.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/widgets/fy_monthly_card.dart';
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

  // So lieu bang bao cao "Electric saving PJ" (MWh -> kWh).
  @override
  Future<FyMonthly> fetchFyMonthly({int? fy, CancelToken? cancelToken}) async {
    const labels = ['Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', 'Jan', 'Feb', 'Mar'];
    List<double?> row(List<double?> mwh) => [for (final v in mwh) v == null ? null : v * 1000];
    return FyMonthly.fromJson({
      'fy': 2026,
      'label': 'FY26',
      'months': [
        for (final (i, l) in labels.indexed)
          {
            'month': '2026-${(i + 4).toString().padLeft(2, '0')}',
            'label': l,
            'from': '2026-03-21',
            'to': '2026-04-21',
            'status': i < 8 ? 'COMPLETE' : (i == 8 ? 'RUNNING' : 'FUTURE'),
          },
      ],
      'rows': [
        for (final (code, name, total, values) in [
          ('AIR_COND', 'Air Conditioner', false, [null, null, 453.0, 449.0, 472.0, 417.0, 409.0, 469.0, 151.0]),
          ('LIGHT', 'Light', false, [null, null, 86.0, 86.0, 91.0, 85.0, 87.0, 89.0, 29.0]),
          ('OTHER', 'WWTS / Other', false, [null, null, 8.0, 8.0, 8.0, 7.0, 8.0, 9.0, 3.0]),
          ('INFRA', 'Total Infra', true, [null, null, 547.0, 543.0, 572.0, 510.0, 504.0, 567.0, 179.0]),
          ('MACHINE', 'Machine', false, [null, null, 786.0, 745.0, 817.0, 750.0, 818.0, 832.0, 280.0]),
          ('SOLAR', 'Solar', false, [null, 107.0, 190.0, 190.0, 197.0, 172.0, 167.0, 183.0, 60.0]),
          ('TOTAL', 'Total KVH', true, [1509.0, 1332.0, 1523.0, 1478.0, 1585.0, 1431.0, 1490.0, 1582.0, 519.0]),
        ])
          {
            'code': code,
            'name': name,
            'total': total,
            'kwh': [...row(values), null, null, null],
            'avgKwh': 1491000,
          },
      ],
    });
  }
}

void main() {
  setUpAll(loadAppFonts);

  test('FY table copies as TSV for Excel', () async {
    final tsv = FyMonthlyCard.toTsv(await _FakeApi().fetchFyMonthly());
    final lines = tsv.split('\n');
    expect(lines.first.split('\t'), [
      'Description', 'Unit', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct',
      'Nov', 'Dec*', 'Jan', 'Feb', 'Mar', 'FY26-ave',
    ]);
    // Total KVH: so khong dau phan cach, o trong = khong co du lieu.
    expect(
      lines.last.split('\t'),
      ['Total KVH', 'MWh', '1509', '1332', '1523', '1478', '1585', '1431', '1490',
        '1582', '519', '', '', '', '1491'],
    );
    expect(lines, hasLength(8));
  });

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
        // Bang FY: dong Total KVH va cot trung binh.
        expect(find.text('Total KVH'), findsOneWidget);
        expect(find.text('FY26-ave'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);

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

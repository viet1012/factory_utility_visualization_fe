import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/model/fy_monthly.dart';
import 'package:factory_utility_visualization/utility_dashboard/monitoring/electric_consumption/widgets/fy_monthly_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 2 hang x 3 thang (Apr, May, Jun), kWh.
FyMonthly _data() => FyMonthly.fromJson({
  'fy': 2026,
  'label': 'FY26',
  'months': [
    for (final m in ['Apr', 'May', 'Jun'])
      {'month': '2026-04', 'label': m, 'from': '2026-03-21', 'to': '2026-04-21', 'status': 'COMPLETE'},
  ],
  'rows': [
    {'code': 'AIR_COND', 'name': 'Air Conditioner', 'total': false, 'kwh': [100000, 200000, 300000], 'avgKwh': 200000},
    {'code': 'LIGHT', 'name': 'Light', 'total': false, 'kwh': [10000, null, 30000], 'avgKwh': 20000},
  ],
});

void main() {
  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FyMonthlyCard(data: _data(), loading: false),
          ),
        ),
      ),
    );
  }

  Offset centerOf(WidgetTester tester, String text) =>
      tester.getCenter(find.text(text).first);

  testWidgets('keo ngang 3 o -> Sum / Average / Count nhu Excel', (tester) async {
    await pump(tester);

    final gesture = await tester.startGesture(centerOf(tester, '100'));
    await tester.pump();
    await gesture.moveTo(centerOf(tester, '200'));
    await tester.pump();
    await gesture.moveTo(centerOf(tester, '300'));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(find.textContaining('3 cells selected'), findsOneWidget);
    expect(find.textContaining('600 MWh'), findsOneWidget); // Sum
    expect(find.textContaining('200 MWh'), findsWidgets); // Average (va cot ave)
  });

  testWidgets('vung 2x3 bo qua o trong (–), Esc bo chon', (tester) async {
    await pump(tester);

    final gesture = await tester.startGesture(centerOf(tester, '100'));
    await tester.pump();
    await gesture.moveTo(centerOf(tester, '30'));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    // 6 o, 1 o trong -> Count 5, Sum 100+200+300+10+30 = 640
    expect(find.textContaining('6 cells selected'), findsOneWidget);
    expect(find.textContaining('640 MWh'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.textContaining('cells selected'), findsNothing);
    expect(find.textContaining('drag across cells'), findsOneWidget);
  });
}

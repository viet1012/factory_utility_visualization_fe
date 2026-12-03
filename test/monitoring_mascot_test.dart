import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_overview/utility_dashboard_overview_widgets/monitoring_mascot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 600, height: 300, child: child)),
);

void main() {
  testWidgets('doi mood normal -> alert -> offline khong loi, ve lien tuc',
      (tester) async {
    for (final mood in MascotMood.values) {
      await tester.pumpWidget(
        _host(MovingMascot(size: 140, idleAlignment: const Alignment(.9, 1), mood: mood)),
      );
      // Chay qua nhieu moc trong vong 40s (vay tay, nhay, bat nhay...).
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('di bo toi vi tri moi + bong thoai + bam', (tester) async {
    var taps = 0;
    Widget build(Alignment at) => _host(
      MovingMascot(
        size: 140,
        idleAlignment: at,
        mood: MascotMood.alert,
        onTap: () => taps++,
        bubbleBuilder: (_, anchorRight) =>
            Text(anchorRight ? 'right' : 'left'),
      ),
    );

    await tester.pumpWidget(build(const Alignment(.9, 1)));
    await tester.pump();
    expect(find.text('right'), findsOneWidget);

    await tester.pumpWidget(build(const Alignment(-.9, 1)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('left'), findsOneWidget);

    await tester.tap(find.byType(GestureDetector).first);
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });
}

import 'package:factory_utility_visualization/utility_dashboard/shared/motion/motion_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_common/info_box/utility_info_box_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// So frame ung dung TU yeu cau ve trong [seconds] giay khi khong co gi
/// thay doi (khong tuong tac, khong du lieu moi). Ly tuong khi dung yen = 0.
///
/// Flutter web ve lai ca scene moi frame, nen day la chi so gian tiep cua
/// "giat": cang nhieu frame idle, GPU / CPU cang ban, TV cang de tut khung.
Future<int> idleFrames(WidgetTester tester, {int seconds = 3}) async {
  // bo qua frame dau (layout / animation khoi dong)
  await tester.pump(const Duration(milliseconds: 100));

  var frames = 0;
  const step = Duration(milliseconds: 16);
  final steps = seconds * 1000 ~/ 16;
  for (var i = 0; i < steps; i++) {
    if (tester.binding.hasScheduledFrame) frames++;
    await tester.pump(step);
  }
  return frames;
}

/// 20 header panel chart (moi cai co cham Live nhap nhay) ~ man Minutes.
Widget _chartHeaders() => MaterialApp(
  home: Scaffold(
    body: ListView(
      children: [
        for (var i = 0; i < 20; i++)
          UtilityInfoBoxWidgets.header(
            facilityColor: Colors.amber,
            facTitle: 'Fac_A',
            isLoading: false,
            hasError: false,
            err: null,
            boxDeviceId: 'Signal $i',
            plcAddress: 'D$i',
            unit: 'V',
          ),
      ],
    ),
  ),
);

void main() {
  tearDown(() => MotionController.instance.set(MotionLevel.full));

  testWidgets('Motion Full: cham Live nhap nhay -> ve lien tuc', (tester) async {
    MotionController.instance.set(MotionLevel.full);
    await tester.pumpWidget(_chartHeaders());

    final frames = await idleFrames(tester);
    // ignore: avoid_print
    print('[idle frames / 3s] Motion Full    : $frames');
    expect(frames, greaterThan(100));
  });

  testWidgets('Motion Reduced: dung yen -> 0 frame', (tester) async {
    MotionController.instance.set(MotionLevel.reduced);
    await tester.pumpWidget(_chartHeaders());

    final frames = await idleFrames(tester);
    // ignore: avoid_print
    print('[idle frames / 3s] Motion Reduced : $frames');
    expect(frames, 0);
  });

  testWidgets('Doi Full -> Reduced khi dang chay: dung ngay', (tester) async {
    MotionController.instance.set(MotionLevel.full);
    await tester.pumpWidget(_chartHeaders());
    expect(await idleFrames(tester, seconds: 1), greaterThan(0));

    MotionController.instance.set(MotionLevel.reduced);
    await tester.pump();
    expect(await idleFrames(tester, seconds: 1), 0);

    // bat lai -> chay lai
    MotionController.instance.set(MotionLevel.full);
    await tester.pump();
    expect(await idleFrames(tester, seconds: 1), greaterThan(0));
  });
}

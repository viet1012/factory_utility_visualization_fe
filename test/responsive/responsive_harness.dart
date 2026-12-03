// Tien ich chung cho test responsive: font that + bat loi tran layout.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vung noi dung that cua app (da tru sidebar ~64px).
const responsiveSizes = {
  'TV 1920x1080': Size(1856, 1080),
  'desktop 1440x900': Size(1376, 900),
  'laptop 1366x768': Size(1302, 768),
  'small laptop 1280x720': Size(1216, 720),
  'tablet landscape 1024x768': Size(960, 768),
  'tablet portrait 820x1180': Size(756, 1180),
};

/// Font mac dinh cua flutter_test co ky tu vuong (rong hon chu that nhieu)
/// -> nap Roboto cua du an (Ucs: Inter, du phong Roboto) de do chu dung.
Future<void> loadAppFonts() async {
  final file = File('assets/fonts/Roboto/Roboto-VariableFont_wdth.ttf');
  if (!file.existsSync()) return;
  final bytes = await file.readAsBytes();
  for (final family in ['Roboto', 'Inter']) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    await loader.load();
  }
}

/// Bat loi TRAN LAYOUT (bo qua loi khac nhu anh / mang trong test).
/// Tra ve danh sach "thong bao @ lib/file.dart:dong".
class OverflowCatcher {
  final List<String> overflows = [];
  FlutterExceptionHandler? _previous;

  void start() {
    _previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString();
      if (!text.contains('overflowed')) return;
      final full = details.toString(minLevel: DiagnosticLevel.debug);
      final where = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(full)?.group(0);
      overflows.add('${text.split('\n').first}  @ $where');
    };
  }

  void stop() => FlutterError.onError = _previous;

  String get report => overflows.toSet().join('\n');
}

void setTestSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

import 'package:flutter/foundation.dart';

/// Ngoai web: khong co Fullscreen API -> khong lam gi.
abstract final class BrowserFullscreen {
  static bool get isActive => false;

  static Future<void> enter() async {}

  static Future<void> exit() async {}

  static VoidCallback listen(VoidCallback onChange) => () {};
}

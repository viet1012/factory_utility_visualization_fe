import 'package:flutter/services.dart';

/// Ngoai web: Clipboard cua Flutter. Tra ve `true` neu copy thanh cong.
Future<bool> copyTextToClipboard(String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  } catch (_) {
    return false;
  }
}

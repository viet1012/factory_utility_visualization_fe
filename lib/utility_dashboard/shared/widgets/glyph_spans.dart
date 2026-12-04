import 'package:flutter/material.dart';

/// Ky hieu ve bang Material Icons (font dong goi trong app) thay cho ky tu
/// ▲ ▼ ⚠: Roboto (font cua app) khong co cac glyph nay, va Flutter web chi
/// tai font du phong tu fonts.gstatic.com -> mang noi bo (khong internet) se
/// hien o vuong.

/// Mui ten ▲ (up) / ▼ (down) dat trong `Text.rich`, co theo [fontSize].
InlineSpan arrowSpan(bool up, Color color, double fontSize) {
  return WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Padding(
      padding: const EdgeInsets.only(right: 1),
      child: Icon(
        up ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
        size: fontSize * 1.6,
        color: color,
      ),
    ),
  );
}

/// Icon canh bao ⚠ dat trong `Text.rich`, co theo [fontSize].
InlineSpan warningSpan(Color color, double fontSize) {
  return WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Padding(
      padding: const EdgeInsets.only(right: 3),
      child: Icon(
        Icons.warning_amber_rounded,
        size: fontSize * 1.15,
        color: color,
      ),
    ),
  );
}

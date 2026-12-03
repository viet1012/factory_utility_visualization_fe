import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'app_theme_controller.dart';

/// Giao dien dang dung:
/// - [modern]: UI moi (Overview tokens [Ucs], sidebar icon).
/// - [classic]: UI cu cua nhanh `main`, snapshot trong `lib/legacy_ui/`.
enum UiStyle { modern, classic }

/// Chuyen qua lai UI moi / UI cu. Ghi nho lua chon trong localStorage.
///
/// UI cu chi co che do toi: o [UiStyle.classic] bo loc sang (smart invert)
/// bi tat, chon lua sang / toi van giu cho lan quay lai UI moi.
class UiStyleController extends ChangeNotifier {
  UiStyleController._() : _style = _readStored();

  static final UiStyleController instance = UiStyleController._();

  static const String _storageKey = 'ucs.uiStyle';

  UiStyle _style;

  UiStyle get style => _style;
  bool get isClassic => _style == UiStyle.classic;

  Future<void> toggle() =>
      setStyle(isClassic ? UiStyle.modern : UiStyle.classic);

  /// Doi giao dien sau tam rem (dung chung hieu ung voi doi sang / toi).
  Future<void> setStyle(UiStyle value) {
    if (value == _style) return Future.value();

    final theme = AppThemeController.instance;
    return theme.runWithCurtain(
      // Rem mang mau cua giao dien dich.
      toLight: value == UiStyle.modern && theme.isLight,
      apply: () => _apply(value),
    );
  }

  void _apply(UiStyle value) {
    if (value == _style) return;
    _style = value;
    _writeStored(value);
    notifyListeners();
  }

  static UiStyle _readStored() {
    try {
      return web.window.localStorage.getItem(_storageKey) == 'classic'
          ? UiStyle.classic
          : UiStyle.modern;
    } catch (_) {
      return UiStyle.modern;
    }
  }

  static void _writeStored(UiStyle value) {
    try {
      web.window.localStorage.setItem(_storageKey, value.name);
    } catch (_) {
      // localStorage bi chan: chi mat ghi nho.
    }
  }
}

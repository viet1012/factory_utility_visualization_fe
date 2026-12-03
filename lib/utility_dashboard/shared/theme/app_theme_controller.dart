import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Ham chay hieu ung chuyen theme (rem cua). [apply] phai duoc goi dung 1 lan
/// khi rem da dong kin.
typedef ThemeTransitionRunner =
    Future<void> Function({required bool toLight, required VoidCallback apply});

/// Che do sang / toi cua toan app.
///
/// UI goc duoc thiet ke cho nen toi (token [Ucs] + mau hard-code). Che do
/// sang = bo loc "smart invert" dat o goc app (xem `smart_invert_filter.dart`),
/// nen moi man (ke ca dialog, route push) doi theo ma khong can sua tung mau.
class AppThemeController extends ChangeNotifier {
  AppThemeController._() : _isLight = _readStored();

  static final AppThemeController instance = AppThemeController._();

  static const String _storageKey = 'ucs.themeMode';

  bool _isLight;
  bool _transitioning = false;
  ThemeTransitionRunner? _runner;

  bool get isLight => _isLight;

  /// Rem dang dong / mo: chan bam toggle lien tiep.
  bool get isTransitioning => _transitioning;

  /// Host hieu ung (CurtainThemeHost) dang ky khi mount.
  void attachRunner(ThemeTransitionRunner runner) => _runner = runner;

  void detachRunner(ThemeTransitionRunner runner) {
    if (identical(_runner, runner)) _runner = null;
  }

  Future<void> toggle() => setLight(!_isLight);

  Future<void> setLight(bool value) async {
    if (value == _isLight) return;
    await runWithCurtain(toLight: value, apply: () => _apply(value));
  }

  /// Chay hieu ung rem cho thay doi khac theme (vd. doi UI moi / cu):
  /// [apply] goi khi rem dong kin. [toLight] = mau rem.
  Future<void> runWithCurtain({
    required bool toLight,
    required VoidCallback apply,
  }) async {
    if (_transitioning) return;

    final runner = _runner;
    if (runner == null) {
      apply();
      return;
    }

    _transitioning = true;
    notifyListeners();
    try {
      await runner(toLight: toLight, apply: apply);
    } finally {
      _transitioning = false;
      notifyListeners();
    }
  }

  void _apply(bool value) {
    if (value == _isLight) return;
    _isLight = value;
    _writeStored(value);
    notifyListeners();
  }

  static bool _readStored() {
    try {
      return web.window.localStorage.getItem(_storageKey) == 'light';
    } catch (_) {
      return false;
    }
  }

  static void _writeStored(bool isLight) {
    try {
      web.window.localStorage.setItem(_storageKey, isLight ? 'light' : 'dark');
    } catch (_) {
      // localStorage bi chan (private mode...): chi mat ghi nho, khong loi.
    }
  }
}

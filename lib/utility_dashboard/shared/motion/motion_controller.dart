import 'package:flutter/widgets.dart';

import '../storage/web_storage.dart';

/// Muc hieu ung cua toan app, ghi nho theo may (localStorage).
///
/// - [full]: day du hieu ung trang tri (cham LIVE nhap nhay, xe chay, mascot,
///   mua, nen dong...).
/// - [reduced]: tat moi hieu ung CHAY LIEN TUC (lap vo han) -> man dung yen
///   khong ve lai frame nao (0 fps khi so lieu khong doi). Hieu ung ngan khi
///   tuong tac / chuyen canh van giu. Nen dung cho TV treo tuong.
///
/// Ly do: Flutter web ve lai ca scene moi frame; mot cham nhap nhay nho cung
/// bat ca man (ke ca blur, bo loc dao mau che do sang) ve lai 60 lan / giay.
enum MotionLevel { full, reduced }

class MotionController extends ChangeNotifier {
  MotionController._() : _level = _readStored();

  static final MotionController instance = MotionController._();

  static const String _storageKey = 'ucs.motion';

  MotionLevel _level;

  MotionLevel get level => _level;

  /// Hieu ung lap vo han duoc phep chay.
  bool get ambient => _level == MotionLevel.full;

  void toggle() =>
      set(ambient ? MotionLevel.reduced : MotionLevel.full);

  void set(MotionLevel value) {
    if (value == _level) return;
    _level = value;
    _writeStored(value);
    notifyListeners();
  }

  static MotionLevel _readStored() {
    try {
      return storageGet(_storageKey) == 'reduced'
          ? MotionLevel.reduced
          : MotionLevel.full;
    } catch (_) {
      return MotionLevel.full;
    }
  }

  static void _writeStored(MotionLevel level) {
    try {
      storageSet(_storageKey, level.name);
    } catch (_) {
      // localStorage bi chan: chi mat ghi nho.
    }
  }
}

/// Gan [AnimationController] lap vo han vao [MotionController]: chi `repeat`
/// khi hieu ung duoc phep VA dieu kien rieng cua widget dung (vd. dang mua,
/// khong loi); nguoc lai dung o [restValue] (khung hinh tinh dep nhat).
///
/// ```dart
/// class _S extends State<W> with SingleTickerProviderStateMixin, AmbientMotion {
///   late final _c = AnimationController(vsync: this, duration: ...);
///   @override
///   void initState() {
///     super.initState();
///     bindAmbient(_c, when: () => widget.animate);
///   }
///   @override
///   void didUpdateWidget(W old) { super.didUpdateWidget(old); syncAmbient(); }
/// }
/// ```
mixin AmbientMotion<T extends StatefulWidget> on State<T> {
  final List<_AmbientBinding> _ambient = [];
  bool _listening = false;

  /// Hieu ung trang tri lap vo han dang duoc phep (theo cong tac Motion).
  bool get ambientAllowed => MotionController.instance.ambient;

  void bindAmbient(
    AnimationController controller, {
    bool reverse = false,
    double restValue = 0,
    bool Function()? when,
  }) {
    _ambient.add(_AmbientBinding(controller, reverse, restValue, when));
    if (!_listening) {
      _listening = true;
      MotionController.instance.addListener(_onMotionChanged);
    }
    _apply(_ambient.last);
  }

  /// Goi lai khi dieu kien `when` co the da doi (didUpdateWidget, setState).
  void syncAmbient() {
    for (final binding in _ambient) {
      _apply(binding);
    }
  }

  /// Ghi de neu widget can phan ung them (vd. setState de doi giao dien tinh).
  void onAmbientChanged() {}

  void _onMotionChanged() {
    if (!mounted) return;
    syncAmbient();
    onAmbientChanged();
  }

  void _apply(_AmbientBinding b) {
    final run = ambientAllowed && (b.when?.call() ?? true);
    if (run) {
      if (!b.controller.isAnimating) b.controller.repeat(reverse: b.reverse);
    } else if (b.controller.isAnimating || b.controller.value != b.restValue) {
      b.controller
        ..stop()
        ..value = b.restValue;
    }
  }

  @override
  void dispose() {
    if (_listening) {
      MotionController.instance.removeListener(_onMotionChanged);
    }
    super.dispose();
  }
}

class _AmbientBinding {
  final AnimationController controller;
  final bool reverse;
  final double restValue;
  final bool Function()? when;

  _AmbientBinding(this.controller, this.reverse, this.restValue, this.when);
}

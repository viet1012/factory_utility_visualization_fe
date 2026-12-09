import 'dart:async';

/// Thoi gian animate o lan ve dau cua mot chart.
const int kFirstPaintAnimationMs = 300;

/// Chi animate o lan ve dau co du lieu; sau khi animation chay xong, moi lan
/// build sau (polling, doi range, resize) tra 0 de Syncfusion ve thang, khong
/// chay lai animation.
///
/// Giu nguyen [kFirstPaintAnimationMs] cho toi khi animation ket thuc: neu doi
/// sang 0 ngay frame ke tiep (luc chart con dang animate, vd grid nhieu the
/// rebuild khi tung lo du lieu ve) Syncfusion co the chi ve truc ma khong ve
/// duong cho toi lan cap nhat sau.
///
/// Giu mot instance trong State cua chart:
/// ```dart
/// final _animation = FirstPaintAnimation();
/// ...
/// animationDuration: _animation.duration(),
/// ```
class FirstPaintAnimation {
  bool _painted = false;
  Timer? _timer;

  /// [hasData] = false: chua tinh la lan ve dau (vd dang skeleton).
  double duration({bool hasData = true}) {
    if (_painted || !hasData) return 0;

    _timer ??= Timer(
      const Duration(milliseconds: kFirstPaintAnimationMs + 100),
      () => _painted = true,
    );

    return kFirstPaintAnimationMs.toDouble();
  }
}

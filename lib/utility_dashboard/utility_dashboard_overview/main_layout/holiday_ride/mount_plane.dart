part of '../holiday_ride.dart';

// ============================================================
// LE QUOC GIA: MAY BAY CANH QUAT KEO CO DO SAO VANG
// ============================================================

/// Robot ngoi trong buong lai ho (than may bay ve DE len phan duoi robot);
/// phia sau keo la co do sao vang tung bay.
class _PlaneMount extends _RideMount {
  const _PlaneMount();

  @override
  Size get design => const Size(400, 130);

  /// Hong robot trong buong lai (thap hon mep buong ~14 don vi).
  @override
  Offset get seat => const Offset(300, 66);

  @override
  double get scaleToRider => 4.0;

  @override
  double get tempo => 1.2;

  @override
  double get bobAmp => .015;

  @override
  double get bounceAmp => .008;

  @override
  double get pitchGain => .8;

  @override
  double get maxPitch => .35;

  @override
  double get leanForward => .04;

  /// Sao vang / giay do roi tu giua la co.
  @override
  Offset get trailFrom => const Offset(1.6, .3);

  @override
  Offset get glowAt => const Offset(.2, .45);

  @override
  Size get glowSize => const Size(1.6, .3);

  @override
  bool hasFront(_MountFrame f) => true;

  // ── co ──
  static const double _hoist = 170, _flagLen = 114, _flagTop = 32;
  static const double _flagH = 76;

  /// Do gon song cua co tai [u] (0 = can co, 1 = mep bay).
  static double _wave(double phase, double u) =>
      math.sin(phase * 1.6 - u * 5.5) * (2 + 9 * u);

  @override
  void paintBack(Canvas c, _MountFrame f) {
    final ph = f.phase;
    final pics = _pictures;
    _flag(c, ph);
    c.drawPicture(pics.back);
  }

  void _flag(Canvas c, double ph) {
    const n = 12;
    final dy = [for (var i = 0; i <= n; i++) _wave(ph, i / n)];
    Offset top(int i) => Offset(_hoist - _flagLen * i / n, _flagTop + dy[i]);
    Offset bot(int i) =>
        Offset(_hoist - _flagLen * i / n, _flagTop + _flagH + dy[i]);

    // day keo: duoi may bay -> 2 dau can co
    const hook = Offset(220, 56);
    final rope = _stroke(const Color(0xFF5D6670), 1.2);
    c.drawLine(hook, const Offset(196, 72), rope);
    c.drawLine(const Offset(196, 72), top(0), rope);
    c.drawLine(const Offset(196, 72), bot(0), rope);

    final cloth = Path()..moveTo(top(0).dx, top(0).dy);
    for (var i = 1; i <= n; i++) {
      cloth.lineTo(top(i).dx, top(i).dy);
    }
    for (var i = n; i >= 0; i--) {
      cloth.lineTo(bot(i).dx, bot(i).dy);
    }
    cloth.close();
    c.drawPath(
      cloth.shift(const Offset(0, 3)),
      Paint()..color = Colors.black.withValues(alpha: .18),
    );
    c.drawPath(cloth, Paint()..color = const Color(0xFFDA251D));

    // sao vang 5 canh giua co, theo nep song
    final mid = n ~/ 2;
    final slope = (dy[mid + 1] - dy[mid - 1]) / (2 * _flagLen / n);
    _drawUnit(
      c,
      _unitStar,
      Offset(_hoist - _flagLen / 2, _flagTop + _flagH / 2 + dy[mid]),
      _flagH * .3,
      -math.atan(slope) * .6,
      Paint()..color = const Color(0xFFFFFF00),
    );

    // bong nep vai: dai sang / toi theo do doc cua song
    for (var i = 0; i < n; i++) {
      final s = (dy[i + 1] - dy[i]) * .05;
      if (s.abs() < .01) continue;
      final strip = Path()
        ..moveTo(top(i).dx, top(i).dy)
        ..lineTo(top(i + 1).dx, top(i + 1).dy)
        ..lineTo(bot(i + 1).dx, bot(i + 1).dy)
        ..lineTo(bot(i).dx, bot(i).dy)
        ..close();
      c.drawPath(
        strip,
        Paint()
          ..color = (s > 0 ? Colors.white : Colors.black).withValues(
            alpha: s.abs().clamp(0.0, .22),
          ),
      );
    }
    // can co
    c.drawLine(
      top(0) + const Offset(0, -2),
      bot(0) + const Offset(0, 2),
      _stroke(const Color(0xFF455A64), 3),
    );
  }

  @override
  void paintFront(Canvas c, _MountFrame f) {
    final pics = _pictures;
    c.drawPicture(pics.front);
    // canh quat quay: 2 la chieu len mat phang dung (co dan theo goc)
    const hub = Offset(391, 72);
    c.drawOval(
      Rect.fromCenter(center: hub, width: 8, height: 72),
      Paint()..color = Colors.white.withValues(alpha: .14),
    );
    final blade = _stroke(const Color(0xFF37474F).withValues(alpha: .85), 5);
    for (final off in const [0.0, math.pi / 2]) {
      final a = f.t * 47 + off;
      final l = math.cos(a) * 34;
      c.drawLine(hub + Offset(0, -l), hub + Offset(0, l), blade);
    }
    c.drawPicture(pics.spinner);
  }

  static ({ui.Picture back, ui.Picture front, ui.Picture spinner})? _cache;

  static ({ui.Picture back, ui.Picture front, ui.Picture spinner})
  get _pictures => _cache ??= (
    back: _record(_back),
    front: _record(_front),
    spinner: _record(_spinner),
  );

  /// Sau robot: canh xa, duoi dung + sao, lung ghe, long buong lai.
  static void _back(Canvas c) {
    // canh ngang duoi + canh chinh phia xa (toi)
    final far = Paint()..color = const Color(0xFF9A1B1B);
    c.drawOval(
      Rect.fromCenter(center: const Offset(238, 58), width: 46, height: 7),
      far,
    );
    c.drawPath(
      Path()
        ..moveTo(290, 74)
        ..lineTo(344, 72)
        ..quadraticBezierTo(354, 73, 346, 78)
        ..lineTo(292, 80)
        ..close(),
      far,
    );
    // duoi dung do + sao vang
    final fin = Path()
      ..moveTo(230, 48)
      ..lineTo(216, 14)
      ..quadraticBezierTo(214, 6, 223, 6)
      ..lineTo(236, 6)
      ..quadraticBezierTo(244, 7, 247, 15)
      ..lineTo(264, 52)
      ..close();
    c.drawPath(
      fin,
      _grad(
        const Rect.fromLTRB(214, 6, 264, 52),
        const [Color(0xFFEF5350), Color(0xFFC62828)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    );
    c.drawPath(fin, _stroke(const Color(0xFF8E1B1B), 1.2));
    _drawUnit(
      c,
      _unitStar,
      const Offset(234, 25),
      8,
      0,
      Paint()..color = const Color(0xFFFFEB3B),
    );
    // lung ghe da + long buong lai toi
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(264, 30, 278, 56),
        const Radius.circular(6),
      ),
      _grad(
        const Rect.fromLTRB(264, 30, 278, 56),
        const [Color(0xFF8D6E63), Color(0xFF4E342E)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(300, 53), width: 56, height: 10),
      Paint()..color = const Color(0xFF1F2328),
    );
  }

  static Path get _fuselage => Path()
    ..moveTo(388, 74)
    ..cubicTo(388, 58, 374, 50, 350, 50)
    ..lineTo(322, 50)
    ..lineTo(268, 53)
    ..cubicTo(250, 54, 236, 50, 224, 40)
    ..lineTo(218, 44)
    ..cubicTo(226, 62, 248, 80, 280, 86)
    ..lineTo(340, 90)
    ..cubicTo(372, 90, 388, 86, 388, 74)
    ..close();

  /// Truoc robot: than may bay (che hong robot), soc do, canh gan, kinh
  /// chan gio, banh xe.
  static void _front(Canvas c) {
    final body = _fuselage;
    const bounds = Rect.fromLTRB(218, 40, 388, 90);
    c.drawPath(
      body,
      _grad(
        bounds,
        const [Colors.white, Color(0xFFECEFF1), Color(0xFFB0BEC5)],
        stops: const [0, .45, 1],
      ),
    );
    c.save();
    c.clipPath(body);
    // soc do + chi vang doc than
    c.drawPath(
      Path()
        ..moveTo(218, 60)
        ..cubicTo(260, 64, 320, 66, 392, 64)
        ..lineTo(392, 73)
        ..cubicTo(320, 75, 260, 73, 218, 69)
        ..close(),
      Paint()..color = const Color(0xFFDA251D),
    );
    c.drawPath(
      Path()
        ..moveTo(218, 71)
        ..cubicTo(260, 75, 320, 77, 392, 75),
      _stroke(const Color(0xFFFFD600), 1.6),
    );
    // mui may (vo dong) + duong ghep tam
    c.drawRect(
      const Rect.fromLTRB(366, 40, 392, 96),
      _grad(const Rect.fromLTRB(366, 40, 392, 96), const [
        Color(0xFFCFD8DC),
        Color(0xFF78909C),
      ]),
    );
    final seam = _stroke(const Color(0xFF90A4AE), .8);
    for (final x in const [250.0, 340.0, 366.0]) {
      c.drawLine(Offset(x, 40), Offset(x, 96), seam);
    }
    c.restore();
    c.drawPath(body, _stroke(const Color(0xFF78909C), 1.2));
    // vien sang tren lung
    c.drawLine(
      const Offset(326, 52),
      const Offset(360, 52),
      _stroke(Colors.white, 1.6),
    );
    // mep buong lai boc da
    c.drawLine(
      const Offset(276, 52.5),
      const Offset(322, 50.5),
      _stroke(const Color(0xFF3E2723), 4.4),
    );
    c.drawLine(
      const Offset(278, 51.5),
      const Offset(320, 49.6),
      _stroke(const Color(0xFF8D6E63), 1.4),
    );
    // kinh chan gio
    final glass = Path()
      ..moveTo(322, 50)
      ..lineTo(330, 33)
      ..quadraticBezierTo(333, 29, 337, 33)
      ..lineTo(343, 50)
      ..close();
    c.drawPath(glass, Paint()..color = const Color(0x6681D4FA));
    c.drawPath(glass, _stroke(Colors.white.withValues(alpha: .75), 1.2));
    c.drawLine(
      const Offset(329, 46),
      const Offset(333, 36),
      _stroke(Colors.white.withValues(alpha: .8), 1.2),
    );
    // canh ngang duoi + canh chinh phia gan (do)
    c.drawOval(
      Rect.fromCenter(center: const Offset(242, 64), width: 50, height: 9),
      _grad(const Rect.fromLTRB(217, 60, 267, 69), const [
        Color(0xFFEF5350),
        Color(0xFFB71C1C),
      ]),
    );
    final wing = Path()
      ..moveTo(282, 80)
      ..lineTo(352, 79)
      ..quadraticBezierTo(366, 82, 354, 90)
      ..lineTo(288, 95)
      ..quadraticBezierTo(272, 90, 282, 80)
      ..close();
    c.drawPath(
      wing,
      _grad(
        const Rect.fromLTRB(272, 79, 366, 95),
        const [Color(0xFFEF5350), Color(0xFFC62828), Color(0xFF8E1B1B)],
        stops: const [0, .5, 1],
      ),
    );
    c.drawLine(
      const Offset(286, 82),
      const Offset(350, 81),
      _stroke(Colors.white.withValues(alpha: .35), 1.2),
    );
    _drawUnit(
      c,
      _unitStar,
      const Offset(318, 87),
      5,
      0,
      Paint()..color = const Color(0xFFFFEB3B),
    );
    // cang + banh xe
    c.drawLine(
      const Offset(318, 92),
      const Offset(322, 108),
      _stroke(const Color(0xFF607D8B), 3),
    );
    c.drawCircle(
      const Offset(322, 110),
      7.5,
      Paint()..color = const Color(0xFF263238),
    );
    c.drawCircle(
      const Offset(322, 110),
      3,
      Paint()..color = const Color(0xFFB0BEC5),
    );
  }

  /// Chop mui canh quat bac (ve tren canh quat).
  static void _spinner(Canvas c) {
    final cone = Path()
      ..moveTo(386, 62)
      ..quadraticBezierTo(404, 72, 386, 82)
      ..close();
    c.drawPath(
      cone,
      _grad(
        const Rect.fromLTRB(386, 62, 400, 82),
        const [Color(0xFFFFF59D), Color(0xFFFFC940), Color(0xFFB8860B)],
        stops: const [0, .45, 1],
      ),
    );
  }
}

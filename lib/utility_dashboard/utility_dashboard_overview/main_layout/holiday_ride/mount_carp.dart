part of '../holiday_ride.dart';

// ============================================================
// TET: CA CHEP VANG (boi uon trong khong trung, vay do, rau rong)
// ============================================================

class _CarpMount extends _RideMount {
  const _CarpMount();

  @override
  Size get design => const Size(220, 120);

  /// Tren lung, truoc vay lung (vay lung lam "lung ghe").
  @override
  Offset get seat => const Offset(122, 37);

  @override
  double get sink => 4;

  @override
  double get scaleToRider => 2.2;

  @override
  double get tempo => 1.4;

  @override
  double get bobAmp => .035;

  @override
  double get bounceAmp => .015;

  @override
  double get pitchGain => .5;

  @override
  Offset get trailFrom => const Offset(1.15, .25);

  @override
  Offset get glowAt => const Offset(0, .55);

  @override
  Size get glowSize => const Size(1.9, .35);

  @override
  void sway(Canvas c, double phase) {
    // than uon nhe quanh giua bung
    c.translate(126, 62);
    c.rotate(math.sin(phase) * .03);
    c.translate(-126, -62);
  }

  /// Day cuong lua do buoc vong vang o mieng ca.
  @override
  Offset? reinRing(double phase) => const Offset(203, 69);

  @override
  (Color, Color) get reinColors =>
      (const Color(0xFFFFD54F), const Color(0xFFD32F2F));

  static const _finRed = Color(0xFFF4511E);
  static const _finGold = Color(0xFFFFB300);

  @override
  void paintBack(Canvas c, _MountFrame f) {
    final ph = f.phase;
    sway(c, ph);
    final pics = _pictures;

    // vay nguc phia xa (toi hon)
    _fin(c, pics.pecFar, const Offset(146, 80), .75 + math.sin(ph + 1.6) * .3);
    // duoi quat: lech nhip voi than -> boi uon
    c.save();
    c.translate(50, 64);
    c.rotate(math.sin(ph - 1.2) * .28);
    c.scale(1, 1 + math.sin(ph - 1.2) * .06);
    c.drawPicture(pics.tail);
    c.restore();
    _fin(c, pics.small, const Offset(74, 76), .9 + math.sin(ph - .8) * .2);

    c.drawPicture(pics.body);
    if (f.rider) {
      _softOval(
        c,
        Rect.fromCenter(center: const Offset(122, 41), width: 50, height: 9),
        Colors.black.withValues(alpha: .35),
        2.4,
      );
    }
    // vay bung + vay nguc gan
    _fin(c, pics.small, const Offset(112, 90), .6 + math.sin(ph + .4) * .25);
    _fin(c, pics.pec, const Offset(154, 82), .55 + math.sin(ph + 1.2) * .35);

    // rau rong vang uon theo nhip
    final w1 = math.sin(ph * 1.2), w2 = math.sin(ph * 1.2 + 1.1);
    final whisker = _stroke(const Color(0xFFFFD54F), 1.7);
    c.drawPath(
      Path()
        ..moveTo(201, 70)
        ..quadraticBezierTo(216, 80 + w1 * 4, 210 + w1 * 5, 98)
        ..quadraticBezierTo(206 + w1 * 3, 106, 214 + w1 * 2, 110),
      whisker,
    );
    c.drawPath(
      Path()
        ..moveTo(196, 73)
        ..quadraticBezierTo(204, 92 + w2 * 3, 192 + w2 * 5, 102)
        ..quadraticBezierTo(186 + w2 * 3, 108, 190 + w2 * 2, 114),
      whisker,
    );
  }

  void _fin(Canvas c, ui.Picture pic, Offset at, double angle) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    c.drawPicture(pic);
    c.restore();
  }

  static ({
    ui.Picture body,
    ui.Picture tail,
    ui.Picture pec,
    ui.Picture pecFar,
    ui.Picture small,
  })?
  _cache;

  static ({
    ui.Picture body,
    ui.Picture tail,
    ui.Picture pec,
    ui.Picture pecFar,
    ui.Picture small,
  })
  get _pictures => _cache ??= (
    body: _record(_body),
    tail: _record(_tail),
    pec: _record((c) => _finShape(c, 26)),
    pecFar: _record((c) => _finShape(c, 26, far: true)),
    small: _record((c) => _finShape(c, 16)),
  );

  /// Vay hinh giot nuoc chia ve sau - xuong, goc tai (0, 0), nan vay.
  /// [far]: vay phia ben kia than (toi hon).
  static void _finShape(Canvas c, double len, {bool far = false}) {
    final p = Path()
      ..moveTo(0, -3)
      ..quadraticBezierTo(len * .5, len * .3, len * .15, len)
      ..quadraticBezierTo(-len * .35, len * .55, 0, -3)
      ..close();
    c.drawPath(
      p,
      _grad(
        Rect.fromLTRB(-len * .4, -3, len * .5, len),
        far
            ? const [Color(0xFFB36B00), Color(0xFF9C2E12)]
            : [_finGold.withValues(alpha: .95), _finRed.withValues(alpha: .85)],
      ),
    );
    final ray = _stroke(Colors.white.withValues(alpha: .3), .8);
    for (var i = 0; i < 3; i++) {
      final e = Offset(-len * .15 + i * len * .15, len * .8);
      c.drawLine(Offset.zero, e, ray);
    }
  }

  /// Duoi quat 2 thuy, goc tai (0, 0) = cuong duoi.
  static void _tail(Canvas c) {
    final p = Path()
      ..moveTo(3, -4)
      ..cubicTo(-12, -14, -30, -34, -48, -42)
      ..cubicTo(-42, -24, -34, -9, -24, 0)
      ..cubicTo(-34, 9, -42, 26, -46, 42)
      ..cubicTo(-30, 34, -12, 14, 3, 4)
      ..close();
    c.drawPath(
      p,
      _grad(
        const Rect.fromLTRB(-48, -42, 3, 42),
        [
          _finRed.withValues(alpha: .9),
          _finGold,
          _finRed.withValues(alpha: .9),
        ],
        stops: const [0, .5, 1],
      ),
    );
    // nan duoi + mep sang
    final ray = _stroke(Colors.white.withValues(alpha: .28), .9);
    for (var i = 0; i < 7; i++) {
      final a = -.85 + i * .28;
      c.drawLine(Offset.zero, Offset(-math.cos(a) * 44, math.sin(a) * 44), ray);
    }
    c.drawPath(p, _stroke(const Color(0x66FFE082), 1.1));
  }

  static void _body(Canvas c) {
    // vay lung phia sau cho ngoi (ve truoc than)
    final dorsal = Path()
      ..moveTo(106, 37)
      ..cubicTo(98, 18, 82, 10, 60, 12)
      ..cubicTo(70, 22, 70, 38, 64, 52)
      ..close();
    c.drawPath(
      dorsal,
      _grad(const Rect.fromLTRB(60, 10, 106, 52), [
        _finRed,
        _finGold.withValues(alpha: .95),
      ]),
    );
    final ray = _stroke(Colors.white.withValues(alpha: .3), .9);
    for (var i = 0; i < 5; i++) {
      final f = i / 4;
      c.drawLine(
        Offset(100 - f * 30, 38 + f * 10),
        Offset(92 - f * 26, 18 - f * 4 + f * f * 6),
        ray,
      );
    }

    final body = Path()
      ..moveTo(204, 66)
      ..cubicTo(200, 44, 172, 33, 140, 33)
      ..cubicTo(110, 33, 82, 42, 62, 54)
      ..quadraticBezierTo(54, 58, 48, 60)
      ..lineTo(48, 68)
      ..quadraticBezierTo(56, 70, 64, 74)
      ..cubicTo(88, 88, 120, 93, 150, 91)
      ..cubicTo(182, 89, 202, 81, 204, 66)
      ..close();
    c.drawPath(
      body.shift(const Offset(0, 3)),
      Paint()..color = Colors.black.withValues(alpha: .16),
    );
    const bounds = Rect.fromLTRB(48, 33, 204, 93);
    c.drawPath(
      body,
      _grad(
        bounds,
        const [
          Color(0xFFE65100),
          Color(0xFFFFA000),
          Color(0xFFFFC94D),
          Color(0xFFFFF3C4),
        ],
        stops: const [0, .35, .65, 1],
      ),
    );

    c.save();
    c.clipPath(body);
    // vay ca xep lop (cung mo ve phia duoi)
    final scale = _stroke(const Color(0xFFB45309).withValues(alpha: .38), 1.1);
    final glint = Paint()..color = Colors.white.withValues(alpha: .22);
    var row = 0;
    for (var y = 38.0; y < 92; y += 9, row++) {
      for (var x = 66.0 + (row.isOdd ? 5.5 : 0); x < 168; x += 11) {
        c.drawArc(
          Rect.fromCircle(center: Offset(x, y), radius: 6.2),
          math.pi / 2,
          math.pi,
          false,
          scale,
        );
        c.drawCircle(Offset(x - 2.5, y - 2), 1.1, glint);
      }
    }
    // duong ben than
    c.drawPath(
      Path()
        ..moveTo(60, 62)
        ..cubicTo(100, 58, 140, 58, 172, 62),
      _stroke(const Color(0xFFB45309).withValues(alpha: .45), 1.2),
    );
    // dau ca (vung mang ma) sang hon, khong vay
    c.drawPath(
      Path()
        ..moveTo(172, 30)
        ..cubicTo(162, 52, 162, 72, 174, 96)
        ..lineTo(220, 96)
        ..lineTo(220, 30)
        ..close(),
      _grad(const Rect.fromLTRB(160, 30, 210, 96), const [
        Color(0xFFFFB74D),
        Color(0xFFFFE082),
        Color(0xFFFFF8E1),
      ]),
    );
    c.restore();
    // nap mang
    c.drawPath(
      Path()
        ..moveTo(176, 42)
        ..quadraticBezierTo(166, 64, 178, 86),
      _stroke(const Color(0xFFE65100).withValues(alpha: .55), 1.6),
    );
    // vien sang tren lung
    c.drawPath(
      Path()
        ..moveTo(66, 52)
        ..cubicTo(90, 40, 130, 33, 170, 36),
      _stroke(Colors.white.withValues(alpha: .35), 1.6),
    );

    // khan lua do vien vang lam yen
    final cloth = Path()
      ..moveTo(106, 37)
      ..quadraticBezierTo(122, 31, 140, 34)
      ..lineTo(138, 52)
      ..quadraticBezierTo(122, 57, 108, 53)
      ..close();
    c.drawPath(
      cloth.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.black.withValues(alpha: .2),
    );
    c.drawPath(
      cloth,
      _grad(
        const Rect.fromLTRB(106, 31, 140, 57),
        const [Color(0xFFFF5A4E), Color(0xFFD32F2F), Color(0xFF8E1B1B)],
        stops: const [0, .5, 1],
      ),
    );
    c.drawPath(
      Path()
        ..moveTo(108, 52)
        ..quadraticBezierTo(122, 56, 138, 51),
      _stroke(const Color(0xFFFFD54F), 2),
    );
    // tua vang 2 goc
    for (final o in const [Offset(108, 54), Offset(138, 52)]) {
      c.drawLine(
        o,
        o + const Offset(0, 8),
        _stroke(const Color(0xFFFFC940), 1.6),
      );
      c.drawCircle(
        o + const Offset(0, 9),
        2,
        Paint()..color = const Color(0xFFFFC940),
      );
    }
    // dong xu vang tren khan
    _goldBall(c, const Offset(123, 45), 4.2);
    c.drawRect(
      Rect.fromCenter(center: const Offset(123, 45), width: 2.4, height: 2.4),
      Paint()..color = const Color(0xFF9A6A00),
    );

    // mat to long lanh
    const eye = Offset(188, 53);
    c.drawCircle(eye, 5.6, Paint()..color = Colors.white);
    c.drawCircle(
      eye + const Offset(.8, .4),
      3.6,
      Paint()..color = const Color(0xFF1B110B),
    );
    c.drawCircle(
      eye + const Offset(1.8, -1),
      1.3,
      Paint()..color = Colors.white,
    );
    c.drawArc(
      Rect.fromCircle(center: eye, radius: 7.4),
      math.pi * 1.1,
      math.pi * .7,
      false,
      _stroke(const Color(0xFFE65100), 1.2),
    );
    // mieng + ma hong
    c.drawArc(
      Rect.fromCenter(center: const Offset(199, 70), width: 9, height: 6),
      .2,
      2.2,
      false,
      _stroke(const Color(0xFFB45309), 1.3),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(190, 66), width: 8, height: 4),
      Paint()..color = const Color(0xFFF97583).withValues(alpha: .45),
    );
    // vong vang o mieng (buoc day cuong)
    c.drawCircle(
      const Offset(203, 69),
      2.4,
      _stroke(const Color(0xFFFFD54F), 1.3),
    );
  }
}

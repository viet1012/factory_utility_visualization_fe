part of '../holiday_ride.dart';

// ============================================================
// NOEL: TUAN LOC (phi nuoc dai, day cuong do vien vang)
// ============================================================

class _ReindeerMount extends _RideMount {
  const _ReindeerMount();

  @override
  Size get design => const Size(200, 140);

  /// Giua yen tren lung.
  @override
  Offset get seat => const Offset(96, 47);

  @override
  double get sink => 5;

  @override
  double get scaleToRider => 2.1;

  @override
  double get tempo => 2;

  @override
  double get topExtent => .75;

  /// Diem buoc day cuong o ham thiec (truoc khi cong nhun dau).
  static const Offset _bitRing = Offset(176.5, 33.5);

  static double _headBob(double phase) => math.sin(phase + .8) * 1.6;

  @override
  void sway(Canvas c, double phase) {
    c.translate(98, 70);
    c.rotate(math.sin(phase) * .035);
    c.translate(-98, -70);
  }

  @override
  Offset? reinRing(double phase) => _bitRing + Offset(0, _headBob(phase));

  @override
  bool get reinBell => true;

  static const _furLight = Color(0xFFC8925C);
  static const _fur = Color(0xFF96622F);
  static const _furDark = Color(0xFF5E3B1C);
  static const _cream = Color(0xFFF3E5C8);
  static const _hoof = Color(0xFF2B1D14);
  static const _antler = Color(0xFFEBD5A8);
  static const _antlerDark = Color(0xFF9C7A4C);
  static const _red = Color(0xFFD32F2F);
  static const _redDark = Color(0xFF8E1B1B);
  static const _gold = Color(0xFFFFC940);

  @override
  void paintBack(Canvas c, _MountFrame f) {
    final phase = f.phase;
    final s = math.sin(phase);
    // than nhun nhe theo nhip phi
    sway(c, phase);

    final pics = _pictures;

    _leg(c, const Offset(130, 80), front: true, ph: phase + .7, far: true);
    _leg(c, const Offset(68, 76), front: false, ph: phase + .7, far: true);
    _tail(c, s);

    final headBob = _headBob(phase);
    c.save();
    c.translate(0, headBob);
    c.drawPicture(pics.neck);
    c.restore();

    c.drawPicture(pics.body);
    _leg(c, const Offset(136, 82), front: true, ph: phase, far: false);
    _leg(c, const Offset(64, 78), front: false, ph: phase, far: false);
    c.drawPicture(pics.saddle);
    if (f.rider) {
      // bong mong robot ep xuong chan yen -> thay ro dang "ngoi"
      _softOval(
        c,
        Rect.fromCenter(center: const Offset(96, 52), width: 54, height: 10),
        Colors.black.withValues(alpha: .4),
        2.6,
      );
    }

    c.save();
    c.translate(0, headBob);
    _collar(c, phase);
    _ear(c, s);
    c.drawPicture(pics.head);
    c.restore();
  }

  /// Cac phan KHONG doi theo nhip phi (than, co + gac xa, yen, dau + gac
  /// gan) ghi 1 lan thanh Picture dung chung.
  static ({
    ui.Picture neck,
    ui.Picture body,
    ui.Picture saddle,
    ui.Picture head,
  })?
  _cache;

  static ({
    ui.Picture neck,
    ui.Picture body,
    ui.Picture saddle,
    ui.Picture head,
  })
  get _pictures => _cache ??= () {
    const p = _ReindeerMount();
    return (
      neck: _record((c) {
        p._antlerShape(c, const Offset(153, 9), far: true);
        p._neck(c);
      }),
      body: _record(p._body),
      saddle: _record(p._saddle),
      head: _record((c) {
        p._head(c);
        p._antlerShape(c, const Offset(159, 10), far: false);
      }),
    );
  }();

  Offset _dir(double a) => Offset(math.sin(a), math.cos(a));

  void _leg(
    Canvas c,
    Offset top, {
    required bool front,
    required double ph,
    required bool far,
  }) {
    final sw = math.sin(ph);
    final fold = .5 + .5 * math.cos(ph);
    final double up, low;
    if (front) {
      up = .8 + .45 * sw;
      low = up - (.45 + .75 * fold);
    } else {
      up = -.9 - .35 * sw;
      low = up + (.15 + .55 * fold);
    }
    final knee = top + _dir(up) * 19;
    final foot = knee + _dir(low) * 19;
    final color = far ? _furDark : _fur;

    c.drawLine(top, knee, _stroke(color, 10));
    c.drawLine(knee, foot, _stroke(color, 5.6));
    if (!far) {
      c.drawLine(
        top + const Offset(-1.5, -1),
        knee + const Offset(-1.2, -.5),
        _stroke(Colors.white.withValues(alpha: .16), 2.4),
      );
    }
    // tum long co chan + mong guoc
    final d = _dir(low);
    c.drawCircle(
      foot - d * 2.2,
      3.3,
      Paint()..color = far ? const Color(0xFFBFAE8E) : _cream,
    );
    c.save();
    c.translate(foot.dx + d.dx * 2.2, foot.dy + d.dy * 2.2);
    c.rotate(-low);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 6.4, height: 4.6),
        const Radius.circular(1.6),
      ),
      Paint()..color = _hoof,
    );
    c.restore();
  }

  void _tail(Canvas c, double s) {
    c.save();
    c.translate(52, 58);
    c.rotate(-.3 + s * .25);
    final p = Paint()..color = _cream;
    c.drawCircle(const Offset(-4, -2), 5, p);
    c.drawCircle(const Offset(-8, -5), 3.8, p);
    c.drawCircle(const Offset(-3, -7), 3.4, p);
    c.restore();
  }

  void _body(Canvas c) {
    final body = Path()
      ..moveTo(55, 58)
      ..cubicTo(70, 44, 120, 42, 140, 52)
      ..cubicTo(153, 58, 154, 82, 141, 88)
      ..cubicTo(118, 97, 78, 97, 60, 89)
      ..cubicTo(44, 82, 42, 64, 55, 58)
      ..close();
    c.drawPath(
      body.shift(const Offset(0, 3)),
      Paint()..color = Colors.black.withValues(alpha: .16),
    );
    c.drawPath(
      body,
      _grad(
        body.getBounds(),
        const [_furLight, _fur, _furDark],
        stops: const [0, .55, 1],
      ),
    );
    c.save();
    c.clipPath(body);
    // bung mau kem
    c.drawOval(
      Rect.fromCenter(center: const Offset(100, 95), width: 82, height: 20),
      Paint()..color = _cream.withValues(alpha: .92),
    );
    // co vai / mong sang nhe
    for (final o in const [Offset(128, 64), Offset(66, 64)]) {
      c.drawOval(
        Rect.fromCenter(center: o, width: 26, height: 18),
        Paint()
          ..shader = ui.Gradient.radial(o, 13, [
            Colors.white.withValues(alpha: .14),
            Colors.white.withValues(alpha: 0),
          ]),
      );
    }
    c.restore();
    // vien sang tren lung
    c.drawPath(
      Path()
        ..moveTo(58, 57)
        ..cubicTo(72, 45, 120, 43, 138, 52),
      _stroke(Colors.white.withValues(alpha: .22), 1.4),
    );
  }

  void _neck(Canvas c) {
    final neck = Path()
      ..moveTo(122, 58)
      ..cubicTo(128, 42, 140, 28, 151, 20)
      ..lineTo(166, 28)
      ..cubicTo(158, 42, 153, 62, 147, 82)
      ..close();
    c.drawPath(
      neck,
      _grad(
        neck.getBounds(),
        const [_furLight, _fur],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    );
    // bom long trang duoi co
    final ruff = Paint()..color = _cream;
    for (var i = 0; i < 6; i++) {
      final f = i / 5;
      final p = Offset(160 - 11 * f, 38 + 32 * f);
      c.drawOval(Rect.fromCenter(center: p, width: 8 - f * 2, height: 6), ruff);
    }
  }

  void _saddle(Canvas c) {
    // dai yen vong qua bung
    final girth = Path()
      ..moveTo(103, 60)
      ..lineTo(110, 60)
      ..lineTo(112, 94)
      ..lineTo(105, 95)
      ..close();
    c.drawPath(girth, Paint()..color = _redDark);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(108, 80), width: 8, height: 6),
        const Radius.circular(1.2),
      ),
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final blanket = Path()
      ..moveTo(74, 50)
      ..quadraticBezierTo(96, 42, 120, 48)
      ..lineTo(118, 70)
      ..quadraticBezierTo(97, 77, 77, 71)
      ..close();
    c.drawPath(
      blanket.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.black.withValues(alpha: .22),
    );
    c.drawPath(
      blanket,
      _grad(
        blanket.getBounds(),
        const [Color(0xFFFF5A4E), _red, _redDark],
        stops: const [0, .45, 1],
      ),
    );
    // vien vang o gau + ngoi sao
    c.drawPath(
      Path()
        ..moveTo(118, 69)
        ..quadraticBezierTo(97, 76, 77, 70),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = _gold,
    );
    for (var i = 0; i < 5; i++) {
      final x = 80.0 + i * 9;
      final y = 71.5 + math.sin((i / 4) * math.pi) * 3.5;
      c.drawCircle(Offset(x, y + 2.5), 1.6, Paint()..color = _gold);
    }
    // vien long trang tren mep
    final fur = Paint()..color = Colors.white;
    for (var i = 0; i <= 8; i++) {
      final f = i / 8;
      final x = 74 + 46 * f;
      final y = 50 - math.sin(f * math.pi) * 5.5 + (f > .9 ? -1 : 0);
      c.drawCircle(Offset(x, y), 3.2, fur);
    }
  }

  void _collar(Canvas c, double phase) {
    final collar = Path()
      ..moveTo(130, 44)
      ..quadraticBezierTo(140, 58, 154, 64);
    c.drawPath(collar, _stroke(_gold, 8));
    c.drawPath(collar, _stroke(_red, 5.6));
    for (var i = 0; i < 3; i++) {
      final f = .45 + i * .22;
      final pos = _quad(
        const Offset(130, 44),
        const Offset(140, 58),
        const Offset(154, 64),
        f,
      );
      final swing = math.sin(phase * 2 + i * 1.3) * .35;
      c.save();
      c.translate(pos.dx, pos.dy + 2);
      c.rotate(swing);
      _bell(c, const Offset(0, 4.2), 3.4);
      c.restore();
    }
  }

  void _bell(Canvas c, Offset p, double r) {
    _goldBall(c, p, r);
    c.drawLine(
      p + Offset(-r * .55, r * .35),
      p + Offset(r * .55, r * .35),
      Paint()
        ..color = const Color(0xFF7A5200)
        ..strokeWidth = .8,
    );
    c.drawCircle(
      p + Offset(0, r * .62),
      r * .22,
      Paint()..color = const Color(0xFF7A5200),
    );
  }

  void _ear(Canvas c, double s) {
    c.save();
    c.translate(151, 17);
    c.rotate(-.1 + s * .12);
    final ear = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-12, -12, -17, -6)
      ..quadraticBezierTo(-10, 2, 0, 5)
      ..close();
    c.drawPath(ear, Paint()..color = _fur);
    final inner = Path()
      ..moveTo(-2, 1)
      ..quadraticBezierTo(-10, -7, -14, -5)
      ..quadraticBezierTo(-9, 0, -2, 3)
      ..close();
    c.drawPath(inner, Paint()..color = const Color(0xFFF4B6B0));
    c.restore();
  }

  void _head(Canvas c) {
    final paint = _grad(
      const Rect.fromLTRB(146, 8, 194, 38),
      const [_furLight, _fur],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(161, 21), width: 27, height: 22),
      paint,
    );
    c.save();
    c.translate(178, 28);
    c.rotate(.18);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 25, height: 14),
      paint,
    );
    // mom mau kem
    c.drawOval(
      Rect.fromCenter(center: const Offset(4, 2), width: 15, height: 9),
      Paint()..color = _cream.withValues(alpha: .9),
    );
    c.restore();

    // ham thiec: dai mom + dai ma noi len tai, vong vang buoc cuong
    final strap = _stroke(_red, 2.2);
    c.drawLine(const Offset(174, 21.5), const Offset(176.5, 35), strap);
    c.drawLine(const Offset(174, 22.5), const Offset(152, 19), strap);
    for (final o in const [Offset(166, 21), Offset(159, 20)]) {
      c.drawCircle(o, .9, Paint()..color = _gold);
    }
    c.drawCircle(
      _bitRing,
      2.1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _gold,
    );

    // mui den bong
    const nose = Offset(190.5, 27.5);
    c.drawCircle(
      nose,
      4.4,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.4),
          colors: [Color(0xFF6D4C41), Color(0xFF1B110B)],
        ).createShader(Rect.fromCircle(center: nose, radius: 4.4)),
    );
    c.drawCircle(
      nose + const Offset(-1.4, -1.5),
      1.2,
      Paint()..color = Colors.white.withValues(alpha: .8),
    );
    // mieng cuoi
    c.drawArc(
      Rect.fromCenter(center: const Offset(182, 33), width: 7, height: 4),
      .2,
      2.4,
      false,
      _stroke(_furDark, .9),
    );
    // ma hong
    c.drawOval(
      Rect.fromCenter(center: const Offset(171, 27), width: 6.5, height: 3.6),
      Paint()..color = const Color(0xFFF97583).withValues(alpha: .4),
    );
    // mat to long lanh
    const eye = Offset(166.5, 19);
    c.drawOval(
      Rect.fromCenter(center: eye, width: 5.4, height: 6.6),
      Paint()..color = const Color(0xFF1B110B),
    );
    c.drawCircle(
      eye + const Offset(.9, -1.4),
      1.4,
      Paint()..color = Colors.white,
    );
    c.drawCircle(
      eye + const Offset(-1, 1.5),
      .6,
      Paint()..color = Colors.white,
    );
    c.drawArc(
      Rect.fromCenter(center: eye + const Offset(0, -1), width: 8, height: 8),
      math.pi * 1.15,
      math.pi * .6,
      false,
      _stroke(_furDark, .9),
    );
  }

  /// Gac: than chinh cong ra sau + 3 nhanh huong len + nhanh tran ra truoc.
  void _antlerShape(Canvas c, Offset base, {required bool far}) {
    Offset cubic(Offset a, Offset b, Offset cc, Offset d, double t) {
      final u = 1 - t;
      return a * (u * u * u) +
          b * (3 * u * u * t) +
          cc * (3 * u * t * t) +
          d * (t * t * t);
    }

    final p0 = base;
    final p1 = base + const Offset(-2, -11);
    final p2 = base + const Offset(-10, -21);
    final p3 = base + const Offset(-22, -25);
    final beam = Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);
    final tines = Path();
    void tine(double t, Offset d) {
      final a = cubic(p0, p1, p2, p3, t);
      tines
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(
          a.dx + d.dx * .2,
          a.dy + d.dy * .7,
          a.dx + d.dx,
          a.dy + d.dy,
        );
    }

    tine(.3, const Offset(5, -12));
    tine(.62, const Offset(3, -12));
    tine(.88, const Offset(-1, -9));
    tines
      ..moveTo(base.dx + .5, base.dy - 4)
      ..quadraticBezierTo(base.dx + 5, base.dy - 6, base.dx + 9, base.dy - 11);

    final outline = far ? const Color(0xFF6E5333) : _antlerDark;
    final fill = far ? const Color(0xFFC4AB80) : _antler;
    c.drawPath(beam, _stroke(outline, 5));
    c.drawPath(tines, _stroke(outline, 3.8));
    c.drawPath(beam, _stroke(fill, 3.2));
    c.drawPath(tines, _stroke(fill, 2.2));
  }
}

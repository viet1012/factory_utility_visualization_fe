part of '../holiday_ride.dart';

// ============================================================
// TET DUONG LICH: TEN LUA PHAO HOA (robot cuoi, lua phut phia sau)
// ============================================================

class _RocketMount extends _RideMount {
  const _RocketMount();

  @override
  Size get design => const Size(240, 120);

  /// Tren lung ten lua, giua than.
  @override
  Offset get seat => const Offset(124, 46);

  @override
  double get sink => 4;

  @override
  double get scaleToRider => 2.4;

  @override
  double get tempo => 3;

  @override
  double get bobAmp => .012;

  @override
  double get bounceAmp => .015;

  @override
  double get pitchGain => 1.0;

  @override
  double get maxPitch => .5;

  @override
  double get leanForward => .12;

  @override
  Offset get trailFrom => const Offset(1.0, .16);

  @override
  Offset get glowAt => const Offset(-.6, .25);

  @override
  Size get glowSize => const Size(1.2, .35);

  /// Quai vang tren mui -> robot nam nhu tay lai.
  @override
  Offset? reinRing(double phase) => const Offset(166, 40);

  @override
  (Color, Color) get reinColors =>
      (const Color(0xFFFFC940), const Color(0xFF1565C0));

  @override
  void sway(Canvas c, double phase) {
    // rung nhe vi luc day
    c.translate(0, math.sin(phase * 2.3) * .6);
  }

  @override
  void paintBack(Canvas c, _MountFrame f) {
    sway(c, f.phase);
    _flame(c, f);
    c.drawPicture(_picture);
    if (f.rider) {
      _softOval(
        c,
        Rect.fromCenter(center: const Offset(124, 49), width: 44, height: 8),
        Colors.black.withValues(alpha: .35),
        2.2,
      );
    }
  }

  /// Lua phut: giot lua ngoai cam - vang, loi trang; dai theo toc do, chap
  /// chon theo thoi gian.
  void _flame(Canvas c, _MountFrame f) {
    const base = Offset(44, 66);
    final t = f.t;
    final len =
        36 + 22 * f.thrust + 6 * math.sin(t * 31) + 4 * math.sin(t * 47 + 1);
    final w = 17 + 2 * math.sin(t * 23);
    _soft(
      c,
      base + Offset(-len * .35, 0),
      len * .45,
      const Color(0x66FF9100),
      len * .3,
    );

    Path drop(double l, double wd) => Path()
      ..moveTo(base.dx, base.dy - wd / 2)
      ..quadraticBezierTo(
        base.dx - l * .45,
        base.dy - wd * .75,
        base.dx - l,
        base.dy + math.sin(t * 19) * 1.5,
      )
      ..quadraticBezierTo(
        base.dx - l * .45,
        base.dy + wd * .75,
        base.dx,
        base.dy + wd / 2,
      )
      ..close();

    c.drawPath(
      drop(len, w),
      Paint()
        ..shader = ui.Gradient.linear(
          base,
          base - Offset(len, 0),
          const [
            Color(0xFFFFF59D),
            Color(0xFFFFB300),
            Color(0xFFFF5722),
            Color(0x00FF5722),
          ],
          const [0, .3, .7, 1],
        ),
    );
    c.drawPath(
      drop(len * .5, w * .55),
      Paint()
        ..shader = ui.Gradient.linear(
          base,
          base - Offset(len * .5, 0),
          const [Colors.white, Color(0xFFFFF9C4), Color(0x00FFF9C4)],
          const [0, .5, 1],
        ),
    );
  }

  static ui.Picture? _cache;
  static ui.Picture get _picture => _cache ??= _record(_body);

  static void _body(Canvas c) {
    // vay tren / duoi (vang) + vay giua huong ve nguoi xem
    final fin = _grad(
      const Rect.fromLTRB(36, 18, 86, 114),
      const [Color(0xFFFFE082), Color(0xFFFFB300), Color(0xFFE65100)],
      stops: const [0, .5, 1],
    );
    c.drawPath(
      Path()
        ..moveTo(62, 47)
        ..lineTo(42, 24)
        ..quadraticBezierTo(37, 17, 46, 19)
        ..lineTo(88, 47)
        ..close(),
      fin,
    );
    c.drawPath(
      Path()
        ..moveTo(62, 85)
        ..lineTo(42, 108)
        ..quadraticBezierTo(37, 115, 46, 113)
        ..lineTo(88, 85)
        ..close(),
      fin,
    );
    // ong phut bac
    final nozzle = Path()
      ..moveTo(60, 52)
      ..lineTo(44, 49)
      ..lineTo(44, 83)
      ..lineTo(60, 80)
      ..close();
    c.drawPath(
      nozzle,
      _grad(
        const Rect.fromLTRB(44, 49, 60, 83),
        const [Color(0xFFECEFF1), Color(0xFF90A4AE), Color(0xFF455A64)],
        stops: const [0, .45, 1],
      ),
    );

    final body = Path()
      ..moveTo(60, 46)
      ..lineTo(178, 46)
      ..cubicTo(204, 46, 222, 56, 229, 66)
      ..cubicTo(222, 76, 204, 86, 178, 86)
      ..lineTo(60, 86)
      ..cubicTo(55, 80, 55, 52, 60, 46)
      ..close();
    c.drawPath(
      body.shift(const Offset(0, 3)),
      Paint()..color = Colors.black.withValues(alpha: .2),
    );
    c.drawPath(
      body,
      _grad(
        const Rect.fromLTRB(55, 46, 229, 86),
        const [Color(0xFF90CAF9), Color(0xFF1E6FD9), Color(0xFF0D2B6B)],
        stops: const [0, .35, 1],
      ),
    );
    c.save();
    c.clipPath(body);
    // mui vang
    c.drawRect(
      const Rect.fromLTRB(180, 40, 232, 92),
      _grad(
        const Rect.fromLTRB(180, 46, 232, 86),
        const [Color(0xFFFFF3B0), Color(0xFFFFC940), Color(0xFFB8860B)],
        stops: const [0, .4, 1],
      ),
    );
    // dai vang
    final band = _grad(
      const Rect.fromLTRB(0, 46, 1, 86),
      const [Color(0xFFFFF3B0), Color(0xFFFFC940), Color(0xFF9A6A00)],
      stops: const [0, .4, 1],
    );
    c.drawRect(const Rect.fromLTRB(76, 40, 84, 92), band);
    c.drawRect(const Rect.fromLTRB(172, 40, 180, 92), band);
    // sao trang nho tren than
    final dot = Paint()..color = Colors.white.withValues(alpha: .85);
    _drawUnit(c, _unitStar, const Offset(98, 74), 4.5, .2, dot);
    _drawUnit(c, _unitStar, const Offset(152, 76), 4, -.2, dot);
    _drawUnit(c, _unitStar, const Offset(108, 60), 2.6, 0, dot);
    // vet sang hinh tru
    c.drawRect(
      const Rect.fromLTRB(60, 50, 230, 53),
      Paint()..color = Colors.white.withValues(alpha: .28),
    );
    c.restore();
    // cua so tron
    const port = Offset(198, 64);
    c.drawCircle(port, 7.5, Paint()..color = const Color(0xFFFFC940));
    c.drawCircle(
      port,
      5.4,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.4),
          colors: [Color(0xFFE1F5FE), Color(0xFF4FC3F7), Color(0xFF01579B)],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCircle(center: port, radius: 5.4)),
    );
    c.drawCircle(
      port + const Offset(-1.8, -1.8),
      1.4,
      Paint()..color = Colors.white,
    );
    // quai vang tren mui (buoc day cuong)
    c.drawArc(
      Rect.fromCenter(center: const Offset(166, 45), width: 12, height: 12),
      math.pi,
      math.pi,
      false,
      _stroke(const Color(0xFFFFC940), 2.4),
    );
    // vay giua (phia nguoi xem)
    c.drawPath(
      Path()
        ..moveTo(92, 66)
        ..lineTo(58, 74)
        ..quadraticBezierTo(52, 76, 58, 79)
        ..lineTo(94, 72)
        ..close(),
      _grad(const Rect.fromLTRB(52, 66, 94, 79), const [
        Color(0xFFFFD54F),
        Color(0xFFE65100),
      ]),
    );
  }
}

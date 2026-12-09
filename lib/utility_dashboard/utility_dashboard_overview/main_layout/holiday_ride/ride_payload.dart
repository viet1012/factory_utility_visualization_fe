part of '../holiday_ride.dart';

// ============================================================
// QUA THA XUONG MAI (ve o co 100, ghi Picture 1 lan, phat lai co [s])
// ============================================================

abstract final class _Payloads {
  static final Map<_Payload, ui.Picture> _pics = {};

  /// Ve qua [p] tam [pos], co ~[s] px, xoay [angle]; [t] cho phan dong.
  static void paint(
    Canvas c,
    _Payload p,
    Offset pos,
    double s,
    double angle,
    double t,
  ) {
    if (p == _Payload.shell) {
      _shell(c, pos, s, t);
      return;
    }
    final pic = _pics[p] ??= _record((c) => _draw(c, p));
    c.save();
    c.translate(pos.dx, pos.dy);
    c.rotate(angle);
    c.scale(s / 100);
    c.drawPicture(pic);
    c.restore();
  }

  static void _draw(Canvas c, _Payload p) {
    switch (p) {
      case _Payload.gift:
        _gift(c);
      case _Payload.liXi:
        _liXi(c);
      case _Payload.mooncake:
        _mooncake(c);
      case _Payload.star:
        _star(c);
      case _Payload.bouquet:
        _bouquet(c);
      case _Payload.shell:
        break;
    }
  }

  static void _gift(Canvas c) {
    const s = 100.0;
    _soft(c, Offset.zero, s * .8, const Color(0x59FFD54F), s * .4);
    final box = Rect.fromCenter(
      center: const Offset(0, s * .12),
      width: s,
      height: s * .78,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(s * .08)),
      _grad(
        box,
        const [Color(0xFFFF6B5E), Color(0xFFD32F2F), Color(0xFF8E1B1B)],
        stops: const [0, .55, 1],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    );
    final lid = Rect.fromCenter(
      center: const Offset(0, -s * .3),
      width: s * 1.12,
      height: s * .22,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(lid, const Radius.circular(s * .05)),
      _grad(lid, const [Color(0xFFFF8A80), Color(0xFFE53935)]),
    );
    final ribbon = Paint()..color = const Color(0xFFFFC940);
    c.drawRect(Rect.fromLTRB(-s * .09, lid.top, s * .09, box.bottom), ribbon);
    c.drawRect(Rect.fromLTRB(box.left, s * .08, box.right, s * .22), ribbon);
    for (final dir in [-1.0, 1.0]) {
      c.save();
      c.translate(0, lid.top);
      c.rotate(dir * .5);
      c.drawOval(
        Rect.fromCenter(
          center: Offset(dir * s * .2, -s * .1),
          width: s * .38,
          height: s * .22,
        ),
        _stroke(const Color(0xFFFFC940), s * .08),
      );
      c.restore();
    }
    c.drawCircle(Offset(0, lid.top), s * .08, ribbon);
    c.drawOval(
      Rect.fromLTWH(box.left + s * .1, box.top + s * .08, s * .22, s * .1),
      Paint()..color = Colors.white.withValues(alpha: .35),
    );
  }

  /// Bao li xi do, nap tam giac, dau tron vang hinh hoa mai.
  static void _liXi(Canvas c) {
    _soft(c, Offset.zero, 70, const Color(0x66FFD54F), 34);
    const body = Rect.fromLTRB(-34, -48, 34, 50);
    final rr = RRect.fromRectAndRadius(body, const Radius.circular(7));
    c.drawRRect(
      rr.shift(const Offset(0, 4)),
      Paint()..color = Colors.black.withValues(alpha: .25),
    );
    c.drawRRect(
      rr,
      _grad(
        body,
        const [Color(0xFFFF5A4E), Color(0xFFD32F2F), Color(0xFF9A1B1B)],
        stops: const [0, .5, 1],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    );
    // hoa van vang mo o 4 goc
    final faint = Paint()..color = const Color(0x40FFD54F);
    for (final o in const [
      Offset(-24, 38),
      Offset(24, 38),
      Offset(-24, -38),
      Offset(24, -38),
    ]) {
      for (var i = 0; i < 4; i++) {
        final a = i * math.pi / 2 + math.pi / 4;
        c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * 4, 3, faint);
      }
    }
    c.drawRRect(rr.deflate(4.5), _stroke(const Color(0xFFFFD54F), 1.8));
    // nap tam giac
    final flapV = Path()
      ..moveTo(body.left + 1, body.top + 3)
      ..lineTo(0, -6)
      ..lineTo(body.right - 1, body.top + 3)
      ..close();
    c.drawPath(
      flapV,
      _grad(const Rect.fromLTRB(-34, -48, 34, -6), const [
        Color(0xFFE53935),
        Color(0xFFB71C1C),
      ]),
    );
    c.drawPath(
      Path()
        ..moveTo(body.left + 2, body.top + 4)
        ..lineTo(0, -6)
        ..lineTo(body.right - 2, body.top + 4),
      _stroke(const Color(0xFFFFD54F), 2),
    );
    // dau tron vang + hoa mai 5 canh
    const seal = Offset(0, -4);
    _goldBall(c, seal, 13);
    c.drawCircle(seal, 13, _stroke(const Color(0xFFB8860B), 1.4));
    final petal = Paint()..color = const Color(0xFFD32F2F);
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      c.drawCircle(seal + Offset(math.cos(a), math.sin(a)) * 4.6, 3.6, petal);
    }
    c.drawCircle(seal, 2.4, Paint()..color = const Color(0xFFFFF59D));
    // chu "LOC" vang (vach don gian, khong can font)
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-16, 18, 16, 22),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFFFD54F),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-11, 28, 11, 31),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xCCFFD54F),
    );
    // vet bong
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-28, -40, -22, 34),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white.withValues(alpha: .12),
    );
  }

  /// Banh trung thu nuong vang: vanh gon song, mat hoa noi.
  static void _mooncake(Canvas c) {
    _soft(c, Offset.zero, 70, const Color(0x55FFCA28), 34);
    // than banh (be day phia duoi)
    c.drawOval(
      Rect.fromCenter(center: const Offset(0, 12), width: 92, height: 78),
      Paint()..color = const Color(0xFF8D5418),
    );
    final rim = Path();
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      rim.addOval(
        Rect.fromCircle(
          center: Offset(math.cos(a) * 38, math.sin(a) * 36),
          radius: 9.5,
        ),
      );
    }
    rim.addOval(Rect.fromCenter(center: Offset.zero, width: 80, height: 76));
    const face = Rect.fromLTRB(-48, -46, 48, 46);
    c.drawPath(
      rim,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.4),
          colors: [Color(0xFFFFD98A), Color(0xFFE0A04A), Color(0xFFA8661E)],
          stops: [0, .55, 1],
        ).createShader(face),
    );
    // mat banh noi
    const inner = Rect.fromLTRB(-28, -27, 28, 27);
    c.drawOval(
      inner,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.35),
          colors: [Color(0xFFFFE3A3), Color(0xFFE8A957)],
        ).createShader(inner),
    );
    final line = _stroke(const Color(0xFF9C5C17), 2.2);
    c.drawOval(inner, line);
    // hoa 8 canh giua mat banh
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      c.save();
      c.rotate(a);
      c.drawOval(
        Rect.fromCenter(center: const Offset(0, -12), width: 8, height: 14),
        _stroke(const Color(0xFF9C5C17), 1.8),
      );
      c.restore();
    }
    c.drawCircle(Offset.zero, 4, Paint()..color = const Color(0xFF9C5C17));
    // anh bong tren vanh
    c.drawArc(
      Rect.fromCenter(center: Offset.zero, width: 70, height: 66),
      math.pi * 1.1,
      math.pi * .5,
      false,
      _stroke(Colors.white.withValues(alpha: .35), 3),
    );
  }

  /// Ngoi sao vang noi khoi + 2 dai do.
  static void _star(Canvas c) {
    _soft(c, Offset.zero, 72, const Color(0x66FFD600), 34);
    // 2 dai do bay phia duoi
    final ribbon = Paint()..color = const Color(0xFFD32F2F);
    for (final dir in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(dir * 6, 18)
          ..quadraticBezierTo(dir * 16, 42, dir * 10, 62)
          ..lineTo(dir * 18, 56)
          ..lineTo(dir * 24, 64)
          ..quadraticBezierTo(dir * 28, 38, dir * 16, 14)
          ..close(),
        ribbon,
      );
    }
    c.save();
    c.scale(48);
    c.drawPath(
      _unitStar,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.2, -.3),
          colors: [Color(0xFFFFF9C4), Color(0xFFFFD600), Color(0xFFF9A825)],
          stops: [0, .5, 1],
        ).createShader(const Rect.fromLTRB(-1, -1, 1, 1)),
    );
    c.restore();
    // mat vat noi khoi: canh sang / toi xen ke tu tam ra dinh
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final tip = Offset(math.cos(a), math.sin(a)) * 48;
      final notchL =
          Offset(math.cos(a - math.pi / 5), math.sin(a - math.pi / 5)) * 20;
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(notchL.dx, notchL.dy)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: .22),
      );
    }
    c.save();
    c.scale(48);
    c.drawPath(_unitStar, _stroke(const Color(0xFFB8860B), 2.4 / 48));
    c.restore();
    c.drawCircle(
      Offset.zero,
      5,
      Paint()..color = Colors.white.withValues(alpha: .5),
    );
  }

  /// Bo hoa hong boc giay hong, no ruy bang.
  static void _bouquet(Canvas c) {
    _soft(c, const Offset(0, -10), 66, const Color(0x55F8BBD0), 32);
    // la xanh phia sau
    final leaf = Paint()..color = const Color(0xFF43A047);
    for (final (o, a) in const [
      (Offset(-30, -14), -.9),
      (Offset(30, -14), .9),
      (Offset(-20, -40), -.4),
      (Offset(22, -40), .5),
    ]) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(a);
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 12, height: 26),
        leaf,
      );
      c.drawLine(
        const Offset(0, -11),
        const Offset(0, 11),
        _stroke(const Color(0xFF2E7D32), 1.2),
      );
      c.restore();
    }
    // 3 bong hong
    void rose(Offset p, double r, Color base, Color dark) {
      final rect = Rect.fromCircle(center: p, radius: r);
      c.drawCircle(
        p,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.3, -.35),
            colors: [Color.lerp(base, Colors.white, .35)!, base, dark],
            stops: const [0, .55, 1],
          ).createShader(rect),
      );
      final petalLine = _stroke(dark.withValues(alpha: .8), r * .12);
      c.drawArc(
        Rect.fromCircle(center: p, radius: r * .7),
        .3,
        3.4,
        false,
        petalLine,
      );
      c.drawArc(
        Rect.fromCircle(center: p + Offset(r * .08, -r * .05), radius: r * .42),
        2.6,
        3.6,
        false,
        petalLine,
      );
      c.drawArc(
        Rect.fromCircle(center: p, radius: r * .18),
        0,
        4.4,
        false,
        petalLine,
      );
    }

    rose(
      const Offset(0, -34),
      15,
      const Color(0xFFE53958),
      const Color(0xFF8E1B3A),
    );
    rose(
      const Offset(-17, -18),
      14,
      const Color(0xFFF06292),
      const Color(0xFFAD1457),
    );
    rose(
      const Offset(17, -18),
      14,
      const Color(0xFFEC407A),
      const Color(0xFF880E4F),
    );
    // giay goi hinh non
    final paper = Path()
      ..moveTo(-34, -12)
      ..quadraticBezierTo(0, -2, 34, -12)
      ..lineTo(5, 56)
      ..lineTo(-5, 56)
      ..close();
    c.drawPath(
      paper,
      _grad(
        const Rect.fromLTRB(-34, -12, 34, 56),
        const [Color(0xFFFFE4EE), Color(0xFFF8BBD0), Color(0xFFF48FB1)],
        stops: const [0, .5, 1],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    );
    final fold = _stroke(const Color(0xFFEC407A).withValues(alpha: .5), 1.4);
    c.drawLine(const Offset(-14, -6), const Offset(0, 54), fold);
    c.drawLine(const Offset(14, -6), const Offset(0, 54), fold);
    // no ruy bang vang
    const knot = Offset(0, 24);
    final bow = Paint()..color = const Color(0xFFFFC940);
    for (final dir in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(knot.dx, knot.dy)
          ..quadraticBezierTo(dir * 18, 10, dir * 16, 26)
          ..close(),
        bow,
      );
      c.drawLine(
        knot,
        knot + Offset(dir * 9, 20),
        _stroke(const Color(0xFFFFC940), 3),
      );
    }
    c.drawCircle(knot, 4, Paint()..color = const Color(0xFFFFB300));
  }

  /// Qua phao dang chay: loi trang, quang mau doi theo [t], tia lua quay.
  static void _shell(Canvas c, Offset p, double s, double t) {
    final hue = (t * 1.7) % 1;
    final color = HSVColor.fromAHSV(1, hue * 360, .55, 1).toColor();
    _soft(c, p, s * .55, color.withValues(alpha: .45), s * .4);
    _soft(c, p, s * .22, Colors.white.withValues(alpha: .95), s * .12);
    for (var i = 0; i < 6; i++) {
      final a = t * 9 + i * math.pi / 3;
      final len = s * (.32 + .12 * math.sin(t * 23 + i));
      final tip = p + Offset(math.cos(a), math.sin(a)) * len;
      c.drawLine(
        p + Offset(math.cos(a), math.sin(a)) * s * .12,
        tip,
        _stroke(Color.lerp(color, Colors.white, .5)!, s * .05),
      );
    }
  }
}

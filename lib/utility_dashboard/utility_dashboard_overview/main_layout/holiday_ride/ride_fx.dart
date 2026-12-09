part of '../holiday_ride.dart';

// ============================================================
// HIEU UNG: vet bui theo chu de, poof, qua roi, xu vang, no / phao hoa
// ============================================================

class _FxPainter extends CustomPainter {
  _FxPainter({required this.plan, required this.t, required this.facing});

  final _RidePlan plan;
  final double t;

  /// Huong mat thu cuoi (-1 / 1) -> vung sang duoi bung lech dung phia.
  final double facing;

  _RideTheme get theme => plan.theme;
  double get r => plan.rider;

  @override
  void paint(Canvas canvas, Size size) {
    _trail(canvas);
    if (t < plan.exitT) _underGlow(canvas);
    _dust(canvas, plan.mountJump + _RidePlan.jumpDur * .12);
    _stars(canvas, plan.pickupT - .05);
    _stars(canvas, plan.landT);
    _dust(canvas, plan.landEnd - .05);
    for (final d in plan.drops) {
      _tether(canvas, d);
      _falling(canvas, d);
      if (theme.fireworks) {
        _fireworks(canvas, d);
      } else {
        _burst(canvas, d);
      }
    }
  }

  Color _pick(List<Color> colors, double x) =>
      colors[(x * colors.length).floor().clamp(0, colors.length - 1)];

  /// Day kim tuyen noi the voi mai (nhu day buoc the qua): biet ngay the
  /// cua xuong nao, du the nam ngoai mai.
  void _tether(Canvas c, _Drop d) {
    if (t < d.tagAt) return;
    final m = _TagMotion.of(plan, d, t);
    if (m.fly <= 0 || m.opacity <= 0) return;
    final a = d.stop.target;
    final b = m.pos;
    final len = (b - a).distance;
    if (len < 2) return;
    final mid = Offset.lerp(a, b, .5)! + Offset(len * .12, len * .06);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
    final alpha = m.opacity * m.fly;
    final gold = theme.accent;
    c.drawPath(path, _stroke(gold.withValues(alpha: .16 * alpha), 4.5));
    // net dut chay doc day: lay mau thang tren duong cong (tham so ~ do dai
    // vi do cong nho), gom 1 lenh drawPoints.
    const dash = 7.0, gap = 5.0;
    final n = (len / (dash + gap)).ceil();
    final shift = ((t * 30) % (dash + gap)) / len;
    final pts = <Offset>[];
    for (var i = -1; i < n; i++) {
      final s0 = (i * (dash + gap) / len + shift).clamp(0.0, 1.0);
      final s1 = ((i * (dash + gap) + dash) / len + shift).clamp(0.0, 1.0);
      if (s1 <= s0) continue;
      pts
        ..add(_quad(a, mid, b, s0))
        ..add(_quad(a, mid, b, s1));
    }
    c.drawPoints(
      ui.PointMode.lines,
      pts,
      Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = gold.withValues(alpha: .9 * alpha),
    );
    // dinh ghim tren mai
    _soft(c, a, 5, gold.withValues(alpha: .5 * alpha), 3);
    c.drawCircle(a, 3.2, Paint()..color = gold.withValues(alpha: alpha));
    c.drawCircle(
      a + const Offset(-1, -1),
      1.1,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
  }

  /// Hat bui roi lai sau thu cuoi; moi hat gan voi thoi diem phat ra nen
  /// dung yen trong khong trung roi troi xuong.
  void _trail(Canvas c) {
    final shape = theme.trail;
    final dt = shape == _TrailShape.spark ? .03 : .045;
    final life = switch (shape) {
      _TrailShape.petal || _TrailShape.blossom => 1.6,
      _TrailShape.spark => .8,
      _ => 1.1,
    };
    final fall = switch (shape) {
      _TrailShape.petal || _TrailShape.blossom => .45,
      _TrailShape.glow => -.12, // dom lua am bay len nhe
      _ => .28,
    };
    final from = plan.mount.trailFrom;
    final n0 = (t / dt).floor();
    final count = (life / dt).ceil();
    final sparks = <Color, List<Offset>>{};
    for (var j = 0; j < count; j++) {
      final n = n0 - j;
      final e = n * dt;
      if (e < 0 || e > plan.exitT) continue;
      final age = t - e;
      final a = 1 - age / life;
      if (a <= 0) continue;
      final (p, v) = plan.sample(e);
      final len = v.distance;
      final dir = len < 1 ? const Offset(1, 0) : v / len;
      final perp = Offset(-dir.dy, dir.dx);
      var pos =
          p -
          dir * r * from.dx +
          Offset(0, r * from.dy) +
          perp * (_rnd(n, 1) - .5) * r * .4 +
          Offset(0, age * r * fall);
      final color = _pick(theme.trailColors, _rnd(n, 3));
      final tw = .6 + .4 * math.sin(age * 18 + n);
      final s = (1.2 + 2.2 * _rnd(n, 2)) * (r / 110) * (.4 + .6 * a);
      switch (shape) {
        case _TrailShape.sparkle:
          if (n % 4 == 0) {
            _sparkle(c, pos, s * 2.6, color, a * tw);
          } else {
            c.drawCircle(
              pos,
              s,
              Paint()..color = color.withValues(alpha: a * tw),
            );
          }
        case _TrailShape.blossom:
          // canh mai lac lu khi roi
          pos += Offset(math.sin(age * 3 + n) * r * .08, 0);
          if (n % 3 == 0) {
            _blossom(c, pos, s * 2.3, age * 2.5 + n, a);
          } else if (n % 3 == 1) {
            _petal(c, pos, s * 2, age * 4 + n, color, a);
          } else {
            _sparkle(c, pos, s * 2.2, _RideTheme._gold, a * tw);
          }
        case _TrailShape.glow:
          final flick = .65 + .35 * math.sin(age * 20 + n * 1.7);
          if (n % 3 == 0) {
            _soft(
              c,
              pos,
              s * 1.4,
              color.withValues(alpha: .45 * a * flick),
              s * 1.6,
            );
          }
          c.drawCircle(
            pos,
            s * .9,
            Paint()..color = color.withValues(alpha: a * flick),
          );
        case _TrailShape.star:
          if (n % 2 == 0) {
            _drawUnit(
              c,
              _unitStar,
              pos,
              s * 2.4,
              age * 3 * (n.isEven ? 1 : -1),
              Paint()
                ..color = const Color(0xFFFFD600).withValues(alpha: a * tw),
            );
          } else {
            _paper(c, pos, s, age, n, color, a);
          }
        case _TrailShape.petal:
          pos += Offset(math.sin(age * 3 + n) * r * .1, 0);
          if (n % 4 == 0) {
            _drawUnit(
              c,
              _unitHeart,
              pos,
              s * 2.8,
              math.sin(age * 4 + n) * .4,
              Paint()..color = const Color(0xFFEC407A).withValues(alpha: a),
            );
          } else {
            _petal(c, pos, s * 2.2, age * 3 + n, color, a);
          }
        case _TrailShape.spark:
          // tia lua: vach ngan theo huong phut, gom theo mau -> drawPoints
          final tail = pos + dir * s * (3 + 2 * a);
          // alpha luong tu 4 muc -> it lenh ve
          final qa = (a * 4).ceil() / 4;
          (sparks[color.withValues(alpha: qa)] ??= [])
            ..add(pos)
            ..add(tail);
          if (n % 6 == 0) _sparkle(c, pos, s * 2.2, Colors.white, a * tw);
      }
    }
    for (final e in sparks.entries) {
      c.drawPoints(
        ui.PointMode.lines,
        e.value,
        Paint()
          ..strokeWidth = 1.8 * (r / 110)
          ..strokeCap = StrokeCap.round
          ..color = e.key,
      );
    }
  }

  /// Hoa mai vang 5 canh.
  void _blossom(Canvas c, Offset p, double s, double angle, double alpha) {
    final petal = Paint()
      ..color = const Color(0xFFFFD740).withValues(alpha: alpha);
    for (var i = 0; i < 5; i++) {
      final a = angle + i * 2 * math.pi / 5;
      c.drawCircle(
        p + Offset(math.cos(a), math.sin(a)) * s * .42,
        s * .36,
        petal,
      );
    }
    c.drawCircle(
      p,
      s * .22,
      Paint()..color = const Color(0xFFFF8F00).withValues(alpha: alpha),
    );
  }

  /// Canh hoa hinh giot nuoc xoay.
  void _petal(
    Canvas c,
    Offset p,
    double s,
    double angle,
    Color color,
    double alpha,
  ) {
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(angle);
    c.scale(1, .55 + .45 * math.cos(angle * 1.3).abs());
    c.drawPath(
      Path()
        ..moveTo(0, -s * .6)
        ..quadraticBezierTo(s * .55, -s * .1, 0, s * .6)
        ..quadraticBezierTo(-s * .55, -s * .1, 0, -s * .6)
        ..close(),
      Paint()..color = color.withValues(alpha: alpha),
    );
    c.restore();
  }

  /// Manh giay mau lat qua lat lai.
  void _paper(
    Canvas c,
    Offset p,
    double s,
    double age,
    int n,
    Color color,
    double alpha,
  ) {
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(age * (6 + 8 * _rnd(n, 13)) * (n.isEven ? 1 : -1));
    c.drawRect(
      Rect.fromCenter(
        center: Offset.zero,
        width: s * 2.4,
        height: s * 1.3 * (.3 + .7 * math.cos(age * 12 + n).abs()),
      ),
      Paint()..color = color.withValues(alpha: alpha),
    );
    c.restore();
  }

  void _underGlow(Canvas c) {
    final m = plan.mount;
    final p = plan.sample(t).$1;
    _softOval(
      c,
      Rect.fromCenter(
        center: p + Offset(m.glowAt.dx * facing, m.glowAt.dy) * r,
        width: r * m.glowSize.width,
        height: r * m.glowSize.height,
      ),
      theme.accent.withValues(alpha: .16),
      r * .15,
    );
  }

  /// Bui toe ngang mat dat duoi chan mascot (bat nhay / tiep dat).
  void _dust(Canvas c, double at) {
    const dur = .7;
    final age = t - at;
    if (age < 0 || age > dur) return;
    final f = age / dur;
    final e = Curves.easeOutCubic.transform(f);
    final feet = plan.home + Offset(0, plan.ground * .23);
    for (var i = 0; i < 8; i++) {
      final side = i.isEven ? 1.0 : -1.0;
      final d = r * (.12 + .5 * e) * (.7 + .5 * _rnd(i, 7));
      final pos = feet + Offset(side * d, -r * .08 * e * (1 + _rnd(i, 8)));
      c.drawCircle(
        pos,
        r * (.06 + .05 * _rnd(i, 9)) * (1 - .5 * f),
        Paint()..color = theme.dust.withValues(alpha: .8 * (1 - f)),
      );
    }
  }

  /// Sao lap lanh quanh yen khi mascot dap xuong / roi yen.
  void _stars(Canvas c, double at) {
    const dur = .8;
    final age = t - at;
    if (age < 0 || age > dur) return;
    final f = age / dur;
    final e = Curves.easeOutCubic.transform(f);
    final center = plan.sample(at).$1 + Offset(0, -r * .1);
    final gold = theme.accent;
    _soft(
      c,
      center,
      r * (.2 + .3 * e),
      gold.withValues(alpha: .35 * (1 - f)),
      r * .15,
    );
    for (var i = 0; i < 9; i++) {
      final ang = -math.pi * (i / 8);
      final pos =
          center +
          Offset(math.cos(ang), math.sin(ang) * .8) * r * (.25 + .55 * e);
      _sparkle(
        c,
        pos,
        r * .06 * (1 - f * .5),
        i.isEven ? gold : Colors.white,
        1 - f,
      );
    }
  }

  void _falling(Canvas c, _Drop d) {
    final s = (t - d.t) / _Drop.fall;
    if (s < 0 || s >= 1) return;
    final to = d.stop.target;
    Offset at(double s, Offset target) => Offset(
      d.from.dx + (target.dx - d.from.dx) * Curves.easeOut.transform(s),
      d.from.dy +
          (target.dy - d.from.dy) * s * s -
          r * .35 * math.sin(math.pi * s) * (1 - s),
    );

    // xu vang xoay, roi lech nhip quanh qua
    for (var i = 0; i < 3; i++) {
      final cs = s - .06 * (i + 1);
      if (cs <= 0) continue;
      final off = Offset((i - 1) * r * .28, 0);
      _coin(c, at(cs, to + off), r * .075, cs * 14 + i);
    }

    // vet sang sau qua
    for (var j = 1; j <= 4; j++) {
      final ps = s - j * .05;
      if (ps <= 0) continue;
      _sparkle(
        c,
        at(ps, to),
        r * .05 * (1 - j / 5),
        theme.accent,
        .8 * (1 - j / 5),
      );
    }
    // qua lac nhe (bao li xi, bo hoa) thay vi lan tron nhu hop qua
    final spin = switch (theme.payload) {
      _Payload.gift ||
      _Payload.mooncake ||
      _Payload.star => s * math.pi * 2 * .9 * d.stop.heading,
      _ => math.sin(s * math.pi * 3) * .35 * d.stop.heading,
    };
    _Payloads.paint(c, theme.payload, at(s, to), r * .22, spin, t);
  }

  /// No kim tuyen khi qua cham mai.
  void _burst(Canvas c, _Drop d) {
    const dur = 1.4;
    final age = t - d.impact;
    if (age < 0 || age > dur) return;
    final f = age / dur;
    final p = d.stop.target;
    final e = Curves.easeOutCubic.transform((age / .6).clamp(0.0, 1.0));
    final gold = theme.accent;

    // loe sang
    final flash = (1 - age / .35).clamp(0.0, 1.0);
    if (flash > 0) {
      _soft(c, p, r * .5, gold.withValues(alpha: .55 * flash), r * .25);
    }
    // vong song
    c.drawCircle(
      p,
      r * (.15 + .85 * e),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * (1 - f) + .5
        ..color = gold.withValues(alpha: .8 * (1 - f)),
    );
    // tia sao
    for (var i = 0; i < 12; i++) {
      final ang = i * 2 * math.pi / 12 + .2;
      final pos = p + Offset(math.cos(ang), math.sin(ang)) * r * (.2 + .7 * e);
      _sparkle(
        c,
        pos,
        r * .06 * (1 - f),
        i.isEven ? gold : Colors.white,
        1 - f,
      );
    }
    // kim tuyen / canh hoa / sao bung len roi roi xuong
    final g = r * 3.2;
    final colors = theme.burstColors;
    for (var i = 0; i < 14; i++) {
      final ang = -math.pi * (.05 + .9 * _rnd(i, 11)) - (i.isEven ? 0 : .3);
      final sp = r * (1.0 + 1.6 * _rnd(i, 12));
      final pos =
          p +
          Offset(math.cos(ang), math.sin(ang)) * sp * age +
          Offset(0, .5 * g * age * age);
      final color = colors[i % colors.length];
      final alpha = 1 - f * f;
      switch (theme.trail) {
        case _TrailShape.blossom when i % 3 == 0:
          _blossom(c, pos, r * .07, age * 5 + i, alpha);
        case _TrailShape.petal:
          i % 3 == 0
              ? _drawUnit(
                  c,
                  _unitHeart,
                  pos,
                  r * .09,
                  math.sin(age * 5 + i) * .5,
                  Paint()..color = color.withValues(alpha: alpha),
                )
              : _petal(c, pos, r * .08, age * 6 + i, color, alpha);
        case _TrailShape.star when i.isEven:
          _drawUnit(
            c,
            _unitStar,
            pos,
            r * .05,
            age * 6,
            Paint()..color = const Color(0xFFFFD600).withValues(alpha: alpha),
          );
        default:
          _paper(c, pos, r * .03, age, i, color, alpha);
      }
    }
  }

  /// Tet Duong lich: qua phao cham mai -> 3 chum phao hoa no lech nhip.
  void _fireworks(Canvas c, _Drop d) {
    final p = d.stop.target;
    final colors = theme.burstColors;
    final seed = d.index * 3;
    _shellBurst(c, p, t - d.impact, 1, seed, colors);
    _shellBurst(
      c,
      p + Offset(-r * .75, -r * .55),
      t - d.impact - .28,
      .65,
      seed + 1,
      colors,
    );
    _shellBurst(
      c,
      p + Offset(r * .7, -r * .4),
      t - d.impact - .5,
      .55,
      seed + 2,
      colors,
    );
  }

  /// 1 chum phao hoa: tia toa tron, cham dan (luc can) + troi xuong
  /// (trong luc), duoi vet ngan; cuoi doi lap lanh tat dan.
  void _shellBurst(
    Canvas c,
    Offset center,
    double age,
    double scale,
    int seed,
    List<Color> colors,
  ) {
    const dur = 1.7;
    if (age < 0 || age > dur) return;
    final f = age / dur;
    final c0 = colors[seed % colors.length];
    final c1 = colors[(seed + 2) % colors.length];

    // loe sang luc no
    final flash = (1 - age / .25).clamp(0.0, 1.0);
    if (flash > 0) {
      _soft(
        c,
        center,
        r * .45 * scale,
        Colors.white.withValues(alpha: .7 * flash),
        r * .3 * scale,
      );
      _soft(
        c,
        center,
        r * .8 * scale,
        c0.withValues(alpha: .35 * flash),
        r * .4 * scale,
      );
    }

    // 2 lop tia: vong ngoai (mau c0) bay xa, vong trong (c1) ngan hon, lech
    // goc -> chum tron day dan thay vi 1 vong net dut.
    const n = 36;
    final g = r * 1.0 * scale;
    Offset at(int i, double a) {
      final outer = i.isEven;
      final ang = i * 2 * math.pi / n + seed * .7 + (outer ? 0 : .09);
      final sp =
          r *
          (outer
              ? 2.6 + .5 * _rnd(i, seed + 40)
              : 1.4 + .6 * _rnd(i, seed + 41)) *
          scale;
      // x = v (1 - e^-3a) / 3: bung nhanh roi cham dan
      final dist = sp * (1 - math.exp(-3 * a)) / 3;
      return center +
          Offset(math.cos(ang), math.sin(ang)) * dist +
          Offset(0, .5 * g * a * a);
    }

    final fade = math.pow(1 - f, 1.2).toDouble();
    final a0 = <Offset>[], a1 = <Offset>[], heads = <Offset>[];
    for (var i = 0; i < n; i++) {
      final head = at(i, age);
      final tail = at(i, math.max(0, age - .28));
      (i.isEven ? a0 : a1)
        ..add(tail)
        ..add(head);
      // lap lanh cuoi doi: nhay bat / tat ngau nhien
      if (f < .5 || _rnd(i, (age * 24).floor()) > .45) heads.add(head);
    }
    if (f < .45) {
      // quang sang cua chum khi con ruc
      _soft(
        c,
        center,
        r * .7 * scale,
        c0.withValues(alpha: .18 * (1 - f / .45)),
        r * .5 * scale,
      );
    }
    final w = (3.2 * (1 - f * .55)) * scale.clamp(.7, 1.0) * (r / 110);
    c.drawPoints(
      ui.PointMode.lines,
      a0,
      Paint()
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = c0.withValues(alpha: fade),
    );
    c.drawPoints(
      ui.PointMode.lines,
      a1,
      Paint()
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = c1.withValues(alpha: fade),
    );
    c.drawPoints(
      ui.PointMode.points,
      heads,
      Paint()
        ..strokeWidth = w * 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: fade),
    );
  }

  @override
  bool shouldRepaint(covariant _FxPainter old) =>
      old.t != t || old.plan != plan || old.facing != facing;
}

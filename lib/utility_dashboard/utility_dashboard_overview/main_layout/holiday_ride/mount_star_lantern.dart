part of '../holiday_ride.dart';

// ============================================================
// TRUNG THU: DEN ONG SAO (giay bong kinh do, nen lung linh, tua giay)
// ============================================================

/// Robot ngoi vao hoc giua 2 canh tren cua ngoi sao (canh truoc nhu nui
/// yen, canh sau nhu lung ghe); can tre keo dai ra sau nhu dang cuoi choi.
class _StarLanternMount extends _RideMount {
  const _StarLanternMount();

  static const Offset _c = Offset(100, 96);
  static const double _outer = 62, _inner = 27;

  /// Xoay 18 do: hoc giua dinh tren va canh sau nam ngang -> cho ngoi.
  static const double _rot = math.pi / 10;

  static Offset _pt(double deg, double rad) {
    final a = deg * math.pi / 180 + _rot;
    return _c + Offset(math.cos(a), math.sin(a)) * rad;
  }

  /// 5 dinh ngoai (bat dau tu dinh tren, theo chieu kim dong ho).
  static List<Offset> get _tips => [
    for (var i = 0; i < 5; i++) _pt(-90 + i * 72, _outer),
  ];

  @override
  Size get design => const Size(200, 180);

  /// Dinh lom giua dinh tren va canh sau tren.
  @override
  Offset get seat => _pt(-126, _inner) + const Offset(0, -1);

  @override
  double get sink => 3;

  @override
  double get scaleToRider => 2.4;

  @override
  double get tempo => 1.0;

  @override
  double get bobAmp => .025;

  @override
  double get bounceAmp => .012;

  @override
  double get pitchGain => .35;

  @override
  double get leanForward => .05;

  @override
  Offset get trailFrom => const Offset(.9, .5);

  @override
  Offset get glowAt => const Offset(0, .95);

  @override
  Size get glowSize => const Size(1.8, .45);

  @override
  void sway(Canvas c, double phase) {
    c.translate(_c.dx, _c.dy);
    c.rotate(math.sin(phase) * .04);
    c.translate(-_c.dx, -_c.dy);
  }

  @override
  void paintBack(Canvas c, _MountFrame f) {
    final ph = f.phase;
    sway(c, ph);
    final pics = _pictures;
    c.drawPicture(pics.back);
    // tua giay sau cac dinh duoi / sau, bay phap phoi
    final tips = _tips;
    for (final (i, tip) in [(0, tips[4]), (1, tips[3]), (2, tips[2])]) {
      _tassel(c, tip, ph * 1.6 + i * 1.3, i);
    }
    c.drawPicture(pics.star);
    // nen lung linh trong ruot den
    final flick =
        .75 + .15 * math.sin(f.t * 13) + .1 * math.sin(f.t * 29 + 1.3);
    _soft(
      c,
      _c,
      20 * flick,
      const Color(0xFFFFF59D).withValues(alpha: .55 * flick),
      16,
    );
    _soft(c, _c, 7, Colors.white.withValues(alpha: .8 * flick), 5);
    c.drawPicture(pics.front);
    if (f.rider) {
      _softOval(
        c,
        Rect.fromCenter(
          center: seat + const Offset(0, 4),
          width: 40,
          height: 8,
        ),
        Colors.black.withValues(alpha: .3),
        2.2,
      );
    }
  }

  /// 3 soi giay mau tu [tip] bay ve phia sau, gon song theo [w].
  void _tassel(Canvas c, Offset tip, double w, int k) {
    const colors = [Color(0xFFFFD54F), Color(0xFFE53935), Color(0xFFFFB300)];
    for (var s = 0; s < 3; s++) {
      final path = Path()..moveTo(tip.dx, tip.dy);
      var p = tip;
      for (var j = 1; j <= 5; j++) {
        final next =
            tip +
            Offset(
              -j * 7.0 - s * 2,
              j * 4.0 + s * 3 + math.sin(w - j * .9 + s) * j * 1.4,
            );
        path.quadraticBezierTo(
          p.dx - 3,
          (p.dy + next.dy) / 2 + 2,
          next.dx,
          next.dy,
        );
        p = next;
      }
      c.drawPath(path, _stroke(colors[(s + k) % 3], 2.2 - s * .3));
    }
  }

  static ({ui.Picture back, ui.Picture star, ui.Picture front})? _cache;

  static ({ui.Picture back, ui.Picture star, ui.Picture front}) get _pictures =>
      _cache ??= (
        back: _record(_back),
        star: _record(_star),
        front: _record(_front),
      );

  static Path _starPath({double grow = 0}) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final o = _pt(-90 + i * 36, (i.isEven ? _outer : _inner) + grow);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  /// Hao quang + can tre + mat sau (be day ngoi sao).
  static void _back(Canvas c) {
    _soft(c, _c, _outer * 1.05, const Color(0x40FFB300), _outer * .5);
    // can tre keo ra sau - xuong
    const a = Offset(92, 112), b = Offset(8, 172);
    c.drawLine(a, b, _stroke(const Color(0xFF8D6E3F), 6));
    c.drawLine(a, b, _stroke(const Color(0xFFD7B377), 4));
    c.drawLine(
      a + const Offset(-1, -1.5),
      b + const Offset(-1, -1.5),
      _stroke(Colors.white.withValues(alpha: .3), 1),
    );
    for (final f in const [.3, .62, .9]) {
      final p = Offset.lerp(a, b, f)!;
      c.drawCircle(p, 3.4, Paint()..color = const Color(0xFF8D6E3F));
    }
    // mat sau (be day): lech xuong - ra sau
    c.drawPath(
      _starPath().shift(const Offset(-5, 5)),
      Paint()..color = const Color(0xFF8E1B1B),
    );
  }

  /// Mat truoc: giay kinh do sang dan vao tam (nen), nan tre.
  static void _star(Canvas c) {
    final star = _starPath();
    c.drawPath(
      star,
      Paint()
        ..shader = ui.Gradient.radial(
          _c,
          _outer,
          const [
            Color(0xFFFFF3B0),
            Color(0xFFFFB300),
            Color(0xFFE65100),
            Color(0xFFB71C1C),
          ],
          const [0, .3, .7, 1],
        ),
    );
    // nep giay: canh sang / toi xen ke tu tam ra dinh
    for (var i = 0; i < 5; i++) {
      final tip = _pt(-90 + i * 72, _outer);
      final notch = _pt(-90 + i * 72 - 36, _inner);
      c.drawPath(
        Path()
          ..moveTo(_c.dx, _c.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(notch.dx, notch.dy)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: .12),
      );
    }
    // nan tre tu tam ra dinh + vien
    final rib = _stroke(const Color(0xCCD7B377), 1.6);
    for (final tip in _tips) {
      c.drawLine(_c, tip, rib);
    }
    c.drawPath(star, _stroke(const Color(0xFF8D6E3F), 3.6));
    c.drawPath(star, _stroke(const Color(0xFFE8C98A), 2));
  }

  /// Nhuy giua (vong giay xep) phu len anh nen.
  static void _front(Canvas c) {
    final fringe = Paint()..color = const Color(0xFFE53935);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final d = Offset(math.cos(a), math.sin(a));
      final n = Offset(-d.dy, d.dx);
      c.drawPath(
        Path()
          ..moveTo(_c.dx + d.dx * 8 + n.dx * 3, _c.dy + d.dy * 8 + n.dy * 3)
          ..lineTo(_c.dx + d.dx * 15, _c.dy + d.dy * 15)
          ..lineTo(_c.dx + d.dx * 8 - n.dx * 3, _c.dy + d.dy * 8 - n.dy * 3)
          ..close(),
        fringe,
      );
    }
    _goldBall(c, _c, 8.5);
    c.drawCircle(_c, 8.5, _stroke(const Color(0xFF9A6A00), 1.2));
    // 5 ngoi sao nho vang tren canh
    final dot = Paint()..color = const Color(0xFFFFF59D);
    for (var i = 0; i < 5; i++) {
      _drawUnit(c, _unitStar, _pt(-90 + i * 72, _outer * .62), 4.2, 0, dot);
    }
  }
}

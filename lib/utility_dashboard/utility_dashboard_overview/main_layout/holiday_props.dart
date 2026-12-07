import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shared/holiday/vn_holiday.dart';
import '../../shared/motion/motion_controller.dart';
import '../../shared/theme/theme_filter_exempt.dart';

/// Vat dac trung ngay le dung tren mep footer / dock, goc trai ban do
/// (mascot dung goc phai -> 2 ben can doi):
/// - Noel: cay thong (den nhap nhay, ngoi sao sang) + hop qua
/// - Tet: chau mai vang su xanh trang treo li xi + banh chung
/// - Trung thu: banh trung thu + am tra (trang tron ve tren troi)
/// - Le quoc gia: cot co tung bay + chau sen
/// - 8/3, 20/10: binh hoa hong + hop qua
/// - Tet duong lich: chum bong bay + so nam ma vang
///
/// Ve trong he toa do thiet ke 120 x 120 (mat dat y = 118), co gian theo
/// chieu cao widget. Khong nhan thao tac.
class HolidayGroundProp extends StatefulWidget {
  final VnHoliday holiday;
  final bool isActive;

  const HolidayGroundProp({
    super.key,
    required this.holiday,
    required this.isActive,
  });

  @override
  State<HolidayGroundProp> createState() => _HolidayGroundPropState();
}

class _HolidayGroundPropState extends State<HolidayGroundProp>
    with SingleTickerProviderStateMixin, AmbientMotion {
  /// Moi nhip (lap lanh, lac, bay phap phoi) la so nguyen vong / 12 s.
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void initState() {
    super.initState();
    bindAmbient(_ctrl, restValue: .2, when: () => widget.isActive);
  }

  @override
  void didUpdateWidget(covariant HolidayGroundProp oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncAmbient();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: ThemeFilterExempt(
          child: CustomPaint(
            painter: HolidayPropPainter(
              holiday: widget.holiday,
              progress: _ctrl,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

// ============================================================
// helpers
// ============================================================

Path _starPath(Offset c, double outer, double inner, [double rot = 0]) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? outer : inner;
    final a = rot - math.pi / 2 + i * math.pi / 5;
    final pt = c + Offset(math.cos(a), math.sin(a)) * r;
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

Paint _blur(Color color, double sigma) => Paint()
  ..color = color
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);

void _groundShadow(Canvas c, double cx, double w) => c.drawOval(
  Rect.fromCenter(center: Offset(cx, 117.5), width: w, height: 6),
  _blur(Colors.black.withValues(alpha: .38), 2.5),
);

/// Qua cau bong (ornament, bong bay...) co diem sang.
void _glossBall(Canvas c, Offset p, double r, Color color) {
  c.drawCircle(
    p,
    r,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.4, -.45),
        colors: [
          Color.lerp(color, Colors.white, .75)!,
          color,
          Color.lerp(color, Colors.black, .45)!,
        ],
        stops: const [0, .45, 1],
      ).createShader(Rect.fromCircle(center: p, radius: r)),
  );
  c.drawCircle(
    p + Offset(-r * .35, -r * .38),
    r * .22,
    Paint()..color = Colors.white.withValues(alpha: .85),
  );
}

/// Hop qua co no.
void _giftBox(Canvas c, Rect box, Color base, Color ribbon, {bool bow = true}) {
  final lid = Rect.fromLTRB(
    box.left - 1.2,
    box.top - 3.6,
    box.right + 1.2,
    box.top + .6,
  );
  c.drawRect(
    box,
    Paint()
      ..shader = LinearGradient(
        colors: [
          Color.lerp(base, Colors.white, .18)!,
          base,
          Color.lerp(base, Colors.black, .35)!,
        ],
        stops: const [0, .5, 1],
      ).createShader(box),
  );
  c.drawRect(
    lid,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(base, Colors.white, .30)!, base],
      ).createShader(lid),
  );
  c.drawRect(
    Rect.fromLTRB(lid.left, lid.bottom - .6, lid.right, lid.bottom + .6),
    Paint()..color = Colors.black.withValues(alpha: .25),
  );
  final rb = Paint()..color = ribbon;
  c.drawRect(
    Rect.fromCenter(
      center: Offset(box.center.dx, (lid.top + box.bottom) / 2),
      width: box.width * .16,
      height: box.bottom - lid.top,
    ),
    rb,
  );
  if (!bow) return;
  final k = Offset(box.center.dx, lid.top);
  final loop = Paint()
    ..color = ribbon
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  for (final dir in [-1.0, 1.0]) {
    c.save();
    c.translate(k.dx, k.dy);
    c.rotate(dir * .55);
    c.drawOval(
      Rect.fromCenter(center: Offset(dir * 3.4, -1.8), width: 6.4, height: 3.8),
      loop,
    );
    c.restore();
  }
  c.drawCircle(k, 1.4, rb);
}

// ============================================================
// GROUND PROP PAINTER
// ============================================================

class HolidayPropPainter extends CustomPainter {
  final VnHoliday holiday;
  final Animation<double> progress;

  /// Gio (so nam tren chum bong bay nam moi).
  final DateTime Function() clock;

  HolidayPropPainter({
    required this.holiday,
    required this.progress,
    this.clock = DateTime.now,
  }) : super(repaint: progress);

  static const double design = 120;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final k = size.height / design;
    canvas.save();
    canvas.scale(k);
    final v = progress.value; // 0..1 / 12 s
    switch (holiday) {
      case VnHoliday.christmas:
        _xmasTree(canvas, v);
      case VnHoliday.tet:
        _maiPot(canvas, v);
      case VnHoliday.midAutumn:
        _mooncakes(canvas, v);
      case VnHoliday.hungKings:
      case VnHoliday.reunification:
      case VnHoliday.nationalDay:
        _flagAndLotus(canvas, v);
      case VnHoliday.womensDay:
      case VnHoliday.vnWomensDay:
        _roseVase(canvas, v);
      case VnHoliday.newYear:
        _balloons(canvas, v);
    }
    canvas.restore();
  }

  double _wave(double v, int hz, double phase) =>
      math.sin(2 * math.pi * (v * hz + phase));

  // ------------------------------------------------------------ Noel

  void _xmasTree(Canvas c, double v) {
    const cx = 46.0;
    _groundShadow(c, 62, 104);

    // than cay + chau
    c.drawRect(
      const Rect.fromLTRB(42.5, 92, 49.5, 103),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF8D6E63), Color(0xFF4E342E)],
        ).createShader(const Rect.fromLTRB(42.5, 92, 49.5, 103)),
    );
    final tub = Path()
      ..moveTo(34, 101)
      ..lineTo(58, 101)
      ..lineTo(55, 117.5)
      ..lineTo(37, 117.5)
      ..close();
    c.drawPath(
      tub,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE53935), Color(0xFFB71C1C), Color(0xFF7F0000)],
          stops: [0, .55, 1],
        ).createShader(const Rect.fromLTRB(34, 101, 58, 118)),
    );
    c.drawRect(
      const Rect.fromLTRB(34.6, 104, 57.4, 106),
      Paint()..color = const Color(0xFFFFC940),
    );
    c.drawRect(
      const Rect.fromLTRB(33, 99.5, 59, 102),
      Paint()..color = const Color(0xFF8E0000),
    );

    // 4 tang la, ve tu duoi len (tang tren de len tang duoi)
    const tiers = [
      (98.0, 36.0, 34.0),
      (80.0, 29.0, 30.0),
      (62.0, 22.0, 27.0),
      (45.0, 15.0, 24.0),
    ];
    for (var i = 0; i < tiers.length; i++) {
      final (yb, hw, h) = tiers[i];
      final top = yb - h;
      final tier = Path()
        ..moveTo(cx, top)
        ..quadraticBezierTo(cx - hw * .35, top + h * .58, cx - hw, yb);
      final bumps = math.max(3, (hw / 6.5).round());
      for (var b = 0; b < bumps; b++) {
        final x0 = cx - hw + 2 * hw * b / bumps;
        final x1 = cx - hw + 2 * hw * (b + 1) / bumps;
        tier.quadraticBezierTo((x0 + x1) / 2, yb + 4.2, x1, yb);
      }
      tier
        ..quadraticBezierTo(cx + hw * .35, top + h * .58, cx, top)
        ..close();
      final r = tier.getBounds();

      c.drawPath(
        tier.shift(const Offset(1.2, 2.6)),
        _blur(Colors.black.withValues(alpha: .40), 1.8),
      );
      c.drawPath(
        tier,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0xFF4CAF50),
              Color(0xFF2E7D32),
              Color(0xFF1B5E20),
              Color(0xFF0B3D16),
            ],
            stops: [0, .35, .65, 1],
          ).createShader(r),
      );
      c.save();
      c.clipPath(tier);
      c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withValues(alpha: .28)],
          ).createShader(r),
      );
      // vet la kim
      final needle = Paint()
        ..color = const Color(0xFF0B3D16).withValues(alpha: .55)
        ..strokeWidth = .7
        ..strokeCap = StrokeCap.round;
      for (var n = 0; n < 7; n++) {
        final nx = cx - hw * .7 + hw * 1.4 * ((n * 37) % 7) / 7;
        final ny = top + h * (.45 + .45 * ((n * 53) % 5) / 5);
        c.drawLine(Offset(nx - 1.8, ny - 1.6), Offset(nx, ny), needle);
        c.drawLine(Offset(nx + 1.8, ny - 1.6), Offset(nx, ny), needle);
      }
      // day kim tuyen vang vat cheo + den nho tren day
      final a = Offset(cx - hw * .95, yb - h * .18);
      final ctrl = Offset(cx - hw * .1, yb + 1.5);
      final b = Offset(cx + hw * .85, yb - h * .50);
      c.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy),
        Paint()
          ..color = const Color(0xFFFFD54F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
      for (var L = 0; L < 5; L++) {
        final t = (L + .5) / 5;
        final p = Offset(
          (1 - t) * (1 - t) * a.dx + 2 * (1 - t) * t * ctrl.dx + t * t * b.dx,
          (1 - t) * (1 - t) * a.dy + 2 * (1 - t) * t * ctrl.dy + t * t * b.dy,
        );
        final on = .5 + .5 * _wave(v, 7, i * .23 + L * .37);
        c.drawCircle(
          p,
          2.6,
          _blur(const Color(0xFFFFE082).withValues(alpha: .65 * on), 1.8),
        );
        c.drawCircle(
          p,
          .95,
          Paint()
            ..color = Color.lerp(const Color(0xFFFFB300), Colors.white, on)!,
        );
      }
      c.restore();
      // tuyet dong tren mep duoi tang
      c.drawPath(
        Path()
          ..moveTo(cx - hw + 1, yb + .4)
          ..quadraticBezierTo(cx - hw * .3, yb + 3.4, cx + hw * .2, yb + 1.2),
        Paint()
          ..color = Colors.white.withValues(alpha: .85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }

    // qua chau trang tri
    const balls = [
      (30.0, 91.0, Color(0xFFE53935), 3.4),
      (60.0, 92.0, Color(0xFFFFC940), 3.2),
      (45.0, 85.0, Color(0xFF42A5F5), 2.8),
      (34.0, 73.0, Color(0xFFFFC940), 2.8),
      (57.0, 75.0, Color(0xFFE53935), 3.0),
      (40.0, 57.0, Color(0xFFCFD8DC), 2.5),
      (52.0, 58.0, Color(0xFF42A5F5), 2.4),
      (46.0, 41.0, Color(0xFFE53935), 2.3),
    ];
    for (final (x, y, col, r) in balls) {
      c.drawRect(
        Rect.fromCenter(
          center: Offset(x, y - r - .5),
          width: r * .7,
          height: 1.2,
        ),
        Paint()..color = const Color(0xFFFFE082),
      );
      _glossBall(c, Offset(x, y), r, col);
    }

    // ngoi sao dinh cay
    const star = Offset(cx, 19.5);
    final pulse = .5 + .5 * _wave(v, 3, 0);
    c.drawCircle(
      star,
      10 + 2 * pulse,
      _blur(const Color(0xFFFFE082).withValues(alpha: .35 + .25 * pulse), 6),
    );
    final rays = Paint()
      ..color = const Color(0xFFFFF8E1).withValues(alpha: .25 + .25 * pulse)
      ..strokeWidth = .7
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + v * math.pi * 2;
      c.drawLine(
        star + Offset(math.cos(a), math.sin(a)) * 8.5,
        star + Offset(math.cos(a), math.sin(a)) * 12.5,
        rays,
      );
    }
    final sp = _starPath(star, 7, 3);
    c.drawPath(
      sp,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.white, Color(0xFFFFE082), Color(0xFFFFB300)],
          stops: [0, .4, 1],
        ).createShader(Rect.fromCircle(center: star, radius: 7)),
    );
    c.drawPath(
      sp,
      Paint()
        ..color = const Color(0xFFC88A00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6,
    );

    // hop qua duoi goc cay
    _giftBox(
      c,
      const Rect.fromLTRB(64, 101, 86, 117.5),
      const Color(0xFFD32F2F),
      const Color(0xFFFFC940),
    );
    _giftBox(
      c,
      const Rect.fromLTRB(87, 107, 107, 117.5),
      const Color(0xFFECEFF1),
      const Color(0xFFE53935),
    );
    _giftBox(
      c,
      const Rect.fromLTRB(90, 96, 103, 103.4),
      const Color(0xFF2E7D32),
      const Color(0xFFFFC940),
    );
  }

  // ------------------------------------------------------------ Tet

  void _maiPot(Canvas c, double v) {
    _groundShadow(c, 62, 104);

    // canh mai: (diem, do day goc -> ngon)
    const branches = <(List<Offset>, double, double)>[
      (
        [
          Offset(60, 93),
          Offset(57, 80),
          Offset(62, 68),
          Offset(57, 56),
          Offset(60, 44),
        ],
        6.5,
        2.6,
      ),
      (
        [Offset(58, 79), Offset(46, 71), Offset(34, 64), Offset(23, 55)],
        3.8,
        1.1,
      ),
      (
        [Offset(61, 68), Offset(72, 60), Offset(84, 54), Offset(96, 44)],
        3.6,
        1.1,
      ),
      (
        [Offset(57, 56), Offset(47, 46), Offset(41, 34), Offset(36, 23)],
        3.2,
        1.0,
      ),
      (
        [Offset(60, 46), Offset(68, 34), Offset(76, 24), Offset(81, 14)],
        2.8,
        1.0,
      ),
      ([Offset(60, 45), Offset(58, 31), Offset(61, 18)], 2.4, .9),
      ([Offset(46, 71), Offset(43, 59), Offset(38, 51)], 1.8, .8),
      ([Offset(84, 54), Offset(92, 60), Offset(100, 58)], 1.6, .8),
      ([Offset(41, 34), Offset(30, 31)], 1.4, .7),
      ([Offset(68, 34), Offset(80, 37)], 1.4, .7),
    ];
    for (final (pts, w0, w1) in branches) {
      for (var i = 0; i < pts.length - 1; i++) {
        final w = w0 + (w1 - w0) * i / (pts.length - 1);
        c.drawLine(
          pts[i],
          pts[i + 1],
          Paint()
            ..color = const Color(0xFF3E2723)
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round,
        );
        c.drawLine(
          pts[i] + const Offset(-.5, -.3),
          pts[i + 1] + const Offset(-.5, -.3),
          Paint()
            ..color = const Color(0xFF8D6E63).withValues(alpha: .7)
            ..strokeWidth = w * .3
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // hoa mai + nu + la non doc canh (vi tri on dinh theo chi so)
    var n = 0;
    for (final (pts, _, _) in branches.skip(1)) {
      for (var i = 0; i < pts.length - 1; i++) {
        for (var j = 0; j < 3; j++) {
          final t = (j + .5) / 3;
          final base = Offset.lerp(pts[i], pts[i + 1], t)!;
          final h1 = ((n * 73) % 11) / 11 - .5, h2 = ((n * 41) % 13) / 13 - .5;
          final p = base + Offset(h1 * 6, h2 * 6);
          final kind = n % 7;
          if (kind == 3) {
            c.drawOval(
              Rect.fromCenter(center: p, width: 3.4, height: 1.8),
              Paint()..color = const Color(0xFF9CCC65),
            );
          } else if (kind == 5) {
            c.drawCircle(p, 1.3, Paint()..color = const Color(0xFFC0CA33));
          } else {
            _maiFlower(
              c,
              p,
              2.6 + (n % 3) * .55,
              n * .7 + _wave(v, 1, n * .1) * .06,
            );
          }
          n++;
        }
      }
    }
    // nhanh ngon tren cung them hoa
    for (final p in const [
      Offset(36, 22),
      Offset(81, 13),
      Offset(61, 17),
      Offset(23, 54),
      Offset(96, 43),
      Offset(100, 57),
    ]) {
      _maiFlower(c, p, 3.2, p.dx);
    }

    // bao li xi treo canh, du dua
    const hangs = [
      (Offset(31, 62), 7.0),
      (Offset(88, 52), 8.0),
      (Offset(45, 39), 6.0),
      (Offset(72, 30), 7.0),
    ];
    for (var i = 0; i < hangs.length; i++) {
      final (at, len) = hangs[i];
      final sw = _wave(v, 2, i * .27) * .12;
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(sw);
      c.drawLine(
        Offset.zero,
        Offset(0, len),
        Paint()
          ..color = const Color(0xFFFFC940)
          ..strokeWidth = .5,
      );
      final env = Rect.fromLTWH(-2.7, len, 5.4, 7.6);
      c.drawRRect(
        RRect.fromRectAndRadius(env, const Radius.circular(.8)),
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFF5A4E), Color(0xFFC62828)],
          ).createShader(env),
      );
      c.drawCircle(
        env.center + const Offset(0, .8),
        1.3,
        Paint()..color = const Color(0xFFFFC940),
      );
      c.restore();
    }

    // chau su xanh trang
    final pot = Path()
      ..moveTo(29, 92)
      ..cubicTo(26, 102, 33, 114, 40, 117.5)
      ..lineTo(80, 117.5)
      ..cubicTo(87, 114, 94, 102, 91, 92)
      ..close();
    final potR = pot.getBounds();
    c.drawPath(
      pot,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFEAF0F6), Color(0xFFB8C6D4)],
          stops: [0, .45, 1],
        ).createShader(potR),
    );
    c.save();
    c.clipPath(pot);
    final cobalt = Paint()
      ..color = const Color(0xFF1E4FA3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    c.drawLine(
      const Offset(26, 96.5),
      const Offset(94, 96.5),
      cobalt..strokeWidth = 1.4,
    );
    c.drawLine(
      const Offset(26, 113.5),
      const Offset(94, 113.5),
      cobalt..strokeWidth = 1.2,
    );
    // hoa van may cuon
    cobalt.strokeWidth = .9;
    for (var x = 31.0; x < 92; x += 11) {
      c.drawArc(
        Rect.fromCircle(center: Offset(x, 105), radius: 3.2),
        math.pi * .1,
        math.pi * 1.6,
        false,
        cobalt,
      );
      c.drawArc(
        Rect.fromCircle(center: Offset(x + 2.2, 104.4), radius: 1.4),
        math.pi * .8,
        math.pi * 1.4,
        false,
        cobalt,
      );
      c.drawLine(Offset(x + 3.2, 105.6), Offset(x + 7.8, 105.6), cobalt);
    }
    c.drawRect(
      potR,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: .35),
            Colors.transparent,
            Colors.black.withValues(alpha: .18),
          ],
          stops: const [0, .35, 1],
        ).createShader(potR),
    );
    c.restore();
    // mieng chau + dat
    c.drawOval(
      Rect.fromCenter(center: const Offset(60, 92), width: 66, height: 7),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF5F8FB), Color(0xFF9FB2C4)],
        ).createShader(const Rect.fromLTRB(27, 88, 93, 96)),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(60, 92), width: 58, height: 4.4),
      Paint()..color = const Color(0xFF3E2723),
    );

    // banh chung
    const front = Rect.fromLTRB(96, 106.5, 114, 117.5);
    final top = Path()
      ..moveTo(96, 106.5)
      ..lineTo(114, 106.5)
      ..lineTo(117.5, 103)
      ..lineTo(99.5, 103)
      ..close();
    final side = Path()
      ..moveTo(114, 106.5)
      ..lineTo(117.5, 103)
      ..lineTo(117.5, 114)
      ..lineTo(114, 117.5)
      ..close();
    c.drawRect(front, Paint()..color = const Color(0xFF2E7D32));
    c.drawPath(top, Paint()..color = const Color(0xFF66BB6A));
    c.drawPath(side, Paint()..color = const Color(0xFF1B5E20));
    final lat = Paint()
      ..color = const Color(0xFFE8DCC0)
      ..strokeWidth = .8;
    for (final x in [101.5, 108.5]) {
      c.drawLine(Offset(x, 106.5), Offset(x, 117.5), lat);
      c.drawLine(Offset(x, 106.5), Offset(x + 3.5, 103), lat);
    }
    c.drawLine(const Offset(96, 112), const Offset(114, 112), lat);
    c.drawLine(const Offset(114, 112), const Offset(117.5, 108.5), lat);
    c.drawLine(const Offset(97.8, 104.7), const Offset(115.8, 104.7), lat);
  }

  void _maiFlower(Canvas c, Offset p, double r, double rot) {
    for (var i = 0; i < 5; i++) {
      final a = rot + i * 2 * math.pi / 5;
      final pc = p + Offset(math.cos(a), math.sin(a)) * r * .55;
      c.drawCircle(
        pc,
        r * .52,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFFFF59D), Color(0xFFFFCA28), Color(0xFFFFA000)],
            stops: [0, .5, 1],
          ).createShader(Rect.fromCircle(center: pc, radius: r * .52)),
      );
    }
    c.drawCircle(p, r * .26, Paint()..color = const Color(0xFFE65100));
    final stamen = Paint()..color = const Color(0xFFBF360C);
    for (var i = 0; i < 5; i++) {
      final a = rot + .6 + i * 2 * math.pi / 5;
      c.drawCircle(p + Offset(math.cos(a), math.sin(a)) * r * .38, .35, stamen);
    }
  }

  // ------------------------------------------------------------ Trung thu

  void _mooncakes(Canvas c, double v) {
    _groundShadow(c, 62, 100);

    // dia su
    c.drawOval(
      Rect.fromCenter(center: const Offset(70, 113), width: 76, height: 11),
      Paint()..color = const Color(0xFF90A4AE),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(70, 112), width: 76, height: 11),
      Paint()..color = const Color(0xFFF5F8FB),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(70, 112), width: 72, height: 9),
      Paint()
        ..color = const Color(0xFF1E4FA3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );

    _mooncake(c, const Offset(60, 101), 15);
    _mooncake(c, const Offset(83, 106), 12);

    // am tra dat nung + khoi am
    const body = Rect.fromLTRB(9, 92, 37, 117);
    c.drawOval(
      body,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.35, -.35),
          colors: [Color(0xFFB0643A), Color(0xFF7B3B1C), Color(0xFF4A2210)],
          stops: [0, .55, 1],
        ).createShader(body),
    );
    c.drawPath(
      Path()
        ..moveTo(11, 104)
        ..quadraticBezierTo(2, 101, 1, 92),
      Paint()
        ..color = const Color(0xFF6D3317)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    c.drawArc(
      Rect.fromCenter(center: const Offset(37, 104), width: 10, height: 13),
      -math.pi / 2,
      math.pi,
      false,
      Paint()
        ..color = const Color(0xFF6D3317)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(23, 92.5), width: 16, height: 4),
      Paint()..color = const Color(0xFF5D2A12),
    );
    c.drawCircle(
      const Offset(23, 89.6),
      2.2,
      Paint()..color = const Color(0xFF7B3B1C),
    );
    for (var i = 0; i < 2; i++) {
      final rise = (v * 3 + i * .5) % 1.0;
      final p = Offset(1 + math.sin(rise * 6 + i) * 2, 90 - rise * 16);
      c.drawCircle(
        p,
        2 + rise * 2.5,
        _blur(Colors.white.withValues(alpha: .28 * (1 - rise)), 2.2),
      );
    }
  }

  void _mooncake(Canvas c, Offset top, double r) {
    final h = r * .42;
    final topOval = Rect.fromCenter(center: top, width: r * 2, height: r * .62);
    final side = Path()
      ..moveTo(top.dx - r, top.dy)
      ..lineTo(top.dx - r, top.dy + h)
      ..arcTo(
        Rect.fromCenter(
          center: top + Offset(0, h),
          width: r * 2,
          height: r * .62,
        ),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(top.dx + r, top.dy)
      ..close();
    c.drawPath(
      side,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB66A2C), Color(0xFF8A4A1A), Color(0xFF5E3010)],
          stops: [0, .5, 1],
        ).createShader(side.getBounds()),
    );
    c.drawOval(
      topOval,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.3),
          colors: [Color(0xFFF2C27A), Color(0xFFD9954A), Color(0xFFB0662A)],
          stops: [0, .6, 1],
        ).createShader(topOval),
    );
    // hoa van in khuon: vien canh hoa + vong + chu thap
    final emboss = Paint()
      ..color = const Color(0xFF8A4A1A).withValues(alpha: .75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    c.drawOval(topOval.deflate(r * .18), emboss);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final p = top + Offset(math.cos(a) * r * .9, math.sin(a) * r * .28);
      c.drawCircle(p, r * .1, emboss);
    }
    c.drawLine(top + Offset(-r * .3, 0), top + Offset(r * .3, 0), emboss);
    c.drawLine(top + Offset(0, -r * .1), top + Offset(0, r * .1), emboss);
  }

  // ------------------------------------------------------------ Le quoc gia

  void _flagAndLotus(Canvas c, double v) {
    _groundShadow(c, 60, 100);

    // de da + cot co
    final base = Path()
      ..moveTo(17, 117.5)
      ..lineTo(35, 117.5)
      ..lineTo(32, 110)
      ..lineTo(20, 110)
      ..close();
    c.drawPath(
      base,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB0BEC5), Color(0xFF607D8B)],
        ).createShader(base.getBounds()),
    );
    c.drawLine(
      const Offset(26, 111),
      const Offset(26, 9),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFECEFF1), Color(0xFF90A4AE)],
        ).createShader(const Rect.fromLTRB(24, 9, 28, 111))
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    _glossBall(c, const Offset(26, 8), 2.4, const Color(0xFFFFC940));

    // la co tung bay (luoi song + do bong theo nep)
    const w = 54.0, h = 36.0;
    const o = Offset(27, 11);
    double wave(double f) =>
        math.sin(2 * math.pi * (v * 4) - f * 5.5) * 3.2 * f;
    final flag = Path()..moveTo(o.dx, o.dy);
    const n = 18;
    for (var i = 1; i <= n; i++) {
      final f = i / n;
      flag.lineTo(o.dx + w * f, o.dy + wave(f));
    }
    for (var i = n; i >= 0; i--) {
      final f = i / n;
      flag.lineTo(o.dx + w * f, o.dy + h + wave(f) * 1.1);
    }
    flag.close();
    c.drawPath(
      flag.shift(const Offset(1, 2)),
      _blur(Colors.black.withValues(alpha: .30), 1.5),
    );
    c.drawPath(flag, Paint()..color = const Color(0xFFDA251D));
    final fs = Offset(o.dx + w * .5, o.dy + h * .5 + wave(.5));
    c.drawPath(
      _starPath(fs, h * .30, h * .12),
      Paint()..color = const Color(0xFFFFFF00),
    );
    c.save();
    c.clipPath(flag);
    for (var i = 0; i < n; i++) {
      final f = (i + .5) / n;
      final slope = math.cos(2 * math.pi * (v * 4) - f * 5.5);
      c.drawRect(
        Rect.fromLTWH(o.dx + w * i / n, o.dy - 6, w / n + .5, h + 14),
        Paint()
          ..color = (slope > 0 ? Colors.white : Colors.black).withValues(
            alpha: slope.abs() * .14 * f + .02,
          ),
      );
    }
    c.restore();

    // chau sen
    final bowl = Path()
      ..moveTo(68, 106)
      ..quadraticBezierTo(70, 117.5, 80, 117.5)
      ..lineTo(100, 117.5)
      ..quadraticBezierTo(110, 117.5, 112, 106)
      ..close();
    c.drawPath(
      bowl,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF4F7C8A), Color(0xFF2C4D57), Color(0xFF1B3138)],
          stops: [0, .5, 1],
        ).createShader(bowl.getBounds()),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(90, 106), width: 44, height: 6),
      Paint()..color = const Color(0xFF6E9AA6),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(90, 106), width: 40, height: 4.4),
      Paint()..color = const Color(0xFF2A6F6B),
    );
    // la sen tron
    for (final (p, r) in const [
      (Offset(78, 104.5), 7.5),
      (Offset(101, 105), 6.5),
    ]) {
      c.drawOval(
        Rect.fromCenter(center: p, width: r * 2, height: r * .8),
        Paint()..color = const Color(0xFF388E3C),
      );
      c.drawLine(
        p,
        p + Offset(r * .8, -r * .25),
        Paint()
          ..color = const Color(0xFF81C784)
          ..strokeWidth = .6,
      );
    }
    // than + bong sen
    final stem = Paint()
      ..color = const Color(0xFF558B2F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    c.drawPath(
      Path()
        ..moveTo(88, 105)
        ..quadraticBezierTo(86, 96, 87, 86),
      stem,
    );
    c.drawPath(
      Path()
        ..moveTo(95, 105)
        ..quadraticBezierTo(98, 99, 100, 93),
      stem,
    );
    _lotus(c, const Offset(87, 85), 9.5, _wave(v, 1, 0) * .04);
    // nu sen
    final bud = Path()
      ..moveTo(100, 93)
      ..quadraticBezierTo(95, 88, 100, 81)
      ..quadraticBezierTo(105, 88, 100, 93)
      ..close();
    c.drawPath(
      bud,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFFF8BBD0), Color(0xFFEC407A)],
        ).createShader(bud.getBounds()),
    );
  }

  void _lotus(Canvas c, Offset p, double r, double sway) {
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(sway);
    void petal(double angle, double len, double wid, double alpha) {
      c.save();
      c.rotate(angle);
      final pp = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(-wid, -len * .5, 0, -len)
        ..quadraticBezierTo(wid, -len * .5, 0, 0)
        ..close();
      c.drawPath(
        pp,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Color(0xFFFCE4EC).withValues(alpha: alpha),
              Color(0xFFF06292).withValues(alpha: alpha),
              Color(0xFFD81B60).withValues(alpha: alpha),
            ],
            stops: const [0, .6, 1],
          ).createShader(Rect.fromLTWH(-wid, -len, wid * 2, len)),
      );
      c.restore();
    }

    for (final a in [-1.25, 1.25, -.75, .75]) {
      petal(a, r * .95, r * .42, .95);
    }
    for (final a in [-.35, .35, 0.0]) {
      petal(a, r * 1.1, r * .45, 1);
    }
    c.drawCircle(
      const Offset(0, -1.5),
      r * .16,
      Paint()..color = const Color(0xFFFFD54F),
    );
    c.restore();
  }

  // ------------------------------------------------------------ 8/3, 20/10

  void _roseVase(Canvas c, double v) {
    _groundShadow(c, 60, 96);

    // canh + la
    final stem = Paint()
      ..color = const Color(0xFF388E3C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    const roses = [
      (Offset(34, 60), 6.5, Color(0xFFE91E63)),
      (Offset(50, 48), 7.0, Color(0xFFD81B60)),
      (Offset(66, 58), 6.5, Color(0xFFF06292)),
      (Offset(42, 74), 5.8, Color(0xFFF48FB1)),
      (Offset(60, 74), 6.0, Color(0xFFC2185B)),
      (Offset(52, 64), 5.6, Color(0xFFEC407A)),
    ];
    for (final (p, _, _) in roses) {
      c.drawPath(
        Path()
          ..moveTo(50, 92)
          ..quadraticBezierTo(
            (p.dx + 50) / 2,
            (p.dy + 92) / 2 + 4,
            p.dx,
            p.dy + 3,
          ),
        stem,
      );
    }
    for (final (p, a) in const [
      (Offset(38, 70), -.7),
      (Offset(64, 68), .7),
      (Offset(46, 82), -.4),
      (Offset(58, 84), .5),
      (Offset(30, 64), -1.0),
    ]) {
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(a);
      c.drawOval(
        const Rect.fromLTWH(-2, -6, 4, 8),
        Paint()..color = const Color(0xFF43A047),
      );
      c.drawLine(
        const Offset(0, -5),
        const Offset(0, 1.5),
        Paint()
          ..color = const Color(0xFF81C784)
          ..strokeWidth = .4,
      );
      c.restore();
    }
    // hoa baby trang
    for (var i = 0; i < 26; i++) {
      final a = i * 2.4;
      final rr = 14 + (i * 7 % 11);
      final p = Offset(
        50 + math.cos(a) * rr * 1.1,
        63 + math.sin(a) * rr * .75,
      );
      final tw = .6 + .4 * _wave(v, 2, i * .13);
      c.drawCircle(
        p,
        .9,
        Paint()..color = Colors.white.withValues(alpha: .9 * tw),
      );
    }
    for (var i = 0; i < roses.length; i++) {
      final (p, r, col) = roses[i];
      _rose(c, p + Offset(_wave(v, 1, i * .2) * .4, 0), r, col);
    }

    // binh thuy tinh
    final vase = Path()
      ..moveTo(44, 90)
      ..lineTo(56, 90)
      ..cubicTo(56, 96, 66, 100, 64, 110)
      ..quadraticBezierTo(63, 117.5, 56, 117.5)
      ..lineTo(44, 117.5)
      ..quadraticBezierTo(37, 117.5, 36, 110)
      ..cubicTo(34, 100, 44, 96, 44, 90)
      ..close();
    final vr = vase.getBounds();
    c.drawPath(
      vase,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFB2EBF2).withValues(alpha: .55),
            const Color(0xFF4DD0E1).withValues(alpha: .35),
            const Color(0xFF00838F).withValues(alpha: .55),
          ],
        ).createShader(vr),
    );
    c.save();
    c.clipPath(vase);
    c.drawRect(
      Rect.fromLTRB(vr.left, 103, vr.right, vr.bottom),
      Paint()..color = const Color(0xFF80DEEA).withValues(alpha: .35),
    );
    c.restore();
    c.drawPath(
      vase,
      Paint()
        ..color = Colors.white.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );
    c.drawLine(
      const Offset(40, 103),
      const Offset(40.5, 112),
      Paint()
        ..color = Colors.white.withValues(alpha: .7)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    c.drawRect(
      const Rect.fromLTRB(43, 89, 57, 91.5),
      Paint()..color = const Color(0xFFF8BBD0),
    );

    // hop qua + trai tim
    _giftBox(
      c,
      const Rect.fromLTRB(78, 101, 102, 117.5),
      const Color(0xFFF48FB1),
      Colors.white,
    );
    final heart = Path()
      ..moveTo(90, 115)
      ..cubicTo(84, 110.5, 85.5, 105.5, 90, 108)
      ..cubicTo(94.5, 105.5, 96, 110.5, 90, 115)
      ..close();
    c.drawPath(heart, Paint()..color = const Color(0xFFE53935));
  }

  void _rose(Canvas c, Offset p, double r, Color col) {
    c.drawCircle(
      p,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.2, -.3),
          colors: [
            Color.lerp(col, Colors.white, .35)!,
            col,
            Color.lerp(col, Colors.black, .35)!,
          ],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: p, radius: r)),
    );
    final curl = Paint()
      ..color = Color.lerp(col, Colors.black, .45)!.withValues(alpha: .8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..strokeCap = StrokeCap.round;
    c.drawArc(
      Rect.fromCircle(center: p, radius: r * .75),
      .4,
      2.4,
      false,
      curl,
    );
    c.drawArc(
      Rect.fromCircle(center: p + Offset(r * .05, -r * .05), radius: r * .5),
      2.6,
      2.6,
      false,
      curl,
    );
    c.drawArc(
      Rect.fromCircle(center: p + Offset(-r * .05, 0), radius: r * .26),
      .2,
      3.6,
      false,
      curl,
    );
  }

  // ------------------------------------------------------------ Tet duong lich

  void _balloons(Canvas c, double v) {
    _groundShadow(c, 60, 100);
    const anchor = Offset(34, 109);
    const balloons = [
      (Offset(18, 40), Color(0xFFFFC940)),
      (Offset(36, 28), Color(0xFF1E88E5)),
      (Offset(52, 44), Color(0xFFF5E1B8)),
      (Offset(30, 54), Color(0xFFCFD8DC)),
      (Offset(46, 62), Color(0xFFFFB300)),
    ];
    for (var i = 0; i < balloons.length; i++) {
      final (p0, col) = balloons[i];
      final p =
          p0 + Offset(_wave(v, 1, i * .21) * 1.2, _wave(v, 2, i * .17) * 1.4);
      final knot = p + const Offset(0, 9);
      c.drawPath(
        Path()
          ..moveTo(knot.dx, knot.dy + 1)
          ..quadraticBezierTo(
            (knot.dx + anchor.dx) / 2 + _wave(v, 1, i * .3) * 2,
            (knot.dy + anchor.dy) / 2,
            anchor.dx,
            anchor.dy,
          ),
        Paint()
          ..color = Colors.white.withValues(alpha: .7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .5,
      );
      final oval = Rect.fromCenter(center: p, width: 14, height: 17);
      c.drawOval(
        oval.shift(const Offset(1, 1.5)),
        _blur(Colors.black.withValues(alpha: .25), 1.5),
      );
      c.drawOval(
        oval,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.35, -.45),
            colors: [
              Color.lerp(col, Colors.white, .7)!,
              col,
              Color.lerp(col, Colors.black, .4)!,
            ],
            stops: const [0, .45, 1],
          ).createShader(oval),
      );
      c.drawOval(
        Rect.fromCenter(center: p + const Offset(-3, -4), width: 3, height: 5),
        Paint()..color = Colors.white.withValues(alpha: .55),
      );
      c.drawPath(
        Path()
          ..moveTo(knot.dx - 1.4, knot.dy + 1.2)
          ..lineTo(knot.dx + 1.4, knot.dy + 1.2)
          ..lineTo(knot.dx, knot.dy - .6)
          ..close(),
        Paint()..color = Color.lerp(col, Colors.black, .3)!,
      );
    }
    // qua nang giu bong
    _giftBox(
      c,
      const Rect.fromLTRB(29, 109, 39, 117.5),
      const Color(0xFFFFC940),
      const Color(0xFF1E88E5),
      bow: false,
    );

    // so nam ma vang + vet sang quet qua
    final now = clock();
    final year = now.month == 12 ? now.year + 1 : now.year;
    final rect = const Rect.fromLTRB(50, 84, 120, 118);
    final tp = TextPainter(
      text: TextSpan(
        text: '$year',
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 30,
          fontWeight: FontWeight.w900,
          letterSpacing: -.5,
          height: 1,
          foreground: Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: const [
                Color(0xFFFFF3C4),
                Color(0xFFFFC940),
                Color(0xFFB8860B),
                Color(0xFFFFE082),
                Color(0xFFC88A00),
              ],
              stops: const [0, .3, .55, .75, 1],
            ).createShader(rect),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final at = Offset(
      rect.left + (rect.width - tp.width) / 2,
      117.5 - tp.height,
    );
    final shadow = TextPainter(
      text: TextSpan(
        text: '$year',
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 30,
          fontWeight: FontWeight.w900,
          letterSpacing: -.5,
          height: 1,
          color: Colors.black.withValues(alpha: .35),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    shadow.paint(c, at + const Offset(1, 1.5));
    // lop rieng cho chu -> vet sang (srcATop) chi phu len net chu
    final textRect = Rect.fromLTWH(at.dx, at.dy, tp.width, tp.height);
    c.saveLayer(textRect, Paint());
    tp.paint(c, at);
    final sweep = at.dx - 20 + (tp.width + 40) * ((v * 2) % 1.0);
    c.drawRect(
      Rect.fromLTWH(sweep - 6, at.dy, 12, tp.height),
      Paint()
        ..blendMode = BlendMode.srcATop
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .55),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(sweep - 6, at.dy, 12, tp.height)),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(covariant HolidayPropPainter old) =>
      old.holiday != holiday || old.progress != progress;
}

// ============================================================
// SKY (ve trong HolidayDecorPainter)
// ============================================================

/// Vat tren bau troi: trang ram (Trung thu), phao hoa (Tet duong lich).
/// [t] = giay that (live) hoac gio gia lap (khung tinh).
void paintHolidaySky(
  Canvas c,
  Size size,
  VnHoliday holiday,
  double t,
  bool live,
) {
  switch (holiday) {
    case VnHoliday.midAutumn:
      _moon(c, size, t);
    case VnHoliday.newYear:
      if (live) _fireworks(c, size, t);
    default:
      break;
  }
}

void _moon(Canvas c, Size size, double t) {
  // canh phai 2 den long goc trai, tranh bang xep hang goc phai
  final p = Offset(math.min(150.0, size.width * .25), 62);
  const r = 25.0;
  c.drawCircle(
    p,
    r * 2.4,
    _blur(const Color(0xFFFFE9A8).withValues(alpha: .16), 26),
  );
  c.drawCircle(
    p,
    r * 1.35,
    _blur(const Color(0xFFFFF3C4).withValues(alpha: .30), 10),
  );
  final disk = Rect.fromCircle(center: p, radius: r);
  c.drawCircle(
    p,
    r,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.25, -.3),
        colors: [Color(0xFFFFFDF2), Color(0xFFFFF4C2), Color(0xFFF5D98A)],
        stops: [0, .6, 1],
      ).createShader(disk),
  );
  c.save();
  c.clipPath(Path()..addOval(disk));
  final crater = Paint()
    ..color = const Color(0xFFC9A55A).withValues(alpha: .14);
  for (final (o, cr) in const [
    (Offset(8, -8), 4.5),
    (Offset(12, 6), 3.2),
    (Offset(-4, -12), 2.4),
    (Offset(2, 2), 2.0),
  ]) {
    c.drawCircle(p + o, cr, crater);
  }
  // bong cay da + chu Cuoi (nhat, tinh te)
  final shade = Paint()..color = const Color(0xFF8C6B2E).withValues(alpha: .20);
  c.drawLine(
    p + const Offset(-8, 16),
    p + const Offset(-8, 5),
    shade..strokeWidth = 2,
  );
  for (final (o, rr) in const [
    (Offset(-8, 2), 6.0),
    (Offset(-13, 5), 4.4),
    (Offset(-3, 5), 4.4),
    (Offset(-9, -2), 4.0),
  ]) {
    c.drawCircle(p + o, rr, shade);
  }
  c.drawCircle(p + const Offset(-1.5, 11.5), 1.4, shade);
  c.drawLine(
    p + const Offset(-1.5, 13),
    p + const Offset(-1.5, 17),
    shade..strokeWidth = 1.6,
  );
  c.restore();
  // may mong troi ngang qua mat trang
  final drift = ((t / 40) % 1.0) * (r * 6) - r * 3;
  for (final (dx, dy, w) in [(0.0, 9.0, 34.0), (14.0, 14.0, 22.0)]) {
    c.drawOval(
      Rect.fromCenter(center: p + Offset(drift + dx, dy), width: w, height: 5),
      _blur(Colors.white.withValues(alpha: .20), 2.5),
    );
  }
}

double _hash(int a, int b) =>
    math.Random((a * 7919 + b * 104729 + 31) & 0x3FFFFFFF).nextDouble();

void _fireworks(Canvas c, Size size, double t) {
  const slot = 2.4; // giay / 1 qua
  const palette = [
    Color(0xFFFFD54F),
    Color(0xFFFF6E9C),
    Color(0xFF64FFDA),
    Color(0xFF82B1FF),
    Color(0xFFFFAB40),
  ];
  final now = (t / slot).floor();
  // xet 2 qua gan nhat (qua truoc con dang tan)
  for (var s = now - 1; s <= now; s++) {
    if (_hash(s, 1) < .40) continue; // khoang lang ngau nhien
    final f = (t - s * slot) / (slot * 1.6);
    if (f < 0 || f > 1) continue;
    // chi ban vung troi ben trai / giua (bang xep hang o goc phai)
    final center = Offset(
      size.width * (.12 + .45 * _hash(s, 2)),
      size.height * (.08 + .20 * _hash(s, 3)),
    );
    final color = palette[(_hash(s, 4) * palette.length).floor()];
    final radius = 22 + 18 * _hash(s, 5);
    final e = 1 - math.pow(1 - f, 3).toDouble();
    final alpha = math.pow(1 - f, 1.6).toDouble();
    c.drawCircle(
      center,
      radius * e * .5,
      _blur(color.withValues(alpha: .10 * alpha), 10),
    );
    const rays = 18;
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * math.pi / rays + _hash(s, 6) * 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final head = center + dir * radius * e + Offset(0, f * f * 10);
      final tail = center + dir * radius * e * .72 + Offset(0, f * f * 8);
      c.drawLine(
        tail,
        head,
        Paint()
          ..color = color.withValues(alpha: .55 * alpha)
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round,
      );
      c.drawCircle(
        head,
        1.3,
        Paint()
          ..color = Color.lerp(
            color,
            Colors.white,
            .5,
          )!.withValues(alpha: alpha),
      );
    }
  }
}

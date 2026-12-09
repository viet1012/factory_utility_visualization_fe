part of '../holiday_ride.dart';

// ============================================================
// 8/3, 20/10: CHUM BONG BAY TRAI TIM (robot treo 2 tay)
// ============================================================

/// Robot gio 2 tay nam chum day bong; bong trai tim ang anh dung dua lech
/// nhip, robot dap chan nhe.
class _BalloonsMount extends _RideMount {
  const _BalloonsMount();

  @override
  Size get design => const Size(200, 280);

  /// Hong robot treo duoi chum bong.
  @override
  Offset get seat => const Offset(100, 250);

  @override
  double get scaleToRider => 2.0;

  @override
  _RiderPose get pose => _RiderPose.hanging;

  @override
  double get tempo => .55;

  @override
  double get bobAmp => .05;

  @override
  double get bounceAmp => 0;

  @override
  double get pitchGain => .12;

  @override
  double get maxPitch => .1;

  @override
  double get leanForward => 0;

  /// Dinh chum bong cao ~2 co robot tren hong -> khong trom mep tren.
  @override
  double get topExtent => 1.9;

  @override
  Offset get trailFrom => const Offset(.35, -1.0);

  @override
  Offset get glowAt => const Offset(0, .32);

  @override
  Size get glowSize => const Size(.9, .22);

  /// Bo hoa roi tu truoc nguc robot.
  @override
  Offset get dropFrom => const Offset(.15, -.15);

  @override
  bool hasFront(_MountFrame f) => f.rider;

  /// 2 tay robot gio cao (theo dang "cheer" cua mascot): +-0.37 r ngang,
  /// 0.32 r tren hong.
  static Offset _hand(double side) => Offset(100 + side * 37, 218);

  /// (tam, be ngang, mau, tay nam day: -1 trai / 1 phai). Chum gon, day
  /// ngan: dinh chum ~2 co robot tren hong; day van ne 2 ben dau robot.
  static const _balloons = [
    (Offset(100, 67), 42.0, Color(0xFFEC407A), 1.0),
    (Offset(62, 87), 40.0, Color(0xFFF48FB1), -1.0),
    (Offset(139, 88), 40.0, Color(0xFFE53958), 1.0),
    (Offset(99, 110), 46.0, Color(0xFFFF80AB), -1.0),
    (Offset(55, 132), 37.0, Color(0xFFCE93D8), -1.0),
    (Offset(145, 133), 37.0, Color(0xFFF8BBD0), 1.0),
    (Offset(80, 153), 39.0, Color(0xFFEC407A), -1.0),
    (Offset(120, 155), 39.0, Color(0xFFF06292), 1.0),
  ];

  @override
  void sway(Canvas c, double phase) {
    // ca chum dung dua quanh 2 tay
    c.translate(100, 218);
    c.rotate(math.sin(phase) * .025);
    c.translate(-100, -218);
  }

  Offset _offsetOf(int i, double ph) =>
      Offset(math.sin(ph + i * 1.3) * 3, math.cos(ph * 1.3 + i * .9) * 2.2);

  @override
  void paintBack(Canvas c, _MountFrame f) {
    final ph = f.phase;
    sway(c, ph);
    final pics = _pictures;
    // day bong (sau bong): tu nut bong -> tay robot, chung nhe
    final string = _stroke(Colors.white.withValues(alpha: .75), 1);
    for (var i = 0; i < _balloons.length; i++) {
      final (center, s, _, side) = _balloons[i];
      final tip = center + _offsetOf(i, ph) + Offset(0, s * .5);
      final hand = _hand(side);
      final ctrl =
          Offset.lerp(tip, hand, .5)! + Offset(math.sin(ph * 1.4 + i) * 4, 0);
      c.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, hand.dx, hand.dy),
        string,
      );
    }
    // bong tren truoc, bong duoi de len
    for (var i = 0; i < _balloons.length; i++) {
      final (center, s, _, _) = _balloons[i];
      final p = center + _offsetOf(i, ph);
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(math.sin(ph + i * 1.7) * .07);
      c.scale(s / 100);
      c.drawPicture(pics[i]);
      c.restore();
    }
  }

  /// Truoc robot: doan day cuon quanh nam tay + no ruy bang.
  @override
  void paintFront(Canvas c, _MountFrame f) {
    sway(c, f.phase);
    final bow = Paint()..color = const Color(0xFFEC407A);
    for (final side in const [-1.0, 1.0]) {
      final h = _hand(side);
      c.drawLine(
        h + const Offset(0, -9),
        h + const Offset(0, 3),
        _stroke(Colors.white.withValues(alpha: .85), 1.2),
      );
      for (final d in const [-1.0, 1.0]) {
        c.drawPath(
          Path()
            ..moveTo(h.dx, h.dy - 6)
            ..quadraticBezierTo(h.dx + d * 8, h.dy - 13, h.dx + d * 7, h.dy - 3)
            ..close(),
          bow,
        );
      }
      c.drawCircle(
        h + const Offset(0, -6),
        2,
        Paint()..color = const Color(0xFFAD1457),
      );
    }
  }

  static List<ui.Picture>? _cache;

  static List<ui.Picture> get _pictures =>
      _cache ??= [for (final b in _balloons) _record((c) => _heart(c, b.$3))];

  /// Bong trai tim giay bac o co 100 (cao ~90), tam (0, 0).
  static void _heart(Canvas c, Color base) {
    const s = 100.0;
    final dark = Color.lerp(base, Colors.black, .35)!;
    final light = Color.lerp(base, Colors.white, .55)!;
    c.save();
    c.scale(s);
    c.drawPath(
      _unitHeart,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.45),
          radius: .95,
          colors: [light, base, dark],
          stops: const [0, .45, 1],
        ).createShader(const Rect.fromLTRB(-.55, -.45, .55, .45)),
    );
    c.restore();
    // bong sang giay bac
    c.save();
    c.translate(-s * .22, -s * .2);
    c.rotate(-.6);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: s * .2, height: s * .09),
      Paint()..color = Colors.white.withValues(alpha: .7),
    );
    c.restore();
    c.drawCircle(
      Offset(s * .2, -s * .27),
      s * .03,
      Paint()..color = Colors.white.withValues(alpha: .55),
    );
    // nut buoc
    c.drawPath(
      Path()
        ..moveTo(0, s * .43)
        ..lineTo(-s * .05, s * .51)
        ..lineTo(s * .05, s * .51)
        ..close(),
      Paint()..color = dark,
    );
  }
}

part of '../holiday_ride.dart';

// ============================================================
// THU CUOI: khung chung (kich thuoc, cho ngoi, nhip, lop truoc / sau)
// ============================================================

/// Tu the robot tren thu cuoi.
enum _RiderPose {
  /// Ngoi (chan cuoi nhin ngang): tuan loc, ca chep, den ong sao, ten lua,
  /// may bay (than may bay che phan duoi).
  seated,

  /// Treo 2 tay gio cao (chum bong bay).
  hanging,
}

/// Trang thai 1 frame truyen cho painter (record -> so sanh theo gia tri).
typedef _MountFrame = ({
  /// Pha nhip (rad) = t * 2pi * [_RideMount.tempo].
  double phase,

  /// Giay tu luc cat canh (lua / canh quat / co phap phoi...).
  double t,

  /// Robot dang ngoi / treo tren thu cuoi.
  bool rider,

  /// 0..1 robot gio 2 tay (tha day cuong).
  double cheer,

  /// Do nay cua robot (don vi thiet ke).
  double bounce,

  /// 0..1 toc do so voi toc do hanh trinh (lua ten lua dai / ngan...).
  double thrust,
});

/// 1 loai thu cuoi ve tay, huong sang PHAI (+x = phia truoc) trong he toa
/// do thiet ke [design]; lat ngang quanh [seat] khi bay sang trai.
///
/// Phan tinh ghi Picture 1 lan (static), moi frame chi ve phan dong.
abstract class _RideMount {
  const _RideMount();

  /// Kich thuoc thiet ke.
  Size get design;

  /// Diem hong robot (ngoi / treo), he toa do thiet ke.
  Offset get seat;

  /// Be ngang thu cuoi / co robot.
  double get scaleToRider;

  /// Robot ngoi lun vao yen (don vi thiet ke) -> khong "lo lung".
  double get sink => 0;

  _RiderPose get pose => _RiderPose.seated;

  /// Nhip phi / boi / rung (Hz).
  double get tempo => 2;

  /// Bien do nhun ca thu cuoi / do nay tre nhip cua robot (x co robot).
  double get bobAmp => .03;
  double get bounceAmp => .02;

  /// Ngoc len / chui xuong theo goc bay (ten lua ngoc manh, bong bay gan
  /// nhu khong).
  double get pitchGain => .45;
  double get maxPitch => .32;

  /// Robot nga nguoi ve phia truoc (rad) khi cam cuong.
  double get leanForward => .07;

  /// Phan nho len tren hong robot (x co robot) -> khong bay trom mep tren.
  double get topExtent => .75;

  /// Diem phat vet bui (x co robot): (lui sau theo huong bay, xuong duoi).
  Offset get trailFrom => const Offset(.75, .2);

  /// Vung sang mem duoi bung (x co robot, x theo huong mat).
  Offset get glowAt => const Offset(0, .66);
  Size get glowSize => const Size(1.7, .4);

  /// Diem qua roi khoi tay robot (x co robot; x theo huong bay).
  Offset get dropFrom => const Offset(.1, -.45);

  /// Co robot theo don vi thiet ke.
  double get riderDesign => design.width / scaleToRider;

  /// Bien doi canvas theo nhip (than nhun...), dung chung lop truoc / sau.
  void sway(Canvas c, double phase) {}

  /// Diem buoc day cuong (sau [sway]); null = khong co day cuong.
  Offset? reinRing(double phase) => null;

  /// (vien, loi) cua day cuong.
  (Color, Color) get reinColors =>
      (const Color(0xFFFFC940), const Color(0xFFC62828));

  /// Chuong nho tren day cuong (tuan loc Noel).
  bool get reinBell => false;

  /// Lop SAU robot (than thu cuoi).
  void paintBack(Canvas c, _MountFrame f);

  /// Lop TREN robot (day cuong, than may bay che chan...).
  void paintFront(Canvas c, _MountFrame f) => _paintReins(c, f);

  bool hasFront(_MountFrame f) =>
      f.rider && f.cheer < .98 && reinRing(0) != null;

  /// Day cuong tu tay robot (canh than, ngang mat yen) chung xuong toi
  /// [reinRing]; nhat dan khi robot gio tay.
  void _paintReins(Canvas c, _MountFrame f) {
    final alpha = 1 - f.cheer;
    if (alpha <= 0) return;
    final rd = riderDesign;
    final u = rd / 95;
    final hand = seat + Offset(rd * .22, sink + f.bounce);
    c.save();
    sway(c, f.phase);
    final ring = reinRing(f.phase);
    if (ring == null) {
      c.restore();
      return;
    }
    final sag = Offset.lerp(hand, ring, .45)! + Offset(0, 11 * u);
    final rein = Path()
      ..moveTo(hand.dx, hand.dy)
      ..quadraticBezierTo(sag.dx, sag.dy, ring.dx, ring.dy);
    final (outer, inner) = reinColors;
    c.drawPath(rein, _stroke(outer.withValues(alpha: alpha), 3.4 * u));
    c.drawPath(rein, _stroke(inner.withValues(alpha: alpha), 2 * u));
    if (reinBell) {
      final bell = _quad(hand, sag, ring, .5);
      c.drawCircle(
        bell + Offset(0, 2.4 * u),
        2.3 * u,
        Paint()..color = const Color(0xFFFFC940).withValues(alpha: alpha),
      );
    }
    // nam tay robot (gang xanh cua robot) om lay day
    c.drawCircle(
      hand,
      3.6 * u,
      Paint()..color = const Color(0xFF164EA6).withValues(alpha: alpha),
    );
    c.drawCircle(
      hand + Offset(-u, -u),
      1.1 * u,
      Paint()..color = Colors.white.withValues(alpha: .5 * alpha),
    );
    c.restore();
  }
}

/// Ve 1 lop cua thu cuoi, co theo be ngang widget.
class _MountPainter extends CustomPainter {
  _MountPainter(this.mount, this.f, {required this.front});

  final _RideMount mount;
  final _MountFrame f;
  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final k = size.width / mount.design.width;
    canvas.save();
    canvas.scale(k);
    if (front) {
      mount.paintFront(canvas, f);
    } else {
      mount.paintBack(canvas, f);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MountPainter old) =>
      old.f != f || old.front != front || old.mount != mount;
}

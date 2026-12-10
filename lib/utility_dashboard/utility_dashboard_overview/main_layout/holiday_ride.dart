/// Chuyen bay giao so lieu ngay le tren ban do MAIN.
///
/// Moi 30 phut, mascot cuoi "thu cuoi" theo ngay le bay qua tung xuong, tha
/// qua xuong mai roi bung ra the kWh + USD:
///
/// | Ngay le                  | Thu cuoi            | Qua            |
/// |--------------------------|---------------------|----------------|
/// | Noel                     | tuan loc            | hop qua        |
/// | Tet Nguyen Dan           | ca chep vang        | bao li xi      |
/// | Trung thu                | den ong sao         | banh trung thu |
/// | Gio To / 30-4 / Quoc khanh | may bay keo co    | ngoi sao vang  |
/// | 8/3, 20/10               | chum bong bay tim   | bo hoa hong    |
/// | Tet Duong lich           | ten lua phao hoa    | phao hoa       |
///
/// Khung chung (lich bay, quy dao, nhay len / xuong, the so lieu) o file
/// nay + `holiday_ride/ride_*.dart`; moi thu cuoi 1 file `mount_*.dart`.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../shared/holiday/vn_holiday.dart';
import '../../shared/motion/motion_controller.dart';
import '../../shared/theme/theme_filter_exempt.dart';
import '../utility_dashboard_overview_widgets/monitoring_mascot.dart';
import 'ucs_tokens.dart';

part 'holiday_ride/ride_util.dart';
part 'holiday_ride/ride_plan.dart';
part 'holiday_ride/ride_fx.dart';
part 'holiday_ride/ride_payload.dart';
part 'holiday_ride/ride_theme.dart';
part 'holiday_ride/ride_tag.dart';
part 'holiday_ride/mount.dart';
part 'holiday_ride/mount_reindeer.dart';
part 'holiday_ride/mount_carp.dart';
part 'holiday_ride/mount_star_lantern.dart';
part 'holiday_ride/mount_plane.dart';
part 'holiday_ride/mount_balloons.dart';
part 'holiday_ride/mount_rocket.dart';

/// Chu ky (phut) giua 2 chuyen bay, tinh moc tu 0:00 moi ngay:
/// 30 = 0:00, 0:30, 1:00, 1:30... 60 = moi dau gio. Nen chon so chia het
/// 1440 de ngay nao cung cung cac moc.
const int kHolidayRideEveryMinutes = 30;

/// Xem truoc khong can doi gio: them `?ride=1` vao URL (chay sau 3 s, lap
/// lai moi ~40 s) hoac build `--dart-define=UCS_RIDE=true`.
/// Ket hop `?holiday=tet` (christmas, midAutumn, nationalDay, womensDay,
/// newYear...) de xem tung ngay le ngoai mua.
const bool _kRideDefine = bool.fromEnvironment('UCS_RIDE');

/// Loi chao mascot noi sau khi giao xong (bong thoai).
String holidayRideGreeting(VnHoliday holiday) =>
    _RideTheme.of(holiday).greeting;

/// 1 diem giao qua: mascot luot qua mai [label], tha qua xuong [target]
/// roi bung ra the kWh / USD.
@immutable
class RideStop {
  const RideStop({
    required this.label,
    required this.target,
    required this.heading,
    required this.caption,
    required this.tagAnchor,
    required this.tagBelow,
    this.kwh,
    this.usd,
  });

  /// "FAC A".
  final String label;

  /// Diem qua roi xuong (px trong khung ban do), thuong = tam nhan tren mai.
  final Offset target;

  /// Cho the dung yen (ngoai mai, khong che so tren mai): giua mep tren
  /// ([tagBelow] = false, the nam tren diem) hoac giua mep duoi.
  final Offset tagAnchor;
  final bool tagBelow;

  /// Huong bay khi luot qua mai: -1 sang trai, 1 sang phai.
  final double heading;

  /// "Today" / "Month to date".
  final String caption;

  final double? kwh;
  final double? usd;
}

/// Lop tren cung cua ban do MAIN (khi co ngay le): moi 30 phut, thu cuoi bay
/// tu mep tren xuong, lo lung canh mascot; mascot nhun, nhay vong cung len
/// lung; bay qua tung xuong tha qua -> qua roi xuong mai, no hieu ung va mo
/// ra the kWh + USD; ve lo lung canh cho cu, mascot nhay xuong, thu cuoi
/// vut len qua dau mascot bay di.
///
/// Ngoai luc bay: widget rong (khong ve gi, khong ton frame).
class HolidayRideLayer extends StatefulWidget {
  const HolidayRideLayer({
    super.key,
    required this.holiday,
    required this.enabled,
    required this.stops,
    required this.home,
    required this.riderSize,
    required this.groundSize,
    required this.outfit,
    required this.onRidingChanged,
  });

  /// Ngay le dang dien ra (chon thu cuoi / qua / mau). null = khong bay.
  final VnHoliday? holiday;

  /// Tab MAIN dang hien. false giua chuyen -> huy chuyen bay.
  final bool enabled;

  /// Thu tu bay qua cac xuong.
  final List<RideStop> stops;

  /// Diem "ghe ngoi" cua mascot dang dung (hong robot, px).
  final Offset home;

  /// Co robot khi ngoi tren thu cuoi.
  final double riderSize;

  /// Co mascot dang dung duoi dat (luc nhay len / xuong co dan dan).
  final double groundSize;
  final MascotOutfit outfit;

  /// true: mascot dang tren lung thu cuoi -> an mascot duoi dat.
  final ValueChanged<bool> onRidingChanged;

  bool get _active => enabled && holiday != null;

  @override
  State<HolidayRideLayer> createState() => _HolidayRideLayerState();
}

class _HolidayRideLayerState extends State<HolidayRideLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this)
    ..addListener(_onTick)
    ..addStatusListener(_onStatus);

  Timer? _timer;
  _RidePlan? _plan;
  Size _box = Size.zero;
  bool _riding = false;
  int _ridesDone = 0;
  ui.Image? _logo;

  /// -1..1, doi chieu muot (lat ngang qua 0 nhu quay nguoi).
  double _facing = -1;

  /// Ngoc len / chui xuong theo van toc (rad).
  double _pitch = 0;
  double _lastT = 0;

  /// The da dem xong so -> giu nguyen 1 widget (khong build / layout / ve
  /// lai bong do moi frame).
  final Map<String, Widget> _tagCache = {};
  Widget _banner = const SizedBox.shrink();

  static bool get _demo {
    if (_kRideDefine) return true;
    try {
      final v = Uri.base.queryParameters['ride']?.toLowerCase();
      return v == '1' || v == 'true' || v == 'demo';
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadLogo();
    _schedule();
  }

  Future<void> _loadLogo() async {
    try {
      final image = await loadUiImage('assets/images/logo_misumi.png');
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _logo = image);
    } catch (_) {
      // khong co logo: badge ve chu SPC.
    }
  }

  @override
  void didUpdateWidget(covariant HolidayRideLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._active == widget._active) return;
    if (widget._active) {
      _schedule();
    } else {
      _abort();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    _logo?.dispose();
    super.dispose();
  }

  // ───────────────────────── lich bay ─────────────────────────

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (!widget._active) return;

    final Duration wait;
    if (_demo) {
      wait = Duration(seconds: _ridesDone == 0 ? 3 : 40);
    } else {
      final now = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day);
      final slot = now.difference(midnight).inMinutes ~/ kHolidayRideEveryMinutes + 1;
      final next = DateTime(
        now.year,
        now.month,
        now.day,
        0,
        slot * kHolidayRideEveryMinutes,
      );
      wait = next.difference(now);
    }
    _timer = Timer(wait, _start);
  }

  void _start() {
    _timer = null;
    final holiday = widget.holiday;
    if (!mounted || !widget._active || holiday == null) return;
    // Motion "Reduced" (TV yeu): bo qua chuyen bay, hen gio sau.
    if (_box.isEmpty ||
        widget.stops.isEmpty ||
        !MotionController.instance.ambient) {
      _schedule();
      return;
    }
    final plan = _RidePlan.build(
      theme: _RideTheme.of(holiday),
      box: _box,
      home: widget.home,
      rider: widget.riderSize,
      ground: widget.groundSize,
      stops: widget.stops,
      start: DateTime.now(),
    );
    final v0 = plan.sample(0).$2;
    _tagCache.clear();
    setState(() {
      _banner = RepaintBoundary(
        child: _RideBanner(theme: plan.theme, text: plan.bannerText),
      );
      _plan = plan;
      _lastT = 0;
      _facing = v0.dx >= 0 ? 1 : -1;
      _pitch = 0;
    });
    _ctrl
      ..duration = Duration(milliseconds: (plan.total * 1000).round())
      ..forward(from: 0);
  }

  void _abort() {
    _timer?.cancel();
    _timer = null;
    _ctrl.stop();
    _plan = null;
    if (_riding) {
      _riding = false;
      // dang trong didUpdateWidget (pha build) -> bao cha sau frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onRidingChanged(false);
      });
    }
  }

  void _setRiding(bool value) {
    if (value == _riding) return;
    _riding = value;
    widget.onRidingChanged(value);
  }

  void _onTick() {
    final plan = _plan;
    if (plan == null) return;
    final t = _ctrl.value * plan.total;
    final dt = (t - _lastT).clamp(0.0, .1);
    _lastT = t;

    final m = plan.theme.mount;
    final v = plan.sample(t).$2;
    if (v.dx.abs() > 6) {
      _facing += (v.dx.sign - _facing) * math.min(1.0, dt * 9);
    }
    final climb = math.atan2(v.dy, math.max(v.dx.abs(), 1.0));
    final targetPitch =
        (climb * m.pitchGain).clamp(-m.maxPitch, m.maxPitch) * _facing.sign;
    _pitch += (targetPitch - _pitch) * math.min(1.0, dt * 6);

    // mascot duoi dat an tu luc bat nhay len den luc cham dat tro lai
    _setRiding(t >= plan.mountJump && t < plan.landEnd);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _setRiding(false);
    _ridesDone++;
    _tagCache.clear();
    if (mounted) setState(() => _plan = null);
    _schedule();
  }

  // ───────────────────────── ve ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        _box = Size(c.maxWidth, c.maxHeight);
        final plan = _plan;
        if (plan == null) return const SizedBox.shrink();
        return IgnorePointer(
          child: ThemeFilterExempt(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) => _scene(plan, _ctrl.value * plan.total),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _scene(_RidePlan plan, double t) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _FxPainter(plan: plan, t: t, facing: _facing.sign),
            ),
          ),
        ),
        for (final d in plan.drops)
          if (t >= d.tagAt)
            KeyedSubtree(
              key: ValueKey('tag-${d.stop.label}'),
              child: _tag(plan, d, t),
            ),
        if (t < plan.exitT)
          KeyedSubtree(key: const ValueKey('mount'), child: _mount(plan, t)),
        if (_jumper(plan, t) case final jumper?)
          KeyedSubtree(key: const ValueKey('jumper'), child: jumper),
        KeyedSubtree(key: const ValueKey('banner'), child: _bannerAt(plan, t)),
      ],
    );
  }

  MonitoringMascot _robot({
    required double size,
    required double facing,
    required double lean,
    required bool seated,
    required bool hanging,
    required double cheer,
  }) {
    return MonitoringMascot(
      size: size,
      groundY: size * .90,
      facing: facing,
      lean: lean,
      seated: seated,
      hanging: hanging,
      cheer: cheer,
      outfit: widget.outfit,
      accentColor: Ucs.good,
      misumiLogo: _logo,
    );
  }

  /// Mascot nhay tu dat len lung (va nguoc lai): nhun -> bat len theo vong
  /// cung, co chan giua khong trung, co dan tu co "dung" sang co "ngoi".
  Widget? _jumper(_RidePlan plan, double t) {
    final mounting = t >= plan.mountJump && t < plan.pickupT;
    final dismounting = t >= plan.landT && t < plan.landEnd;
    if (!mounting && !dismounting) return null;

    final hanging = plan.theme.mount.pose == _RiderPose.hanging;
    final s = mounting
        ? (t - plan.mountJump) / _RidePlan.jumpDur
        : (t - plan.landT) / _RidePlan.jumpDur;
    final seat = plan.riderHip(t);
    final from = mounting ? plan.home : seat;
    final to = mounting ? seat : plan.home;
    final e = Curves.easeInOut.transform(s);
    final size = mounting
        ? plan.ground + (plan.rider - plan.ground) * e
        : plan.rider + (plan.ground - plan.rider) * e;
    final arc = plan.rider * 1.05 * 4 * s * (1 - s);
    // nhun truoc khi bat (len) / khuyu goi khi cham dat (xuong)
    final squat = mounting
        ? (s < .16 ? math.sin(s / .16 * math.pi) * size * .05 : 0.0)
        : (s > .84 ? math.sin((s - .84) / .16 * math.pi) * size * .05 : 0.0);
    final standing = mounting ? s < .16 : s > .84;
    final hip = Offset.lerp(from, to, e)! + Offset(0, squat - arc);
    final dir = (to.dx - from.dx).sign == 0 ? 1.0 : (to.dx - from.dx).sign;

    return Positioned(
      left: hip.dx - size * .35,
      top: hip.dy - size * .67,
      width: size * .7,
      height: size,
      child: _robot(
        size: size,
        facing: dir,
        lean: dir * .22 * math.sin(s * math.pi),
        seated: !standing && !hanging,
        hanging: !standing && hanging,
        cheer: 1,
      ),
    );
  }

  /// So lieu moi nhat cua xuong (du lieu co the ve sau luc cat canh); vi tri
  /// van theo ke hoach da chot.
  RideStop _live(RideStop s) {
    for (final x in widget.stops) {
      if (x.label == s.label) return x;
    }
    return s;
  }

  Widget _tag(_RidePlan plan, _Drop d, double t) {
    final age = t - d.tagAt;
    final appear = (age / .75).clamp(0.0, 1.0);
    final m = _TagMotion.of(plan, d, t);
    return Positioned(
      left: m.pos.dx,
      top: m.pos.dy,
      child: FractionalTranslation(
        translation: Offset(-.5, m.translateY),
        child: Opacity(
          opacity: m.opacity,
          child: Transform.scale(
            scale: .25 + .75 * Curves.elasticOut.transform(appear),
            child: _tagBody(plan.theme, d, age),
          ),
        ),
      ),
    );
  }

  /// Than the: dang dem so -> build moi frame (1.4 s); dem xong -> 1 widget
  /// co dinh trong cache (Flutter bo qua build, RepaintBoundary giu nguyen
  /// hinh da ve). So lieu doi (poll moi) -> key moi -> ve lai 1 lan.
  Widget _tagBody(_RideTheme theme, _Drop d, double age) {
    final stop = _live(d.stop);
    final p = Curves.easeOutCubic.transform((age / 1.4).clamp(0.0, 1.0));
    if (p < 1) {
      return RepaintBoundary(
        child: _RideTag(theme: theme, stop: stop, progress: p),
      );
    }
    final key = '${stop.label}|${stop.caption}|${stop.kwh}|${stop.usd}';
    return _tagCache.putIfAbsent(
      key,
      () => RepaintBoundary(
        child: _RideTag(theme: theme, stop: stop, progress: 1),
      ),
    );
  }

  /// Thu cuoi + robot ngoi / treo + lop truoc (day cuong, than may bay...).
  Widget _mount(_RidePlan plan, double t) {
    final m = plan.theme.mount;
    final r = plan.rider;
    final (p, v) = plan.sample(t);
    final w = r * m.scaleToRider;
    final k = w / m.design.width;
    final h = m.design.height * k;
    final phase = plan.phase(t);
    final seat = m.seat * k;
    final riding = t >= plan.pickupT && t < plan.landT;
    final facing = _facing.abs() < .03 ? .03 * _facing.sign : _facing;
    final hanging = m.pose == _RiderPose.hanging;
    final cheer = !riding ? 0.0 : (hanging ? 1.0 : plan.cheerAt(t));
    final bounce = plan.riderBounce(t);
    final _MountFrame frame = (
      phase: phase,
      t: t,
      rider: riding,
      cheer: cheer,
      bounce: bounce / k,
      thrust: (v.distance / plan.speed).clamp(0.0, 1.0),
    );

    Widget flipped({required bool front}) => Positioned.fill(
      child: Transform(
        origin: seat,
        transform: Matrix4.diagonal3Values(facing, 1, 1),
        child: CustomPaint(painter: _MountPainter(m, frame, front: front)),
      ),
    );

    return Positioned(
      left: p.dx - seat.dx,
      top: p.dy - seat.dy + plan.bob(t),
      width: w,
      height: h,
      child: Transform(
        origin: seat,
        transform: Matrix4.rotationZ(_pitch),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            flipped(front: false),
            if (riding)
              Positioned(
                left: seat.dx - r * .35,
                // hong robot (67% chieu cao) = diem ngoi / diem treo, lun vao
                // yen [sink], nay tre nhip so voi thu cuoi
                top: seat.dy - r * .67 + m.sink * k + bounce,
                width: r * .7,
                height: r,
                child: RepaintBoundary(
                  child: _robot(
                    size: r,
                    facing: facing,
                    // ngoi: nga ve truoc theo huong bay; treo: dung dua
                    lean: hanging
                        ? math.sin(phase + .6) * .06
                        : m.leanForward * facing * (1 - cheer),
                    seated: !hanging,
                    hanging: hanging,
                    cheer: cheer,
                  ),
                ),
              ),
            if (m.hasFront(frame)) flipped(front: true),
          ],
        ),
      ),
    );
  }

  Widget _bannerAt(_RidePlan plan, double t) {
    final inE = Curves.easeOutBack.transform(((t - .2) / .6).clamp(0.0, 1.0));
    final out = Curves.easeIn.transform(
      ((plan.total - .3 - t) / .5).clamp(0.0, 1.0),
    );
    final e = math.min(inE, out);
    // thu cuoi bay sat mep tren (xuong o cao) -> bang ron mo di, khong che
    final top = plan.sample(t).$1.dy - plan.rider * plan.mount.topExtent;
    final near = t < plan.exitT ? 1 - ((top - 70) / 60).clamp(0.0, 1.0) : 0.0;
    return Positioned(
      top: 46,
      left: 0,
      right: 0,
      child: Center(
        child: Opacity(
          opacity: e.clamp(0.0, 1.0) * (1 - .8 * near),
          child: Transform.translate(
            offset: Offset(0, -28 * (1 - e)),
            child: _banner,
          ),
        ),
      ),
    );
  }
}

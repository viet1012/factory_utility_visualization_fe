part of '../holiday_ride.dart';

// ============================================================
// KE HOACH BAY (quy dao Hermite qua cac diem moc theo thoi gian)
// ============================================================

class _Key {
  const _Key(this.t, this.p, [this.v]);
  final double t;
  final Offset p;

  /// Van toc ep (px/s); null = tu tinh tu 2 diem lan can (Catmull-Rom).
  final Offset? v;
}

class _Drop {
  _Drop(this.stop, this.t, this.index, {this.tagDelay = 0});

  static const double fall = .95;

  final RideStop stop;

  /// Luc robot tung qua.
  final double t;

  /// Thu tu xuong (doi mau phao hoa...).
  final int index;

  /// Diem qua roi khoi tay robot (gan khi lap ke hoach xong).
  late final Offset from;

  /// The hien sau luc cham mai bao lau (phao hoa no truoc roi moi hien).
  final double tagDelay;

  double get impact => t + fall;

  /// Luc the bung ra.
  double get tagAt => impact + tagDelay;
}

class _RidePlan {
  _RidePlan._({
    required this.theme,
    required this.keys,
    required this.drops,
    required this.mountJump,
    required this.pickupT,
    required this.landT,
    required this.landEnd,
    required this.exitT,
    required this.total,
    required this.home,
    required this.rider,
    required this.ground,
    required this.speed,
    required this.bannerText,
  }) : _tangents = [for (var i = 0; i < keys.length; i++) _tangentOf(keys, i)];

  /// Thoi gian 1 cu nhay len / xuong lung thu cuoi.
  static const double jumpDur = .62;

  final _RideTheme theme;
  final List<_Key> keys;
  final List<_Drop> drops;

  /// [mountJump] -> [pickupT]: nhay len lung; [pickupT] -> [landT]: ngoi
  /// tren lung; [landT] -> [landEnd]: nhay xuong dat.
  final double mountJump, pickupT, landT, landEnd, exitT, total;
  final Offset home;
  final double rider, ground;

  /// Toc do bay hanh trinh (px/s) -> chuan hoa "luc day" cho painter.
  final double speed;

  /// "08:00 · Energy delivery!".
  final String bannerText;
  final List<Offset> _tangents;

  _RideMount get mount => theme.mount;

  // ───────────── nhip chuyen dong (phi / boi / rung) ─────────────

  double phase(double t) => t * 2 * math.pi * mount.tempo;

  /// Nhun ca thu cuoi theo nhip.
  double bob(double t) => -math.sin(phase(t)) * rider * mount.bobAmp;

  /// Robot nay tre hon nhip thu cuoi mot chut (quan tinh) -> ngoi "that".
  double riderBounce(double t) =>
      (math.sin(phase(t) - 1.0) - math.sin(phase(t))) * rider * mount.bounceAmp;

  /// Hong robot khi ngoi / treo (toa do man hinh, bo qua goc ngoc nho).
  Offset riderHip(double t) {
    final k = rider * mount.scaleToRider / mount.design.width;
    return sample(t).$1 + Offset(0, bob(t) + mount.sink * k + riderBounce(t));
  }

  static _RidePlan build({
    required _RideTheme theme,
    required Size box,
    required Offset home,
    required double rider,
    required double ground,
    required List<RideStop> stops,
    required DateTime start,
  }) {
    final m = theme.mount;
    final w = box.width, h = box.height, r = rider;
    final speed = math.max(300.0, w * .34);
    final keys = <_Key>[];
    var t = 0.0;

    void add(Offset p, {double? dur, Offset? v}) {
      if (keys.isNotEmpty) {
        t += dur ?? ((p - keys.last.p).distance / speed).clamp(.8, 3.0);
      }
      keys.add(_Key(t, p, v));
    }

    double clampX(double x) => x.clamp(r * .5, math.max(r * .5, w - r * .4));

    final lift = r * 1.05 + h * .04;
    // thu cuoi cao (bong bay) khong duoc trom mep tren khung
    final minY = r * (m.topExtent + .15);
    final aboves = [
      for (final s in stops)
        Offset(s.target.dx, math.max(minY, s.target.dy - lift)),
    ];
    var firstDir = (aboves.first.dx - home.dx).sign;
    if (firstDir == 0) firstDir = -1;

    // Don: bay tu mep tren xuong, luot qua dau mascot roi phanh lai, lo
    // lung CANH mascot (dau huong ra xa mascot) -> mascot nhay len lung tu
    // phia sau -> thu cuoi cat canh thang ve phia truoc.
    final mount = Offset(
      clampX(home.dx + firstDir * r * 1.2),
      home.dy - r * .32,
    );
    add(Offset(home.dx - firstDir * r * 1.6, -r * 1.8));
    add(home + Offset(firstDir * r * .3, -r * 1.7));
    add(mount, v: Offset.zero);
    final mountJump = t + .3;
    final pickupT = mountJump + jumpDur;
    add(mount, dur: pickupT + .4 - t, v: Offset.zero);
    add(mount + Offset(firstDir * r * 1.5, -r * .9));

    final drops = <_Drop>[];
    double? prevHeading;
    const glideDur = 1.6;
    final glide = r * .6;
    for (var i = 0; i < stops.length; i++) {
      final s = stops[i];
      final a = aboves[i];
      final hd = s.heading;
      // doi chieu: vong chu U ra ngoai roi quay lai
      if (prevHeading != null && prevHeading != hd) {
        final last = keys.last.p;
        final x = prevHeading < 0
            ? math.min(last.dx, a.dx) - r * 1.4
            : math.max(last.dx, a.dx) + r * 1.4;
        add(Offset(clampX(x), (last.dy + a.dy) / 2 - r * .2));
      }
      final gv = Offset(hd * glide * 2 / glideDur, 0);
      add(a - Offset(hd * glide, 0), v: gv);
      drops.add(_Drop(s, t + .3, i, tagDelay: theme.fireworks ? .55 : 0));
      add(a + Offset(hd * glide, 0), dur: glideDur, v: gv);
      prevHeading = hd;
    }

    // Tra: lo lung CANH cho cu (dau huong ve mascot), mascot nhay xuong
    // phia truoc, thu cuoi vut len qua dau mascot roi bay di.
    final last = keys.last.p;
    var backDir = (home.dx - last.dx).sign;
    if (backDir == 0) backDir = 1;
    final dismount = Offset(
      clampX(home.dx - backDir * r * 1.2),
      home.dy - r * .32,
    );
    add(dismount + Offset(-backDir * r * 1.3, -r * .8));
    add(dismount, v: Offset.zero);
    final landT = t + .3;
    final landEnd = landT + jumpDur;
    add(dismount, dur: landEnd + .45 - t, v: Offset.zero);
    add(home + Offset(backDir * r * .7, -r * 2.1));
    add(Offset(home.dx + backDir * w * .25, -r * 2.2 - r * m.topExtent));
    final exitT = t;

    final lastImpact = drops.isEmpty ? 0.0 : drops.last.impact;
    final plan = _RidePlan._(
      theme: theme,
      keys: keys,
      drops: drops,
      mountJump: mountJump,
      pickupT: pickupT,
      landT: landT,
      landEnd: landEnd,
      exitT: exitT,
      total: math.max(exitT + 1.0, lastImpact + 9.0),
      home: home,
      rider: r,
      ground: ground,
      speed: speed,
      bannerText:
          '${DateFormat('HH:mm').format(start)} · ${theme.bannerFor(start)}',
    );
    final df = m.dropFrom;
    for (final d in drops) {
      final p = plan.sample(d.t).$1;
      d.from = p + Offset(d.stop.heading * r * df.dx, r * df.dy);
    }
    return plan;
  }

  static Offset _tangentOf(List<_Key> keys, int i) {
    final k = keys[i];
    if (k.v != null) return k.v!;
    if (keys.length < 2) return Offset.zero;
    if (i == 0) return (keys[1].p - k.p) / (keys[1].t - k.t);
    if (i == keys.length - 1) {
      return (k.p - keys[i - 1].p) / (k.t - keys[i - 1].t);
    }
    return (keys[i + 1].p - keys[i - 1].p) / (keys[i + 1].t - keys[i - 1].t);
  }

  /// (vi tri ghe ngoi, van toc px/s) tai giay [t].
  (Offset, Offset) sample(double t) {
    if (t <= keys.first.t) return (keys.first.p, _tangents.first);
    if (t >= keys.last.t) {
      final v = _tangents.last;
      return (keys.last.p + v * (t - keys.last.t), v);
    }
    var i = 0;
    while (keys[i + 1].t < t) {
      i++;
    }
    final k0 = keys[i], k1 = keys[i + 1];
    final dt = k1.t - k0.t;
    final s = (t - k0.t) / dt;
    final m0 = _tangents[i] * dt, m1 = _tangents[i + 1] * dt;
    final s2 = s * s, s3 = s2 * s;
    final p =
        k0.p * (2 * s3 - 3 * s2 + 1) +
        m0 * (s3 - 2 * s2 + s) +
        k1.p * (-2 * s3 + 3 * s2) +
        m1 * (s3 - s2);
    final v =
        (k0.p * (6 * s2 - 6 * s) +
            m0 * (3 * s2 - 4 * s + 1) +
            k1.p * (-6 * s2 + 6 * s) +
            m1 * (3 * s2 - 2 * s)) /
        dt;
    return (p, v);
  }

  /// 0..1: robot gio 2 tay (reo khi len lung, tung qua).
  double cheerAt(double t) {
    double win(double a, double b) =>
        _smooth((t - a) / .18) * _smooth((b - t) / .18);
    var v = win(pickupT + .15, pickupT + 1.0);
    for (final d in drops) {
      v = math.max(v, win(d.t - .35, d.t + .35));
    }
    return v;
  }
}

/// Chuyen dong cua the: bung ra tu diem qua roi (giua mai) roi bay ve
/// [RideStop.tagAnchor] ngoai mai; mo dan khi het chuyen bay.
class _TagMotion {
  const _TagMotion(this.pos, this.translateY, this.opacity, this.fly);

  /// Diem neo cua the (giua mep tren / duoi khi da ve cho).
  final Offset pos;

  /// FractionalTranslation.y: -0.5 (tam the) -> -1 (the tren diem) / 0.
  final double translateY;
  final double opacity;

  /// 0..1 tien do bay tu mai ra cho dung.
  final double fly;

  static _TagMotion of(_RidePlan plan, _Drop d, double t) {
    final age = t - d.tagAt;
    final fly = Curves.easeInOutCubic.transform(
      ((age - .35) / .6).clamp(0.0, 1.0),
    );
    final s = d.stop;
    final opacity =
        (age / .2).clamp(0.0, 1.0) * ((plan.total - t) / .7).clamp(0.0, 1.0);
    return _TagMotion(
      Offset.lerp(s.target, s.tagAnchor, fly)!,
      -.5 + ((s.tagBelow ? 0 : -1) + .5) * fly,
      opacity,
      fly,
    );
  }
}

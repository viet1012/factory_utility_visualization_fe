import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shared/holiday/vn_holiday.dart';
import '../../shared/holiday/vn_lunar_calendar.dart';
import '../../shared/motion/motion_controller.dart';
import '../../shared/theme/theme_filter_exempt.dart';
import '../utility_dashboard_overview_widgets/monitoring_mascot.dart'
    show MascotOutfit;
import 'holiday_props.dart' show paintHolidaySky;
import 'ucs_tokens.dart';

/// Trang phuc mascot theo ngay le (null = do thuong).
MascotOutfit mascotOutfitFor(VnHoliday? holiday) => switch (holiday?.outfit) {
  null => MascotOutfit.none,
  HolidayOutfit.santa => MascotOutfit.santa,
  HolidayOutfit.partyHat => MascotOutfit.partyHat,
  HolidayOutfit.tet => MascotOutfit.tet,
  HolidayOutfit.lantern => MascotOutfit.lantern,
  HolidayOutfit.flag => MascotOutfit.flag,
  HolidayOutfit.flower => MascotOutfit.flower,
};

/// Ten hien tren chip header: Tet -> "Tết Bính Ngọ", con lai nhan tieng Anh.
String holidayChipLabel(VnHoliday h, [DateTime? now]) => h == VnHoliday.tet
    ? 'Tết ${LunarDate.canChi(VnHolidayCalendar.tetLunarYear(now ?? DateTime.now()))}'
    : h.label;

// ============================================================
// HEADER CHIP
// ============================================================

/// Chip loi chuc ngay le tren header MAIN.
class HolidayBadge extends StatelessWidget {
  final VnHoliday holiday;

  const HolidayBadge({super.key, required this.holiday});

  @override
  Widget build(BuildContext context) {
    final c = holiday.badgeColor;
    return Tooltip(
      message: holiday.viName,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: c.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.withValues(alpha: .55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(holiday.icon, size: 15, color: c),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                holidayChipLabel(holiday),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t13(color: Ucs.text, w: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// MAP OVERLAY
// ============================================================

/// Lop trang tri phu len ban do: hat roi / bay (tuyet, hoa mai - dao, giay
/// kim tuyen, den long...) + day trang tri o mep tren.
///
/// Khong nhan thao tac. Motion "Reduced" -> dung yen o 1 khung tinh (van
/// thay trang tri, 0 fps). Giu mau that o che do sang (nhu anh ban do).
class HolidayDecorLayer extends StatefulWidget {
  final VnHoliday holiday;
  final bool isActive;

  const HolidayDecorLayer({
    super.key,
    required this.holiday,
    required this.isActive,
  });

  @override
  State<HolidayDecorLayer> createState() => _HolidayDecorLayerState();
}

class _HolidayDecorLayerState extends State<HolidayDecorLayer>
    with SingleTickerProviderStateMixin, AmbientMotion {
  /// 1 vong lap; moi hat chay so nguyen vong / chu ky -> lap lien mach.
  static const Duration _loop = Duration(seconds: 30);

  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: _loop,
  );

  @override
  void initState() {
    super.initState();
    bindAmbient(_ctrl, restValue: .37, when: () => widget.isActive);
  }

  @override
  void didUpdateWidget(covariant HolidayDecorLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncAmbient();
  }

  /// Dang chay hieu ung that (Motion Full + tab dang hien).
  bool get _live => ambientAllowed && widget.isActive;

  @override
  void onAmbientChanged() => setState(() {});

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
            painter: HolidayDecorPainter(
              holiday: widget.holiday,
              progress: _ctrl,
              live: _live,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _Particle {
  final double x, phase, size, sway, rot;
  final int speed, swayFreq, spin, tone;

  const _Particle({
    required this.x,
    required this.phase,
    required this.size,
    required this.sway,
    required this.rot,
    required this.speed,
    required this.swayFreq,
    required this.spin,
    required this.tone,
  });

  static final List<_Particle> pool = () {
    final r = math.Random(20261225);
    return List.generate(
      140,
      (_) => _Particle(
        x: r.nextDouble(),
        phase: r.nextDouble(),
        size: r.nextDouble(),
        sway: .006 + r.nextDouble() * .02,
        rot: r.nextDouble() * math.pi * 2,
        speed: 1 + r.nextInt(2),
        swayFreq: 2 + r.nextInt(4),
        spin: (r.nextBool() ? 1 : -1) * (1 + r.nextInt(3)),
        tone: r.nextInt(1000),
      ),
    );
  }();
}

/// Ve hat + day trang tri; [progress] 0..1 cua vong lap 30 s.
class HolidayDecorPainter extends CustomPainter {
  final VnHoliday holiday;
  final Animation<double> progress;

  /// true: hieu ung dang chay -> tuyet roi theo dot ngau nhien (theo gio
  /// that). false (Motion Reduced / tab an): khung tinh, tuyet vua phai.
  final bool live;

  /// Nguon gio (test co the gan gio co dinh).
  final DateTime Function() clock;

  HolidayDecorPainter({
    required this.holiday,
    required this.progress,
    this.live = false,
    this.clock = DateTime.now,
  }) : super(repaint: progress);

  static const _confetti = [
    Color(0xFFFFC940),
    Color(0xFF38BDF8),
    Color(0xFFF26D6D),
    Color(0xFF3FB68B),
    Color(0xFFA78BFA),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final v = progress.value;
    final t = live ? clock().millisecondsSinceEpoch / 1000.0 : v * 30;
    paintHolidaySky(canvas, size, holiday, t, live);
    _paintParticles(canvas, size, v);
    switch (holiday.garland) {
      case HolidayGarland.bulbs:
        _bulbs(canvas, size, v);
      case HolidayGarland.lanterns:
        _hangingLanterns(canvas, size, v);
      case HolidayGarland.flags:
        _flagString(canvas, size, v);
      case HolidayGarland.none:
        break;
    }
  }

  // ------------------------------------------------------------ particles

  // ---- hat roi / bay theo DOT ngau nhien (moi ngay le) ----

  /// Moi "khung" 40 s boc ngau nhien 1 muc: tanh / lac rac / vua / day dac.
  static const double _slotSeconds = 40;

  /// So ngau nhien on dinh theo (a, b): cung khung gio -> cung ket qua tren
  /// moi may / moi lan ve (khong nhay lung tung giua cac frame).
  static double _hash(int a, [int b = 0]) =>
      math.Random((a * 7919 + b * 104729 + 17) & 0x3FFFFFFF).nextDouble();

  /// [salt] = loai hieu ung -> moi ngay le co lich dot rieng.
  static double _slotLevel(int slot, int salt) {
    final r = _hash(slot, 5 + salt * 31);
    if (r < .30) return 0; // tanh
    if (r < .65) return .30; // lac rac
    if (r < .90) return .65; // vua
    return 1; // day dac (bao tuyet / mua hoa)
  }

  /// Cuong do 0..1 tai giay [t]; chuyen muc em trong 1/4 cuoi khung.
  static double showerIntensityAt(
    double t, [
    HolidayParticles kind = HolidayParticles.snow,
  ]) {
    final x = t / _slotSeconds;
    final slot = x.floor();
    final f = x - slot;
    final k = ((f - .75) / .25).clamp(0.0, 1.0);
    final ease = k * k * (3 - 2 * k);
    final a = _slotLevel(slot, kind.index),
        b = _slotLevel(slot + 1, kind.index);
    return a + (b - a) * ease;
  }

  /// Moi hat quyet dinh "co xuat hien hay khong" luc no vao khung (mep tren,
  /// hoac mep duoi voi den long bay len) theo cuong do luc do -> dot bat dau
  /// tu mep vao va thua dan, khong hat nao bien mat giua chung.
  void _paintParticles(Canvas canvas, Size size, double v) {
    final kind = holiday.particles;
    final rising = kind == HolidayParticles.lanterns;
    final density = switch (kind) {
      HolidayParticles.snow => 4200.0,
      HolidayParticles.lanterns => 16000.0,
      _ => 7500.0,
    };
    final count = (size.width * size.height / density)
        .clamp(12, _Particle.pool.length)
        .round();
    final t = live ? clock().millisecondsSinceEpoch / 1000.0 : v * 30;
    final loop = t / 30; // so vong 30 s (cho xoay / lap lanh)

    for (var i = 0; i < count; i++) {
      final p = _Particle.pool[i];
      final fall = 30.0 / p.speed; // giay / 1 lan di het chieu cao
      final cyc = t / fall + p.phase;
      final round = cyc.floor();
      final travel = cyc - round;

      final spawn = (round - p.phase) * fall;
      final intensity = live ? showerIntensityAt(spawn, kind) : .6;
      if (_hash(i, round) >= intensity) continue;

      // moi luot 1 cot khac; dot day -> lac manh + troi xien theo gio
      final x0 = _hash(i * 3 + 1, round);
      final sway =
          math.sin(2 * math.pi * (loop * p.swayFreq + p.phase)) *
          p.sway *
          (1 + intensity * 1.5);
      final xN = x0 + sway + travel * intensity * .08;
      final yN = rising ? 1.08 - travel * 1.16 : -.08 + travel * 1.16;
      final c = Offset(xN * size.width, yN * size.height);
      final angle = p.rot + 2 * math.pi * loop * p.spin;
      // mo dan o 2 dau duong di
      final fade = math.min(1.0, math.min(travel, 1 - travel) * 8);
      if (fade <= 0) continue;

      switch (kind) {
        case HolidayParticles.snow:
          _snow(canvas, c, p, fade);
        case HolidayParticles.blossoms:
          _blossom(canvas, c, p, angle, fade);
        case HolidayParticles.confetti:
          _confettiPiece(
            canvas,
            c,
            p,
            angle,
            fade,
            _confetti[p.tone % _confetti.length],
          );
        case HolidayParticles.lanterns:
          _floatingLantern(canvas, c, p, loop, fade);
        case HolidayParticles.stars:
          if (p.tone % 3 == 0) {
            _star(
              canvas,
              c,
              3 + p.size * 3.5,
              angle,
              const Color(0xFFFFD600),
              fade,
            );
          } else {
            _confettiPiece(
              canvas,
              c,
              p,
              angle,
              fade * .8,
              const Color(0xFFE53935),
            );
          }
        case HolidayParticles.petals:
          _petal(canvas, c, p, angle, fade);
      }
    }
  }

  void _snow(Canvas canvas, Offset c, _Particle p, double fade) {
    final r = 1.2 + p.size * 2.4;
    final a = (.45 + p.size * .5) * fade;
    if (p.tone % 6 == 0) {
      // bong tuyet 6 canh
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round;
      final len = r * 2.2;
      for (var k = 0; k < 3; k++) {
        final ang = p.rot + k * math.pi / 3;
        final d = Offset(math.cos(ang), math.sin(ang)) * len;
        canvas.drawLine(c - d, c + d, paint);
      }
      return;
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..maskFilter = p.size > .6
            ? const MaskFilter.blur(BlurStyle.normal, 1.2)
            : null,
    );
  }

  void _blossom(
    Canvas canvas,
    Offset c,
    _Particle p,
    double angle,
    double fade,
  ) {
    // 60% mai vang, 40% dao hong
    final mai = p.tone % 5 < 3;
    final petal = mai ? const Color(0xFFFFD54F) : const Color(0xFFF8BBD0);
    final heart = mai ? const Color(0xFFE65100) : const Color(0xFFD81B60);
    final r = 3.0 + p.size * 3.2;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final paint = Paint()..color = petal.withValues(alpha: .92 * fade);
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * math.pi / 5;
      canvas.drawCircle(
        Offset(math.cos(a), math.sin(a)) * r * .55,
        r * .5,
        paint,
      );
    }
    canvas.drawCircle(
      Offset.zero,
      r * .28,
      Paint()..color = heart.withValues(alpha: fade),
    );
    canvas.restore();
  }

  void _confettiPiece(
    Canvas canvas,
    Offset c,
    _Particle p,
    double angle,
    double fade,
    Color color,
  ) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    // lat 3D: co theo cos
    canvas.scale(1, math.cos(angle * 1.7).abs() * .8 + .2);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset.zero,
        width: 3 + p.size * 2.5,
        height: 6 + p.size * 4,
      ),
      Paint()..color = color.withValues(alpha: .9 * fade),
    );
    canvas.restore();
  }

  void _petal(Canvas canvas, Offset c, _Particle p, double angle, double fade) {
    final color = p.tone.isEven
        ? const Color(0xFFF48FB1)
        : const Color(0xFFF8BBD0);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    canvas.scale(1, math.cos(angle * 1.3).abs() * .6 + .4);
    final w = 5 + p.size * 4;
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: w * 1.5),
      Paint()..color = color.withValues(alpha: .9 * fade),
    );
    canvas.restore();
  }

  void _floatingLantern(
    Canvas canvas,
    Offset c,
    _Particle p,
    double v,
    double fade,
  ) {
    final w = 7 + p.size * 6;
    final flicker = .75 + .25 * math.sin(2 * math.pi * (v * 9 + p.phase));
    canvas.drawCircle(
      c,
      w * 1.4,
      Paint()
        ..color = const Color(
          0xFFFFB300,
        ).withValues(alpha: .30 * fade * flicker)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .8),
    );
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: w, height: w * 1.25),
      Radius.circular(w * .35),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF59D).withValues(alpha: fade),
            const Color(0xFFFF8F00).withValues(alpha: fade),
            const Color(0xFFD84315).withValues(alpha: fade),
          ],
          stops: const [0, .5, 1],
        ).createShader(body.outerRect),
    );
  }

  void _star(
    Canvas canvas,
    Offset c,
    double r,
    double angle,
    Color color,
    double fade,
  ) {
    canvas.drawPath(
      _starPath(c, r, r * .45, angle),
      Paint()..color = color.withValues(alpha: .95 * fade),
    );
  }

  static Path _starPath(Offset c, double outer, double inner, double rotation) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outer : inner;
      final a = rotation - math.pi / 2 + i * math.pi / 5;
      final pt = c + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  // ------------------------------------------------------------ garlands

  /// Day vong cung giua 2 diem neo, vong [sag] px.
  static Offset _sagAt(double x0, double x1, double y, double sag, double t) =>
      Offset(x0 + (x1 - x0) * t, y + sag * 4 * t * (1 - t));

  void _wire(
    Canvas canvas,
    double x0,
    double x1,
    double y,
    double sag,
    Color color,
  ) {
    canvas.drawPath(
      Path()
        ..moveTo(x0, y)
        ..quadraticBezierTo((x0 + x1) / 2, y + sag * 2, x1, y),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  /// Day bong den tron (kieu ban dau), CHOP TAT XEN KE: bong chan sang thi
  /// bong le tat va nguoc lai, doi nhip ~1 s.
  void _bulbs(Canvas canvas, Size size, double v) {
    const colors = [
      Color(0xFFFF5252),
      Color(0xFF69F0AE),
      Color(0xFFFFD740),
      Color(0xFF40C4FF),
    ];
    // 15 chu ky / vong 30 s -> moi nhom sang 1 s, tat 1 s (lap lien mach)
    const blinksPerLoop = 15;
    final wave = math.sin(2 * math.pi * v * blinksPerLoop);
    const spanW = 180.0;
    const sag = 16.0;
    final spans = (size.width / spanW).ceil();
    final w = size.width / spans;
    var idx = 0;
    for (var s = 0; s < spans; s++) {
      final x0 = s * w, x1 = x0 + w;
      _wire(canvas, x0, x1, -2, sag, const Color(0xFF2E3B2E));
      const n = 5;
      for (var k = 1; k <= n; k++) {
        final t = k / (n + 1);
        final at = _sagAt(x0, x1, -2, sag, t);
        final color = colors[idx % colors.length];
        // xen ke: bong le dao pha; doi nhanh nhung co fade ngan cho mem
        final x = idx.isEven ? wave : -wave;
        final on = (.5 + x * 3).clamp(0.0, 1.0);
        final bulb = at + const Offset(0, 6);
        if (on > 0) {
          canvas.drawCircle(
            bulb,
            8,
            Paint()
              ..color = color.withValues(alpha: .55 * on)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
        }
        canvas.drawRect(
          Rect.fromCenter(
            center: at + const Offset(0, 1.5),
            width: 3.5,
            height: 3,
          ),
          Paint()..color = const Color(0xFF37474F),
        );
        // tat: bong toi mau (van thay hinh bong), sang: gan trang o loi
        final body = Color.lerp(
          Color.lerp(color, Colors.black, .55)!,
          Color.lerp(color, Colors.white, .3)!,
          on,
        )!;
        canvas.drawOval(
          Rect.fromCenter(center: bulb, width: 6, height: 8),
          Paint()..color = body,
        );
        idx++;
      }
    }
  }

  void _hangingLanterns(Canvas canvas, Size size, double v) {
    final isTet = holiday == VnHoliday.tet;
    final specs = [(30.0, 26.0, 1.0), (74.0, 48.0, .82)];
    for (var i = 0; i < specs.length; i++) {
      final (x, string, scale) = specs[i];
      final swing = math.sin(2 * math.pi * (v * 3 + i * .3)) * .06;
      canvas.save();
      canvas.translate(x, 0);
      canvas.rotate(swing);
      canvas.drawLine(
        Offset.zero,
        Offset(0, string),
        Paint()
          ..color = const Color(0xFFFFC940)
          ..strokeWidth = 1.2,
      );
      _lantern(canvas, Offset(0, string), scale, isTet);
      canvas.restore();
    }
  }

  void _lantern(Canvas canvas, Offset top, double scale, bool isTet) {
    final w = 30 * scale, h = 34 * scale;
    final body = Rect.fromLTWH(top.dx - w / 2, top.dy + 4 * scale, w, h);
    canvas.drawOval(
      body.inflate(6 * scale),
      Paint()
        ..color = const Color(0xFFFF7043).withValues(alpha: .30)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * scale),
    );
    canvas.drawOval(
      body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.2, -.2),
          colors: isTet
              ? const [Color(0xFFFF8A80), Color(0xFFE53935), Color(0xFF8E0000)]
              : const [Color(0xFFFFF59D), Color(0xFFFF8F00), Color(0xFFBF360C)],
          stops: const [0, .55, 1],
        ).createShader(body),
    );
    // gan long den
    final rib = Paint()
      ..color = Colors.black.withValues(alpha: .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final f in [.3, .7]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: body.center,
          width: body.width * f,
          height: body.height,
        ),
        rib,
      );
    }
    final cap = Paint()..color = const Color(0xFFFFC940);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(top.dx, body.top + 1),
          width: w * .5,
          height: 5 * scale,
        ),
        Radius.circular(2 * scale),
      ),
      cap,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(top.dx, body.bottom - 1),
          width: w * .5,
          height: 5 * scale,
        ),
        Radius.circular(2 * scale),
      ),
      cap,
    );
    // tua
    final tassel = Paint()
      ..color = isTet ? const Color(0xFFFFC940) : const Color(0xFFE53935)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var k = -2; k <= 2; k++) {
      final a = Offset(top.dx + k * 1.6 * scale, body.bottom + 1.5);
      canvas.drawLine(a, a + Offset(k * .6, 11 * scale), tassel);
    }
  }

  void _flagString(Canvas canvas, Size size, double v) {
    const spanW = 220.0;
    const sag = 14.0;
    final spans = (size.width / spanW).ceil();
    final w = size.width / spans;
    var idx = 0;
    for (var s = 0; s < spans; s++) {
      final x0 = s * w, x1 = x0 + w;
      _wire(canvas, x0, x1, -1, sag, const Color(0xFFBDBDBD));
      const n = 9;
      for (var k = 1; k <= n; k++) {
        final t = k / (n + 1);
        final at = _sagAt(x0, x1, -1, sag, t);
        final flutter = math.sin(2 * math.pi * (v * 6 + idx * .21)) * 1.6;
        final red = idx.isEven;
        final flag = Path()
          ..moveTo(at.dx - 6, at.dy)
          ..lineTo(at.dx + 6, at.dy)
          ..lineTo(at.dx + flutter, at.dy + 15)
          ..close();
        canvas.drawPath(
          flag,
          Paint()
            ..color = red ? const Color(0xFFDA251D) : const Color(0xFFFFD600),
        );
        if (red) {
          _star(
            canvas,
            at + Offset(flutter * .3, 5),
            2.6,
            0,
            const Color(0xFFFFFF00),
            1,
          );
        }
        idx++;
      }
    }
  }

  @override
  bool shouldRepaint(covariant HolidayDecorPainter old) =>
      old.holiday != holiday || old.progress != progress || old.live != live;
}

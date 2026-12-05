part of '../monitoring_mascot.dart';

/// Ve trang phuc ngay le len robot ([MascotOutfit]). Tach rieng khoi
/// `_RobotPainter` de painter chinh khong phinh to; kich thuoc chi tiet chinh
/// o mascot 210 px (s = 1).
extension _OutfitPainting on _RobotPainter {
  static const _red = Color(0xFFE53935);
  static const _redDeep = Color(0xFF9A0007);
  static const _gold = Color(0xFFFFC940);
  static const _goldDeep = Color(0xFFC88A00);
  static const _fur = Color(0xFFF5F7FA);
  static const _furShade = Color(0xFFCFD8DC);

  double get _t => DateTime.now().millisecondsSinceEpoch / 1000.0;

  /// Mu / khan dong / hoa - ve SAU toc mai, trong khung nghieng dau.
  void drawHeadwear(Canvas canvas, _MascotLayout l) {
    switch (outfit) {
      case MascotOutfit.santa:
        _santaHat(canvas, l);
      case MascotOutfit.partyHat:
        _partyHat(canvas, l);
      case MascotOutfit.tet:
        _khanDong(canvas, l);
      case MascotOutfit.flower:
        _flower(
          canvas,
          Offset(l.headX + l.headW * .80, l.headY + l.headH * .04),
          9 * (l.headW / 88.2),
        );
      case MascotOutfit.none:
      case MascotOutfit.lantern:
      case MascotOutfit.flag:
        break;
    }
  }

  /// Khan choang quanh co - ve sau than, truoc dau.
  void drawScarf(Canvas canvas, _MascotLayout l) {
    final (Color base, Color deep, Color stripe) = switch (outfit) {
      MascotOutfit.santa => (_red, _redDeep, _fur),
      MascotOutfit.tet => (_red, _redDeep, _gold),
      _ => (Colors.transparent, Colors.transparent, Colors.transparent),
    };
    if (base == Colors.transparent) return;
    final s = l.headW / 88.2;

    // phan quan quanh co
    final wrap = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(l.cx, l.bodyY + 1.5 * s),
        width: l.bodyW * .66,
        height: 11 * s,
      ),
      Radius.circular(5.5 * s),
    );
    // duoi khan rủ xuong ben trai nguc
    final tailTop = Offset(l.cx - l.bodyW * .20, l.bodyY + 3 * s);
    final tail = Path()
      ..moveTo(tailTop.dx - 5 * s, tailTop.dy)
      ..lineTo(tailTop.dx + 5 * s, tailTop.dy)
      ..lineTo(tailTop.dx + 1 * s, tailTop.dy + l.bodyH * .62)
      ..lineTo(tailTop.dx - 10 * s, tailTop.dy + l.bodyH * .58)
      ..close();

    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color.lerp(base, Colors.white, .15)!, base, deep],
      stops: const [0, .5, 1],
    );
    canvas.drawPath(
      tail.shift(Offset(0, 1.2 * s)),
      Paint()..color = Colors.black.withValues(alpha: .25),
    );
    canvas.drawPath(tail, Paint()..shader = shader.createShader(tail.getBounds()));
    // soc tua cuoi duoi khan
    canvas.save();
    canvas.clipPath(tail);
    final tb = tail.getBounds();
    final stripePaint = Paint()
      ..color = stripe
      ..strokeWidth = 2.2 * s;
    for (final f in [.30, .60]) {
      final y = tb.top + tb.height * f;
      canvas.drawLine(Offset(tb.left, y + 2 * s), Offset(tb.right, y - 1 * s), stripePaint);
    }
    canvas.restore();
    final fringe = Paint()
      ..color = stripe
      ..strokeWidth = 1.1 * s
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final p = Offset.lerp(
        Offset(tb.left + 0.5 * s, tb.bottom - 2 * s),
        Offset(tb.right - 1 * s, tb.bottom),
        i / 3,
      )!;
      canvas.drawLine(p, p + Offset(-.5 * s, 3.2 * s), fringe);
    }

    canvas.drawRRect(
      wrap.shift(Offset(0, 1.2 * s)),
      Paint()..color = Colors.black.withValues(alpha: .25),
    );
    canvas.drawRRect(wrap, Paint()..shader = shader.createShader(wrap.outerRect));
    canvas.save();
    canvas.clipRRect(wrap);
    final r = wrap.outerRect;
    for (var x = r.left + 6 * s; x < r.right; x += 10 * s) {
      canvas.drawLine(Offset(x, r.top), Offset(x - 3 * s, r.bottom), stripePaint);
    }
    canvas.restore();
  }

  /// Do vat cam tay PHAI (ve truoc ban tay -> tay "nam" lay).
  void drawHandProp(Canvas canvas, Offset hand, double s) {
    switch (outfit) {
      case MascotOutfit.tet:
        _liXi(canvas, hand, s);
      case MascotOutfit.lantern:
        _starLantern(canvas, hand, s);
      case MascotOutfit.flag:
        _flag(canvas, hand, s);
      default:
        break;
    }
  }

  // ============================================================ headwear

  /// Mu Noel vai nhung: than mu dung len roi gap, duoi mu rủ xuong ben phai
  /// (lac theo nhip tho / buoc di), vien long xu, qua bong long, canh tam gui.
  void _santaHat(Canvas canvas, _MascotLayout l) {
    final s = l.headW / 88.2;
    final hw = l.headW, hh = l.headH;
    final sway = pose.antennaSway + pose.hairOffset * .4;
    final droop = pose.hairOffset * .6;

    final bandH = hh * .30;
    final bandTop = l.headY - hh * .12;
    final bandBottom = bandTop + bandH;
    final left = l.headX + hw * .02;
    final right = l.headX + hw * .98;

    // diem gap (dinh mu) va chop mu rủ xuong ben phai
    final bend = Offset(l.cx + hw * .14 + sway * .5, bandTop - hh * .66);
    final tip = Offset(right + hw * .06 + sway, bandTop + hh * .02 + droop);

    final hat = Path()
      ..moveTo(left + 4 * s, bandTop + 4 * s)
      // lung mu ben trai cong len dinh
      ..cubicTo(
        left + hw * .02,
        bandTop - hh * .42,
        l.cx - hw * .16,
        bend.dy - hh * .04,
        bend.dx,
        bend.dy,
      )
      // mep ngoai duoi mu do xuong chop
      ..cubicTo(
        bend.dx + hw * .20,
        bend.dy + hh * .02,
        tip.dx + hw * .02,
        tip.dy - hh * .26,
        tip.dx,
        tip.dy,
      )
      // mep trong duoi mu quay ve than
      ..cubicTo(
        tip.dx - hw * .07,
        tip.dy - hh * .16,
        bend.dx + hw * .10,
        bend.dy + hh * .26,
        right - hw * .14,
        bandTop - hh * .06,
      )
      ..lineTo(right - 4 * s, bandTop + 4 * s)
      ..close();
    final hatRect = hat.getBounds();

    // bong do xuong toc / dau
    canvas.drawPath(
      hat.shift(Offset(1.5 * s, 2.5 * s)),
      Paint()
        ..color = Colors.black.withValues(alpha: .30)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.5 * s),
    );
    canvas.drawPath(
      hat,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-.8, -1),
          end: Alignment(.9, 1),
          colors: [Color(0xFFFF6B5E), Color(0xFFE3262B), Color(0xFFB0121A), Color(0xFF7A0A10)],
          stops: [0, .35, .72, 1],
        ).createShader(hatRect),
    );

    canvas.save();
    canvas.clipPath(hat);
    // mat duoi cua duoi mu chim trong bong
    canvas.drawPath(
      Path()
        ..moveTo(right - hw * .16, bandTop - hh * .02)
        ..cubicTo(
          bend.dx + hw * .10,
          bend.dy + hh * .30,
          tip.dx - hw * .08,
          tip.dy - hh * .14,
          tip.dx,
          tip.dy,
        ),
      Paint()
        ..color = Colors.black.withValues(alpha: .38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * s
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * s),
    );
    // anh sang vai nhung doc lung mu
    canvas.drawPath(
      Path()
        ..moveTo(left + hw * .12, bandTop)
        ..cubicTo(
          left + hw * .12,
          bandTop - hh * .34,
          l.cx - hw * .10,
          bend.dy + hh * .06,
          bend.dx - hw * .02,
          bend.dy + hh * .04,
        ),
      Paint()
        ..color = Colors.white.withValues(alpha: .30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * s
        ..strokeCap = StrokeCap.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.2 * s),
    );
    // nep gap o cho mu bi gay
    final crease = Paint()
      ..color = const Color(0xFF5E0008).withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 * s
      ..strokeCap = StrokeCap.round;
    for (final k in [0.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(bend.dx - hw * (.05 + .06 * k), bend.dy + hh * (.16 + .10 * k))
          ..quadraticBezierTo(
            bend.dx + hw * .02,
            bend.dy + hh * (.08 + .08 * k),
            bend.dx + hw * (.09 - .02 * k),
            bend.dy + hh * (.14 + .12 * k),
          ),
        crease,
      );
    }
    canvas.restore();

    // vien long trang hoi cong (om quanh dau)
    _furBand(canvas, left, right, bandTop, bandBottom, s);
    _holly(canvas, Offset(left + hw * .17, bandTop + bandH * .40), s);

    // qua bong long o chop mu
    _pompom(canvas, tip + Offset(1.5 * s, 2 * s), 7.5 * s);
  }

  /// Vien long: than cong nhe, mep tren / duoi xu bong bang nhieu chum tron.
  void _furBand(
    Canvas canvas,
    double left,
    double right,
    double top,
    double bottom,
    double s,
  ) {
    final h = bottom - top;
    final mid = (left + right) / 2;
    final arch = 2.5 * s;
    final band = Path()
      ..moveTo(left, top + h * .5)
      ..quadraticBezierTo(left, top + arch * .6, left + h * .5, top + arch * .6)
      ..quadraticBezierTo(mid, top - arch, right - h * .5, top + arch * .6)
      ..quadraticBezierTo(right, top + arch * .6, right, top + h * .5)
      ..quadraticBezierTo(right, bottom, right - h * .5, bottom)
      ..quadraticBezierTo(mid, bottom - arch * 1.4, left + h * .5, bottom)
      ..quadraticBezierTo(left, bottom, left, top + h * .5)
      ..close();
    final rect = band.getBounds();

    canvas.drawPath(
      band.shift(Offset(0, 1.8 * s)),
      Paint()
        ..color = Colors.black.withValues(alpha: .30)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.8 * s),
    );

    // chum long xu ra ngoai mep (ve truoc, than band phu len)
    final tuft = Paint()..color = _furShade;
    final r = h * .30;
    var i = 0;
    for (var x = left + r * .8; x <= right - r * .8; x += r * 1.05, i++) {
      final f = (x - left) / (right - left);
      final lift = math.sin(f * math.pi) * arch;
      final jitter = ((i * 37) % 7) / 7.0;
      canvas.drawCircle(Offset(x, top + r * .55 - lift + jitter * .8 * s), r * (.85 + .25 * jitter), tuft);
      canvas.drawCircle(
        Offset(x + r * .5, bottom - r * .55 - lift * 1.4 + jitter * .6 * s),
        r * (.8 + .3 * (1 - jitter)),
        tuft,
      );
    }
    canvas.drawPath(
      band,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFF2F5F8), Color(0xFFD5DCE2)],
          stops: [0, .5, 1],
        ).createShader(rect),
    );
    // vet long xoan nho (texture)
    canvas.save();
    canvas.clipPath(band);
    final curl = Paint()
      ..color = const Color(0xFFB8C3CC).withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9 * s
      ..strokeCap = StrokeCap.round;
    i = 0;
    for (var x = left + h * .4; x < right - h * .2; x += h * .48, i++) {
      final y = top + h * (i.isEven ? .38 : .66);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, y), radius: h * .14),
        i * 1.3,
        3.6,
        false,
        curl,
      );
    }
    // anh sang mep tren
    canvas.drawPath(
      Path()
        ..moveTo(left + h * .6, top + h * .22)
        ..quadraticBezierTo(mid, top - arch * .4 + h * .14, right - h * .6, top + h * .22),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1 * s),
    );
    canvas.restore();
  }

  /// Canh tam gui: 2 la xanh co gan + 3 qua do.
  void _holly(Canvas canvas, Offset c, double s) {
    for (final a in [-2.55, -.6]) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(a);
      final leaf = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(5 * s, -4.5 * s, 11 * s, -1.5 * s)
        ..lineTo(9.5 * s, 0)
        ..lineTo(11.5 * s, 1.5 * s)
        ..quadraticBezierTo(5 * s, 4.5 * s, 0, 0)
        ..close();
      canvas.drawPath(
        leaf,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF66BB6A), Color(0xFF2E7D32), Color(0xFF1B5E20)],
          ).createShader(Rect.fromLTWH(0, -4.5 * s, 11.5 * s, 9 * s)),
      );
      canvas.drawLine(
        Offset(1 * s, 0),
        Offset(9.5 * s, -.2 * s),
        Paint()
          ..color = const Color(0xFFA5D6A7).withValues(alpha: .8)
          ..strokeWidth = .7 * s,
      );
      canvas.restore();
    }
    for (final o in [const Offset(-1.8, .6), const Offset(1.8, .8), const Offset(0, -1.6)]) {
      final p = c + o * s * 1.3;
      canvas.drawCircle(p, 2.4 * s, Paint()..color = const Color(0xFFB71C1C));
      canvas.drawCircle(p, 2.0 * s, Paint()..color = const Color(0xFFE53935));
      canvas.drawCircle(
        p + Offset(-.7 * s, -.7 * s),
        .7 * s,
        Paint()..color = Colors.white.withValues(alpha: .85),
      );
    }
  }

  /// Qua bong long: nhieu chum nho quanh loi -> mem nhu bong that.
  void _pompom(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(
      c + Offset(r * .15, r * .35),
      r * 1.05,
      Paint()
        ..color = Colors.black.withValues(alpha: .28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .25),
    );
    const n = 11;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final p = c + Offset(math.cos(a), math.sin(a)) * r * .62;
      // phia duoi-phai toi hon (khuat sang)
      final shade = (.5 + .5 * math.sin(a + math.pi / 4)).clamp(0.0, 1.0);
      canvas.drawCircle(
        p,
        r * .48,
        Paint()..color = Color.lerp(Colors.white, _furShade, shade * .9)!,
      );
    }
    canvas.drawCircle(
      c,
      r * .72,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.35, -.45),
          colors: [Colors.white, _fur, Color(0xFFDCE3E8)],
          stops: [0, .6, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r * .72)),
    );
    canvas.drawCircle(
      c + Offset(-r * .28, -r * .30),
      r * .18,
      Paint()..color = Colors.white,
    );
  }

  /// Mu chop tiec nam moi: non 3D (do bong theo chieu tron), soc xoan
  /// vang - hong om theo than non, kim tuyen lap lanh, vien diem xep o
  /// chan, chum tua kim tuyen nhieu mau tren dinh.
  void _partyHat(Canvas canvas, _MascotLayout l) {
    final s = l.headW / 88.2;
    final hw = l.headW, hh = l.headH;
    final sway = pose.antennaSway * .6;

    final base = Offset(l.cx + hw * .03, l.headY + hh * .02);
    final rx = hw * .23;
    final ry = hh * .06;
    final apex = Offset(base.dx + hw * .07 + sway, l.headY - hh * 1.02);

    /// Diem tren mat non: u -1..1 (trai -> phai), t 0 (chan) .. 1 (dinh).
    Offset at(double u, double t) {
      final bx = base.dx + u * rx;
      final by = base.dy + ry * math.sqrt(math.max(0, 1 - u * u));
      return Offset(bx + (apex.dx - bx) * t, by + (apex.dy - by) * t);
    }

    final cone = Path()..moveTo(base.dx - rx, base.dy);
    cone.lineTo(apex.dx, apex.dy);
    cone.lineTo(base.dx + rx, base.dy);
    cone.arcTo(Rect.fromCenter(center: base, width: rx * 2, height: ry * 2), 0, math.pi, false);
    cone.close();
    final rect = cone.getBounds();

    canvas.drawPath(
      cone.shift(Offset(1.5 * s, 2 * s)),
      Paint()
        ..color = Colors.black.withValues(alpha: .30)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * s),
    );
    canvas.drawPath(cone, Paint()..color = const Color(0xFF0D47A1));

    canvas.save();
    canvas.clipPath(cone);
    // soc xoan: dai cheo leo tu trai len phai, om theo mat non
    const stripeColors = [Color(0xFFFFC940), Color(0xFFFF4FA3)];
    for (var j = -2; j < 7; j++) {
      final c0 = j * .17;
      final band = Path();
      const n = 16;
      for (var k = 0; k <= n; k++) {
        final u = -1 + 2 * k / n;
        final p = at(u, (c0 + .22 * (u + 1) / 2).clamp(0.0, 1.0));
        k == 0 ? band.moveTo(p.dx, p.dy) : band.lineTo(p.dx, p.dy);
      }
      for (var k = n; k >= 0; k--) {
        final u = -1 + 2 * k / n;
        final p = at(u, (c0 + .075 + .22 * (u + 1) / 2).clamp(0.0, 1.0));
        band.lineTo(p.dx, p.dy);
      }
      band.close();
      canvas.drawPath(band, Paint()..color = stripeColors[(j + 2) % 2]);
    }
    // bong tron 3D: sang ben trai, toi ben phai
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: .10),
            Colors.white.withValues(alpha: .32),
            Colors.transparent,
            Colors.black.withValues(alpha: .40),
          ],
          stops: const [0, .30, .55, 1],
        ).createShader(rect),
    );
    // kim tuyen lap lanh
    for (var i = 0; i < 9; i++) {
      final u = math.sin(i * 2.3) * .8;
      final t = .12 + (i * .093) % .75;
      final tw = .5 + .5 * math.sin(_t * 4 + i * 1.7);
      final p = at(u, t);
      final r = (1.0 + .9 * tw) * s;
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: .5 + .5 * tw)
        ..strokeWidth = .7 * s
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p - Offset(r * 1.8, 0), p + Offset(r * 1.8, 0), paint);
      canvas.drawLine(p - Offset(0, r * 1.8), p + Offset(0, r * 1.8), paint);
      canvas.drawCircle(p, r * .55, Paint()..color = Colors.white);
    }
    canvas.restore();

    // vien chan: diem xep tron xen ke vang / trang
    const n = 9;
    for (var i = 0; i <= n; i++) {
      final u = -1 + 2 * i / n;
      final p = at(u * .98, 0) + Offset(0, .8 * s);
      final r = 3.1 * s;
      canvas.drawCircle(p + Offset(0, .8 * s), r, Paint()..color = Colors.black.withValues(alpha: .25));
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.3, -.4),
            colors: i.isEven
                ? const [Color(0xFFFFF3C4), Color(0xFFFFC940), Color(0xFFC88A00)]
                : const [Colors.white, Color(0xFFF2F5F8), Color(0xFFC9D2DA)],
          ).createShader(Rect.fromCircle(center: p, radius: r)),
      );
    }

    // chum tua kim tuyen tren dinh
    const tassel = [
      Color(0xFFFFC940),
      Color(0xFFFF4FA3),
      Color(0xFF40C4FF),
      Color(0xFF69F0AE),
      Color(0xFFFF7043),
      Color(0xFFB388FF),
    ];
    for (var i = 0; i < 14; i++) {
      final a = -math.pi / 2 + (i - 6.5) * .30 + math.sin(_t * 3 + i * .8) * .10;
      final len = (7.5 + (i % 3) * 1.8) * s;
      final end = apex + Offset(math.cos(a), math.sin(a)) * len;
      final ctrl = apex +
          Offset(math.cos(a + .5), math.sin(a + .5)) * len * .55;
      canvas.drawPath(
        Path()
          ..moveTo(apex.dx, apex.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy),
        Paint()
          ..color = tassel[i % tassel.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 * s
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(
      apex,
      3.2 * s,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.35, -.4),
          colors: [Color(0xFFFFF3C4), Color(0xFFFFC940), Color(0xFFC88A00)],
        ).createShader(Rect.fromCircle(center: apex, radius: 3.2 * s)),
    );
  }

  /// Khan dong Tet: vanh tru tron bang nhung do, nhin hoi tu tren xuong
  /// (thay mat dinh), cac lop khan xep chu "Nhan" chong len nhau co bong
  /// do, vien chi vang tren / duoi va mieng ngoc tron vang truoc tran.
  void _khanDong(Canvas canvas, _MascotLayout l) {
    final s = l.headW / 88.2;
    final hw = l.headW, hh = l.headH;
    final left = l.headX - hw * .01;
    final right = l.headX + hw * 1.01;
    final w = right - left;
    final cx = (left + right) / 2;
    final topY = l.headY - hh * .17;
    final botY = l.headY + hh * .19;
    final eTop = hh * .10; // do det elip mat dinh
    final eBot = hh * .07; // do cong mep duoi

    final topOval = Rect.fromCenter(center: Offset(cx, topY), width: w, height: eTop * 2);
    final botOval = Rect.fromCenter(center: Offset(cx, botY), width: w, height: eBot * 2);

    final front = Path()
      ..moveTo(left, topY)
      ..arcTo(topOval, math.pi, -math.pi, false)
      ..lineTo(right, botY)
      ..arcTo(botOval, 0, math.pi, false)
      ..close();
    final outline = Path()
      ..addOval(topOval)
      ..addPath(front, Offset.zero);

    // bong do xuong dau
    canvas.drawPath(
      outline.shift(Offset(0, 2.5 * s)),
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.5 * s),
    );

    // mat dinh (phia trong vanh, toi hon)
    canvas.drawOval(
      topOval,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.2, .1),
          radius: .8,
          colors: [Color(0xFFB3141C), Color(0xFF7A0A10), Color(0xFF4A0408)],
          stops: [0, .6, 1],
        ).createShader(topOval),
    );
    final swirl = Paint()
      ..color = Colors.black.withValues(alpha: .25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9 * s;
    for (final f in [.72, .45]) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, topY + eTop * .1), width: w * f, height: eTop * 2 * f),
        math.pi * .15,
        math.pi * 1.2,
        false,
        swirl,
      );
    }

    // mat truoc: than tru tron
    const cyl = LinearGradient(
      colors: [
        Color(0xFF6E0710),
        Color(0xFFC81E28),
        Color(0xFFFF5A4E),
        Color(0xFFD7262E),
        Color(0xFF6E0710),
      ],
      stops: [0, .22, .38, .70, 1],
    );
    final frontRect = front.getBounds();
    canvas.drawPath(front, Paint()..shader = cyl.createShader(frontRect));

    // cac lop khan xep chu "Nhan" (^): ve tu duoi len, lop tren de len lop duoi
    canvas.save();
    canvas.clipPath(front);
    const layers = 4;
    final drop = hh * .30; // do doc tu giua ra 2 ben
    final span = (botY + eBot) - (topY + eTop * .6);
    final step = span / (layers - .2);
    for (var i = layers - 1; i >= 0; i--) {
      final apexY = topY + eTop * .5 + i * step;
      double yAt(double x) => apexY + drop * math.pow(((x - cx) / (w / 2)).abs(), 1.15);
      final strip = Path();
      const n = 20;
      for (var k = 0; k <= n; k++) {
        final x = left + w * k / n;
        k == 0 ? strip.moveTo(x, yAt(x)) : strip.lineTo(x, yAt(x));
      }
      for (var k = n; k >= 0; k--) {
        final x = left + w * k / n;
        strip.lineTo(x, yAt(x) + step * 1.25);
      }
      strip.close();
      // bong cua lop nay do len lop duoi
      canvas.drawPath(
        strip.shift(Offset(0, 2.2 * s)),
        Paint()
          ..color = Colors.black.withValues(alpha: .60)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * s),
      );
      canvas.drawPath(strip, Paint()..shader = cyl.createShader(frontRect));
      // phan toi dan ve mep duoi lop (vai cuon vao)
      canvas.drawPath(
        strip,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: .14),
              Colors.transparent,
              Colors.black.withValues(alpha: .35),
            ],
          ).createShader(Rect.fromLTRB(left, apexY, right, apexY + drop + step * 1.25)),
      );
      // mep vai sang (gan nhung)
      final edge = Path();
      for (var k = 0; k <= n; k++) {
        final x = left + w * k / n;
        k == 0 ? edge.moveTo(x, yAt(x) + .6 * s) : edge.lineTo(x, yAt(x) + .6 * s);
      }
      canvas.drawPath(
        edge,
        Paint()
          ..color = const Color(0xFFFFB3AA).withValues(alpha: .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * s,
      );
      // nep gap o dinh chu Nhan (2 mep vai chom len nhau)
      canvas.drawLine(
        Offset(cx + (i.isEven ? 1 : -1) * 1.2 * s, apexY + .8 * s),
        Offset(cx + (i.isEven ? 2.6 : -2.6) * s, apexY + step * .9),
        Paint()
          ..color = Colors.black.withValues(alpha: .35)
          ..strokeWidth = .9 * s
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();

    // vien chi vang: mieng vanh tren + mep duoi
    final gold = Paint()
      ..shader = const LinearGradient(
        colors: [_goldDeep, Color(0xFFFFE08A), _gold, _goldDeep],
        stops: [0, .35, .6, 1],
      ).createShader(frontRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * s;
    canvas.drawOval(topOval, gold);
    canvas.drawArc(botOval.deflate(.6 * s), 0, math.pi, false, gold..strokeWidth = 2.4 * s);
    // hat cuom chay doc mep duoi
    for (var i = 1; i < 12; i++) {
      final a = math.pi * i / 12;
      final p = Offset(cx + math.cos(a) * (w / 2 - 1 * s), botY + math.sin(a) * eBot - 2.6 * s);
      canvas.drawCircle(p, .9 * s, Paint()..color = const Color(0xFFFFF3C4));
    }

    // mieng ngoc tron truoc tran
    final gem = Offset(cx, topY + eTop + (botY - topY) * .30);
    final gr = 5 * s;
    canvas.drawCircle(gem + Offset(0, 1 * s), gr, Paint()..color = Colors.black.withValues(alpha: .35));
    canvas.drawCircle(
      gem,
      gr,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.4),
          colors: [Color(0xFFFFF3C4), _gold, _goldDeep],
        ).createShader(Rect.fromCircle(center: gem, radius: gr)),
    );
    canvas.drawCircle(
      gem,
      gr * .58,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.4),
          colors: [Color(0xFFFF8A80), Color(0xFFD50000), Color(0xFF7F0000)],
        ).createShader(Rect.fromCircle(center: gem, radius: gr * .58)),
    );
    final shine = .5 + .5 * math.sin(_t * 2);
    canvas.drawCircle(
      gem + Offset(-gr * .22, -gr * .24),
      gr * .16,
      Paint()..color = Colors.white.withValues(alpha: .6 + .4 * shine),
    );
  }

  void _flower(Canvas canvas, Offset c, double r) {
    // la
    final leaf = Path()
      ..moveTo(c.dx, c.dy)
      ..quadraticBezierTo(c.dx - r * 1.6, c.dy + r * .2, c.dx - r * 1.9, c.dy + r * 1.1)
      ..quadraticBezierTo(c.dx - r * .9, c.dy + r * 1.0, c.dx, c.dy)
      ..close();
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF43A047));

    const petal = Color(0xFFF48FB1);
    const petalDeep = Color(0xFFD81B60);
    final spin = math.sin(_t * 1.2) * .08;
    for (var i = 0; i < 5; i++) {
      final a = spin + i * 2 * math.pi / 5 - math.pi / 2;
      final pc = c + Offset(math.cos(a), math.sin(a)) * r * .62;
      canvas.save();
      canvas.translate(pc.dx, pc.dy);
      canvas.rotate(a + math.pi / 2);
      final oval = Rect.fromCenter(center: Offset.zero, width: r * .95, height: r * 1.25);
      canvas.drawOval(
        oval,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFFCE4EC), petal, petalDeep],
            stops: [0, .55, 1],
          ).createShader(oval),
      );
      canvas.restore();
    }
    canvas.drawCircle(c, r * .34, Paint()..color = const Color(0xFFFFD54F));
    canvas.drawCircle(
      c + Offset(-r * .1, -r * .1),
      r * .12,
      Paint()..color = Colors.white.withValues(alpha: .8),
    );
  }

  // ============================================================ props

  void _liXi(Canvas canvas, Offset hand, double s) {
    final rect = Rect.fromCenter(
      center: hand + Offset(4 * s, -6 * s),
      width: 13 * s,
      height: 18 * s,
    );
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(.18 + math.sin(_t * 2.2) * .05);
    canvas.translate(-rect.center.dx, -rect.center.dy);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(1.8 * s));
    canvas.drawRRect(
      rr.shift(Offset(0, 1.2 * s)),
      Paint()..color = Colors.black.withValues(alpha: .3),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF5A4E), _red, _redDeep],
        ).createShader(rect),
    );
    // nap phong bi
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, rect.top + 1 * s)
        ..lineTo(rect.center.dx, rect.top + rect.height * .32)
        ..lineTo(rect.right, rect.top + 1 * s),
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * s,
    );
    // dong tien vang
    final coin = Offset(rect.center.dx, rect.top + rect.height * .62);
    canvas.drawCircle(coin, 3.4 * s, Paint()..color = _gold);
    canvas.drawRect(
      Rect.fromCenter(center: coin, width: 2 * s, height: 2 * s),
      Paint()..color = _redDeep,
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8 * s,
    );
    canvas.restore();
  }

  void _starLantern(Canvas canvas, Offset hand, double s) {
    final sway = math.sin(_t * 1.6) * 2.5 * s;
    final top = hand + Offset(12 * s + sway, -34 * s);
    canvas.drawLine(
      hand,
      top,
      Paint()
        ..color = const Color(0xFF8D6E63)
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round,
    );
    final c = top + Offset(0, -2 * s);
    final r = 12 * s;

    final glow = .5 + .5 * math.sin(_t * 2.4);
    canvas.drawCircle(
      c,
      r * 1.5,
      Paint()
        ..color = const Color(0xFFFFB300).withValues(alpha: .25 + .2 * glow)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * s),
    );

    final star = _starPath(c, r, r * .46, rotation: math.sin(_t * 1.6) * .12);
    canvas.drawPath(
      star,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF59D), Color(0xFFFFB300), Color(0xFFE53935)],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawPath(
      star,
      Paint()
        ..color = _redDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * s
        ..strokeJoin = StrokeJoin.round,
    );
    // tua giay hai canh duoi
    final tassel = Paint()
      ..color = _gold
      ..strokeWidth = 1.2 * s
      ..strokeCap = StrokeCap.round;
    for (final dx in [-.55, .55]) {
      final a = c + Offset(r * dx, r * .72);
      canvas.drawLine(a, a + Offset(sway * .3, 6 * s), tassel);
    }
  }

  void _flag(Canvas canvas, Offset hand, double s) {
    final poleTop = hand + Offset(3 * s, -42 * s);
    canvas.drawLine(
      hand + Offset(0, 4 * s),
      poleTop,
      Paint()
        ..color = const Color(0xFFCFD8DC)
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(poleTop, 2.2 * s, Paint()..color = _gold);

    final w = 26 * s;
    final h = 17 * s;
    final origin = poleTop + Offset(1 * s, 2 * s);
    double wave(double f) => math.sin(_t * 5 - f * 4) * 2.2 * s * f;
    final flag = Path()..moveTo(origin.dx, origin.dy);
    const n = 12;
    for (var i = 1; i <= n; i++) {
      final f = i / n;
      flag.lineTo(origin.dx + w * f, origin.dy + wave(f));
    }
    for (var i = n; i >= 0; i--) {
      final f = i / n;
      flag.lineTo(origin.dx + w * f, origin.dy + h + wave(f));
    }
    flag.close();
    canvas.drawPath(
      flag.shift(Offset(0, 1 * s)),
      Paint()..color = Colors.black.withValues(alpha: .25),
    );
    canvas.drawPath(flag, Paint()..color = const Color(0xFFDA251D));
    final starC = origin + Offset(w * .5, h * .5 + wave(.5));
    canvas.drawPath(
      _starPath(starC, h * .30, h * .12),
      Paint()..color = const Color(0xFFFFFF00),
    );
  }

  Path _starPath(Offset c, double outer, double inner, {double rotation = 0}) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outer : inner;
      final a = rotation - math.pi / 2 + i * math.pi / 5;
      final pt = c + Offset(math.cos(a), math.sin(a)) * r;
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    return p..close();
  }
}

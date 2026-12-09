part of '../holiday_ride.dart';

// ============================================================
// THE SO LIEU (kWh + USD) & BANG RON TREN DAU
// ============================================================

class _RideTag extends StatelessWidget {
  const _RideTag({
    required this.theme,
    required this.stop,
    required this.progress,
  });

  final _RideTheme theme;
  final RideStop stop;

  /// 0..1: so dem tang dan tu 0 len gia tri that.
  final double progress;

  static final _fmt = NumberFormat('#,##0');

  String _value(double? v) =>
      v == null || !v.isFinite ? '—' : _fmt.format(v * progress);

  Widget _row(
    IconData icon,
    Color color,
    String value,
    String unit,
    double size,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size * .85, color: color),
        const SizedBox(width: 5),
        Text(
          value,
          style: Ucs.t24(color: color, w: FontWeight.w800).copyWith(
            fontSize: size,
            height: 1.1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 5),
        Text(
          unit,
          style: Ucs.t13(color: Ucs.muted, w: FontWeight.w600),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cap = theme.cap;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xF21C2430), Color(0xF20D1117)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.tagBorder.withValues(alpha: .8),
              width: 1.4,
            ),
            boxShadow: [
              // 1 bong nho (blur lon ton GPU tren web)
              BoxShadow(
                color: Colors.black.withValues(alpha: .45),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: theme.tagHeader),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12.6),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(theme.tagIcon, size: 15, color: theme.tagIconColor),
                      const SizedBox(width: 6),
                      Text(
                        '${stop.label} · ${stop.caption.toUpperCase()}',
                        style: Ucs.t13(
                          color: Colors.white,
                          w: FontWeight.w800,
                        ).copyWith(letterSpacing: .8, fontSize: 12.5),
                      ),
                      // chua cho trang tri goc phai
                      if (cap != _TagCap.snow) const SizedBox(width: 22),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _row(
                        Icons.bolt_rounded,
                        Ucs.elec,
                        _value(stop.kwh),
                        'kWh',
                        26,
                      ),
                      const SizedBox(height: 2),
                      _row(
                        Icons.payments_rounded,
                        Ucs.moneyDark,
                        _value(stop.usd),
                        'USD',
                        20,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (cap == _TagCap.snow)
          // tuyet dong tren mep the
          const Positioned(
            left: -2,
            right: -2,
            top: -8,
            height: 12,
            child: CustomPaint(painter: _SnowCapPainter()),
          )
        else
          // trang tri goc phai tren (canh mai, trang, sao, tim, phao hoa)
          Positioned(
            right: -10,
            top: -16,
            width: 46,
            height: 34,
            child: CustomPaint(painter: _CornerCapPainter(cap)),
          ),
      ],
    );
  }
}

class _SnowCapPainter extends CustomPainter {
  const _SnowCapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0) return;
    // 1 khoi tuyet lien: mat tren gon song nhe (day hon o giua), mep duoi
    // ram rap + vai giot chay xuong mep the.
    final top = Path()..moveTo(0, h * .75);
    const humps = 5;
    for (var i = 0; i < humps; i++) {
      final x0 = w * i / humps, x1 = w * (i + 1) / humps;
      final mid = (x0 + x1) / 2;
      final f = mid / w;
      final rise =
          h * (.15 + .35 * math.sin(f * math.pi)) + h * .15 * _rnd(i, 21);
      top.quadraticBezierTo(mid, h * .5 - rise, x1, h * .55 - rise * .3);
    }
    final drips = [
      for (var i = 0; i < 3; i++)
        (w * (.18 + .3 * i + .07 * _rnd(i, 22)), h * (.6 + .7 * _rnd(i, 23))),
    ];
    top.lineTo(w, h * .9);
    var x = w;
    while (x > 0) {
      final next = math.max(0.0, x - w / 9);
      // giot tuyet nam trong doan nay?
      final dr = drips.where((d) => d.$1 <= x && d.$1 > next);
      if (dr.isNotEmpty) {
        final (dx, len) = dr.first;
        top
          ..lineTo(dx + 3.5, h * .95)
          ..quadraticBezierTo(dx + 3.5, h + len, dx, h + len)
          ..quadraticBezierTo(dx - 3.5, h + len, dx - 3.5, h * .95);
      }
      top.quadraticBezierTo((x + next) / 2, h * 1.12, next, h * .9);
      x = next;
    }
    top.close();

    canvas.drawPath(
      top.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.black.withValues(alpha: .25),
    );
    canvas.drawPath(
      top,
      _grad(
        Rect.fromLTWH(0, -h * .2, w, h * 2),
        const [Colors.white, Color(0xFFF2F8FD), Color(0xFFC9DDED)],
        stops: const [0, .55, 1],
      ),
    );
    // vet bong lap lanh tren mat tuyet
    final glint = Paint()..color = Colors.white;
    for (var i = 0; i < 4; i++) {
      final gx = w * (.12 + .22 * i + .06 * _rnd(i, 24));
      canvas.drawCircle(Offset(gx, h * .35), .9, glint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowCapPainter old) => false;
}

/// Trang tri nho o goc phai tren cua the (ve 1 lan, khong doi).
class _CornerCapPainter extends CustomPainter {
  const _CornerCapPainter(this.cap);

  final _TagCap cap;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    switch (cap) {
      case _TagCap.snow:
        break;
      case _TagCap.blossom:
        // canh mai: nhanh nau + 3 bong vang + nu
        final twig = _stroke(const Color(0xFF6D4C41), 2.2);
        c.drawPath(
          Path()
            ..moveTo(w * .05, h * .95)
            ..quadraticBezierTo(w * .45, h * .7, w * .95, h * .15),
          twig,
        );
        c.drawLine(Offset(w * .5, h * .62), Offset(w * .62, h * .92), twig);
        void flower(Offset p, double s) {
          final petal = Paint()..color = const Color(0xFFFFD740);
          for (var i = 0; i < 5; i++) {
            final a = -math.pi / 2 + i * 2 * math.pi / 5;
            c.drawCircle(
              p + Offset(math.cos(a), math.sin(a)) * s * .5,
              s * .42,
              petal,
            );
          }
          c.drawCircle(p, s * .25, Paint()..color = const Color(0xFFFF8F00));
        }

        flower(Offset(w * .36, h * .62), 9);
        flower(Offset(w * .72, h * .32), 10);
        flower(Offset(w * .62, h * .88), 6.5);
        c.drawCircle(
          Offset(w * .93, h * .12),
          2.6,
          Paint()..color = const Color(0xFFFFE082),
        );
      case _TagCap.moon:
        // trang tron vang toa sang + ngoi sao nho
        final m = Offset(w * .6, h * .45);
        _soft(c, m, 11, const Color(0x66FFE082), 7);
        c.drawCircle(
          m,
          11,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-.3, -.35),
              colors: [Color(0xFFFFFDE7), Color(0xFFFFE082), Color(0xFFFFB300)],
            ).createShader(Rect.fromCircle(center: m, radius: 11)),
        );
        final crater = Paint()..color = const Color(0x33B8860B);
        c.drawCircle(m + const Offset(3, 2), 2.6, crater);
        c.drawCircle(m + const Offset(-3.5, -2), 1.8, crater);
        _sparkle(c, Offset(w * .18, h * .3), 4, Colors.white, .9);
      case _TagCap.stars:
        final star = Paint()..color = const Color(0xFFFFD600);
        _drawUnit(c, _unitStar, Offset(w * .62, h * .48), 11, .15, star);
        _drawUnit(c, _unitStar, Offset(w * .2, h * .3), 6, -.2, star);
        _drawUnit(c, _unitStar, Offset(w * .9, h * .18), 5, .3, star);
      case _TagCap.hearts:
        _drawUnit(
          c,
          _unitHeart,
          Offset(w * .6, h * .48),
          20,
          .18,
          Paint()..color = const Color(0xFFEC407A),
        );
        _drawUnit(
          c,
          _unitHeart,
          Offset(w * .22, h * .3),
          11,
          -.25,
          Paint()..color = const Color(0xFFF8BBD0),
        );
        c.drawCircle(
          Offset(w * .54, h * .36),
          2.2,
          Paint()..color = Colors.white.withValues(alpha: .7),
        );
      case _TagCap.fireworks:
        final center = Offset(w * .58, h * .45);
        const colors = [
          Color(0xFFFFC940),
          Color(0xFF38BDF8),
          Color(0xFFFF6E9C),
          Color(0xFF69F0AE),
        ];
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          final d = Offset(math.cos(a), math.sin(a));
          c.drawLine(
            center + d * 4,
            center + d * 13,
            _stroke(colors[i % colors.length], 1.8),
          );
          c.drawCircle(center + d * 15, 1.3, Paint()..color = Colors.white);
        }
        c.drawCircle(center, 2.4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _CornerCapPainter old) => old.cap != cap;
}

class _RideBanner extends StatelessWidget {
  const _RideBanner({required this.theme, required this.text});

  final _RideTheme theme;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: theme.bannerColors),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.bannerBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(theme.bannerLead, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            text,
            style: Ucs.t15(color: Colors.white, w: FontWeight.w800),
          ),
          const SizedBox(width: 8),
          Icon(theme.bannerTrail, size: 16, color: theme.bannerTrailColor),
        ],
      ),
    );
  }
}

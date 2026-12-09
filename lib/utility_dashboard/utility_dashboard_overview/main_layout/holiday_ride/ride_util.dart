part of '../holiday_ride.dart';

// Ham ve dung chung. Quy tac hieu nang (Flutter web / CanvasKit, ve lai moi
// frame): KHONG MaskFilter.blur, KHONG PathMetrics moi frame; phan tinh ghi
// 1 lan thanh ui.Picture ([_record]).

/// Diem tren duong cong Bezier bac 2 (thay PathMetrics moi frame).
Offset _quad(Offset a, Offset b, Offset c, double t) {
  final u = 1 - t;
  return a * (u * u) + b * (2 * u * t) + c * (t * t);
}

double _smooth(double x) {
  final c = x.clamp(0.0, 1.0);
  return c * c * (3 - 2 * c);
}

/// So gia ngau nhien on dinh 0..1.
double _rnd(int a, int b) {
  final v = math.sin(a * 12.9898 + b * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

/// Ghi 1 lan cac net ve thanh Picture (phat lai moi frame gan nhu mien phi).
ui.Picture _record(void Function(Canvas c) draw) {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  return recorder.endRecording();
}

/// Vet sang / bong mem KHONG dung MaskFilter.blur (blur rat ton GPU tren
/// Flutter web, ve lai moi frame): hinh tron gradient toa tam, mo dan ra
/// ngoai - nhin gan nhu blur sigma [sigma].
void _soft(Canvas c, Offset p, double radius, Color color, double sigma) {
  final outer = radius + sigma * 1.5;
  if (outer <= 0 || color.a <= 0) return;
  final inner = ((radius - sigma) / outer).clamp(0.0, .95);
  c.drawCircle(
    p,
    outer,
    Paint()
      ..shader = ui.Gradient.radial(
        p,
        outer,
        [color, color.withValues(alpha: 0)],
        [inner, 1],
      ),
  );
}

/// [_soft] dang elip (bong do duoi chan, bong mong...).
void _softOval(Canvas c, Rect rect, Color color, double sigma) {
  if (rect.isEmpty) return;
  final sy = rect.height / rect.width;
  c.save();
  c.translate(rect.center.dx, rect.center.dy);
  c.scale(1, sy);
  _soft(c, Offset.zero, rect.width / 2, color, sigma);
  c.restore();
}

/// Ngoi sao 4 canh lap lanh.
void _sparkle(Canvas c, Offset p, double len, Color color, double alpha) {
  if (alpha <= 0 || len <= 0) return;
  _soft(c, p, len * .6, color.withValues(alpha: alpha * .35), len * .5);
  final path = Path()
    ..moveTo(p.dx, p.dy - len)
    ..quadraticBezierTo(p.dx, p.dy, p.dx + len, p.dy)
    ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + len)
    ..quadraticBezierTo(p.dx, p.dy, p.dx - len, p.dy)
    ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - len)
    ..close();
  c.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
}

/// Sao 5 canh ban kinh 1, dinh huong len (dung chung, ve bang scale).
final Path _unitStar = () {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final rad = i.isEven ? 1.0 : .42;
    final o = Offset(math.cos(a) * rad, math.sin(a) * rad);
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}();

/// Trai tim cao ~1 (tu -.45 den .45), rong ~1.1, tam (0, 0).
final Path _unitHeart = Path()
  ..moveTo(0, .45)
  ..cubicTo(-.55, .08, -.56, -.45, -.27, -.45)
  ..cubicTo(-.12, -.45, 0, -.36, 0, -.24)
  ..cubicTo(0, -.36, .12, -.45, .27, -.45)
  ..cubicTo(.56, -.45, .55, .08, 0, .45)
  ..close();

/// Ve [unit] (path don vi) tai [p], co [size], xoay [angle].
void _drawUnit(
  Canvas c,
  Path unit,
  Offset p,
  double size,
  double angle,
  Paint paint,
) {
  c.save();
  c.translate(p.dx, p.dy);
  if (angle != 0) c.rotate(angle);
  c.scale(size);
  c.drawPath(unit, paint);
  c.restore();
}

/// Xu vang xoay (mat xu co lai theo goc quay).
void _coin(Canvas c, Offset p, double rad, double spin) {
  final sx = math.max(.15, math.cos(spin).abs());
  final rect = Rect.fromCenter(center: p, width: rad * 2 * sx, height: rad * 2);
  c.drawOval(
    rect,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.35, -.4),
        colors: [Color(0xFFFFF6C8), Color(0xFFFFC940), Color(0xFFB8860B)],
        stops: [0, .5, 1],
      ).createShader(rect),
  );
  c.drawOval(
    rect.deflate(rad * .28 * sx),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rad * .14
      ..color = const Color(0xFFC88A00).withValues(alpha: .8),
  );
}

/// Bong kim loai vang (chuong, nut, num).
void _goldBall(Canvas c, Offset p, double r) {
  c.drawCircle(
    p,
    r,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.35, -.4),
        colors: [Color(0xFFFFF6C8), Color(0xFFFFC940), Color(0xFFB8860B)],
        stops: [0, .5, 1],
      ).createShader(Rect.fromCircle(center: p, radius: r)),
  );
}

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = color;

/// Gradient tuyen tinh nhanh cho 1 hinh (doc tu tren xuong mac dinh).
Paint _grad(
  Rect r,
  List<Color> colors, {
  List<double>? stops,
  Alignment begin = Alignment.topCenter,
  Alignment end = Alignment.bottomCenter,
}) => Paint()
  ..shader = LinearGradient(
    begin: begin,
    end: end,
    colors: colors,
    stops: stops,
  ).createShader(r);

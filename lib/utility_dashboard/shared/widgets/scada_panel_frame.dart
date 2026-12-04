import 'package:flutter/material.dart';

import '../theme/light_mode.dart';

/// Khung panel kieu SCADA (vat goc). Che do toi: nen navy + vien glow mau
/// [color] + khung trong. Che do sang ([isLightUi]): khung phang - nen gan
/// trang, vien xam manh, chi giu vach mau [color] o goc tren trai (glow /
/// gradient qua bo loc dao mau se thanh mang mau duc).
class ScadaPanelFrame extends StatelessWidget {
  final Widget child;
  final Color color;

  const ScadaPanelFrame({super.key, required this.child, required this.color});

  @override
  Widget build(BuildContext context) {
    return LightModeBuilder(
      builder: (context, light) => CustomPaint(
        painter: light ? _FlatFramePainter(color) : _ScadaFramePainter(color),
        child: child,
      ),
    );
  }
}

/// Lop be mat ben trong [ScadaPanelFrame] (bo tron 20, cat noi dung).
/// Che do toi: gradient trang mo + vien / bong mau [glow]. Che do sang:
/// trong suot (khung da ve nen phang), khong bong mau. Doi theme chi ve lai
/// lop nay, [child] (chart) khong build lai.
class ScadaPanelSurface extends StatelessWidget {
  final Color glow;
  final Widget child;
  final double? width;
  final double? height;

  const ScadaPanelSurface({
    super.key,
    required this.glow,
    required this.child,
    this.width,
    this.height,
  });

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(20));

  @override
  Widget build(BuildContext context) {
    return LightModeBuilder(
      builder: (context, light) => Container(
        width: width,
        height: height,
        clipBehavior: Clip.hardEdge,
        decoration: light
            ? const BoxDecoration(borderRadius: _radius)
            : BoxDecoration(
                borderRadius: _radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: .06),
                    Colors.white.withValues(alpha: .02),
                  ],
                ),
                border: Border.all(color: glow.withValues(alpha: .18)),
                boxShadow: [
                  BoxShadow(
                    color: glow.withValues(alpha: .18),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .32),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
        child: child,
      ),
    );
  }
}

Path _chamfer(Rect r, double cut) => Path()
  ..moveTo(r.left + cut, r.top)
  ..lineTo(r.right - cut, r.top)
  ..lineTo(r.right, r.top + cut)
  ..lineTo(r.right, r.bottom - cut)
  ..lineTo(r.right - cut, r.bottom)
  ..lineTo(r.left + cut, r.bottom)
  ..lineTo(r.left, r.bottom - cut)
  ..lineTo(r.left, r.top + cut)
  ..close();

/// Che do sang. Mau la mau theme toi (bo loc dao): #06090D -> ~#F9FAFB,
/// #232A33 -> vien xam nhat.
class _FlatFramePainter extends CustomPainter {
  final Color color;

  _FlatFramePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = _chamfer(Offset.zero & size, 10);

    canvas.drawPath(path, Paint()..color = const Color(0xFF06090D));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF232A33)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // vach mau nhan (nhan dien loai tien ich)
    canvas.drawLine(
      const Offset(18, 1.5),
      const Offset(64, 1.5),
      Paint()
        ..color = color.withValues(alpha: .85)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _FlatFramePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ScadaFramePainter extends CustomPainter {
  final Color color;

  _ScadaFramePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const cut = 10.0;

    final path = _chamfer(Offset.zero & size, cut);

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF081B36).withValues(alpha: 0.92),
            const Color(0xFF050B16).withValues(alpha: 0.96),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final innerPath = _chamfer(
      Rect.fromLTWH(4, 4, size.width - 8, size.height - 8),
      cut,
    );

    canvas.drawPath(
      innerPath,
      Paint()
        ..color = color.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(18, 5), const Offset(80, 5), linePaint);

    canvas.drawLine(
      Offset(size.width - 80, 5),
      Offset(size.width - 18, 5),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScadaFramePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

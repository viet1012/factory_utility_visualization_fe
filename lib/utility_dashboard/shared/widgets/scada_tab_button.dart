import 'package:flutter/material.dart';

import '../theme/light_mode.dart';

/// Nut tab kieu SCADA (vat goc). Che do sang ([isLightUi]): phang - khong
/// glow / gradient, chu w600 (w900 + glow qua bo loc dao mau rat nang).
class ScadaTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final double minWidth;
  final double height;
  const ScadaTabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = const Color(0xFF00C2FF),
    this.minWidth = 72,
    this.height = 34,
  });

  @override
  Widget build(BuildContext context) {
    return LightModeBuilder(
      builder: (context, light) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: light
                ? _FlatTabPainter(color: color, selected: selected)
                : ScadaTabPainter(color: color, selected: selected),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: minWidth,
                maxWidth: 140,
                minHeight: height,
                maxHeight: height,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: light
                        ? TextStyle(
                            // mau theme toi: bo loc dao thanh chu xam than / xam
                            color: selected
                                ? const Color(0xFFE6EDF3)
                                : const Color(0xFF9AA4B2),
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            letterSpacing: 0.2,
                          )
                        : TextStyle(
                            color: selected
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.72),
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Path _tabPath(Size size) {
  const cut = 8.0;
  return Path()
    ..moveTo(cut, 0)
    ..lineTo(size.width - cut, 0)
    ..lineTo(size.width, cut)
    ..lineTo(size.width, size.height - cut)
    ..lineTo(size.width - cut, size.height)
    ..lineTo(cut, size.height)
    ..lineTo(0, size.height - cut)
    ..lineTo(0, cut)
    ..close();
}

/// Che do sang: nen gan trang + vien xam; chon = nen mau nhat + vien mau.
class _FlatTabPainter extends CustomPainter {
  final Color color;
  final bool selected;

  const _FlatTabPainter({required this.color, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    final path = _tabPath(size);

    // #06090D -> ~#F9FAFB sau bo loc
    canvas.drawPath(path, Paint()..color = const Color(0xFF06090D));
    if (selected) {
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: .16));
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = selected
            ? color.withValues(alpha: .75)
            : const Color(0xFF232A33)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 1.2 : 1,
    );
  }

  @override
  bool shouldRepaint(covariant _FlatTabPainter oldDelegate) =>
      oldDelegate.selected != selected || oldDelegate.color != color;
}

class ScadaTabPainter extends CustomPainter {
  final Color color;
  final bool selected;

  const ScadaTabPainter({required this.color, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    const cut = 8.0;

    final path = _tabPath(size);

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: selected
              ? [
                  color.withValues(alpha: 0.34),
                  const Color(0xFF071A33).withValues(alpha: 0.96),
                ]
              : [
                  const Color(0xFF0B1730).withValues(alpha: 0.92),
                  const Color(0xFF060D1D).withValues(alpha: 0.96),
                ],
        ).createShader(Offset.zero & size),
    );

    if (selected) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = selected
            ? color.withValues(alpha: 0.95)
            : Colors.white.withValues(alpha: 0.13)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 1.4 : 1,
    );

    final topLine = Paint()
      ..color = selected
          ? color.withValues(alpha: 0.9)
          : Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(cut + 8, 3),
      Offset(size.width - cut - 8, 3),
      topLine,
    );
  }

  @override
  bool shouldRepaint(covariant ScadaTabPainter oldDelegate) {
    return oldDelegate.selected != selected || oldDelegate.color != color;
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme_controller.dart';
import 'smart_invert_filter.dart';
import 'ui_style_controller.dart';

/// Goc app: ap che do sang / toi cho toan bo cay (moi route, dialog, tooltip)
/// va chay hieu ung "keo rem cua" khi doi che do:
///
/// 1. Hai canh rem tu 2 ben keo vao giua (mau rem = mau cua che do moi).
/// 2. Rem dong kin -> doi theme (chi repaint bo loc, khong rebuild man hinh).
/// 3. Rem mo ra 2 ben, lo ra giao dien moi.
///
/// Dat trong `MaterialApp.builder` de nam tren Navigator.
class CurtainThemeHost extends StatefulWidget {
  const CurtainThemeHost({super.key, required this.child});

  final Widget child;

  @override
  State<CurtainThemeHost> createState() => _CurtainThemeHostState();
}

class _CurtainThemeHostState extends State<CurtainThemeHost>
    with SingleTickerProviderStateMixin {
  static const Duration _closeDuration = Duration(milliseconds: 750);
  static const Duration _holdDuration = Duration(milliseconds: 280);
  static const Duration _openDuration = Duration(milliseconds: 900);

  final AppThemeController _theme = AppThemeController.instance;
  final UiStyleController _uiStyle = UiStyleController.instance;
  late final AnimationController _curtain = AnimationController(vsync: this);

  /// true = dang keo vao (dong), false = dang keo ra (mo): quyet dinh chieu
  /// lac cua mep duoi rem.
  bool _closing = true;
  bool _toLight = false;

  @override
  void initState() {
    super.initState();
    _theme
      ..addListener(_onThemeChanged)
      ..attachRunner(_runTransition);
    _uiStyle.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _uiStyle.removeListener(_onThemeChanged);
    _theme
      ..detachRunner(_runTransition)
      ..removeListener(_onThemeChanged);
    _curtain.dispose();
    super.dispose();
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _runTransition({
    required bool toLight,
    required VoidCallback apply,
  }) async {
    setState(() {
      _toLight = toLight;
      _closing = true;
    });

    try {
      await _curtain
          .animateTo(1, duration: _closeDuration, curve: Curves.easeInOutCubic)
          .orCancel;

      apply();
      // Cho frame theme moi ve xong sau rem roi moi mo.
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(_holdDuration);
      if (!mounted) return;

      setState(() => _closing = false);
      await _curtain
          .animateBack(0, duration: _openDuration, curve: Curves.easeInOutCubic)
          .orCancel;
    } on TickerCanceled {
      // Host bi dispose giua chung: van doi theme (apply idempotent).
      apply();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        // UI cu (classic) chi co che do toi.
        SmartInvertFilter(
          enabled: _theme.isLight && !_uiStyle.isClassic,
          child: widget.child,
        ),
        AnimatedBuilder(
          animation: _curtain,
          builder: (context, _) {
            final progress = _curtain.value;
            if (progress <= 0) return const SizedBox.shrink();

            final palette = _toLight
                ? _CurtainPalette.light
                : _CurtainPalette.dark;

            // Chan thao tac khi rem dang chay.
            return AbsorbPointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _CurtainPainter(
                        progress: progress,
                        closing: _closing,
                        palette: palette,
                      ),
                    ),
                  ),
                  Center(
                    child: _CurtainBadge(
                      progress: progress,
                      toLight: _toLight,
                      palette: palette,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

// ============================================================
// PALETTE
// ============================================================

class _CurtainPalette {
  final Color fabric;
  final Color highlight;
  final Color shade;
  final Color valance;
  final Color trim;
  final Color ink;
  final Color icon;

  const _CurtainPalette({
    required this.fabric,
    required this.highlight,
    required this.shade,
    required this.valance,
    required this.trim,
    required this.ink,
    required this.icon,
  });

  /// Rem cua che do sang: vai xam bac, vien dong.
  static const light = _CurtainPalette(
    fabric: Color(0xFFDCE3EA),
    highlight: Color(0xFFF7F9FB),
    shade: Color(0xFFA3AFBD),
    valance: Color(0xFFC9D2DC),
    trim: Color(0xFFD28E05),
    ink: Color(0xFF1B222B),
    icon: Color(0xFFD28E05),
  );

  /// Rem cua che do toi: vai than (cung tong nen #0B0F14 cua app).
  static const dark = _CurtainPalette(
    fabric: Color(0xFF1A212B),
    highlight: Color(0xFF2E3845),
    shade: Color(0xFF05070A),
    valance: Color(0xFF10151B),
    trim: Color(0xFFF5B544),
    ink: Color(0xFFE6EDF3),
    icon: Color(0xFFC4B5FD),
  );
}

// ============================================================
// PAINTER
// ============================================================

class _CurtainPainter extends CustomPainter {
  final double progress;
  final bool closing;
  final _CurtainPalette palette;

  _CurtainPainter({
    required this.progress,
    required this.closing,
    required this.palette,
  });

  /// So nep gap tren moi canh rem (khi rem mo, nep bi don lai - hep hon).
  static const int _pleats = 9;

  /// Phan rem ve lo ra ngoai mep man hinh de khi lac khong ho khe.
  static const double _overscan = 64;

  static const double _shadowWidth = 32;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0 || size.isEmpty) return;

    final w = size.width;
    final h = size.height;

    // +0.75 de 2 canh chong nhau 1 chut khi dong kin (khong lo duong chi).
    final reach = w / 2 * p + (p >= 1 ? 0.75 : 0);

    // Mep duoi tre hon mep tren (vai co quan tinh), manh nhat giua hanh trinh.
    final swayMax = math.min(42.0, w * 0.03);
    final sway = math.sin(math.pi * p) * swayMax;
    // Toa do canh trai: dong (di sang phai) -> mep duoi lech trai; mo (di
    // sang trai) -> mep duoi lech phai.
    final bottomShift = closing ? -sway : sway;

    // Bong do xuong giao dien ve truoc ca 2 canh (khong de len canh kia).
    for (final mirrored in [false, true]) {
      _withPanelSpace(canvas, size, mirrored, bottomShift, () {
        _paintCastShadow(canvas, h, reach, p);
      });
    }
    for (final mirrored in [false, true]) {
      _withPanelSpace(canvas, size, mirrored, bottomShift, () {
        _paintPanel(canvas, h, reach);
      });
    }

    _paintValance(canvas, size, p);
  }

  /// He toa do cua canh trai; canh phai = lat guong qua truc giua.
  void _withPanelSpace(
    Canvas canvas,
    Size size,
    bool mirrored,
    double bottomShift,
    VoidCallback draw,
  ) {
    canvas.save();
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.skew(bottomShift / size.height, 0);
    draw();
    canvas.restore();
  }

  void _paintCastShadow(Canvas canvas, double h, double reach, double p) {
    final strength = 0.38 * (1 - p * 0.6);
    final rect = Rect.fromLTWH(reach, 0, _shadowWidth, h);
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.black.withValues(alpha: strength),
          Colors.black.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  void _paintPanel(Canvas canvas, double h, double reach) {
    final left = -_overscan;
    final width = reach - left;
    final panel = Rect.fromLTRB(left, 0, reach, h);

    // Nep vai: gradient ngang lap lai, moi nep 1 chu ky toi-sang-toi.
    final pleatWidth = math.max(width / _pleats, 2.0);
    final pleatPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          palette.shade,
          palette.fabric,
          palette.highlight,
          palette.fabric,
          palette.shade,
        ],
        stops: const [0, 0.3, 0.52, 0.74, 1],
        tileMode: TileMode.repeated,
      ).createShader(Rect.fromLTWH(left, 0, pleatWidth, h));
    canvas.drawRect(panel, pleatPaint);

    // Do sau theo chieu doc: toi duoi thanh treo + gan gau rem.
    final depthPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.black.withValues(alpha: 0.30),
          Colors.black.withValues(alpha: 0),
          Colors.black.withValues(alpha: 0),
          Colors.black.withValues(alpha: 0.22),
        ],
        stops: const [0, 0.18, 0.78, 1],
      ).createShader(panel);
    canvas.drawRect(panel, depthPaint);

    // Gau rem (hem) duoi cung.
    canvas.drawRect(
      Rect.fromLTRB(left, h - 10, reach, h),
      Paint()..color = palette.shade.withValues(alpha: 0.55),
    );

    // Vien sang o mep keo + 1 nep vien dong mau trim.
    canvas.drawRect(
      Rect.fromLTRB(reach - 5, 0, reach - 1.5, h),
      Paint()..color = palette.highlight.withValues(alpha: 0.85),
    );
    canvas.drawRect(
      Rect.fromLTRB(reach - 1.5, 0, reach, h),
      Paint()..color = palette.trim.withValues(alpha: 0.7),
    );
  }

  void _paintValance(Canvas canvas, Size size, double p) {
    final w = size.width;
    final vh = (size.height * 0.045).clamp(22.0, 40.0);
    final top = -vh * (1 - p);
    final bottom = top + vh;

    // Diem rua (scallop) o mep duoi diem treo.
    const scallop = 36.0;
    const dip = 9.0;
    final path = Path()
      ..moveTo(0, top)
      ..lineTo(w, top)
      ..lineTo(w, bottom);
    for (var x = w; x > 0; x -= scallop) {
      final next = math.max(0.0, x - scallop);
      path.quadraticBezierTo((x + next) / 2, bottom + dip, next, bottom);
    }
    path.close();

    canvas.drawPath(
      path.shift(const Offset(0, 4)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28 * p)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.highlight, palette.valance],
        ).createShader(Rect.fromLTRB(0, top, w, bottom + dip)),
    );

    final trimPath = Path()..moveTo(w, bottom);
    for (var x = w; x > 0; x -= scallop) {
      final next = math.max(0.0, x - scallop);
      trimPath.quadraticBezierTo((x + next) / 2, bottom + dip, next, bottom);
    }
    canvas.drawPath(
      trimPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = palette.trim.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(covariant _CurtainPainter old) =>
      old.progress != progress ||
      old.closing != closing ||
      old.palette != palette;
}

// ============================================================
// BADGE (hien khi rem dong kin)
// ============================================================

class _CurtainBadge extends StatelessWidget {
  final double progress;
  final bool toLight;
  final _CurtainPalette palette;

  const _CurtainBadge({
    required this.progress,
    required this.toLight,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final t = ((progress - 0.8) / 0.2).clamp(0.0, 1.0);
    if (t <= 0) return const SizedBox.shrink();

    return Opacity(
      opacity: t,
      child: Transform.scale(
        scale: 0.82 + 0.18 * t,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.highlight,
                  border: Border.all(color: palette.trim, width: 1.6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Transform.rotate(
                  angle: (1 - t) * -0.9,
                  child: Icon(
                    toLight ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                    size: 32,
                    color: palette.icon,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: palette.highlight.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  toLight ? 'LIGHT MODE' : 'DARK MODE',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.4,
                    color: palette.ink,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

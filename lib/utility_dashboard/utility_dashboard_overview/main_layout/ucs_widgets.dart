import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../shared/theme/light_mode.dart';
import '../../shared/theme/theme_filter_exempt.dart';
import 'ucs_tokens.dart';

/// Mau TIEN (USD) sang, ro tu xa:
/// - toi: vang kim sang [Ucs.moneyDark];
/// - sang: mau elec qua bo loc dao thanh nau dam -> ve [Ucs.moneyLight]
///   (cam vang tuoi) trong ThemeFilterExempt de giu dung mau goc.
/// [builder] nhan mau can dung cho chu tien.
class UcsMoney extends StatelessWidget {
  final Widget Function(Color color) builder;

  const UcsMoney({super.key, required this.builder});

  @override
  Widget build(BuildContext context) => LightModeBuilder(
    builder: (context, light) => light
        ? ThemeFilterExempt(child: builder(Ucs.moneyLight))
        : builder(Ucs.moneyDark),
  );
}

final _full = NumberFormat('#,##0');

/// So day du, dong nhat moi noi: "8,338", "11,412", "1,298" (khong K / M).
/// [smallDigits]: so le cho so nho (vd kWh tung phut "31.9").
String formatNumber(double? v, {int smallDigits = 0}) {
  if (v == null || !v.isFinite) return '—';
  final sign = v < 0 ? '−' : '';
  final a = v.abs();
  if (smallDigits == 0) return '$sign${_full.format(a)}';
  return '$sign${NumberFormat('#,##0.${'0' * smallDigits}').format(a)}';
}

/// Nhan truc gon: 12K, 1.5M, 850; bo ".0" thua.
String compactAxis(double v, {int smallDigits = 0}) {
  String trim(double x, int d) {
    final s = x.toStringAsFixed(d);
    return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  }

  final a = v.abs();
  final sign = v < 0 ? '−' : '';
  if (a >= 1e6) return '$sign${trim(a / 1e6, 1)}M';
  if (a >= 1e3) return '$sign${trim(a / 1e3, 1)}K';
  return '$sign${trim(a, smallDigits)}';
}

/// Text doi gia tri thi mo nhe (khong nhay so) - hop man hinh TV.
class UcsFadeText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const UcsFadeText(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, ?current],
      ),
      child: Text(text, key: ValueKey(text), style: style, maxLines: 1),
    );
  }
}

/// Ap font chu cua Overview (Inter -> Roboto, so tabular) cho ca 1 man ma
/// khong phai sua tung TextStyle: moi Text / chart label ben duoi ke thua.
class UcsTypography extends StatelessWidget {
  final Widget child;

  const UcsTypography({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          fontFamily: Ucs.fontFamily,
          fontFamilyFallback: const ['Roboto'],
        ),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          fontFamily: Ucs.fontFamily,
          fontFamilyFallback: ['Roboto'],
          fontFeatures: [FontFeature.tabularFigures()],
          color: Ucs.text,
        ),
        child: child,
      ),
    );
  }
}

// ============================================================
// SKELETON / SHIMMER (trang thai dang tai)
// ============================================================

/// Lop "anh sang quet" cheo qua cac khoi skeleton ben trong (1 controller
/// cho ca vung, cac khoi quet dong bo nhu 1 tam - nhin chuyen nghiep hon moi
/// khoi nhap nhay rieng).
class UcsShimmer extends StatefulWidget {
  final Widget child;

  const UcsShimmer({super.key, required this.child});

  @override
  State<UcsShimmer> createState() => _UcsShimmerState();
}

class _UcsShimmerState extends State<UcsShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) {
            // Dai sang rong ~40% vung, chay tu trai sang phai, nghieng nhe.
            final t = Curves.easeInOut.transform(_c.value) * 2.4 - 1.2;
            return LinearGradient(
              begin: Alignment(t - 1, -.3),
              end: Alignment(t + 1, .3),
              colors: [
                Ucs.border,
                Ucs.border.withValues(alpha: 1),
                const Color(0xFF34404D),
                Ucs.border,
                Ucs.border,
              ],
              stops: const [0, .35, .5, .65, 1],
            ).createShader(rect);
          },
          child: child,
        ),
      ),
    );
  }
}

/// Khoi xam bo goc (dat trong [UcsShimmer]).
class UcsSkeleton extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const UcsSkeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 6,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Ucs.border,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Cross-fade mem giua skeleton va noi dung that (khong "nhay" khi co data).
class UcsLoadSwitcher extends StatelessWidget {
  final bool loading;
  final Widget skeleton;
  final Widget child;

  const UcsLoadSwitcher({
    super.key,
    required this.loading,
    required this.skeleton,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.bottomLeft,
        children: [...previous, ?current],
      ),
      child: loading
          ? KeyedSubtree(
              key: const ValueKey('skeleton'),
              child: UcsShimmer(child: skeleton),
            )
          : KeyedSubtree(key: const ValueKey('content'), child: child),
    );
  }
}

/// Pill ?% nen nhat cung mau. [upIsBad]: tang = cam, giam = xanh; null =
/// trung tinh.
class UcsDeltaPill extends StatelessWidget {
  final double? percent;
  final bool? upIsBad;
  final String suffix;

  const UcsDeltaPill({
    super.key,
    required this.percent,
    this.upIsBad = true,
    this.suffix = '',
  });

  @override
  Widget build(BuildContext context) {
    final p = percent;
    // Chua co so de so sanh (vd ngay 1 cua thang): an han, khong hien "—".
    if (p == null || !p.isFinite) return const SizedBox.shrink();

    final up = p >= 0;
    final bad = upIsBad;
    final color = bad == null ? Ucs.text : ((up == bad) ? Ucs.warn : Ucs.good);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 2),
          Text(
            '${p.abs().toStringAsFixed(1)}%$suffix',
            style: Ucs.t13(color: color, w: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

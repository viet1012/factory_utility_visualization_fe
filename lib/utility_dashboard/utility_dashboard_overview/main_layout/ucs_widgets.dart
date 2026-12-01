import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'ucs_tokens.dart';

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

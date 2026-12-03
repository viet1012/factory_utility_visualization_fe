import 'package:flutter/material.dart';

import '../../../utility_dashboard_common/chart_theme.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';

/// Bang mau cua che do Chart, khai bao mot lan de cac widget con khong tu
/// dinh nghia lai. Gia tri lay dung tu cac mau dang dung trong panel chi tiet
/// va bang signal (catalog_signal_detail.dart), line chart dung ChartThemes.
abstract final class SignalChartColors {
  static const Color card = Ucs.surface;
  static const Color cardBorder = Ucs.border;
  static const Color chipIdle = Ucs.bg;
  static const Color chipSelected = Color(0xFF1C3A4D);

  static const Color text = Ucs.text;
  static const Color subText = Ucs.muted;
  static const Color mutedText = Ucs.chartRef;

  static const Color online = Ucs.good;
  static const Color stale = Ucs.warn;
  static const Color alert = Ucs.limit;

  static const Color status = Color(0xFF60A5FA);

  /// Progress bar manh khi doi range (cung tone accent cua tree / device list).
  static const Color progress = Ucs.water;

  static Color get gridLine => Colors.white.withValues(alpha: .07);
  static Color get axisLine => Colors.white.withValues(alpha: .14);

  /// Cham avg tren thanh noi min–max (24h / 7d).
  static const Color avgDot = Colors.white;

  /// Nen khoang mat du lieu.
  static Color get gapZone => const Color(0xFF94A3B8).withValues(alpha: .10);

  static Color get skeleton => Colors.white.withValues(alpha: .05);
  static Color get skeletonHighlight => Colors.white.withValues(alpha: .10);

  /// Mau badge PLC theo category, giong cot PLC cua bang.
  static Color category(String category) {
    final value = category.trim().toUpperCase();

    if (value.contains('ELECTRIC')) return const Color(0xFFFBBF24);
    if (value.contains('WATER')) return const Color(0xFF22D3EE);
    if (value.contains('AIR') || value.contains('COMPRESSED')) {
      return const Color(0xFFA78BFA);
    }

    return const Color(0xFF94A3B8);
  }

  /// Mau duong analog theo theme chart hien co cua app.
  static Color line(String rawCategory) {
    return ChartThemes.byCate(rawCategory).line;
  }
}

/// Mau on dinh cho mot ma trang thai: cung ma -> cung mau o moi noi
/// (badge "Code N", sparkline STATUS, step chart STATUS cua panel device).
Color statusCodeColor(int code) {
  const palette = <Color>[
    Color(0xFF64748B), // 0
    Color(0xFF4ADE80),
    Color(0xFF60A5FA),
    Color(0xFFFBBF24),
    Color(0xFFF472B6),
    Color(0xFFA78BFA),
    Color(0xFF22D3EE),
    Color(0xFFFB923C),
    Color(0xFF2DD4BF),
  ];

  return palette[code.abs() % palette.length];
}

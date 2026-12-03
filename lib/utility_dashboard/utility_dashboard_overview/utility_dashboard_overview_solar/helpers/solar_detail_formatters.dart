import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../shared/charts/value_format.dart';
import '../../../shared/formatters/month_formatter.dart';
import '../../main_layout/ucs_tokens.dart';

/// Bang mau Solar Detail - map ve token cua Overview ([Ucs]) de 2 man cung
/// 1 ngon ngu mau: Solar = lime, Grid = amber dien, fac A/B/C = blue / aqua /
/// orange, tiet kiem = xanh "good".
///
/// Ten field giu nhu cu (cyan / yellow / green) de khong phai sua noi goi:
/// cyan = Grid, yellow = Solar, green = tiet kiem / moi truong.
abstract final class SolarDetailColors {
  static const Color bg = Ucs.bg;

  static const Color panel = Ucs.surface;

  /// Grid (luoi) - amber dam nhu cot Grid cua Overview.
  static const Color cyan = Ucs.chartElec;

  /// Solar - lime chuan cua Overview.
  static const Color yellow = Ucs.solar;

  /// Tiet kiem / moi truong.
  static const Color green = Ucs.good;

  static const Color border = Ucs.border;

  static const Color orange = Ucs.chartFacC;

  /// Duong Solar % (tham chieu, truc phai) - trung tinh, khong tranh mau cot.
  static const Color share = Ucs.text;

  /// Mau co dinh cua tung fac - trung voi Overview (FAC A / B / C).
  static const List<Color> _facilityPalette = [
    Ucs.chartFacA,
    Ucs.chartFacB,
    Ucs.chartFacC,
  ];

  static Color facility(String facId, {int fallbackIndex = 0}) {
    final index = switch (facId.trim().toUpperCase()) {
      'FAC_A' => 0,
      'FAC_B' => 1,
      'FAC_C' => 2,
      _ => fallbackIndex,
    };

    return _facilityPalette[index % _facilityPalette.length];
  }
}

/// Cac ham format dung chung cho nhieu panel cua Solar Detail.
///
/// Chi la ham thuan tuy, khong giu state.
abstract final class SolarDetailFormatters {
  /// yyyyMM -> 'Aug 2026'. Uy quyen cho [MonthFormatter] dung chung.
  static String monthLabel(String value) {
    return MonthFormatter.label(value);
  }

  static String number(double value) {
    return NumberFormat('#,##0.0').format(value);
  }

  static String energy(double kwh) {
    if (kwh >= 1000) {
      return '${(kwh / 1000).toStringAsFixed(1)} MWh';
    }

    return '${kwh.toStringAsFixed(1)} kWh';
  }

  static String money(double value) {
    return NumberFormat('#,##0.00').format(value);
  }

  /// `$1,234.50`; null (khong co bang gia) -> kMissingValue.
  static String usd(double? value) =>
      value == null ? kMissingValue : '\$${money(value)}';

  /// `12%`; null -> kMissingValue.
  static String percent0(double? value) =>
      value == null ? kMissingValue : '${value.toStringAsFixed(0)}%';

  static String compact(double value) {
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }

    return value.toStringAsFixed(0);
  }
}

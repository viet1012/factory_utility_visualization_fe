import 'package:flutter/material.dart';

/// Style tokens cua man MAIN (Utility Control System).
///
/// - Co chu: 11 / 13 / 15 / 18 / 24 / 36 (15 cho so trong bang / legend tren TV).
/// - Khong glow, khong nen gradient / to mau cho card; mau utility chi dung
///   cho diem nhan (vien card dang chon, duong chart, cham trang thai...).
abstract final class Ucs {
  // ---------------------------------------------------------------- colors
  static const Color bg = Color(0xFF0B0F14);
  static const Color surface = Color(0xFF141A21);
  static const Color border = Color(0xFF232A33);
  static const Color text = Color(0xFFE6EDF3);
  static const Color muted = Color(0xFF9AA4B2);

  static const Color elec = Color(0xFFF5B544);
  static const Color water = Color(0xFF38BDF8);
  static const Color air = Color(0xFFA78BFA);
  /// Solar: 1 mau duy nhat cho ca man (KPI, bang xep hang, chart) - lime
  /// giong chart DAILY cu. Dung kem [solarDeep] cho gradient.
  static const Color solar = Color(0xFF76FF03);
  static const Color solarDeep = Color(0xFF10B981);

  /// Gradient Solar chuan (emerald -> lime) - thanh ngang, vong, cot.
  static const List<Color> solarGradient = [solarDeep, solar];

  // ---------------------------------------------------------------- chart
  // Mau series cho bieu do - da chay dataviz validate_palette.js tren nen
  // toi #141A21 (lightness band 0.48-0.70, chroma, CVD, contrast deu PASS).
  // Mau utility o tren (elec / water / air) qua sang de to cot tren nen toi,
  // nen chart dung bac dam hon cung sac.

  /// Dien (luoi) - amber dam.
  static const Color chartElec = Color(0xFFD28E05);

  /// Solar - xanh la ma (lime) giong chart DAILY cu
  /// (utility_daily_electricity_chart.dart: 0x..76FF03).
  static const Color chartSolar = solar;

  /// Day gradient cot Solar (lime -> emerald) giong chart DAILY cu.
  static const Color chartSolarDeep = solarDeep;

  /// Khi nen - tim.
  static const Color chartAir = Color(0xFF9887EF);

  /// Duong tham chieu (Hom qua) - xam trung tinh, ve net dut.
  static const Color chartRef = Color(0xFF6B7480);

  /// 3 nha may (bieu do nuoc): blue / aqua / orange - dat ca 3 cap (all-pairs).
  static const Color chartFacA = Color(0xFF338CED);
  static const Color chartFacB = Color(0xFF00A888);
  static const Color chartFacC = Color(0xFFE76624);

  static const Color good = Color(0xFF3FB68B);
  static const Color warn = Color(0xFFF08A3C);
  static const Color limit = Color(0xFFF26D6D);

  // ---------------------------------------------------------------- metrics
  static const double radiusCard = 12;
  static const double radiusControl = 8;
  static const double gap = 12;
  static const double gapLg = 14;

  // ---------------------------------------------------------------- type
  /// TODO(font): Inter chua duoc bundle trong pubspec (chi co Roboto). Them
  /// assets/fonts/Inter/*.ttf + khai bao family `Inter` de dung dung font;
  /// hien tai Flutter fallback ve font mac dinh.
  static const String fontFamily = 'Inter';

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  static TextStyle _style(double size, FontWeight weight, Color color) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: const ['Roboto'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.2,
      fontFeatures: _tabular,
    );
  }

  /// 11: caption, nhan phu, truc chart.
  static TextStyle t11({Color color = muted, FontWeight w = FontWeight.w500}) =>
      _style(11, w, color);

  /// 13: noi dung, nhan card.
  static TextStyle t13({Color color = text, FontWeight w = FontWeight.w500}) =>
      _style(13, w, color);

  /// 15: so trong bang / legend tren TV (giua 13 va 18).
  static TextStyle t15({Color color = text, FontWeight w = FontWeight.w600}) =>
      _style(15, w, color);

  /// 18: tieu de, gia tri phu.
  static TextStyle t18({Color color = text, FontWeight w = FontWeight.w600}) =>
      _style(18, w, color);

  /// 24: gia tri chinh.
  static TextStyle t24({Color color = text, FontWeight w = FontWeight.w600}) =>
      _style(24, w, color);

  /// 36: so "hero" cua KPI (che do TV treo tuong) - chu manh, khoang chu hep.
  static TextStyle t36({Color color = text, FontWeight w = FontWeight.w500}) =>
      _style(36, w, color).copyWith(height: 1.05, letterSpacing: -0.8);

  static BoxDecoration card({Color? borderColor}) {
    return BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(radiusCard),
      border: Border.all(color: borderColor ?? border, width: 1),
    );
  }
}

// ============================================================
// STATE ENUMS
// ============================================================

enum UtilityKind {
  elec('Electricity', 'kWh', Ucs.elec, Icons.bolt_rounded),
  water('Water', '°C', Ucs.water, Icons.water_drop_outlined),
  air('Air', 'kg/cm²', Ucs.air, Icons.air_rounded);

  const UtilityKind(this.label, this.unit, this.color, this.icon);

  final String label;
  final String unit;
  final Color color;
  final IconData icon;
}

enum TrendRange {
  minutely('Minutely'),
  hourly('Hourly'),
  daily('Daily');

  const TrendRange(this.label);

  final String label;
}

/// Toa nha tren ban do (selectedFactory).
enum FactoryId {
  a('Fac_A', 'FAC A'),
  b('Fac_B', 'FAC B'),
  c('Fac_C', 'FAC C');

  const FactoryId(this.facId, this.label);

  /// facId dung cho API.
  final String facId;
  final String label;

  /// "Fac_A" / "FAC A" / "fac-a" / "A" -> FactoryId.a; khong khop -> null.
  static FactoryId? tryParse(String? raw) {
    final key = (raw ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    for (final id in values) {
      final letter = id.name.toUpperCase();
      if (key == 'FAC$letter' || key == letter) return id;
    }
    return null;
  }
}

/// Site segmented tren header (pham vi KPI + trend dien / khi).
class SiteOption {
  final String facId;
  final String label;

  const SiteOption(this.facId, this.label);

  static const kvh = SiteOption('KVH', 'KVH');

  static const List<SiteOption> all = [
    kvh,
    SiteOption('Fac_A', 'FAC A'),
    SiteOption('Fac_B', 'FAC B'),
    SiteOption('Fac_C', 'FAC C'),
  ];
}

/// Nguong / standard theo utility + range (null = khong ve duong).
///
/// Gia tri lay tu UtilityStandardValues cu (dien 50, nuoc 31, khi 5).
/// TODO(limits): xac nhan nguong dien cho hourly / daily voi nha may.
abstract final class UtilityLimits {
  static const double waterTemp = 31;
  static const double waterNearBand = 1.5;

  /// Thang nhiet do cho intensity cua vung nuoc: (t - 27) / (31 - 27).
  static const double waterIntensityLow = 27;
  static const double waterIntensityHigh = 31;

  static const Map<UtilityKind, Map<TrendRange, double?>> _table = {
    UtilityKind.elec: {
      TrendRange.minutely: 50,
      TrendRange.hourly: null,
      TrendRange.daily: null,
    },
    UtilityKind.water: {
      TrendRange.minutely: waterTemp,
      TrendRange.hourly: waterTemp,
      TrendRange.daily: waterTemp,
    },
    UtilityKind.air: {
      TrendRange.minutely: 5,
      TrendRange.hourly: 5,
      TrendRange.daily: 5,
    },
  };

  static double? of(UtilityKind kind, TrendRange range) => _table[kind]?[range];

  /// Nguong "now vs limit" tren dock.
  static double? now(UtilityKind kind) => of(kind, TrendRange.minutely);
}

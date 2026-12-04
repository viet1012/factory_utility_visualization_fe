import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import '../models/overview_limits_response.dart';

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

  /// Tien (USD): dark mode - vang kim sang hon [elec].
  static const Color moneyDark = Color(0xFFFFC940);

  /// Tien (USD): light mode - mau THAT (ve trong ThemeFilterExempt), cam vang
  /// tuoi doc duoc tren nen sang.
  static const Color moneyLight = Color(0xFFEA9200);

  static const Color good = Color(0xFF3FB68B);
  static const Color warn = Color(0xFFF08A3C);
  static const Color limit = Color(0xFFF26D6D);

  // ---------------------------------------------------------------- metrics
  static const double radiusCard = 12;
  static const double radiusControl = 8;
  static const double gap = 12;
  static const double gapLg = 14;

  // ---------------------------------------------------------------- type
  /// Roboto dong goi trong app (pubspec `fonts:`) -> chay ca mang noi bo
  /// khong internet. Truoc day khai bao 'Inter' nhung khong bundle, thuc te
  /// van ve bang Roboto.
  static const String fontFamily = 'Roboto';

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

  /// 36: so "hero" cua KPI (che do TV treo tuong). w600 + khoang chu hep
  /// vua phai: doc duoc tu xa tren TV (w500 / -0.8 qua manh, dinh chu so).
  static TextStyle t36({Color color = text, FontWeight w = FontWeight.w600}) =>
      _style(36, w, color).copyWith(height: 1.05, letterSpacing: -0.4);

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

/// Hai phia nguong: vuot khi value < [low] hoac value > [high]; "gan nguong"
/// khi con cach phia gan nhat < [nearBand] (BE: 10% nhu water-check).
class LimitBounds {
  final double? low;
  final double? high;
  final double nearBand;

  const LimitBounds({
    required this.low,
    required this.high,
    required this.nearBand,
  });

  static const none = LimitBounds(low: null, high: null, nearBand: 0);

  bool get isEmpty => low == null && high == null;

  /// Cac moc de dua vao thang truc.
  List<double> get values => [?low, ?high];

  bool breached(double v) =>
      (low != null && v < low!) || (high != null && v > high!);

  bool near(double v) =>
      !breached(v) &&
      nearBand > 0 &&
      ((low != null && v < low! + nearBand) ||
          (high != null && v > high! - nearBand));

  /// "Limit 35" / "3 – 6.5".
  String label(String unit) => switch ((low, high)) {
    (final double l, final double h) =>
      '${UtilityLimits.text(l)}–${UtilityLimits.text(h)} $unit',
    (final double l, null) => 'Min ${UtilityLimits.text(l)} $unit',
    (null, final double h) => 'Limit ${UtilityLimits.text(h)} $unit',
    _ => '',
  };

  @override
  bool operator ==(Object other) =>
      other is LimitBounds &&
      other.low == low &&
      other.high == high &&
      other.nearBand == nearBand;

  @override
  int get hashCode => Object.hash(low, high, nearBand);
}

/// Nguong / standard theo utility + range (null = khong ve duong).
///
/// Nuoc / khi: lay tu BE (GET /api/utility/overview-limits = rule THRESHOLD
/// trong F2_Utility_Alert_Master), nap qua UtilityLimitsStore -> [apply].
/// Chua nap / BE cu / loi -> gia tri du phong cu (nuoc 31, khi 5).
/// Nuoc: nguong TREN (high); khi: nguong DUOI (low) - phia xau cua tung loai;
/// thieu phia do thi lay phia con lai.
///
/// Dien: khong co nguong (khong ve duong limit).
abstract final class UtilityLimits {
  static const double _fallbackWaterTemp = 31;
  static const double _fallbackWaterNearBand = 1.5;
  static const double _fallbackAirPressure = 5;

  /// Do rong thang intensity cua vung nuoc: (t - (limit - 4)) / 4.
  static const double _waterIntensitySpan = 4;

  static const String _kvh = 'KVH';

  /// (UTILITY, FACID upper) -> nguong tu BE.
  static Map<(String, String), OverviewLimit> _byKey = const {};

  /// Tang moi lan nguong doi (painter so sanh de ve lai).
  static int version = 0;

  /// Nap nguong tu BE; tra true khi co thay doi.
  static bool apply(List<OverviewLimit> limits) {
    final next = {
      for (final l in limits)
        (l.utility.toUpperCase(), l.facId.toUpperCase()): l,
    };
    if (mapEquals(next, _byKey)) return false;
    _byKey = Map.unmodifiable(next);
    version++;
    return true;
  }

  static String _utilityKey(UtilityKind kind) => switch (kind) {
    UtilityKind.water => 'WATER',
    UtilityKind.air => 'AIR',
    UtilityKind.elec => 'ELEC',
  };

  /// Nguong BE cua (kind, fac); fac null = KVH.
  static OverviewLimit? limitOf(UtilityKind kind, [String? facId]) =>
      _byKey[(_utilityKey(kind), (facId ?? _kvh).toUpperCase())];

  /// Nguong chinh (phia xau) cua kind tai fac, null = khong co.
  static double? primary(UtilityKind kind, [String? facId]) {
    final l = limitOf(kind, facId) ?? (facId == null ? null : limitOf(kind));
    return switch (kind) {
      UtilityKind.water => l?.high ?? l?.low ?? _fallbackWaterTemp,
      UtilityKind.air => l?.low ?? l?.high ?? _fallbackAirPressure,
      UtilityKind.elec => null,
    };
  }

  /// Ca 2 phia nguong cua kind tai fac (fac khong co -> KVH -> du phong).
  /// Dien: rong (khong co nguong).
  static LimitBounds bounds(UtilityKind kind, [String? facId]) {
    if (kind == UtilityKind.elec) return LimitBounds.none;
    final l = limitOf(kind, facId) ?? (facId == null ? null : limitOf(kind));
    if (l == null) {
      return kind == UtilityKind.water
          ? const LimitBounds(
              low: null,
              high: _fallbackWaterTemp,
              nearBand: _fallbackWaterNearBand,
            )
          : const LimitBounds(
              low: _fallbackAirPressure,
              high: null,
              nearBand: 0,
            );
    }
    return LimitBounds(low: l.low, high: l.high, nearBand: l.nearBand ?? 0);
  }

  /// Mau SO theo trang thai (khong theo loai): vuot nguong = do, gan nguong
  /// = cam, binh thuong = chu chinh. Mau loai chi o vien / icon / nhan.
  static Color valueColor(UtilityKind kind, double? v, [String? facId]) {
    if (v == null) return Ucs.text;
    final b = bounds(kind, facId);
    if (b.breached(v)) return Ucs.limit;
    if (b.near(v)) return Ucs.warn;
    return Ucs.text;
  }

  /// Nguong nhiet do nuoc toan khu (KVH).
  static double get waterTemp => primary(UtilityKind.water)!;

  /// Vung "gan nguong" cua nuoc (BE: 10% nhu water-check).
  static double get waterNearBand => waterNearBandOf();

  /// Vung "gan nguong" cua nuoc tai fac; fac khong co -> KVH -> du phong.
  static double waterNearBandOf([String? facId]) =>
      (facId == null ? null : limitOf(UtilityKind.water, facId)?.nearBand) ??
      limitOf(UtilityKind.water)?.nearBand ??
      _fallbackWaterNearBand;

  /// Thang nhiet do cho intensity cua vung nuoc.
  static double get waterIntensityLow => waterTemp - _waterIntensitySpan;
  static double get waterIntensityHigh => waterTemp;

  static double? of(UtilityKind kind, TrendRange range) => primary(kind);

  /// Nguong "now vs limit" tren dock.
  static double? now(UtilityKind kind) => of(kind, TrendRange.minutely);

  /// Nhan nguong: bo so 0 thua (31 -> "31", 31.5 -> "31.5", 5.25 -> "5.25").
  static String text(double? v) {
    if (v == null) return '—';
    final s = v.toStringAsFixed(2);
    return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  }
}

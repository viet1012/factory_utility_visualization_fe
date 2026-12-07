import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;

import '../models/energy_monthly_summary.dart';
import '../models/utility_daily_dashboard_response.dart';
import '../models/utility_hourly_dashboard_response.dart';
import '../models/utility_minute_dashboard_response.dart';
import 'ucs_tokens.dart';
import 'ucs_widgets.dart' show formatNumber;

// ============================================================
// MONTH
// ============================================================

String monthKeyOf(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}';

DateTime monthOfKey(String key) =>
    DateTime(int.parse(key.substring(0, 4)), int.parse(key.substring(4, 6)));

String prevMonthKey(String key) {
  final m = monthOfKey(key);
  return monthKeyOf(DateTime(m.year, m.month - 1));
}

const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "Dec 2026".
String monthShortLabel(String key) {
  final m = monthOfKey(key);
  return '${_monthsShort[m.month - 1]} ${m.year}';
}

/// "Nov" (ten thang ngan, khong nam).
String monthNameShort(String key) => _monthsShort[monthOfKey(key).month - 1];

/// Ky dang xem: "December 2026 · day 1 of 31" (thang hien tai) hoac
/// "November 2026 · full month".
String periodLabel(String key) {
  final m = monthOfKey(key);
  final days = DateTime(m.year, m.month + 1, 0).day;
  final now = DateTime.now();
  final name = '${_monthsLong[m.month - 1]} ${m.year}';
  if (monthKeyOf(now) == key) return '$name · day ${now.day} of $days';
  return '$name · full month';
}

// ============================================================
// SERIES POINTS
// ============================================================

class TrendPoint {
  final DateTime x;
  final double y;

  const TrendPoint(this.x, this.y);
}

bool _finite(double? v) => v != null && v.isFinite;

DateTime _minuteOf(DateTime t) =>
    DateTime(t.year, t.month, t.day, t.hour, t.minute);

/// Diem minute-dashboard -> 1 series: trung binh theo phut (BE thuong tra 1
/// series / fac nen buoc nay khong doi du lieu).
List<TrendPoint> minuteSeries(List<OverviewMinutePointDto> rows) {
  final buckets = <DateTime, List<double>>{};
  for (final row in rows) {
    final v = row.value;
    if (!_finite(v)) continue;
    buckets.putIfAbsent(_minuteOf(row.ts.toLocal()), () => []).add(v!);
  }
  return _averaged(buckets);
}

/// Minute-dashboard cua KVH: ten dang "Fac_A - Tank 1" -> series theo fac
/// (trung binh cac sensor cung fac trong cung phut). Ten khong co tien to fac
/// thi bo qua.
Map<FactoryId, List<TrendPoint>> minuteSeriesByFactory(
  List<OverviewMinutePointDto> rows,
) {
  final buckets = <FactoryId, Map<DateTime, List<double>>>{};
  for (final row in rows) {
    final v = row.value;
    if (!_finite(v)) continue;

    final fac = factoryOfName(row.nameEn);
    if (fac == null) continue;

    buckets
        .putIfAbsent(fac, () => {})
        .putIfAbsent(_minuteOf(row.ts.toLocal()), () => [])
        .add(v!);
  }
  return {for (final e in buckets.entries) e.key: _averaged(e.value)};
}

/// "Fac_A - Tank 01" -> FactoryId.a.
FactoryId? factoryOfName(String? name) {
  final raw = (name ?? '').trim();
  if (raw.isEmpty) return null;
  final sep = raw.indexOf(' - ');
  return FactoryId.tryParse(sep > 0 ? raw.substring(0, sep) : raw);
}

List<TrendPoint> _averaged(Map<DateTime, List<double>> buckets) {
  final points = [
    for (final e in buckets.entries)
      TrendPoint(e.key, e.value.reduce((a, b) => a + b) / e.value.length),
  ]..sort((a, b) => a.x.compareTo(b.x));
  return List.unmodifiable(points);
}

/// Hourly-dashboard (hom nay) -> diem theo gio cua ngay hom nay.
List<TrendPoint> hourlyEnergySeries(List<HourlyEnergyPoint> rows) =>
    _hourly(rows.map((r) => (r.scaleHour, r.today)));

List<TrendPoint> hourlySensorSeries(List<HourlySensorPoint> rows) =>
    _hourly(rows.map((r) => (r.scaleHour, r.today)));

/// So HOM QUA dat len truc gio cua hom nay (de ve chong len so sanh).
List<TrendPoint> hourlyEnergyYesterday(List<HourlyEnergyPoint> rows) =>
    _hourly(rows.map((r) => (r.scaleHour, r.yesterday)));

List<TrendPoint> hourlySensorYesterday(List<HourlySensorPoint> rows) =>
    _hourly(rows.map((r) => (r.scaleHour, r.yesterday)));

/// Hom nay so voi hom qua tren CUNG CAC GIO da co so hom nay.
/// [sum] = true: tong (kWh); false: trung binh (kg/cm²).
SameDaysComparison? todayVsYesterday(
  List<TrendPoint> today,
  List<TrendPoint> yesterday, {
  required bool sum,
}) {
  final hours = {for (final p in today) p.x.hour};
  final y = [
    for (final p in yesterday)
      if (hours.contains(p.x.hour)) p.y,
  ];
  final t = [for (final p in today) p.y];
  if (t.isEmpty || y.isEmpty) return null;

  double agg(List<double> v) {
    final total = v.reduce((a, b) => a + b);
    return sum ? total : total / v.length;
  }

  // days = so gio dang so sanh.
  return SameDaysComparison(
    current: agg(t),
    previous: agg(y),
    days: hours.length,
  );
}

/// Uoc tinh tien tiet kiem nho Solar = kWh solar × don gia TB thang (USD /
/// kWh luoi). Null khi thieu gia / kWh.
double? solarSavingsUsd({
  required double? solarKwh,
  required EnergyMonthlySummary? elec,
}) {
  final kwh = elec?.value;
  final usd = elec?.usdCost;
  if (solarKwh == null ||
      kwh == null ||
      usd == null ||
      kwh <= 0 ||
      solarKwh <= 0) {
    return null;
  }
  return solarKwh * (usd / kwh);
}

List<TrendPoint> _hourly(Iterable<(int, double?)> rows) {
  final now = DateTime.now();
  final points = [
    for (final (hour, value) in rows)
      if (_finite(value))
        TrendPoint(DateTime(now.year, now.month, now.day, hour), value!),
  ]..sort((a, b) => a.x.compareTo(b.x));
  return List.unmodifiable(points);
}

/// Daily dien - cot chong Grid + Solar giong chart DAILY cu.
/// Grid = luoi official (EVN neu co, khong thi so do).
List<TrendPoint> dailyGridSeries(List<UtilityDailyElectricityPoint> rows) =>
    List.unmodifiable(
      [for (final r in rows) TrendPoint(_day(r.date), r.displayGridKwh)]
        ..sort((a, b) => a.x.compareTo(b.x)),
    );

List<TrendPoint> dailySolarSeries(List<UtilityDailyElectricityPoint> rows) =>
    List.unmodifiable(
      [for (final r in rows) TrendPoint(_day(r.date), r.solarKwh)]
        ..sort((a, b) => a.x.compareTo(b.x)),
    );

List<TrendPoint> dailySensorSeries(List<UtilityDailyPoint> rows) =>
    List.unmodifiable(
      [for (final r in rows) TrendPoint(_day(r.date), r.value)]
        ..sort((a, b) => a.x.compareTo(b.x)),
    );

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

// ============================================================
// SAME-DAYS COMPARISON (?%)
// ============================================================

class SameDaysComparison {
  /// Tong (dien) hoac trung binh (nuoc / khi) cua ngay 1..[days] thang nay.
  final double current;

  /// Cung so ngay 1..[days] cua thang truoc.
  final double previous;

  final int days;

  const SameDaysComparison({
    required this.current,
    required this.previous,
    required this.days,
  });

  double? get percent =>
      previous == 0 ? null : (current - previous) / previous * 100;
}

/// ?% = MTD so voi CUNG SO NGAY cua thang truoc (khong phai ca thang truoc).
///
/// - N = ngay cuoi co du lieu cua thang [month]; neu do la hom nay (ngay chua
///   tron) thi bo, dung N - 1.
/// - Thang truoc lay ngay 1..min(N, so ngay thang truoc).
/// - [sum] = true: tong (kWh); false: trung binh cac ngay co du lieu (°C,
///   kg/cm²).
/// - Ngay gia tri 0 coi la chua co du lieu.
SameDaysComparison? sameDaysComparison({
  required List<({DateTime date, double value})> current,
  required List<({DateTime date, double value})> previous,
  required String month,
  required bool sum,
}) {
  final cur = [
    for (final p in current)
      if (p.value != 0 && p.value.isFinite) p,
  ];
  if (cur.isEmpty) return null;

  var lastDay = cur.map((p) => p.date.day).reduce(math.max);

  final now = DateTime.now();
  if (month == monthKeyOf(now) && lastDay >= now.day) {
    lastDay = now.day - 1;
  }
  if (lastDay < 1) return null;

  final curDays = [
    for (final p in cur)
      if (p.date.day <= lastDay) p.value,
  ];
  final prevDays = [
    for (final p in previous)
      if (p.value != 0 && p.value.isFinite && p.date.day <= lastDay) p.value,
  ];
  if (curDays.isEmpty || prevDays.isEmpty) return null;

  double agg(List<double> v) {
    final total = v.reduce((a, b) => a + b);
    return sum ? total : total / v.length;
  }

  return SameDaysComparison(
    current: agg(curDays),
    previous: agg(prevDays),
    days: lastDay,
  );
}

List<({DateTime date, double value})> dailyGridValues(
  UtilityDailyDashboardResponse? r,
) => [
  for (final p in r?.electricity ?? const <UtilityDailyElectricityPoint>[])
    (date: p.date, value: p.displayGridKwh),
];

List<({DateTime date, double value})> dailySensorValues(
  List<UtilityDailyPoint>? rows,
) => [
  for (final p in rows ?? const <UtilityDailyPoint>[])
    (date: p.date, value: p.value),
];

// ============================================================
// MONTHLY SUMMARY PICKERS
// ============================================================

EnergyMonthlySummary? summaryOf(
  List<EnergyMonthlySummary> rows,
  UtilityKind kind,
) {
  final matches = rows.where(
    (r) => switch (kind) {
      UtilityKind.elec => r.isElectricity,
      UtilityKind.water => r.isWater,
      UtilityKind.air => r.isAir,
    },
  );
  if (matches.isEmpty) return null;
  if (kind != UtilityKind.water) return matches.first;

  // Nuoc co the co nhieu dong (nhiet do bon, ap suat ong): uu tien nhiet do.
  for (final r in matches) {
    final name = r.name.toUpperCase();
    if (name.contains('COOLING') ||
        name.contains('TEMP') ||
        r.unit.contains('°')) {
      return r;
    }
  }
  return matches.first;
}

// ============================================================
// MAP ZONE READING
// ============================================================

enum ZoneStatus {
  normal('Normal', Ucs.good),
  nearLimit('Near limit', Ucs.warn),
  noData('No data', Ucs.muted);

  const ZoneStatus(this.label, this.color);

  final String label;
  final Color color;
}

class ZoneReading {
  final double? value;
  final String unit;

  /// Thong tin phu tren chip (vd tien dien "510 USD"); null = khong co.
  final String? secondary;

  /// Tien dien (USD) dang so - hien LED tren mai; null = khong co.
  final double? cost;

  /// Nhan delta (vd "+3.2% vs same days", "+0.4 °C / 1h"); null = khong co.
  final String? deltaLabel;
  final double? delta;

  final List<double> spark;
  final ZoneStatus status;

  /// 0..1 -> alpha to vung = 0.06 + intensity * 0.4.
  final double intensity;

  const ZoneReading({
    required this.value,
    required this.unit,
    required this.deltaLabel,
    required this.delta,
    required this.spark,
    required this.status,
    required this.intensity,
    this.secondary,
    this.cost,
  });

  static const empty = ZoneReading(
    value: null,
    unit: '',
    deltaLabel: null,
    delta: null,
    spark: [],
    status: ZoneStatus.noData,
    intensity: 0,
  );
}

double _clamp01(double v) => v.isFinite ? v.clamp(0.0, 1.0) : 0;

ZoneReading electricityZone({
  required EnergyMonthlySummary? facSummary,
  required double? kvhKwh,
  required UtilityDailyDashboardResponse? daily,
  required UtilityDailyDashboardResponse? prevDaily,
  required String month,
}) {
  final grid = dailyGridValues(daily);
  final value =
      facSummary?.value ??
      (grid.isEmpty ? null : grid.fold<double>(0, (s, p) => s + p.value));

  final cmp = sameDaysComparison(
    current: grid,
    previous: dailyGridValues(prevDaily),
    month: month,
    sum: true,
  );
  final pct = cmp?.percent;

  final spark = [
    for (final p
        in (daily?.electricity ?? const <UtilityDailyElectricityPoint>[]))
      if (p.displayGridKwh > 0) p.displayGridKwh,
  ];

  final share = value == null || kvhKwh == null || kvhKwh <= 0
      ? 0.0
      : value / kvhKwh;

  final usd = facSummary?.usdCost;

  return ZoneReading(
    value: value,
    unit: UtilityKind.elec.unit,
    secondary: usd == null ? null : '${formatNumber(usd)} USD',
    cost: usd,
    delta: pct,
    deltaLabel: pct == null ? null : '${_signed(pct, 1)}%',
    spark: spark.length > 14 ? spark.sublist(spark.length - 14) : spark,
    status: value == null ? ZoneStatus.noData : ZoneStatus.normal,
    intensity: _clamp01(share),
  );
}

/// [facId]: nguong rieng cua fac (BE); null / khong co -> nguong KVH.
ZoneReading waterZone(List<TrendPoint>? series, {String? facId}) {
  if (series == null || series.isEmpty) {
    return const ZoneReading(
      value: null,
      unit: '°C',
      deltaLabel: null,
      delta: null,
      spark: [],
      status: ZoneStatus.noData,
      intensity: 0,
    );
  }

  final now = series.last.y;
  final diff = now - series.first.y;
  final limit = UtilityLimits.primary(UtilityKind.water, facId)!;
  final near = now >= limit - UtilityLimits.waterNearBandOf(facId);

  return ZoneReading(
    value: now,
    unit: UtilityKind.water.unit,
    delta: diff,
    deltaLabel: '${_signed(diff, 1)} °C / 1h',
    spark: [for (final p in series) p.y],
    status: near ? ZoneStatus.nearLimit : ZoneStatus.normal,
    // Thang intensity 4 °C ngay duoi nguong cua fac.
    intensity: _clamp01(
      (now -
              (limit -
                  (UtilityLimits.waterIntensityHigh -
                      UtilityLimits.waterIntensityLow))) /
          (UtilityLimits.waterIntensityHigh - UtilityLimits.waterIntensityLow),
    ),
  );
}

/// TODO(api): minute-dashboard chua chac co ap suat khi theo tung fac (ten
/// "Fac_X - ..."). Khong co -> hien "—" / No data.
/// [window]: khoang cua series de ghi nhan delta ('1h' minute, 'today' hourly).
/// [facId]: nguong rieng cua fac (BE); vuot low / high -> nearLimit.
ZoneReading airZone(
  List<TrendPoint>? series, {
  String window = '1h',
  String? facId,
}) {
  if (series == null || series.isEmpty) {
    return const ZoneReading(
      value: null,
      unit: 'kg/cm²',
      deltaLabel: null,
      delta: null,
      spark: [],
      status: ZoneStatus.noData,
      intensity: 0.15,
    );
  }

  final now = series.last.y;
  final diff = now - series.first.y;

  final bounds = UtilityLimits.bounds(UtilityKind.air, facId);
  final breach = bounds.breached(now) || bounds.near(now);

  return ZoneReading(
    value: now,
    unit: UtilityKind.air.unit,
    delta: diff,
    deltaLabel: '${_signed(diff, 2)} / $window',
    spark: [for (final p in series) p.y],
    status: breach ? ZoneStatus.nearLimit : ZoneStatus.normal,
    intensity: 0.15,
  );
}

String _signed(double v, int digits) =>
    '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(digits)}';

// ============================================================
// SIGNAL HEALTH PER FACTORY
// ============================================================

/// NG register theo fac tu ma tran signal health (truong `fac`,
/// `ngRegisters`). Null khi khong dong nao khop fac (API khong co).
Map<FactoryId, int>? ngRegistersByFactory(List<Map<String, dynamic>> rows) {
  final result = <FactoryId, int>{};
  for (final row in rows) {
    final fac = FactoryId.tryParse(row['fac']?.toString());
    if (fac == null) continue;
    final ng = row['ngRegisters'];
    final count = ng is num ? ng.toInt() : int.tryParse('${ng ?? ''}') ?? 0;
    result[fac] = (result[fac] ?? 0) + count;
  }
  return result.isEmpty ? null : result;
}

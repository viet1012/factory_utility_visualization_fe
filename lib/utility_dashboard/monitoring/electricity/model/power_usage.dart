/// GET /api/utility/power-usage. kWh = grid kWh + solar kWh, USD / rate la
/// USD/kWh. changePct null khi ky truoc bang 0.
library;

import '../../../shared/json/json_read.dart';

enum PowerPeriod {
  day('day', 'Day'),
  week('week', 'Week'),
  month('month', 'Month');

  const PowerPeriod(this.query, this.label);

  final String query;
  final String label;
}

enum PowerUnit {
  kwh('kWh'),
  usd('USD');

  const PowerUnit(this.label);

  final String label;
}

int _toInt(Object? value) => jsonInt(value) ?? 0;

List<T> _toList<T>(Object? value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => parse(Map<String, dynamic>.from(item)))
      .toList(growable: false);
}

class PowerUsageTotal {
  final double? kwh;
  final double? prevKwh;
  final double? changePct;

  /// null khi supplyMix rong (bang gia / ty gia chua dung duoc).
  final double? usd;
  final double? blendedRate;

  /// Co gio khong co bang gia -> USD chi mot phan.
  final bool priceMissing;

  const PowerUsageTotal({
    this.kwh,
    this.prevKwh,
    this.changePct,
    this.usd,
    this.blendedRate,
    this.priceMissing = false,
  });

  /// [priceMissing]: co cap response (BE co the dat o `total` hoac ngoai).
  factory PowerUsageTotal.fromJson(
    Map<String, dynamic> json, {
    bool priceMissing = false,
  }) {
    return PowerUsageTotal(
      kwh: jsonDouble(json['kwh']),
      prevKwh: jsonDouble(json['prevKwh']),
      changePct: jsonDouble(json['changePct']),
      usd: jsonDouble(json['usd']),
      blendedRate: jsonDouble(json['blendedRate']),
      priceMissing: priceMissing || json['priceMissing'] == true,
    );
  }
}

/// Chi co khi period = day | month.
class PowerUsageForecast {
  final double? monthToDateKwh;
  final double? projectedKwh;
  final int dayOfMonth;
  final int daysInMonth;
  final double? changePctVsPrevMonth;

  const PowerUsageForecast({
    this.monthToDateKwh,
    this.projectedKwh,
    required this.dayOfMonth,
    required this.daysInMonth,
    this.changePctVsPrevMonth,
  });

  factory PowerUsageForecast.fromJson(Map<String, dynamic> json) {
    return PowerUsageForecast(
      monthToDateKwh: jsonDouble(json['monthToDateKwh']),
      projectedKwh: jsonDouble(json['projectedKwh']),
      dayOfMonth: _toInt(json['dayOfMonth']),
      daysInMonth: _toInt(json['daysInMonth']),
      changePctVsPrevMonth: jsonDouble(json['changePctVsPrevMonth']),
    );
  }
}

class PowerFactoryUsage {
  final String facId;
  final double? kwh;
  final double? prevKwh;
  final double? sharePct;
  final double? changePct;

  const PowerFactoryUsage({
    required this.facId,
    this.kwh,
    this.prevKwh,
    this.sharePct,
    this.changePct,
  });

  factory PowerFactoryUsage.fromJson(Map<String, dynamic> json) {
    return PowerFactoryUsage(
      facId: jsonText(json['facId']),
      kwh: jsonDouble(json['kwh']),
      prevKwh: jsonDouble(json['prevKwh']),
      sharePct: jsonDouble(json['sharePct']),
      changePct: jsonDouble(json['changePct']),
    );
  }
}

class PowerPurposeMeter {
  final String boxDeviceId;
  final String label;

  /// Cost center (PRESS / GUIDE / MOLD / Common ...) theo sheet ElectricBoxUse.
  final String? costCenter;
  final double? kwh;
  final double? prevKwh;
  final double? changePct;

  /// kWh kỳ này theo giờ trong ngày 0..23 của meter này (BE mới; rỗng nếu BE cũ).
  final List<double?> hourOfDay;

  const PowerPurposeMeter({
    required this.boxDeviceId,
    required this.label,
    this.costCenter,
    this.kwh,
    this.prevKwh,
    this.changePct,
    this.hourOfDay = const [],
  });

  factory PowerPurposeMeter.fromJson(Map<String, dynamic> json) {
    final cc = json['costCenter']?.toString().trim();
    return PowerPurposeMeter(
      boxDeviceId: jsonText(json['boxDeviceId']),
      label: jsonText(json['label']),
      costCenter: cc == null || cc.isEmpty ? null : cc,
      kwh: jsonDouble(json['kwh']),
      prevKwh: jsonDouble(json['prevKwh']),
      changePct: jsonDouble(json['changePct']),
      hourOfDay: _doubles(json['hourOfDay']),
    );
  }
}

/// Mot fac trong mot purpose (vd Compressed air cua Fac_B) va cac meter cua no.
class PowerPurposeFactory {
  final String facId;
  final double? kwh;
  final double? prevKwh;
  final double? changePct;
  final List<PowerPurposeMeter> meters;

  /// kWh kỳ này theo giờ trong ngày 0..23 (BE mới; rỗng nếu BE cũ).
  final List<double?> hourOfDay;

  /// kWh kỳ này theo khung giá của fac này; null nếu BE cũ.
  final PowerBandKwh? bands;

  const PowerPurposeFactory({
    required this.facId,
    this.kwh,
    this.prevKwh,
    this.changePct,
    this.meters = const [],
    this.hourOfDay = const [],
    this.bands,
  });

  factory PowerPurposeFactory.fromJson(Map<String, dynamic> json) {
    return PowerPurposeFactory(
      facId: jsonText(json['facId']),
      kwh: jsonDouble(json['kwh']),
      prevKwh: jsonDouble(json['prevKwh']),
      changePct: jsonDouble(json['changePct']),
      meters: _toList(json['meters'], PowerPurposeMeter.fromJson),
      hourOfDay: _doubles(json['hourOfDay']),
      bands: _bands(json['bands']),
    );
  }
}

class PowerPurposeUsage {
  final String code;
  final String name;
  final String? description;
  final double? kwh;
  final double? prevKwh;
  final double? changePct;

  /// % dien luoi cua ky (BE); null neu BE cu.
  final double? sharePct;
  final List<double?> last7;

  /// Cay fac -> meter cua nhom (BE phan loai theo sheet ElectricBoxUse).
  final List<PowerPurposeFactory> byFactory;

  /// kWh kỳ này theo giờ trong ngày 0..23 (cộng mọi ngày của kỳ).
  final List<double?> hourOfDay;

  /// kWh kỳ này theo khung giá (giờ đã có bảng giá); null nếu BE cũ.
  final PowerBandKwh? bands;

  const PowerPurposeUsage({
    required this.code,
    required this.name,
    this.description,
    this.kwh,
    this.prevKwh,
    this.changePct,
    this.sharePct,
    this.last7 = const [],
    this.byFactory = const [],
    this.hourOfDay = const [],
    this.bands,
  });

  factory PowerPurposeUsage.fromJson(Map<String, dynamic> json) {
    final last7 = json['last7'];
    return PowerPurposeUsage(
      code: jsonText(json['code']),
      name: jsonText(json['name']),
      description: json['description']?.toString(),
      kwh: jsonDouble(json['kwh']),
      prevKwh: jsonDouble(json['prevKwh']),
      changePct: jsonDouble(json['changePct']),
      sharePct: jsonDouble(json['sharePct']),
      last7: last7 is List
          ? last7.map(jsonDouble).toList(growable: false)
          : const [],
      byFactory: _toList(json['byFactory'], PowerPurposeFactory.fromJson),
      hourOfDay: _doubles(json['hourOfDay']),
      bands: _bands(json['bands']),
    );
  }
}

/// 1 khung giờ giá: band NORMAL / HIGH_PEAK / LOW_PEAK, from / to "HH:mm"
/// (to < from = qua nửa đêm).
class PowerTouWindow {
  final String band;
  final String from;
  final String to;

  const PowerTouWindow({
    required this.band,
    required this.from,
    required this.to,
  });

  factory PowerTouWindow.fromJson(Map<String, dynamic> json) => PowerTouWindow(
    band: jsonText(json['band']).toUpperCase(),
    from: jsonText(json['from']),
    to: jsonText(json['to']),
  );

  String get text => '$from–$to';
}

class PowerBandKwh {
  final double? normal;
  final double? highPeak;
  final double? lowPeak;

  /// Phần solar của tải (BE trừ solar của fac theo từng giờ trước khi chia
  /// khung -> normal/high/low = điện lưới, cùng cách Bill period).
  final double? solar;

  const PowerBandKwh({this.normal, this.highPeak, this.lowPeak, this.solar});

  /// Điện lưới (3 khung giá).
  double get grid => (normal ?? 0) + (highPeak ?? 0) + (lowPeak ?? 0);

  /// Tổng tải = lưới + solar.
  double get total => grid + (solar ?? 0);

  factory PowerBandKwh.fromJson(Map<String, dynamic> json) => PowerBandKwh(
    normal: jsonDouble(json['normal']),
    highPeak: jsonDouble(json['highPeak']),
    lowPeak: jsonDouble(json['lowPeak']),
    solar: jsonDouble(json['solar']),
  );
}

PowerBandKwh? _bands(Object? value) => value is Map
    ? PowerBandKwh.fromJson(Map<String, dynamic>.from(value))
    : null;

List<double?> _doubles(Object? value) =>
    value is List ? value.map(jsonDouble).toList(growable: false) : const [];

/// unpriced = grid kWh cua gio khong co version gia (backend band 'UNPRICED',
/// rate / usd null); unknown = band khac chua biet (khong crash, hien ten goc).
enum PowerSupplyBandType { highPeak, normal, lowPeak, solar, unpriced, unknown }

class PowerSupplyBand {
  final String band;
  final double? kwh;
  final double? sharePct;
  final double? rate;
  final double? usd;

  const PowerSupplyBand({
    required this.band,
    this.kwh,
    this.sharePct,
    this.rate,
    this.usd,
  });

  PowerSupplyBandType get type => switch (band.trim().toUpperCase()) {
    'HIGH_PEAK' => PowerSupplyBandType.highPeak,
    'NORMAL' => PowerSupplyBandType.normal,
    'LOW_PEAK' => PowerSupplyBandType.lowPeak,
    'SOLAR' => PowerSupplyBandType.solar,
    'UNPRICED' => PowerSupplyBandType.unpriced,
    _ => PowerSupplyBandType.unknown,
  };

  String get label => switch (type) {
    PowerSupplyBandType.highPeak => 'High-peak',
    PowerSupplyBandType.normal => 'Normal',
    PowerSupplyBandType.lowPeak => 'Low-peak',
    PowerSupplyBandType.solar => 'Solar',
    PowerSupplyBandType.unpriced => 'Unpriced',
    PowerSupplyBandType.unknown => band.trim().isEmpty ? 'Unknown' : band,
  };

  factory PowerSupplyBand.fromJson(Map<String, dynamic> json) {
    return PowerSupplyBand(
      band: jsonText(json['band']),
      kwh: jsonDouble(json['kwh']),
      sharePct: jsonDouble(json['sharePct']),
      rate: jsonDouble(json['rate']),
      usd: jsonDouble(json['usd']),
    );
  }
}

class PowerDayTotal {
  /// yyyy-MM-dd
  final String date;
  final double? kwh;

  const PowerDayTotal({required this.date, this.kwh});

  factory PowerDayTotal.fromJson(Map<String, dynamic> json) {
    return PowerDayTotal(
      date: jsonText(json['date']),
      kwh: jsonDouble(json['kwh']),
    );
  }
}

class PowerUsageResponse {
  final String period;

  /// ISO-8601 kem offset nha may (+07:00).
  final String from;
  final String to;
  final String prevFrom;
  final String prevTo;
  final PowerUsageTotal total;
  final PowerUsageForecast? forecast;
  final List<PowerFactoryUsage> byFactory;
  final List<PowerPurposeUsage> byPurpose;
  final bool purposeConfigured;
  final List<PowerSupplyBand> supplyMix;
  final List<PowerDayTotal> last7Total;

  /// Khung giá của từng giờ 0..23 (NORMAL / HIGH_PEAK / LOW_PEAK); rỗng
  /// khi chưa có bảng giá.
  final List<String> hourBands;

  /// Khung giờ chính xác (đến phút) của Thứ 2–7 / Chủ nhật; rỗng khi
  /// chưa có bảng giá hoặc BE cũ.
  final List<PowerTouWindow> touWindows;
  final List<PowerTouWindow> touWindowsSunday;

  const PowerUsageResponse({
    required this.period,
    required this.from,
    required this.to,
    required this.prevFrom,
    required this.prevTo,
    required this.total,
    this.forecast,
    this.byFactory = const [],
    this.byPurpose = const [],
    this.purposeConfigured = false,
    this.supplyMix = const [],
    this.last7Total = const [],
    this.hourBands = const [],
    this.touWindows = const [],
    this.touWindowsSunday = const [],
  });

  factory PowerUsageResponse.fromJson(Map<String, dynamic> json) {
    final total = json['total'];
    final forecast = json['forecast'];
    final priceMissing = json['priceMissing'] == true;
    return PowerUsageResponse(
      period: jsonText(json['period']),
      from: jsonText(json['from']),
      to: jsonText(json['to']),
      prevFrom: jsonText(json['prevFrom']),
      prevTo: jsonText(json['prevTo']),
      total: total is Map
          ? PowerUsageTotal.fromJson(
              Map<String, dynamic>.from(total),
              priceMissing: priceMissing,
            )
          : PowerUsageTotal(priceMissing: priceMissing),
      forecast: forecast is Map
          ? PowerUsageForecast.fromJson(Map<String, dynamic>.from(forecast))
          : null,
      byFactory: _toList(json['byFactory'], PowerFactoryUsage.fromJson),
      byPurpose: _toList(json['byPurpose'], PowerPurposeUsage.fromJson),
      purposeConfigured: json['purposeConfigured'] == true,
      supplyMix: _toList(json['supplyMix'], PowerSupplyBand.fromJson),
      last7Total: _toList(json['last7Total'], PowerDayTotal.fromJson),
      hourBands: [
        if (json['hourBands'] case final List list)
          for (final b in list) jsonText(b).toUpperCase(),
      ],
      touWindows: _toList(json['touWindows'], PowerTouWindow.fromJson),
      touWindowsSunday: _toList(
        json['touWindowsSunday'],
        PowerTouWindow.fromJson,
      ),
    );
  }

  PowerSupplyBand? get solarBand {
    for (final band in supplyMix) {
      if (band.type == PowerSupplyBandType.solar) return band;
    }
    return null;
  }
}

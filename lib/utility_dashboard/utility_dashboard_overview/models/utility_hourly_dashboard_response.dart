class HourlyEnergyPoint {
  final int scaleHour;

  final double? today;
  final double? yesterday;

  /// null khi gio do khong co bang gia.
  final double? todayUsd;
  final double? yesterdayUsd;

  /// Co gio khong co bang gia -> USD chi mot phan. Lay tu diem hoac tu
  /// `priceMissing` cap response.
  final bool priceMissing;

  const HourlyEnergyPoint({
    required this.scaleHour,
    required this.today,
    required this.yesterday,
    required this.todayUsd,
    required this.yesterdayUsd,
    this.priceMissing = false,
  });

  factory HourlyEnergyPoint.fromJson(
    Map<String, dynamic> json, {
    bool priceMissing = false,
  }) {
    double? toDouble(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toDouble();

      return double.tryParse(value.toString());
    }

    int toInt(dynamic value) {
      if (value is num) return value.toInt();

      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    return HourlyEnergyPoint(
      scaleHour: toInt(json['scaleHour']),
      today: toDouble(json['today']),
      yesterday: toDouble(json['yesterday']),
      todayUsd: toDouble(json['todayUsd']),
      yesterdayUsd: toDouble(json['yesterdayUsd']),
      priceMissing: priceMissing || json['priceMissing'] == true,
    );
  }
}

class HourlySensorPoint {
  final int scaleHour;

  final double? today;
  final double? yesterday;

  const HourlySensorPoint({
    required this.scaleHour,
    required this.today,
    required this.yesterday,
  });

  factory HourlySensorPoint.fromJson(Map<String, dynamic> json) {
    double? toDouble(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toDouble();

      return double.tryParse(value.toString());
    }

    int toInt(dynamic value) {
      if (value is num) return value.toInt();

      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    return HourlySensorPoint(
      scaleHour: toInt(json['scaleHour']),
      today: toDouble(json['today']),
      yesterday: toDouble(json['yesterday']),
    );
  }
}

/// Khung gio dien (TOU) theo F2_Utility_Cost_Master.
enum TouBand {
  normal('Normal'),
  highPeak('Peak'),
  lowPeak('Off-peak');

  final String label;

  const TouBand(this.label);

  static TouBand? tryParse(dynamic raw) => switch (raw?.toString().toUpperCase()) {
    'NORMAL' => TouBand.normal,
    'HIGH_PEAK' => TouBand.highPeak,
    'LOW_PEAK' => TouBand.lowPeak,
    _ => null,
  };
}

/// Khung gio cua 1 gio HOM NAY. [fraction] < 1: gio chuyen khung
/// (vd 09:00-10:00 khi cao diem bat dau 09:30).
class HourlyTouBand {
  final int scaleHour;
  final TouBand band;
  final double fraction;

  const HourlyTouBand({required this.scaleHour, required this.band, required this.fraction});

  static HourlyTouBand? tryParse(Map<String, dynamic> json) {
    final band = TouBand.tryParse(json['band']);
    final hour = json['scaleHour'];
    if (band == null || hour is! num || hour < 0 || hour > 23) return null;
    final f = json['fraction'];
    return HourlyTouBand(
      scaleHour: hour.toInt(),
      band: band,
      fraction: f is num ? f.toDouble() : 1,
    );
  }
}

class UtilityHourlyDashboardResponse {
  final List<HourlyEnergyPoint> electricity;
  final List<HourlySensorPoint> water;
  final List<HourlySensorPoint> air;

  /// Khung gio 24h hom nay; rong khi BE cu / hom nay khong co bang gia.
  final List<HourlyTouBand> touBands;

  const UtilityHourlyDashboardResponse({
    required this.electricity,
    required this.water,
    required this.air,
    this.touBands = const [],
  });

  factory UtilityHourlyDashboardResponse.fromJson(Map<String, dynamic> json) {
    final priceMissing = json['priceMissing'] == true;

    List<HourlyEnergyPoint> parseEnergy(dynamic raw) {
      if (raw is! List) return const [];

      final result =
          raw
              .whereType<Map>()
              .map(
                (item) => HourlyEnergyPoint.fromJson(
                  Map<String, dynamic>.from(item),
                  priceMissing: priceMissing,
                ),
              )
              .where((item) => item.scaleHour >= 0 && item.scaleHour <= 23)
              .toList()
            ..sort((a, b) => a.scaleHour.compareTo(b.scaleHour));

      return List<HourlyEnergyPoint>.unmodifiable(result);
    }

    List<HourlySensorPoint> parseSensor(dynamic raw) {
      if (raw is! List) return const [];

      final result =
          raw
              .whereType<Map>()
              .map(
                (item) =>
                    HourlySensorPoint.fromJson(Map<String, dynamic>.from(item)),
              )
              .where((item) => item.scaleHour >= 0 && item.scaleHour <= 23)
              .toList()
            ..sort((a, b) => a.scaleHour.compareTo(b.scaleHour));

      return List<HourlySensorPoint>.unmodifiable(result);
    }

    return UtilityHourlyDashboardResponse(
      electricity: parseEnergy(json['electricity']),
      water: parseSensor(json['water']),
      air: parseSensor(json['air']),
      touBands: List<HourlyTouBand>.unmodifiable([
        if (json['touBands'] case final List raw)
          for (final item in raw.whereType<Map>())
            ?HourlyTouBand.tryParse(Map<String, dynamic>.from(item)),
      ]),
    );
  }
}

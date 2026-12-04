import '../../../shared/json/json_read.dart';

/// GET /api/utility/electric-consumption/fy-monthly: kWh theo nhom su dung x
/// ky hoa don cua nam tai chinh (Apr .. Mar), bo cuc bang bao cao
/// "Electric saving PJ".
class FyMonthly {
  final int fy;

  /// "FY26".
  final String label;
  final List<FyMonth> months;
  final List<FyRow> rows;

  const FyMonthly({
    required this.fy,
    required this.label,
    required this.months,
    required this.rows,
  });

  factory FyMonthly.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> list(dynamic raw) => raw is List
        ? [for (final e in raw.whereType<Map>()) Map<String, dynamic>.from(e)]
        : const [];

    return FyMonthly(
      fy: (json['fy'] as num?)?.toInt() ?? 0,
      label: jsonText(json['label']),
      months: List.unmodifiable(list(json['months']).map(FyMonth.fromJson)),
      rows: List.unmodifiable(list(json['rows']).map(FyRow.fromJson)),
    );
  }
}

enum FyMonthStatus { complete, running, future }

class FyMonth {
  /// 'yyyy-MM' = thang ky hoa don ket thuc.
  final String month;

  /// "Apr".
  final String label;

  /// yyyy-MM-dd (from: tinh tu, to: khong tinh).
  final String from;
  final String to;
  final FyMonthStatus status;

  const FyMonth({
    required this.month,
    required this.label,
    required this.from,
    required this.to,
    required this.status,
  });

  factory FyMonth.fromJson(Map<String, dynamic> json) => FyMonth(
    month: jsonText(json['month']),
    label: jsonText(json['label']),
    from: jsonText(json['from']),
    to: jsonText(json['to']),
    status: switch (jsonText(json['status']).toUpperCase()) {
      'COMPLETE' => FyMonthStatus.complete,
      'RUNNING' => FyMonthStatus.running,
      _ => FyMonthStatus.future,
    },
  );
}

class FyRow {
  /// AIR_COND, LIGHT, OTHER, INFRA, MACHINE, SOLAR, TOTAL.
  final String code;
  final String name;

  /// Dong tong (Total Infra, Total KVH).
  final bool total;

  /// 1 gia tri / thang; null = khong co du lieu.
  final List<double?> kwh;

  /// Trung binh cac ky da chot.
  final double? avgKwh;

  const FyRow({
    required this.code,
    required this.name,
    required this.total,
    required this.kwh,
    required this.avgKwh,
  });

  factory FyRow.fromJson(Map<String, dynamic> json) {
    final raw = json['kwh'];
    return FyRow(
      code: jsonText(json['code']),
      name: jsonText(json['name']),
      total: json['total'] == true,
      kwh: raw is List ? List.unmodifiable(raw.map(jsonDouble)) : const [],
      avgKwh: jsonDouble(json['avgKwh']),
    );
  }
}

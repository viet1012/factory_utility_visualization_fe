import '../../../shared/json/json_read.dart';

class UtilityPeriodDashboard {
  final DateTime fromDate;
  final DateTime toDate;

  final String unit;

  final double total;
  final double changePercent;

  final List<UtilityPeriodTrend> trend;

  final List<UtilityPeriodBox> byBox;

  final List<String> columns;

  final List<UtilityPeriodBoxTrend> boxTrend;

  final List<double> columnTotals;

  final double grandTotal;

  /// Điện: 'OFFICIAL' = total / trend là điện lưới chính thức (cùng số
  /// Overview); 'MEASURED' = tổng đo theo panel (nước / khí, BE cũ).
  final String totalSource;

  /// Điện: tổng kWh đo theo panel (cơ sở By panel / heatmap); null nếu
  /// không áp dụng.
  final double? panelTotal;

  bool get isOfficial => totalSource.toUpperCase() == 'OFFICIAL';

  const UtilityPeriodDashboard({
    required this.fromDate,
    required this.toDate,
    required this.unit,
    required this.total,
    required this.changePercent,
    required this.trend,
    required this.byBox,
    required this.columns,
    required this.boxTrend,
    required this.columnTotals,
    required this.grandTotal,
    this.totalSource = 'MEASURED',
    this.panelTotal,
  });

  factory UtilityPeriodDashboard.fromJson(Map<String, dynamic> json) {
    return UtilityPeriodDashboard(
      fromDate: DateTime.parse(json['fromDate'].toString()),

      toDate: DateTime.parse(json['toDate'].toString()),

      unit: json['unit']?.toString() ?? '',

      total: _toDouble(json['total']),

      changePercent: _toDouble(json['changePercent']),

      trend: (json['trend'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => UtilityPeriodTrend.fromJson(Map<String, dynamic>.from(e)))
          .toList(),

      byBox: (json['byBox'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => UtilityPeriodBox.fromJson(Map<String, dynamic>.from(e)))
          .toList(),

      columns: (json['columns'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),

      boxTrend: (json['boxTrend'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) => UtilityPeriodBoxTrend.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),

      columnTotals: (json['columnTotals'] as List? ?? const [])
          .map(_toDouble)
          .toList(),

      grandTotal: _toDouble(json['grandTotal']),

      totalSource: json['totalSource']?.toString() ?? 'MEASURED',

      panelTotal: jsonDouble(json['panelTotal']),
    );
  }

  static double _toDouble(dynamic value) => jsonDouble(value) ?? 0;
}

class UtilityPeriodTrend {
  final DateTime date;
  final double value;

  const UtilityPeriodTrend({required this.date, required this.value});

  factory UtilityPeriodTrend.fromJson(Map<String, dynamic> json) {
    return UtilityPeriodTrend(
      date: DateTime.parse(json['date'].toString()),

      value: UtilityPeriodDashboard._toDouble(json['value']),
    );
  }
}

class UtilityPeriodBox {
  final String boxId;

  final double total;

  const UtilityPeriodBox({required this.boxId, required this.total});

  factory UtilityPeriodBox.fromJson(Map<String, dynamic> json) {
    return UtilityPeriodBox(
      boxId: json['boxId']?.toString() ?? '',

      total: UtilityPeriodDashboard._toDouble(json['total']),
    );
  }
}

class UtilityPeriodBoxTrend {
  final String boxId;

  final List<double> values;

  final double total;

  const UtilityPeriodBoxTrend({
    required this.boxId,
    required this.values,
    required this.total,
  });

  factory UtilityPeriodBoxTrend.fromJson(Map<String, dynamic> json) {
    return UtilityPeriodBoxTrend(
      boxId: json['boxId']?.toString() ?? '',

      values: (json['values'] as List? ?? const [])
          .map(UtilityPeriodDashboard._toDouble)
          .toList(),

      total: UtilityPeriodDashboard._toDouble(json['total']),
    );
  }
}

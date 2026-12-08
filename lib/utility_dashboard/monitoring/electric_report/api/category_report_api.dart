import 'package:dio/dio.dart';

import '../../../shared/json/json_read.dart';

/// GET /api/utility/power-usage/category-report: kWh điện lưới / USD theo
/// hạng mục sử dụng (sheet ElectricBoxUse) trong [from, to].
class CategoryReport {
  final String from;
  final String to;
  final String dataUntil;
  final int days;
  final int daysWithData;
  final double? kwh;
  final double? usd;
  final double? avgDayKwh;
  final double? avgDayUsd;
  final bool configured;
  final bool priceMissing;
  final List<CategoryUsage> categories;

  const CategoryReport({
    required this.from,
    required this.to,
    required this.dataUntil,
    required this.days,
    required this.daysWithData,
    this.kwh,
    this.usd,
    this.avgDayKwh,
    this.avgDayUsd,
    required this.configured,
    required this.priceMissing,
    required this.categories,
  });

  factory CategoryReport.fromJson(Map<String, dynamic> json) {
    final list = json['categories'];
    return CategoryReport(
      from: jsonText(json['from']),
      to: jsonText(json['to']),
      dataUntil: jsonText(json['dataUntil']),
      days: jsonInt(json['days']) ?? 0,
      daysWithData: jsonInt(json['daysWithData']) ?? 0,
      kwh: jsonDouble(json['kwh']),
      usd: jsonDouble(json['usd']),
      avgDayKwh: jsonDouble(json['avgDayKwh']),
      avgDayUsd: jsonDouble(json['avgDayUsd']),
      configured: json['configured'] == true,
      priceMissing: json['priceMissing'] == true,
      categories: [
        if (list is List)
          for (final item in list.whereType<Map>())
            CategoryUsage.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }
}

class CategoryUsage {
  final String code;
  final String name;
  final double? kwh;
  final double? sharePct;
  final double? usd;
  final double? usdSharePct;
  final double? avgDayKwh;
  final double? avgDayUsd;
  final int meters;

  const CategoryUsage({
    required this.code,
    required this.name,
    this.kwh,
    this.sharePct,
    this.usd,
    this.usdSharePct,
    this.avgDayKwh,
    this.avgDayUsd,
    this.meters = 0,
  });

  factory CategoryUsage.fromJson(Map<String, dynamic> json) => CategoryUsage(
    code: jsonText(json['code']),
    name: jsonText(json['name']),
    kwh: jsonDouble(json['kwh']),
    sharePct: jsonDouble(json['sharePct']),
    usd: jsonDouble(json['usd']),
    usdSharePct: jsonDouble(json['usdSharePct']),
    avgDayKwh: jsonDouble(json['avgDayKwh']),
    avgDayUsd: jsonDouble(json['avgDayUsd']),
    meters: jsonInt(json['meters']) ?? 0,
  );
}

class CategoryReportApi {
  final Dio _dio;

  CategoryReportApi({required Dio dio}) : _dio = dio;

  /// [from] / [to]: yyyy-MM-dd, [to] tính cả ngày.
  Future<CategoryReport> fetch({
    required String from,
    required String to,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/utility/power-usage/category-report',
        queryParameters: {'from': from, 'to': to},
        cancelToken: cancelToken,
        options: Options(receiveTimeout: const Duration(seconds: 90)),
      );
      final data = response.data;
      if (data is! Map) {
        throw const FormatException('Unexpected category report response');
      }
      return CategoryReport.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        throw FormatException(data['message'].toString());
      }
      rethrow;
    }
  }
}

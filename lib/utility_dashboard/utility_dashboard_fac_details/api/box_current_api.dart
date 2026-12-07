import 'package:dio/dio.dart';

import '../models/box_current_info.dart';

class BoxCurrentApi {
  BoxCurrentApi(this._dio);

  final Dio _dio;

  /// Key = box_id upper-case (same key as the map labels / panel ranks).
  Future<Map<String, BoxCurrentInfo>> getBoxCurrents(String facId) async {
    final response = await _dio.get<dynamic>(
      '/api/utility/box-current',
      queryParameters: {'facId': facId},
    );

    final data = response.data;

    if (data is! List) {
      throw const FormatException('Invalid box-current response');
    }

    final result = <String, BoxCurrentInfo>{};

    for (final item in data.whereType<Map>()) {
      final info = BoxCurrentInfo.fromJson(Map<String, dynamic>.from(item));

      if (info.boxId.isEmpty) continue;

      result[info.boxId.toUpperCase()] = info;
    }

    return result;
  }
}

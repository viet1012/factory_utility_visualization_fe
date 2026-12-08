import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../utility_api/dio_client.dart';
import '../../utility_dashboard_fac_details/api/box_current_api.dart';
import '../../utility_dashboard_fac_details/models/box_current_info.dart';

/// Màu nhãn điện áp: dịu, khác hẳn màu trạng thái (không đỏ/cam).
const kVolt200Color = Color(0xFF7DD3FC); // xanh băng nhạt
const kVolt380Color = Color(0xFFC4B5FD); // tím lavender nhạt

Color voltClassColor(int voltageV) =>
    voltageV >= 300 ? kVolt380Color : kVolt200Color;

/// Hồ sơ điện của tủ (F2_Utility_Box_Master: điện áp, dòng định mức).
///
/// Master tĩnh -> tải một lần cho mỗi fac, dùng chung cho chip lọc và các
/// thẻ chart. Lỗi API: bỏ cache để lần sau thử lại, UI vẫn chạy bình thường.
class BoxProfileStore extends ChangeNotifier {
  BoxProfileStore._();

  static final BoxProfileStore instance = BoxProfileStore._();

  final _api = BoxCurrentApi(DioClient.dio);
  final Map<String, Map<String, BoxCurrentInfo>> _byFac = {};
  final Set<String> _loading = {};

  void ensure(String fac) {
    if (fac.isEmpty || _byFac.containsKey(fac) || !_loading.add(fac)) return;

    _api
        .getBoxCurrents(fac)
        .then((data) {
          _byFac[fac] = data;
          notifyListeners();
        })
        .catchError((Object _) {})
        .whenComplete(() => _loading.remove(fac));
  }

  bool hasFac(String fac) => _byFac[fac]?.isNotEmpty ?? false;

  /// Tủ theo box id hoặc device id ("DB-03_MFM384" -> tủ "DB-03").
  BoxCurrentInfo? lookup(String fac, String label) {
    final boxes = _byFac[fac];
    if (boxes == null || boxes.isEmpty) return null;

    final key = label.trim().toUpperCase();
    final exact = boxes[key];
    if (exact != null) return exact;

    final cut = key.indexOf('_');
    return cut > 0 ? boxes[key.substring(0, cut)] : null;
  }
}

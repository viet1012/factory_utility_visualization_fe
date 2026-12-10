import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../utility_catalog/api/utility_latest_api.dart';
import '../../utility_catalog/models/latest_tree_response.dart';

/// Trạng thái data của một tủ / thiết bị theo lần ghi gần nhất.
enum FreshState { ok, late, noData }

@immutable
class DeviceFreshness {
  /// Lần ghi mới nhất (null = chưa từng có data).
  final DateTime? lastAt;

  /// Số thiết bị đang mất data / tổng thiết bị (với tủ; thiết bị = 1).
  final int down;
  final int total;

  const DeviceFreshness({
    required this.lastAt,
    required this.down,
    required this.total,
  });

  /// Quá lâu không có data -> lỗi (khớp khung 60 phút của tab Minutes).
  static const noDataAfter = Duration(minutes: 60);

  /// Trễ nhưng chưa mất hẳn -> cảnh báo.
  static const lateAfter = Duration(minutes: 15);

  static FreshState stateOf(DateTime? at, DateTime now) {
    if (at == null) return FreshState.noData;
    final age = now.difference(at);
    if (age >= noDataAfter) return FreshState.noData;
    if (age >= lateAfter) return FreshState.late;
    return FreshState.ok;
  }
}

/// Lần ghi gần nhất theo tủ / thiết bị, từ `/api/utility/latest`.
///
/// Tải theo fac, làm mới mỗi phút khi còn người nghe. Lỗi API: giữ số cũ,
/// UI không báo gì (không đoán là mất data).
class DeviceFreshnessStore extends ChangeNotifier {
  DeviceFreshnessStore._();

  static final DeviceFreshnessStore instance = DeviceFreshnessStore._();

  static const _refresh = Duration(seconds: 60);

  final _api = UtilityLatestApi();

  /// fac -> device id (HOA) -> lần ghi mới nhất.
  final Map<String, Map<String, DateTime?>> _devices = {};

  /// fac -> box id (HOA) -> device ids (HOA).
  final Map<String, Map<String, Set<String>>> _boxes = {};

  final Set<String> _loading = {};
  String? _activeFac;
  Timer? _timer;

  /// Theo dõi fac đang xem; tải ngay nếu chưa có.
  void watch(String fac) {
    if (fac.isEmpty) return;
    if (_activeFac != fac) {
      _activeFac = fac;
      _load(fac);
    }
    _timer ??= Timer.periodic(_refresh, (_) {
      final f = _activeFac;
      if (f != null && hasListeners) _load(f);
    });
  }

  void _load(String fac) {
    if (!_loading.add(fac)) return;

    _api
        .getLatestTree(facId: fac)
        .then((tree) {
          _index(fac, tree);
          notifyListeners();
        })
        .catchError((Object _) {})
        .whenComplete(() => _loading.remove(fac));
  }

  void _index(String fac, List<LatestFacilityDto> tree) {
    final devices = <String, DateTime?>{};
    final boxes = <String, Set<String>>{};

    for (final f in tree) {
      for (final c in f.categories) {
        for (final s in c.scadas) {
          for (final b in s.boxes) {
            final boxKey = b.boxId.trim().toUpperCase();
            for (final d in b.devices) {
              final key = d.boxDeviceId.trim().toUpperCase();
              if (key.isEmpty) continue;

              DateTime? last = devices[key];
              for (final sig in d.signals) {
                final at = sig.recordedAt;
                if (at != null && (last == null || at.isAfter(last))) {
                  last = at;
                }
              }
              devices[key] = last;
              if (boxKey.isNotEmpty) {
                (boxes[boxKey] ??= <String>{}).add(key);
              }
            }
          }
        }
      }
    }

    _devices[fac] = devices;
    _boxes[fac] = boxes;
  }

  bool hasFac(String fac) => _devices[fac]?.isNotEmpty ?? false;

  /// Trạng thái theo box id hoặc device id; null = không biết (không báo).
  DeviceFreshness? lookup(String fac, String label) {
    final devices = _devices[fac];
    if (devices == null) return null;

    final key = label.trim().toUpperCase();
    if (devices.containsKey(key)) {
      final at = devices[key];
      final down =
          DeviceFreshness.stateOf(at, DateTime.now()) == FreshState.noData
          ? 1
          : 0;
      return DeviceFreshness(lastAt: at, down: down, total: 1);
    }

    final ids = _boxes[fac]?[key];
    if (ids == null || ids.isEmpty) return null;

    final now = DateTime.now();
    DateTime? last;
    var down = 0;
    for (final id in ids) {
      final at = devices[id];
      if (DeviceFreshness.stateOf(at, now) == FreshState.noData) down++;
      if (at != null && (last == null || at.isAfter(last))) last = at;
    }
    return DeviceFreshness(lastAt: last, down: down, total: ids.length);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      _timer?.cancel();
      _timer = null;
      _activeFac = null; // lần mở lại sẽ tải mới
    }
  }
}

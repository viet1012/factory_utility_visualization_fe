import 'package:dio/dio.dart';

import '../../../utility_api/dio_client.dart';
import '../models/signal_health_history_models.dart';
import '../models/signal_health_incident_models.dart';

/// Read-only client for the hourly Signal Health history endpoint.
///
/// Kept separate from [SignalHealthApi] so the realtime matrix and the
/// historical query evolve independently, matching the existing one-file-per-
/// concern layout of this module.
class SignalHealthHistoryApi {
  SignalHealthHistoryApi();

  static const String _historyHourlyPath =
      '/api/utility/signal-health/history/hourly';

  Dio get _dio => DioClient.dio;

  /// Fetches hourly alert buckets for [filter].
  ///
  /// `from`/`to` are sent as ISO-8601 local wall-clock strings with no `Z` and
  /// no offset, matching the convention the other Utility endpoints already
  /// use. Optional facet filters are omitted entirely when null/blank so the
  /// backend applies its own "all" default rather than matching an empty
  /// string.
  Future<List<SignalHealthHistoryBucket>> getHourlyHistory(
    SignalHealthHistoryFilter filter,
  ) async {
    final query = <String, dynamic>{
      'from': _toIsoNoZone(filter.from),
      'to': _toIsoNoZone(filter.to),
    };

    void putText(String key, String? value) {
      final normalized = value?.trim();

      if (normalized != null &&
          normalized.isNotEmpty &&
          normalized.toUpperCase() != 'ALL') {
        query[key] = normalized;
      }
    }

    putText('fac', filter.fac);
    putText('cate', filter.cate);
    putText('scadaId', filter.scadaId);
    putText('boxDeviceId', filter.boxDeviceId);

    final response = await _dio.get<dynamic>(
      _historyHourlyPath,
      queryParameters: query,
    );

    return _parseBuckets(response.data);
  }

  static const String _incidentsPath =
      '/api/utility/signal-health/history/incidents';

  /// Khoảng thời gian lỗi theo box / thanh ghi trong [from, to) (tối đa 7 ngày).
  Future<List<SignalIncident>> getIncidents({
    required DateTime from,
    required DateTime to,
    String? fac,
    String? cate,
    String? scadaId,
    String? boxDeviceId,
    String? ruleType,
  }) async {
    final query = <String, dynamic>{
      'from': _toIsoNoZone(from),
      'to': _toIsoNoZone(to),
    };
    for (final (k, v) in [
      ('fac', fac),
      ('cate', cate),
      ('scadaId', scadaId),
      ('boxDeviceId', boxDeviceId),
      ('ruleType', ruleType),
    ]) {
      final t = v?.trim();
      if (t != null && t.isNotEmpty && t.toUpperCase() != 'ALL') query[k] = t;
    }

    final response = await _dio.get<dynamic>(
      _incidentsPath,
      queryParameters: query,
    );
    final list = _extractList(response.data);
    if (list == null) {
      throw const FormatException('Invalid signal health incidents response');
    }
    return List<SignalIncident>.unmodifiable([
      for (final item in list)
        if (item is Map)
          ?SignalIncident.tryFromJson(Map<String, dynamic>.from(item)),
    ]);
  }

  /// BE gioi han 7 ngay / lan goi: khoang dai hon (30d) duoc chia thanh cac
  /// doan <= 7 ngay goi song song, roi noi cac khoang loi cat ngang ranh gioi.
  Future<List<SignalIncident>> getIncidentsRange(
    SignalHealthHistoryFilter filter,
  ) async {
    const maxSpan = Duration(days: 7);
    final pieces = <(DateTime, DateTime)>[];
    var start = filter.from;
    while (start.isBefore(filter.to)) {
      final end = start.add(maxSpan).isBefore(filter.to)
          ? start.add(maxSpan)
          : filter.to;
      pieces.add((start, end));
      start = end;
    }

    final parts = await Future.wait([
      for (final (from, to) in pieces)
        getIncidents(
          from: from,
          to: to,
          fac: filter.fac,
          cate: filter.cate,
          scadaId: filter.scadaId,
          boxDeviceId: filter.boxDeviceId,
        ),
    ]);
    if (parts.length == 1) return parts.first;

    // noi khoang cung thanh ghi + cung loai loi, lien nhau qua ranh gioi
    final byKey = <String, List<SignalIncident>>{};
    for (final part in parts) {
      for (final i in part) {
        (byKey['${i.boxDeviceId}|${i.plcAddress}|${i.ruleType}|'
                    '${i.description}'] ??=
                [])
            .add(i);
      }
    }
    final out = <SignalIncident>[];
    for (final list in byKey.values) {
      list.sort((a, b) => a.startAt.compareTo(b.startAt));
      var cur = list.first;
      for (final next in list.skip(1)) {
        if (!next.startAt.isAfter(cur.endAt)) {
          cur = cur.extendTo(next);
        } else {
          out.add(cur.settle(filter.to));
          cur = next;
        }
      }
      out.add(cur.settle(filter.to));
    }
    return List.unmodifiable(out);
  }

  /// Accepts either a bare list of buckets or an envelope carrying them under
  /// a `data`/`buckets`/`items` key, so a backend envelope change does not
  /// break the panel.
  List<SignalHealthHistoryBucket> _parseBuckets(dynamic raw) {
    final list = _extractList(raw);

    if (list == null) {
      throw const FormatException('Invalid signal health history response');
    }

    final result = <SignalHealthHistoryBucket>[];

    for (final item in list) {
      if (item is! Map) continue;

      final bucket = SignalHealthHistoryBucket.tryFromJson(
        Map<String, dynamic>.from(item),
      );

      // Buckets without a usable bucketTime cannot be plotted, so drop them.
      if (bucket != null) result.add(bucket);
    }

    result.sort((a, b) => a.bucketTime.compareTo(b.bucketTime));

    return List<SignalHealthHistoryBucket>.unmodifiable(result);
  }

  List<dynamic>? _extractList(dynamic raw) {
    if (raw is List) return raw;

    if (raw is Map) {
      for (final key in const ['data', 'buckets', 'items', 'result']) {
        final value = raw[key];
        if (value is List) return value;
      }
    }

    return null;
  }

  /// Formats as `yyyy-MM-ddTHH:mm:ss` with no zone designator.
  String _toIsoNoZone(DateTime value) {
    final local = value.isUtc ? value.toLocal() : value;

    String two(int number) => number.toString().padLeft(2, '0');

    return '${local.year.toString().padLeft(4, '0')}-'
        '${two(local.month)}-'
        '${two(local.day)}T'
        '${two(local.hour)}:'
        '${two(local.minute)}:'
        '${two(local.second)}';
  }
}

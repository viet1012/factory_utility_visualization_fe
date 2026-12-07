import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../shared/network/request_retry.dart';
import '../../shared/state/list_snapshot.dart';
import '../../shared/state/safe_change_notifier.dart';
import '../api/utility_dashboard_overview_api.dart';
import '../models/utility_daily_dashboard_response.dart';
import '../models/utility_hourly_dashboard_response.dart';
import '../models/utility_minute_dashboard_response.dart';

enum SeriesKind { minute, hourly, daily }

/// Khoa cache: (loai, facId, thang yyyyMM - chi daily).
@immutable
class SeriesKey {
  final SeriesKind kind;
  final String facId;
  final String? month;

  const SeriesKey._(this.kind, this.facId, this.month);

  const SeriesKey.minute(String facId) : this._(SeriesKind.minute, facId, null);

  const SeriesKey.hourly(String facId) : this._(SeriesKind.hourly, facId, null);

  const SeriesKey.daily(String facId, String month)
    : this._(SeriesKind.daily, facId, month);

  @override
  bool operator ==(Object other) =>
      other is SeriesKey &&
      other.kind == kind &&
      other.facId == facId &&
      other.month == month;

  @override
  int get hashCode => Object.hash(kind, facId, month);

  @override
  String toString() => '${kind.name}:$facId${month == null ? '' : ':$month'}';
}

/// Cache nhieu key cho minute-dashboard / hourly-dashboard / energy-daily
/// (API cu, khong doi backend) phuc vu man MAIN: trend card + chip ban do +
/// KPI (?% cung so ngay thang truoc).
///
/// - Moi key: data / loi / lan tai; request cung key dung chung (dedupe).
/// - [require]: man MAIN khai bao bo key dang can; key moi duoc tai ngay
///   (neu dang active), key cu giu cache.
/// - [refreshWatched]: action cua polling (scope map) - chi tai lai key het
///   han theo TTL cua tung loai.
class OverviewSeriesStore extends ChangeNotifier with SafeChangeNotifier {
  OverviewSeriesStore(this.api);

  final UtilityDashboardOverviewApi api;

  static const Duration _minuteTtl = Duration(seconds: 45);
  static const Duration _hourlyTtl = Duration(minutes: 5);
  static const Duration _dailyCurrentTtl = Duration(minutes: 30);
  static const Duration _dailyPastTtl = Duration(hours: 6);
  static const Duration _realtimeTimeout = Duration(seconds: 15);

  final Map<SeriesKey, _Entry> _entries = {};
  Set<SeriesKey> _watched = const {};

  bool _active = false;
  bool _disposed = false;

  // ============================================================
  // READ
  // ============================================================

  UtilityMinuteDashboardResponse? minute(String facId) =>
      _entries[SeriesKey.minute(facId)]?.data
          as UtilityMinuteDashboardResponse?;

  UtilityHourlyDashboardResponse? hourly(String facId) =>
      _entries[SeriesKey.hourly(facId)]?.data
          as UtilityHourlyDashboardResponse?;

  UtilityDailyDashboardResponse? daily(String facId, String month) =>
      _entries[SeriesKey.daily(facId, month)]?.data
          as UtilityDailyDashboardResponse?;

  bool isLoading(SeriesKey key) => _entries[key]?.inFlight != null;

  Object? errorOf(SeriesKey key) => _entries[key]?.error;

  bool hasData(SeriesKey key) => _entries[key]?.data != null;

  /// Trang thai so sanh duoc cua [keys] (data / loi / dang tai). Dung voi
  /// `context.select` de widget chi rebuild khi CHINH cac key no ve doi,
  /// khong phai moi lan bat ky key nao trong store cap nhat.
  SeriesSnapshot snapshotOf(Iterable<SeriesKey> keys) => SeriesSnapshot([
    for (final key in keys) ...[
      _entries[key]?.data,
      _entries[key]?.error,
      _entries[key]?.inFlight != null,
    ],
  ]);

  /// Lan tai thanh cong gan nhat trong cac key dang xem ("Updated HH:mm").
  DateTime? get lastFetchedAt {
    DateTime? latest;
    for (final key in _watched) {
      final at = _entries[key]?.fetchedAt;
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    return latest;
  }

  // ============================================================
  // WATCH
  // ============================================================

  /// Bo key man MAIN dang can. Key moi duoc tai ngay khi [setActive].
  void require(Set<SeriesKey> keys) {
    if (_disposed) return;
    _watched = Set<SeriesKey>.unmodifiable(keys);
    if (_active) unawaited(_refreshKeys(_watched, swallowErrors: true));
  }

  /// MAP tab dang hien thi (polling van do PollingCoordinator quyet dinh).
  void setActive(bool active) {
    if (_disposed || _active == active) return;
    _active = active;
    if (active) unawaited(_refreshKeys(_watched, swallowErrors: true));
  }

  /// Action cua polling: tai lai key dang xem da het han. Chi nem loi cua
  /// key THAT SU vua goi API va loi trong luot nay (khong nem lai loi cu moi
  /// 50s), de PollingCoordinator khong tinh la lan chay thanh cong.
  Future<void> refreshWatched() => _refreshKeys(_watched, swallowErrors: false);

  Future<void> _refreshKeys(
    Set<SeriesKey> keys, {
    required bool swallowErrors,
  }) async {
    final list = keys.toList(growable: false);
    final roundStart = DateTime.now();
    await Future.wait(list.map(get));

    if (swallowErrors) return;

    final failed = [
      for (final key in list)
        if (_entries[key] case final e?
            when e.error != null &&
                e.lastAttemptAt != null &&
                !e.lastAttemptAt!.isBefore(roundStart))
          key,
    ];
    if (failed.isEmpty) return;

    throw StateError(
      'Overview series failed: ${failed.join(', ')} '
      '(${RequestRetry.describe(_entries[failed.first]!.error!)})',
    );
  }

  // ============================================================
  // GET
  // ============================================================

  Future<void> get(SeriesKey key, {bool force = false}) {
    if (_disposed) return Future<void>.value();

    final entry = _entries.putIfAbsent(key, _Entry.new);

    final inFlight = entry.inFlight;
    if (inFlight != null) return inFlight;
    if (!force && !entry.shouldFetch(_ttlOf(key))) return Future<void>.value();

    entry.lastAttemptAt = DateTime.now();
    final future = _fetch(key, entry);
    entry.inFlight = future;
    // Chi bao "dang tai" khi chua co so (UI hien skeleton). Da co so thi
    // isLoading khong doi gi tren UI -> khong rebuild ca Overview vo ich
    // moi lan poll (~50s).
    if (entry.data == null) safeNotify();
    return future;
  }

  Future<void> _fetch(SeriesKey key, _Entry entry) async {
    // Loi lap lai (van giu so cu): UI khong doi -> khong notify.
    final hadError = entry.error != null;
    var failed = false;
    try {
      final Object data = switch (key.kind) {
        SeriesKind.minute =>
          await api
              .getMinuteDashboard(facId: key.facId, minutes: 60)
              .timeout(_realtimeTimeout),
        SeriesKind.hourly =>
          await api
              .getHourlyDashboard(facId: key.facId)
              .timeout(_realtimeTimeout),
        SeriesKind.daily => await RequestRetry.run(
          (cancelToken) => api.getDailyDashboard(
            facId: key.facId,
            month: key.month!,
            cancelToken: cancelToken,
          ),
          tag: 'energy-daily ${key.facId} ${key.month}',
          policy: RequestPolicy.energyDaily,
          gate: RequestGate.overview,
        ),
      };

      if (_disposed) return;
      entry
        ..data = data
        ..fetchedAt = DateTime.now()
        ..error = null;
    } catch (error) {
      if (_disposed) return;
      // Giu data cu (neu co): UI hien so cu.
      entry.error = error;
      failed = true;
      debugPrint(
        '[SERIES STORE] $key FAILED - ${RequestRetry.describe(error)}',
      );
    } finally {
      if (!_disposed) {
        entry.inFlight = null;
        if (!(failed && hadError && entry.data != null)) safeNotify();
      }
    }
  }

  Duration _ttlOf(SeriesKey key) {
    switch (key.kind) {
      case SeriesKind.minute:
        return _minuteTtl;
      case SeriesKind.hourly:
        return _hourlyTtl;
      case SeriesKind.daily:
        final now = DateTime.now();
        final current =
            '${now.year}${now.month.toString().padLeft(2, '0')}' == key.month;
        return current ? _dailyCurrentTtl : _dailyPastTtl;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _entries.clear();
    super.dispose();
  }
}

/// Xem [OverviewSeriesStore.snapshotOf].
typedef SeriesSnapshot = ListSnapshot;

class _Entry {
  /// Key vua loi: thu lai sau khoang nay (khong doi het TTL, khong goi lien tuc).
  static const Duration errorRetry = Duration(seconds: 60);

  Object? data;
  DateTime? fetchedAt;
  DateTime? lastAttemptAt;
  Object? error;
  Future<void>? inFlight;

  bool shouldFetch(Duration ttl) {
    final now = DateTime.now();

    if (error != null) {
      final at = lastAttemptAt;
      return at == null || now.difference(at) >= errorRetry;
    }

    final at = fetchedAt;
    return at == null || now.difference(at) >= ttl;
  }
}

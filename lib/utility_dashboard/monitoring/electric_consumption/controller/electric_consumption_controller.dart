import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../shared/state/safe_change_notifier.dart';
import '../api/electric_consumption_api.dart';
import '../model/electric_consumption.dart';
import '../model/fy_monthly.dart';

/// Che do xem man Bill period.
enum ConsumptionView {
  overview('Overview'),
  charts('Charts'),

  /// Trang bao cao (khung gio EVN + hang muc) cua cung ky dang chon.
  report('Report');

  const ConsumptionView(this.label);

  final String label;
}

/// MONITORING › Elec. consumption. Doi ky / so ky lich su thi tai lai ngay
/// (giu data cu, mo di); polling chi tai khi dang xem ky hien tai.
class ElectricConsumptionController extends ChangeNotifier
    with SafeChangeNotifier {
  final ElectricConsumptionApi _api;

  ElectricConsumptionController({required ElectricConsumptionApi api})
    : _api = api;

  static const List<int> historyOptions = [6, 12, 24];

  ElectricConsumptionResponse? _data;
  String? _error;
  bool _loading = false;
  int _months = 6;

  /// null: luon theo ky hien tai (qua ngay 21 tu sang ky moi).
  DateTime? _month;

  CancelToken? _cancelToken;
  int _requestSeq = 0;
  bool _disposed = false;

  ElectricConsumptionResponse? get data => _data;
  String? get error => _error;

  /// Dang tai do NGUOI DUNG (doi ky / ngay, retry): man mo + khoa thao tac.
  /// Poll nen khi da co so KHONG bat co nay (khong nhay ca man moi lan poll).
  bool get loading => _loading;

  /// Dang lam moi (ke ca poll nen): chi thanh tai 2px nghe, khong rebuild
  /// ca man.
  final ValueNotifier<bool> refreshing = ValueNotifier<bool>(false);
  bool get hasData => _data != null;
  int get months => _months;

  /// Bang so lieu chi tiet duoi chart (nhu sheet Excel).
  bool _showDetail = true;
  bool get showDetail => _showDetail;

  void toggleDetail() {
    _showDetail = !_showDetail;
    safeNotify();
  }

  /// Toggle "Values" o legend chart: ghi so giua tung doan chong. Dung chung
  /// cho moi chart cua man hinh (chart phong to co trang thai rieng).
  bool _showValues = false;
  bool get showValues => _showValues;

  void setShowValues(bool value) {
    if (_showValues == value) return;
    _showValues = value;
    safeNotify();
  }

  /// Overview (KPI + chart + bang), Charts (chi luoi chart) hoac Report.
  ConsumptionView _view = ConsumptionView.overview;
  ConsumptionView get view => _view;

  void setView(ConsumptionView view) {
    if (_view == view) return;
    _view = view;
    safeNotify();
  }

  static DateTime get currentBillMonth => billMonthOf(DateTime.now());

  /// Ky dang xem (ky hien tai khi chua chon).
  DateTime get month => _month ?? currentBillMonth;

  bool get isViewingCurrent =>
      _month == null || !month.isBefore(currentBillMonth);

  /// Ky chua bat dau thi backend tra 400.
  bool get canGoNext => month.isBefore(currentBillMonth);

  Future<void> setMonths(int months) {
    if (_months == months) return Future.value();
    _months = months;
    return load(silent: true);
  }

  Future<void> shiftMonth(int delta) {
    final next = DateTime(month.year, month.month + delta);
    if (next.isAfter(currentBillMonth)) return Future.value();
    _month = next.isBefore(currentBillMonth) ? next : null;
    return load();
  }

  Future<void> goToCurrent() {
    if (_month == null) return Future.value();
    _month = null;
    return load();
  }

  /// Task polling (scope electricConsumption).
  Future<void> poll() {
    if (hasData && !isViewingCurrent) return Future.value();
    // Poll nen: da co so thi giu nguyen man, chi thanh tai mong.
    return load(silent: true);
  }

  /// Tai truoc luc mo app (chua vao tab Bill period) -> lan dau mo tab co
  /// so ngay; da co data / dang tai thi bo qua.
  Future<void> prefetch() {
    if (hasData || refreshing.value) return Future.value();
    return load(silent: true);
  }

  Future<void> retry() => load();

  // ============================================================
  // BANG THEO THANG CUA NAM TAI CHINH (Apr .. Mar)
  // ============================================================

  FyMonthly? _fyMonthly;
  String? _fyError;
  bool _fyLoading = false;
  int _fySeq = 0;

  FyMonthly? get fyMonthly => _fyMonthly;
  String? get fyError => _fyError;
  bool get fyLoading => _fyLoading;

  /// Nam tai chinh cua ky dang xem (2026 = Apr 2026 .. Mar 2027).
  int get fy => month.month >= 4 ? month.year : month.year - 1;

  /// Tai rieng, khong chan du lieu chinh (BE cache 10 phut).
  Future<void> loadFyMonthly() async {
    if (_disposed) return;
    final seq = ++_fySeq;
    final target = fy;
    _fyLoading = true;
    safeNotify();

    try {
      final result = await _api.fetchFyMonthly(fy: target);
      if (_disposed || seq != _fySeq) return;
      _fyMonthly = result;
      _fyError = null;
    } catch (e) {
      if (_disposed || seq != _fySeq) return;
      _fyError = e.toString();
    } finally {
      if (!_disposed && seq == _fySeq) {
        _fyLoading = false;
        safeNotify();
      }
    }
  }

  /// [silent] (poll nen): da co so thi khong mo man / khong notify luc bat
  /// dau - chi [refreshing].
  Future<void> load({bool silent = false}) async {
    if (_disposed) return;

    // Bang FY: tai lai khi doi nam tai chinh hoac chua co.
    if (_fyMonthly?.fy != fy || _fyError != null) {
      unawaited(loadFyMonthly());
    }

    _cancelToken?.cancel();
    final cancelToken = _cancelToken = CancelToken();
    final seq = ++_requestSeq;

    final quiet = silent && hasData;
    _loading = !quiet;
    refreshing.value = true;
    if (!quiet) safeNotify();

    try {
      final result = await _api.fetch(
        month: _month == null ? null : formatBillMonth(_month!),
        months: _months,
        cancelToken: cancelToken,
      );
      if (_disposed || seq != _requestSeq) return;

      _data = result;
      _error = null;
    } catch (e) {
      if (_disposed || seq != _requestSeq || cancelToken.isCancelled) return;
      _error = e.toString();
    } finally {
      if (!_disposed && seq == _requestSeq) {
        _loading = false;
        refreshing.value = false;
        safeNotify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelToken?.cancel();
    refreshing.dispose();
    super.dispose();
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../shared/charts/signal_chart_spec.dart';
import '../../shared/charts/signal_chart_spec_registry.dart';
import '../api/utility_chart_api.dart';
import '../models/chart_catalog_item.dart';
import '../models/signal_group.dart';

class SignalChartConfig {
  final String boxDeviceId;
  final String plcAddress;

  final String? nameEn;
  final String? unit;

  const SignalChartConfig({
    required this.boxDeviceId,
    required this.plcAddress,
    this.nameEn,
    this.unit,
  });
}

class _CatalogCacheEntry {
  final DateTime createdAt;
  final List<ChartCatalogItem> items;

  const _CatalogCacheEntry({required this.createdAt, required this.items});

  bool isExpired(Duration ttl) {
    return DateTime.now().difference(createdAt) > ttl;
  }
}

class UtilityChartCatalogController extends ChangeNotifier {
  final UtilityChartApi api;

  UtilityChartCatalogController(this.api);

  static const Duration _cacheTtl = Duration(minutes: 5);

  bool _disposed = false;
  bool _loading = false;
  Object? _error;

  int _requestToken = 0;

  List<ChartCatalogItem> _allItems = const [];

  List<String> _scadaIds = const [];
  List<String> _boxIds = const [];
  List<String> _boxDeviceIds = const [];
  List<SignalChartConfig> _charts = const [];

  /// Nhom signal co trong scada / box / device dang chon (theo thu tu enum)
  /// va so chart moi nhom; [_selectedGroup] null = tat ca.
  List<SignalGroup> _groups = const [];
  Map<SignalGroup, int> _groupCounts = const {};
  SignalGroup? _selectedGroup;

  String? _selectedScadaId;
  String? _selectedBoxId;
  String? _selectedBoxDeviceId;

  final Map<String, _CatalogCacheEntry> _cache = {};
  final Map<String, Future<List<ChartCatalogItem>>> _inFlight = {};

  bool get loading => _loading;

  Object? get error => _error;

  List<String> get scadaIds => _scadaIds;

  List<String> get boxIds => _boxIds;

  List<String> get boxDeviceIds => _boxDeviceIds;

  List<SignalChartConfig> get charts => _charts;

  List<SignalGroup> get signalGroups => _groups;

  Map<SignalGroup, int> get signalGroupCounts => _groupCounts;

  SignalGroup? get selectedSignalGroup => _selectedGroup;

  /// Chon nhom signal (null = tat ca); giu khi doi device / box neu nhom van
  /// con.
  void selectSignalGroup(SignalGroup? group) {
    if (group != null && !_groups.contains(group)) return;
    if (group == _selectedGroup) return;

    _selectedGroup = group;
    _rebuildCharts();

    _safeNotifyListeners();
  }

  String? get selectedScadaId => _selectedScadaId;

  String? get selectedBoxId => _selectedBoxId;

  String? get selectedBoxDeviceId => _selectedBoxDeviceId;

  bool get hasData => _allItems.isNotEmpty;

  // ============================================================
  // SIGNAL SPEC
  // ============================================================

  /// Item catalog theo (boxDeviceId, plcAddress), gop tu moi response da tai
  /// trong phien (moi fac / cate / important). Chi la metadata (code, unit,
  /// ten) nen giu ca khi cache het han.
  final Map<String, ChartCatalogItem> _signalIndex = {};

  static String _signalKey(String boxDeviceId, String plcAddress) {
    return '${boxDeviceId.trim().toUpperCase()}|'
        '${plcAddress.trim().toUpperCase()}';
  }

  void _indexSignals(List<ChartCatalogItem> items) {
    for (final item in items) {
      _signalIndex[_signalKey(item.boxDeviceId, item.plcAddress)] = item;
    }
  }

  /// Item catalog cua mot signal (null = chua co trong catalog da tai).
  ChartCatalogItem? catalogItemFor(String boxDeviceId, String plcAddress) {
    return _signalIndex[_signalKey(boxDeviceId, plcAddress)];
  }

  /// SignalChartSpec cua mot signal, thong nhat cho Minutes / Hourly / Daily.
  ///
  /// [code] / [unit] / [kind] / [name] lay tu response /series/history; thieu
  /// thi dung item /chart-catalog theo (box, plc). Kind quyet dinh kieu ve
  /// ([SignalChartSpecRegistry.forKind]): COUNTER luon ve cot theo delta.
  SignalChartSpec resolveSpecForSignal(
    String boxDeviceId,
    String plcAddress, {
    String? code,
    String? unit,
    String? kind,
    String? name,
  }) {
    final item = catalogItemFor(boxDeviceId, plcAddress);

    String? pick(String? primary, String? fallback) {
      final value = primary?.trim() ?? '';
      return value.isNotEmpty ? value : fallback;
    }

    final resolvedKind = pick(kind, item?.kind);

    final spec = SignalChartSpecRegistry.resolve(
      code: pick(code, item?.cateId),
      unit: pick(unit, item?.unit),
      kind: resolvedKind,
      name: pick(name, item?.nameEn),
    );

    return SignalChartSpecRegistry.forKind(spec, resolvedKind);
  }

  /// Canonical catalog request identity.
  ///
  /// These are exactly the parameters that change the catalog the API returns,
  /// so this single helper is the only place the signature is built. Callers
  /// use it to tell whether [charts] belong to the request they are rendering.
  static String buildRequestSignature({
    required String facId,
    required String cate,
    required int importantOnly,
  }) {
    return '${facId.trim().toLowerCase()}|'
        '${cate.trim().toLowerCase()}|'
        '${importantOnly == 1 ? 1 : 0}';
  }

  /// Signature of the request that produced the currently stored [charts].
  ///
  /// Only assigned once a response has been applied, never when a load starts,
  /// so stale charts are never attributed to the incoming request.
  String? get loadedRequestSignature => _loadedRequestSignature;

  /// Signature of the request currently in flight, if any.
  String? get loadingRequestSignature => _loadingRequestSignature;

  String? _loadedRequestSignature;
  String? _loadingRequestSignature;

  /// True when a non-expired cache entry already backs this exact request and
  /// the data is loaded.
  ///
  /// Screen re-entry uses this to skip a reload that would otherwise flip
  /// [loading] twice and rebuild the whole chart tree for identical data.
  bool isFresh({
    required String facId,
    required String cate,
    int importantOnly = 0,
  }) {
    final normalizedFac = _normalizeRequired(facId);
    final normalizedCate = _normalizeRequired(cate);

    if (normalizedFac.isEmpty || normalizedCate.isEmpty) return false;
    if (_loading || _error != null || _allItems.isEmpty) return false;

    final cached =
        _cache[_buildCacheKey(
          facId: normalizedFac,
          cate: normalizedCate,
          importantOnly: importantOnly == 1 ? 1 : 0,
        )];

    return cached != null && !cached.isExpired(_cacheTtl);
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> loadCatalog({
    required String facId,
    required String cate,
    int importantOnly = 0,
    bool forceRefresh = false,
  }) async {
    final normalizedFac = _normalizeRequired(facId);
    final normalizedCate = _normalizeRequired(cate);
    final normalizedImportant = importantOnly == 1 ? 1 : 0;

    if (normalizedFac.isEmpty || normalizedCate.isEmpty) {
      _setError(ArgumentError('facId and cate are required.'));
      return;
    }

    final cacheKey = _buildCacheKey(
      facId: normalizedFac,
      cate: normalizedCate,
      importantOnly: normalizedImportant,
    );

    final token = ++_requestToken;

    final previousScada = _selectedScadaId;
    final previousBox = _selectedBoxId;
    final previousDevice = _selectedBoxDeviceId;

    _loading = true;
    _error = null;
    // Mark what is in flight, but do NOT touch _loadedRequestSignature: the
    // stored charts still belong to the previous request until a response is
    // applied below.
    _loadingRequestSignature = cacheKey;
    _safeNotifyListeners();

    try {
      final items = await _getCatalogItems(
        cacheKey: cacheKey,
        facId: normalizedFac,
        cate: normalizedCate,
        importantOnly: normalizedImportant,
        forceRefresh: forceRefresh,
      );

      if (!_isCurrentRequest(token)) return;

      _allItems = items;

      // Charts now genuinely belong to this request.
      _loadedRequestSignature = cacheKey;

      _restoreSelections(
        previousScada: previousScada,
        previousBox: previousBox,
        previousDevice: previousDevice,
      );
    } catch (error, stackTrace) {
      if (!_isCurrentRequest(token)) return;

      _error = error;

      debugPrint('UtilityChartCatalogController.loadCatalog error: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      if (_isCurrentRequest(token)) {
        _loading = false;
        _loadingRequestSignature = null;
        _safeNotifyListeners();
      }
    }
  }

  Future<List<ChartCatalogItem>> _getCatalogItems({
    required String cacheKey,
    required String facId,
    required String cate,
    required int importantOnly,
    required bool forceRefresh,
  }) async {
    if (!forceRefresh) {
      final cached = _cache[cacheKey];

      if (cached != null && !cached.isExpired(_cacheTtl)) {
        return cached.items;
      }
    }

    final existingRequest = _inFlight[cacheKey];

    if (existingRequest != null) {
      return existingRequest;
    }

    final request = _fetchCatalog(
      facId: facId,
      cate: cate,
      importantOnly: importantOnly,
    );

    _inFlight[cacheKey] = request;

    try {
      final items = await request;

      _cache[cacheKey] = _CatalogCacheEntry(
        createdAt: DateTime.now(),
        items: items,
      );
      _indexSignals(items);

      return items;
    } finally {
      _inFlight.remove(cacheKey);
    }
  }

  Future<List<ChartCatalogItem>> _fetchCatalog({
    required String facId,
    required String cate,
    required int importantOnly,
  }) async {
    final response = await api.getChartCatalog(
      facId: facId,
      cate: cate,
      importantOnly: importantOnly,
    );

    final normalized = response.items
        .where(_isValidCatalogItem)
        .toList(growable: false);
    return List<ChartCatalogItem>.unmodifiable(normalized);
  }

  // ============================================================
  // SELECTION
  // ============================================================

  void selectScadaId(String value) {
    final next = value.trim();

    if (next.isEmpty) return;
    if (!_scadaIds.contains(next)) return;
    if (next == _selectedScadaId) return;

    _selectedScadaId = next;
    _selectedBoxId = null;
    _selectedBoxDeviceId = null;

    _rebuildBoxes();

    if (_boxIds.isNotEmpty) {
      _selectedBoxId = _boxIds.first;
    }

    _rebuildDevices();
    _rebuildCharts();

    _safeNotifyListeners();
  }

  void selectBoxId(String value) {
    final next = value.trim();

    if (next.isEmpty) return;
    if (!_boxIds.contains(next)) return;
    if (next == _selectedBoxId) return;

    _selectedBoxId = next;
    _selectedBoxDeviceId = null;

    _rebuildDevices();
    _rebuildCharts();

    _safeNotifyListeners();
  }

  void selectBoxDeviceId(String? value) {
    final next = _normalizeNullable(value);

    if (next != null && !_boxDeviceIds.contains(next)) {
      return;
    }

    if (next == _selectedBoxDeviceId) {
      return;
    }

    _selectedBoxDeviceId = next;
    _rebuildCharts();

    _safeNotifyListeners();
  }

  void selectAllDevices() {
    if (_selectedBoxDeviceId == null) return;

    _selectedBoxDeviceId = null;
    _rebuildCharts();

    _safeNotifyListeners();
  }

  void _restoreSelections({
    required String? previousScada,
    required String? previousBox,
    required String? previousDevice,
  }) {
    _rebuildScadas();

    _selectedScadaId =
        previousScada != null && _scadaIds.contains(previousScada)
        ? previousScada
        : _scadaIds.firstOrNull;

    _rebuildBoxes();

    _selectedBoxId = previousBox != null && _boxIds.contains(previousBox)
        ? previousBox
        : _boxIds.firstOrNull;

    _rebuildDevices();

    _selectedBoxDeviceId =
        previousDevice != null && _boxDeviceIds.contains(previousDevice)
        ? previousDevice
        : null;

    _rebuildCharts();
  }

  // ============================================================
  // LOCAL INDEXES
  // ============================================================

  void _rebuildScadas() {
    final values = <String>{};

    for (final item in _allItems) {
      if (item.scadaId.isNotEmpty) {
        values.add(item.scadaId);
      }
    }

    final result = values.toList()..sort();

    _scadaIds = List<String>.unmodifiable(result);
  }

  void _rebuildBoxes() {
    final selectedScada = _selectedScadaId;

    if (selectedScada == null) {
      _boxIds = const [];
      return;
    }

    final values = <String>{};

    for (final item in _allItems) {
      if (item.scadaId != selectedScada) continue;
      if (item.boxId.isEmpty) continue;

      values.add(item.boxId);
    }

    final result = values.toList()..sort();

    _boxIds = List<String>.unmodifiable(result);
  }

  void _rebuildDevices() {
    final selectedScada = _selectedScadaId;
    final selectedBox = _selectedBoxId;

    if (selectedScada == null || selectedBox == null) {
      _boxDeviceIds = const [];
      return;
    }

    final values = <String>{};

    for (final item in _allItems) {
      if (item.scadaId != selectedScada) continue;
      if (item.boxId != selectedBox) continue;
      if (item.boxDeviceId.isEmpty) continue;

      values.add(item.boxDeviceId);
    }

    final result = values.toList()..sort();

    _boxDeviceIds = List<String>.unmodifiable(result);
  }

  void _rebuildCharts() {
    final selectedScada = _selectedScadaId;
    final selectedBox = _selectedBoxId;
    final selectedDevice = _selectedBoxDeviceId;

    if (selectedScada == null || selectedBox == null) {
      _charts = const [];
      return;
    }

    final seen = <String>{};
    final result = <SignalChartConfig>[];
    final counts = <SignalGroup, int>{};

    for (final item in _allItems) {
      if (item.scadaId != selectedScada) continue;
      if (item.boxId != selectedBox) continue;

      if (selectedDevice != null && item.boxDeviceId != selectedDevice) {
        continue;
      }

      final group = SignalGroup.of(item);

      final nameEn = item.nameEn?.trim();

      if (nameEn != null && nameEn.toLowerCase().contains('slave')) {
        continue;
      }

      if (item.boxDeviceId.isEmpty || item.plcAddress.isEmpty) {
        continue;
      }

      final uniqueKey = '${item.boxDeviceId}|${item.plcAddress}';

      if (!seen.add(uniqueKey)) {
        continue;
      }

      counts[group] = (counts[group] ?? 0) + 1;
      if (_selectedGroup != null && group != _selectedGroup) {
        continue;
      }

      result.add(
        SignalChartConfig(
          boxDeviceId: item.boxDeviceId,
          plcAddress: item.plcAddress,
          nameEn: item.nameEn,
          unit: item.unit,
        ),
      );
    }

    result.sort((a, b) {
      final deviceCompare = a.boxDeviceId.compareTo(b.boxDeviceId);

      if (deviceCompare != 0) {
        return deviceCompare;
      }

      return _comparePlcAddress(a.plcAddress, b.plcAddress);
    });

    _charts = List<SignalChartConfig>.unmodifiable(result);

    final groups = [
      for (final g in SignalGroup.values)
        if (counts.containsKey(g)) g,
    ];
    if (!_sameGroups(groups, _groups)) {
      _groups = List<SignalGroup>.unmodifiable(groups);
    }
    _groupCounts = Map<SignalGroup, int>.unmodifiable(counts);

    // Nhom dang chon khong con o device / box moi -> ve tat ca.
    if (_selectedGroup != null && !counts.containsKey(_selectedGroup)) {
      _selectedGroup = null;
      _rebuildCharts();
    }
  }

  static bool _sameGroups(List<SignalGroup> a, List<SignalGroup> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // ============================================================
  // NORMALIZATION
  // ============================================================

  bool _isValidCatalogItem(ChartCatalogItem item) {
    return item.scadaId.isNotEmpty &&
        item.boxId.isNotEmpty &&
        item.boxDeviceId.isNotEmpty &&
        item.plcAddress.isNotEmpty;
  }

  String _normalizeRequired(String value) {
    return value.trim();
  }

  String? _normalizeNullable(String? value) {
    if (value == null) return null;

    final normalized = value.trim();

    return normalized.isEmpty ? null : normalized;
  }

  String _buildCacheKey({
    required String facId,
    required String cate,
    required int importantOnly,
  }) {
    return buildRequestSignature(
      facId: facId,
      cate: cate,
      importantOnly: importantOnly,
    );
  }

  // D100 phải đứng trước D20 nếu sort text thường.
  int _comparePlcAddress(String first, String second) {
    final firstMatch = RegExp(r'^([A-Za-z]+)(\d+)$').firstMatch(first);

    final secondMatch = RegExp(r'^([A-Za-z]+)(\d+)$').firstMatch(second);

    if (firstMatch == null || secondMatch == null) {
      return first.compareTo(second);
    }

    final prefixCompare = firstMatch.group(1)!.compareTo(secondMatch.group(1)!);

    if (prefixCompare != 0) {
      return prefixCompare;
    }

    final firstNumber = int.tryParse(firstMatch.group(2)!) ?? 0;

    final secondNumber = int.tryParse(secondMatch.group(2)!) ?? 0;

    return firstNumber.compareTo(secondNumber);
  }

  // ============================================================
  // INTERNAL STATE
  // ============================================================

  bool _isCurrentRequest(int token) {
    return !_disposed && token == _requestToken;
  }

  void _setError(Object error) {
    _error = error;
    _loading = false;
    _safeNotifyListeners();
  }

  void _safeNotifyListeners() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestToken++;
    _inFlight.clear();

    super.dispose();
  }
}

extension _FirstOrNullExtension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

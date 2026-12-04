import 'dart:async';

import 'package:factory_utility_visualization/utility_dashboard/utility_catalog/utility_catalog_tree_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import 'catalog_view_models.dart';
import 'widgets/catalog_left_panels.dart';
import 'widgets/catalog_search_highlight.dart';
import 'widgets/catalog_signal_detail.dart';
import 'models/latest_tree_response.dart';
import 'providers/latest_provider.dart';
import 'providers/signal_history_providers.dart';

// ============================================================
// SCREEN
// ============================================================
enum UtilityCatalogViewMode { monitor, tree }

class UtilityCatalogTabsScreen extends StatefulWidget {
  const UtilityCatalogTabsScreen({super.key});

  @override
  State<UtilityCatalogTabsScreen> createState() =>
      _UtilityCatalogTabsScreenState();
}

class _UtilityCatalogTabsScreenState extends State<UtilityCatalogTabsScreen> {
  final TextEditingController _searchController = TextEditingController();

  /// Phim tat: `/` vao o tim kiem, Esc xoa / thoat, ↑ ↓ chuyen device.
  final FocusNode _searchFocus = FocusNode(debugLabel: 'catalog-search');

  /// Thu tu device dang hien o cot trai (cho ↑ ↓) + device dang mo.
  List<(String, String)> _navOrder = const [];
  String? _effectiveDeviceKey;

  Timer? _searchDebounce;
  LatestProvider? _latestProvider;

  String _keyword = '';
  String? _selectedFacility;
  String? _selectedCategory;
  String? _selectedScada;
  String? _selectedBox;
  String? _selectedStatus;

  String? _selectedTreeKey;
  String? _selectedDeviceKey;

  /// Selection da reconcile dang cho ghi vao state sau frame hien tai.
  _CatalogSelection? _pendingSelection;

  int _devicePage = 0;

  static const int _devicePageSize = 50;

  int _cachedDataVersion = -1;
  String _cachedFilterKey = '';

  List<CatalogTableRow> _cachedRows = const [];

  String _deviceKey(CatalogTableRow row) => row.deviceKey;

  UtilityCatalogViewMode _viewMode = UtilityCatalogViewMode.monitor;

  @override
  void initState() {
    super.initState();

    _searchController.addListener(_handleSearchChanged);

    _latestProvider = context.read<LatestProvider>();
  }

  void _handleSearchChanged() {
    _searchDebounce?.cancel();

    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;

      final next = _searchController.text.trim().toLowerCase();

      if (next == _keyword) return;

      setState(() {
        _keyword = next;

        if (next.isNotEmpty) {
          _resetNavigationSelection();
        }
      });
    });
  }

  Future<void> _refresh() async {
    final provider = _latestProvider;

    if (provider == null || provider.loading) {
      return;
    }

    /*
     * Khong chan theo provider.refreshing nua: refreshAll da tu coalesce,
     * nen neu polling dang chay thi nut Refresh se await chung request do
     * thay vi khong lam gi ca.
     */
    await provider.refreshAll();
  }

  /// Xoa selection dieu huong khi buoc vao global filter mode.
  void _resetNavigationSelection() {
    _selectedTreeKey = null;
    _selectedDeviceKey = null;
    _devicePage = 0;
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _keyword = '';
      _selectedFacility = null;
      _selectedCategory = null;
      _selectedScada = null;
      _selectedBox = null;
      _selectedStatus = null;

      // Bo loc xong, _resolveNormalSelection chon lai ngay trong build nay.
      _devicePage = 0;
    });
  }

  /*
   * Global filter mode: khi co search hoac bat ky filter nao tren toolbar,
   * bang ben phai hien thi toan bo ket qua loc, khong bi gioi han theo
   * device dang chon o cay ben trai.
   */
  bool get _hasActiveSearchOrFilter {
    return _keyword.trim().isNotEmpty ||
        _selectedFacility != null ||
        _selectedCategory != null ||
        _selectedScada != null ||
        _selectedBox != null ||
        _selectedStatus != null;
  }

  List<CatalogTableRow> _prepareRows(
    List<LatestFacilityDto> source,
    int dataVersion,
  ) {
    final base = _prepareBaseRows(source, dataVersion);
    final status = _selectedStatus;

    if (status == null) return base;

    final now = DateTime.now();
    return List<CatalogTableRow>.unmodifiable(
      base.where((row) => row.statusLabelAt(now) == status),
    );
  }

  /// Rows da loc theo moi thu TRU status: dung cho so dem All / Online /
  /// Stale tren header (bam Online thi so Stale van dung, khong ve 0).
  List<CatalogTableRow> _prepareBaseRows(
    List<LatestFacilityDto> source,
    int dataVersion,
  ) {
    final filterKey = [
      _keyword,
      _selectedFacility ?? '',
      _selectedCategory ?? '',
      _selectedScada ?? '',
      _selectedBox ?? '',
    ].join('|');

    if (_cachedDataVersion == dataVersion && filterKey == _cachedFilterKey) {
      return _cachedRows;
    }

    _cachedDataVersion = dataVersion;
    _cachedFilterKey = filterKey;

    final rows = <CatalogTableRow>[];
    final now = DateTime.now();

    for (final facility in source) {
      if (_selectedFacility != null && facility.fac != _selectedFacility) {
        continue;
      }

      final categories = List<LatestCategoryDto>.from(facility.categories)
        ..sort(
          (a, b) => _categoryOrder(a.cate).compareTo(_categoryOrder(b.cate)),
        );

      for (final category in categories) {
        final categoryLabel = _categoryLabel(category.cate);

        if (_selectedCategory != null && categoryLabel != _selectedCategory) {
          continue;
        }

        for (final scada in category.scadas) {
          if (_selectedScada != null && scada.scadaId != _selectedScada) {
            continue;
          }

          for (final box in scada.boxes) {
            if (_selectedBox != null && box.boxId != _selectedBox) {
              continue;
            }

            for (final device in box.devices) {
              for (final signal in device.signals) {
                final row = CatalogTableRow(
                  facility: facility.fac,
                  category: categoryLabel,
                  rawCategory: category.cate,
                  scadaId: scada.scadaId,
                  boxId: box.boxId,
                  boxDeviceId: device.boxDeviceId,
                  plcAddress: signal.plcAddress,
                  cateId: signal.cateId,
                  signalName: signal.nameEn,
                  value: signal.value,
                  unit: signal.unit,
                  recordedAt: signal.recordedAt,
                  kind: signal.kind,
                );

                if (!_matchesKeyword(row, _keyword, now)) {
                  continue;
                }

                rows.add(row);
              }
            }
          }
        }
      }
    }

    rows.sort(_compareRows);

    _cachedRows = List<CatalogTableRow>.unmodifiable(rows);

    return _cachedRows;
  }

  bool _matchesKeyword(CatalogTableRow row, String keyword, DateTime now) {
    if (keyword.isEmpty) {
      return true;
    }

    return row.searchTextAt(now).contains(keyword);
  }

  int _compareRows(CatalogTableRow first, CatalogTableRow second) {
    final facCompare = first.facility.compareTo(second.facility);

    if (facCompare != 0) return facCompare;

    final categoryCompare = _categoryOrder(
      first.category,
    ).compareTo(_categoryOrder(second.category));

    if (categoryCompare != 0) {
      return categoryCompare;
    }

    final scadaCompare = first.scadaId.compareTo(second.scadaId);

    if (scadaCompare != 0) return scadaCompare;

    final boxCompare = first.boxId.compareTo(second.boxId);

    if (boxCompare != 0) return boxCompare;

    final deviceCompare = first.boxDeviceId.compareTo(second.boxDeviceId);

    if (deviceCompare != 0) return deviceCompare;

    return _naturalCompare(first.plcAddress, second.plcAddress);
  }

  int _naturalCompare(String first, String second) {
    final exp = RegExp(r'^([A-Za-z]+)(\d+)$');

    final firstMatch = exp.firstMatch(first);
    final secondMatch = exp.firstMatch(second);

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

  List<String> _facilityOptions(List<LatestFacilityDto> source) {
    final values =
        source
            .map((item) => item.fac.trim())
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    return values;
  }

  List<String> _categoryOptions(List<LatestFacilityDto> source) {
    final values = <String>{};

    for (final facility in source) {
      if (_selectedFacility != null && facility.fac != _selectedFacility) {
        continue;
      }

      for (final category in facility.categories) {
        values.add(_categoryLabel(category.cate));
      }
    }

    final result = values.toList()
      ..sort((a, b) => _categoryOrder(a).compareTo(_categoryOrder(b)));

    return result;
  }

  int _categoryOrder(String category) {
    final value = category.trim().toUpperCase();

    if (value.contains('ELECTRIC')) {
      return 0;
    }

    if (value.contains('WATER')) {
      return 1;
    }

    if (value.contains('AIR') || value.contains('COMPRESSED')) {
      return 2;
    }

    return 99;
  }

  String _categoryLabel(String category) {
    final value = category.trim().toUpperCase();

    if (value.contains('ELECTRIC')) {
      return 'Electricity';
    }

    if (value.contains('WATER')) {
      return 'Water';
    }

    if (value.contains('AIR') || value.contains('COMPRESSED')) {
      return 'Compressed Air';
    }

    return category.trim().isEmpty ? 'Other' : category.trim();
  }

  List<CatalogDeviceGroup> _buildDeviceGroups(List<CatalogTableRow> rows) {
    final grouped = <String, List<CatalogTableRow>>{};

    for (final row in rows) {
      final key = _deviceKey(row);

      grouped.putIfAbsent(key, () => <CatalogTableRow>[]);

      grouped[key]!.add(row);
    }

    final result = grouped.entries.map((entry) {
      final signals = entry.value;
      final first = signals.first;

      signals.sort((a, b) {
        return _naturalCompare(a.plcAddress, b.plcAddress);
      });

      return CatalogDeviceGroup(
        key: entry.key,
        facility: first.facility,
        category: first.category,
        scadaId: first.scadaId,
        boxId: first.boxId,
        boxDeviceId: first.boxDeviceId,
        signals: List<CatalogTableRow>.unmodifiable(signals),
      );
    }).toList();

    result.sort((a, b) {
      final facCompare = a.facility.compareTo(b.facility);

      if (facCompare != 0) {
        return facCompare;
      }

      final categoryCompare = _categoryOrder(
        a.category,
      ).compareTo(_categoryOrder(b.category));

      if (categoryCompare != 0) {
        return categoryCompare;
      }

      final scadaCompare = _naturalCompare(a.scadaId, b.scadaId);

      if (scadaCompare != 0) {
        return scadaCompare;
      }

      return _naturalCompare(a.boxDeviceId, b.boxDeviceId);
    });

    return result;
  }

  String _treeKey({required String scadaId, required String boxId}) {
    return '$scadaId|$boxId';
  }

  List<CatalogTreeGroup> _buildTreeGroups(List<CatalogDeviceGroup> devices) {
    final grouped = <String, List<CatalogDeviceGroup>>{};

    for (final device in devices) {
      final key = _treeKey(scadaId: device.scadaId, boxId: device.boxId);

      grouped.putIfAbsent(key, () => <CatalogDeviceGroup>[]);

      grouped[key]!.add(device);
    }

    final result = <CatalogTreeGroup>[];

    for (final entry in grouped.entries) {
      final devices = List<CatalogDeviceGroup>.from(entry.value);

      if (devices.isEmpty) continue;

      devices.sort((first, second) {
        return _naturalCompare(first.boxDeviceId, second.boxDeviceId);
      });

      final first = devices.first;

      result.add(
        CatalogTreeGroup(
          key: entry.key,
          scadaId: first.scadaId,
          boxId: first.boxId,
          devices: List<CatalogDeviceGroup>.unmodifiable(devices),
        ),
      );
    }

    result.sort((first, second) {
      final scadaCompare = _naturalCompare(first.scadaId, second.scadaId);

      if (scadaCompare != 0) {
        return scadaCompare;
      }

      return _naturalCompare(first.boxId, second.boxId);
    });

    return result;
  }

  /*
   * Selection duoc reconcile ngay trong build, khong qua addPostFrameCallback.
   *
   * Ly do: sau mot lan refresh, dataset co the khong con chua tree/device
   * dang chon. Neu doi den frame sau moi sua, frame hien tai se render bang
   * key da chet -> detail panel trong, device list trong, tree va detail
   * khong khop nhau trong mot frame.
   *
   * Ham nay chi TINH ra selection hop le cho dataset hien tai va tra ve cho
   * build dung ngay. Viec ghi lai vao state (de cac callback nhu onSelected,
   * phan trang doc dung gia tri) duoc hoan sang sau frame qua
   * _persistSelection, nen khong co setState nao chay trong luc build.
   */
  _CatalogSelection _resolveNormalSelection({
    required List<CatalogTreeGroup> treeGroups,
    required List<CatalogDeviceGroup> devices,
  }) {
    if (treeGroups.isEmpty) {
      return const _CatalogSelection(treeKey: null, deviceKey: null);
    }

    final treeExists = treeGroups.any((item) => item.key == _selectedTreeKey);

    final nextTreeKey = treeExists ? _selectedTreeKey : treeGroups.first.key;

    final visibleDevices = devices.where((device) {
      return _treeKey(scadaId: device.scadaId, boxId: device.boxId) ==
          nextTreeKey;
    }).toList();

    final deviceExists = visibleDevices.any(
      (item) => item.key == _selectedDeviceKey,
    );

    final nextDeviceKey = deviceExists
        ? _selectedDeviceKey
        : visibleDevices.isEmpty
        ? null
        : visibleDevices.first.key;

    return _CatalogSelection(treeKey: nextTreeKey, deviceKey: nextDeviceKey);
  }

  /// Ghi selection da reconcile vao state sau khi frame hien tai ket thuc.
  ///
  /// Frame hien tai da render bang chinh cac gia tri nay, nen setState o day
  /// khong lam thay doi giao dien, chi dong bo lai state cho cac tuong tac
  /// tiep theo.
  void _persistSelection(_CatalogSelection selection) {
    if (selection.treeKey == _selectedTreeKey &&
        selection.deviceKey == _selectedDeviceKey) {
      return;
    }

    if (_pendingSelection == selection) {
      return;
    }

    _pendingSelection = selection;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (_pendingSelection != selection) return;

      _pendingSelection = null;

      if (selection.treeKey == _selectedTreeKey &&
          selection.deviceKey == _selectedDeviceKey) {
        return;
      }

      setState(() {
        _selectedTreeKey = selection.treeKey;
        _selectedDeviceKey = selection.deviceKey;
        _devicePage = 0;
      });
    });
  }

  List<CatalogDeviceGroup> _devicesForTree(
    List<CatalogDeviceGroup> devices,
    String? treeKey,
  ) {
    if (treeKey == null) {
      return const <CatalogDeviceGroup>[];
    }

    return devices.where((device) {
      return _treeKey(scadaId: device.scadaId, boxId: device.boxId) == treeKey;
    }).toList();
  }

  int _pageCount(int itemCount) {
    if (itemCount == 0) return 1;

    return (itemCount / _devicePageSize).ceil();
  }

  List<CatalogDeviceGroup> _pagedDevices(List<CatalogDeviceGroup> devices) {
    final pageCount = _pageCount(devices.length);

    final safePage = _devicePage.clamp(0, pageCount - 1);

    final start = safePage * _devicePageSize;

    if (start >= devices.length) {
      return const <CatalogDeviceGroup>[];
    }

    final end = (start + _devicePageSize).clamp(0, devices.length);

    return devices.sublist(start, end);
  }

  /*
   * LAST UPDATED = sample timestamp moi nhat trong cac row DANG HIEN THI.
   *
   * Giu nguyen ngu nghia cu: toan bo cum header (devices / online / stale)
   * deu tinh theo rows da loc, nen LAST UPDATED cung phai theo rows da loc
   * thi con so moi nhat quan.
   *
   * Han che: neu backend tra ve dung timestamp cu, mot lan refresh thanh cong
   * se khong lam gia tri nay doi. Vi vay thoi diem refresh thanh cong duoc
   * hien thi rieng o tooltip cua nut refresh (lastRefreshAt), khong tron
   * vao con so nay.
   */
  DateTime? _latestTime(List<CatalogTableRow> rows) {
    DateTime? latest;

    for (final row in rows) {
      final time = row.recordedAt;

      if (time == null) continue;

      if (latest == null || time.isAfter(latest)) {
        latest = time;
      }
    }

    return latest;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();

    _searchController.removeListener(_handleSearchChanged);

    _searchController.dispose();

    _searchFocus.dispose();

    // Chỉ stop nếu polling được start riêng tại screen.

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Chart mode cua panel chi tiet (view mode, range, history series).
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: SignalHistoryScope(child: _buildMonitor()),
    );
  }

  // ============================================================
  // KEYBOARD
  // ============================================================

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    // Dang go tim kiem: chi bat Esc (xoa chu, lan 2 thoat o tim kiem).
    if (_searchFocus.hasFocus) {
      if (key != LogicalKeyboardKey.escape) return KeyEventResult.ignored;

      if (_searchController.text.isNotEmpty) {
        _searchController.clear();
      } else {
        _searchFocus.unfocus();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.slash) {
      _searchFocus.requestFocus();
      return KeyEventResult.handled;
    }

    if (_viewMode != UtilityCatalogViewMode.monitor) {
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.arrowDown) {
      _moveDevice(1);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp) {
      _moveDevice(-1);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// ↑ ↓: device truoc / sau theo thu tu cot trai (qua box khac neu can).
  void _moveDevice(int delta) {
    final order = _navOrder;
    if (order.isEmpty) return;

    final current = order.indexWhere((e) => e.$2 == _effectiveDeviceKey);
    final next = current < 0
        ? (delta > 0 ? 0 : order.length - 1)
        : (current + delta).clamp(0, order.length - 1);
    if (next == current) return;

    final (treeKey, deviceKey) = order[next];
    setState(() {
      _selectedTreeKey = treeKey;
      _selectedDeviceKey = deviceKey;
    });
  }

  Widget _buildMonitor() {
    return Selector<LatestProvider, _CatalogVm>(
      selector: (_, provider) {
        return _CatalogVm(
          loading: provider.loading,
          refreshing: provider.refreshing,
          error: provider.error,
          items: provider.items,
          dataVersion: provider.dataVersion,
          lastRefreshAt: provider.lastRefreshAt,
        );
      },
      shouldRebuild: (previous, next) {
        return previous.loading != next.loading ||
            previous.refreshing != next.refreshing ||
            previous.error != next.error ||
            previous.dataVersion != next.dataVersion ||
            previous.lastRefreshAt != next.lastRefreshAt;
      },
      builder: (context, vm, _) {
        if (vm.loading && vm.items.isEmpty) {
          return const _CatalogLoadingState();
        }

        if (vm.error != null && vm.items.isEmpty) {
          return _CatalogErrorState(
            error: vm.error!,
            onRetry: context.read<LatestProvider>().loadInitial,
          );
        }

        final rows = _prepareRows(vm.items, vm.dataVersion);

        final isGlobalFilterMode = _hasActiveSearchOrFilter;

        final allDevices = _buildDeviceGroups(rows);

        final treeGroups = _buildTreeGroups(allDevices);

        /*
         * Global filter mode khong dung navigation selection, nen giu nguyen
         * key da luu. Normal mode reconcile ngay tai day de frame hien tai
         * luon render bang selection hop le voi dataset vua nhan.
         */
        final selection = isGlobalFilterMode
            ? _CatalogSelection(
                treeKey: _selectedTreeKey,
                deviceKey: _selectedDeviceKey,
              )
            : _resolveNormalSelection(
                treeGroups: treeGroups,
                devices: allDevices,
              );

        if (!isGlobalFilterMode) {
          _persistSelection(selection);
        }

        final effectiveTreeKey = selection.treeKey;
        final effectiveDeviceKey = selection.deviceKey;

        _effectiveDeviceKey = effectiveDeviceKey;
        _navOrder = [
          for (final group in treeGroups)
            for (final device in group.devices) (group.key, device.key),
        ];

        final devicesForTree = _devicesForTree(allDevices, effectiveTreeKey);

        /*
         * Global filter mode: device list = moi device khop filter (hoac chi
         * nhom tree vua bam), thay vi danh sach rong theo tree key da reset.
         */
        final listDevices = isGlobalFilterMode && effectiveTreeKey == null
            ? allDevices
            : devicesForTree;

        final pagedDevices = _pagedDevices(listDevices);

        final selectedDevice = allDevices
            .cast<CatalogDeviceGroup?>()
            .firstWhere(
              (item) => item?.key == effectiveDeviceKey,
              orElse: () => null,
            );

        final selectedSignals =
            selectedDevice?.signals ?? const <CatalogTableRow>[];

        // Filter results khi chua chon device; bam device -> panel device.
        final showFilterResults = isGlobalFilterMode && selectedDevice == null;

        final dataSource = CatalogDataSource(rows: selectedSignals);

        // Dem cho header: moi signal cua cac device dang liet ke.
        final filterRows = showFilterResults
            ? <CatalogTableRow>[
                for (final device in listDevices) ...device.signals,
              ]
            : const <CatalogTableRow>[];

        // Dang loc va da bam mot nhom tree: chip "Box: <ten> ×" de bo chon.
        final selectedGroup = isGlobalFilterMode && effectiveTreeKey != null
            ? treeGroups.cast<CatalogTreeGroup?>().firstWhere(
                (group) => group?.key == effectiveTreeKey,
                orElse: () => null,
              )
            : null;

        // Bang: chi signal cua cac device tren trang hien tai.
        final filterPageRows = showFilterResults
            ? <CatalogTableRow>[
                for (final device in pagedDevices) ...device.signals,
              ]
            : const <CatalogTableRow>[];

        // So dem All / Online / Stale: tren rows CHUA loc status.
        final summary = CatalogSummary.fromRows(
          _prepareBaseRows(vm.items, vm.dataVersion),
        );

        final facilityOptions = _facilityOptions(vm.items);

        final categoryOptions = _categoryOptions(vm.items);

        final showPagination =
            _viewMode == UtilityCatalogViewMode.monitor &&
            showFilterResults &&
            _pageCount(listDevices.length) > 1;

        return UcsTypography(
          child: Container(
            decoration: BoxDecoration(
              color: Ucs.bg,
              borderRadius: BorderRadius.circular(Ucs.radiusCard),
              border: Border.all(color: Ucs.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _SignalMonitorTopBar(
                  refreshing: vm.refreshing,
                  error: vm.error,
                  summary: summary,
                  selectedStatus: _selectedStatus,
                  onStatusChanged: (value) {
                    setState(() {
                      _selectedStatus = value;
                      _resetNavigationSelection();
                    });
                  },
                  lastUpdated: _latestTime(rows),
                  lastRefreshAt: vm.lastRefreshAt,
                  onRefresh: _refresh,
                  viewMode: _viewMode,
                  onViewModeChanged: (value) {
                    if (_viewMode == value) return;

                    setState(() {
                      _viewMode = value;
                    });
                  },
                ),
                _SignalMonitorFilters(
                  searchController: _searchController,
                  searchFocus: _searchFocus,
                  facilityOptions: facilityOptions,
                  categoryOptions: categoryOptions,
                  selectedFacility: _selectedFacility,
                  selectedCategory: _selectedCategory,
                  hasActiveFilter: _hasActiveSearchOrFilter,
                  resultLabel: isGlobalFilterMode
                      ? '${summary.devices} devices · ${summary.signals} signals match'
                      : null,
                  onFacilityChanged: (value) {
                    setState(() {
                      _selectedFacility = value;
                      _selectedCategory = null;
                      _selectedScada = null;
                      _selectedBox = null;

                      _resetNavigationSelection();
                    });
                  },
                  onCategoryChanged: (value) {
                    setState(() {
                      _selectedCategory = value;
                      _selectedScada = null;
                      _selectedBox = null;

                      _resetNavigationSelection();
                    });
                  },
                  onClearFilters: _clearFilters,
                ),

                Expanded(
                  child: _viewMode == UtilityCatalogViewMode.monitor
                      ? CatalogSearchQuery(
                        query: _keyword,
                        child: Row(
                          children: [
                            // 1 cot dieu huong duy nhat: SCADA > Box > Device
                            // (truoc la 2 cot Tree + Device list).
                            SizedBox(
                              width: 290,
                              child: CatalogNavigatorPanel(
                                groups: treeGroups,
                                selectedTreeKey: effectiveTreeKey,
                                selectedDeviceKey: effectiveDeviceKey,
                                filtered: isGlobalFilterMode,
                                onBoxSelected: (key) {
                                  setState(() {
                                    _selectedTreeKey = key;
                                    _selectedDeviceKey = null;
                                    _devicePage = 0;
                                  });
                                },
                                onDeviceSelected: (treeKey, deviceKey) {
                                  setState(() {
                                    _selectedTreeKey = treeKey;
                                    _selectedDeviceKey = deviceKey;
                                  });
                                },
                              ),
                            ),

                            const VerticalDivider(
                              width: 1,
                              thickness: 1,
                              color: Ucs.border,
                            ),

                            Expanded(
                              child: CatalogSignalDetail(
                                device: selectedDevice,
                                dataSource: dataSource,
                                globalMode: showFilterResults,
                                rows: filterRows,
                                pageRows: filterPageRows,
                                deviceCount: listDevices.length,
                                pageDeviceCount: pagedDevices.length,
                                // Legend chart Filter results: mo panel device.
                                onOpenDevice: (key) {
                                  setState(() {
                                    _selectedDeviceKey = key;
                                  });
                                },
                                groupFilterLabel: selectedGroup == null
                                    ? null
                                    : 'Box: ${selectedGroup.boxId}',
                                onClearGroupFilter: selectedGroup == null
                                    ? null
                                    : () {
                                        setState(() {
                                          _selectedTreeKey = null;
                                          _selectedDeviceKey = null;
                                          _devicePage = 0;
                                        });
                                      },
                                // Dang xem 1 device tu Filter results: nut quay lai.
                                onBackToResults:
                                    isGlobalFilterMode && selectedDevice != null
                                    ? () {
                                        setState(() {
                                          _selectedDeviceKey = null;
                                        });
                                      }
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      )
                      : UtilityCatalogTreeView(
                          items: vm.items,
                          dataVersion: vm.dataVersion,
                        ),
                ),

                // Phan trang chi hien khi Filter results > 1 trang.
                if (showPagination)
                  _DevicePaginationBar(
                    totalItems: listDevices.length,
                    currentPage: _devicePage,
                    pageSize: _devicePageSize,
                    onPrevious: _devicePage <= 0
                        ? null
                        : () {
                            setState(() {
                              _devicePage--;
                              _selectedDeviceKey = null;
                            });
                          },
                    onNext: _devicePage >= _pageCount(listDevices.length) - 1
                        ? null
                        : () {
                            setState(() {
                              _devicePage++;
                              _selectedDeviceKey = null;
                            });
                          },
                    onPageSelected: (page) {
                      setState(() {
                        _devicePage = page;
                        _selectedDeviceKey = null;
                      });
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// VIEW MODEL
// ============================================================
// ============================================================
// VIEW MODEL
// ============================================================

/// Cap tree/device da duoc reconcile cho dataset hien tai.
@immutable
class _CatalogSelection {
  final String? treeKey;
  final String? deviceKey;

  const _CatalogSelection({required this.treeKey, required this.deviceKey});

  @override
  bool operator ==(Object other) {
    return other is _CatalogSelection &&
        other.treeKey == treeKey &&
        other.deviceKey == deviceKey;
  }

  @override
  int get hashCode => Object.hash(treeKey, deviceKey);
}

class _CatalogVm {
  final bool loading;
  final bool refreshing;
  final Object? error;

  final List<LatestFacilityDto> items;

  /*
   * Tăng mỗi khi LatestProvider nhận data mới.
   * Dùng để buộc cache của màn hình cập nhật.
   */
  final int dataVersion;

  /// Thoi diem refresh thanh cong gan nhat, dung cho tooltip nut refresh.
  final DateTime? lastRefreshAt;

  const _CatalogVm({
    required this.loading,
    required this.refreshing,
    required this.error,
    required this.items,
    required this.dataVersion,
    required this.lastRefreshAt,
  });
}

// ============================================================
// HEADER / FILTERS
// ============================================================
class _UtilityCatalogViewSwitcher extends StatelessWidget {
  final UtilityCatalogViewMode value;
  final ValueChanged<UtilityCatalogViewMode> onChanged;

  const _UtilityCatalogViewSwitcher({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ViewModeButton(
            icon: Icons.view_sidebar_rounded,
            tooltip: 'Monitor view',
            selected: value == UtilityCatalogViewMode.monitor,
            onTap: () => onChanged(UtilityCatalogViewMode.monitor),
          ),
          _ViewModeButton(
            icon: Icons.account_tree_rounded,
            tooltip: 'Tree view',
            selected: value == UtilityCatalogViewMode.tree,
            onTap: () => onChanged(UtilityCatalogViewMode.tree),
          ),
        ],
      ),
    );
  }
}

class _ViewModeButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _ViewModeButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 34,
          height: 30,
          decoration: BoxDecoration(
            color: selected ? Ucs.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: selected ? Border.all(color: Ucs.border) : null,
          ),
          child: Icon(icon, size: 17, color: selected ? Ucs.text : Ucs.muted),
        ),
      ),
    );
  }
}

/// Header gon: tieu de + bo dem trang thai (bam = loc) + thoi diem cap nhat.
/// Thay 3 o DEVICES / ONLINE / STALE (trung voi dong phu) + dropdown Status.
class _SignalMonitorTopBar extends StatelessWidget {
  final bool refreshing;
  final Object? error;
  final CatalogSummary summary;
  final String? selectedStatus;
  final ValueChanged<String?> onStatusChanged;
  final DateTime? lastUpdated;
  final DateTime? lastRefreshAt;
  final Future<void> Function() onRefresh;
  final UtilityCatalogViewMode viewMode;
  final ValueChanged<UtilityCatalogViewMode> onViewModeChanged;

  const _SignalMonitorTopBar({
    required this.refreshing,
    required this.error,
    required this.summary,
    required this.selectedStatus,
    required this.onStatusChanged,
    required this.lastUpdated,
    required this.lastRefreshAt,
    required this.onRefresh,
    required this.viewMode,
    required this.onViewModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final fresh = lastUpdated != null &&
        DateTime.now().difference(lastUpdated!.toLocal()) < const Duration(minutes: 2);

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Ucs.bg,
        border: Border(bottom: BorderSide(color: Ucs.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Ucs.water.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              border: Border.all(color: Ucs.water.withValues(alpha: .30)),
            ),
            child: const Icon(Icons.sensors_rounded, color: Ucs.water, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Signal monitor', style: Ucs.t18()),
                const SizedBox(height: 2),
                Text(
                  'Live PLC values  ·  ${summary.devices} devices  ·  '
                  '${summary.signals} signals',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t13(color: Ucs.muted),
                ),
              ],
            ),
          ),

          // All / Online / Stale: vua la so dem vua la bo loc trang thai.
          _StatusSegment(
            summary: summary,
            selected: selectedStatus,
            onChanged: onStatusChanged,
          ),
          const SizedBox(width: 16),

          // Cap nhat: cham xanh = du lieu moi (< 2 phut), cam = cu.
          Tooltip(
            message: 'Newest sample time among the listed signals',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fresh ? Ucs.good : Ucs.warn,
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fresh ? 'LIVE' : 'DATA DELAYED',
                      style: Ucs.t11(
                        color: fresh ? Ucs.good : Ucs.warn,
                        w: FontWeight.w600,
                      ).copyWith(letterSpacing: .6),
                    ),
                    Text(_formatTime(lastUpdated), style: Ucs.t15()),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Tooltip(
            message: _refreshTooltip(),
            child: SizedBox.square(
              dimension: 36,
              child: Material(
                color: error == null ? Ucs.surface : Ucs.warn.withValues(alpha: .12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Ucs.radiusControl),
                  side: const BorderSide(color: Ucs.border),
                ),
                child: InkWell(
                  onTap: refreshing ? null : onRefresh,
                  borderRadius: BorderRadius.circular(Ucs.radiusControl),
                  child: Center(
                    child: refreshing
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Ucs.muted,
                            ),
                          )
                        : Icon(
                            error == null ? Icons.refresh_rounded : Icons.cloud_off_rounded,
                            size: 18,
                            color: error == null ? Ucs.text : Ucs.warn,
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _UtilityCatalogViewSwitcher(value: viewMode, onChanged: onViewModeChanged),
        ],
      ),
    );
  }

  /*
   * Loi refresh khi da co data duoc bao o day (icon + tooltip), khong thay
   * the noi dung man hinh. _CatalogErrorState chi dung khi chua co data nao.
   */
  String _refreshTooltip() {
    if (refreshing) {
      return 'Refreshing...';
    }

    final stamp = lastRefreshAt == null ? 'never' : _formatTime(lastRefreshAt);

    if (error != null) {
      return 'Last refresh failed - showing data from $stamp';
    }

    return 'Refresh all data (last refresh $stamp)';
  }

  static String _formatTime(DateTime? time) {
    if (time == null) return '--:--:--';

    final local = time.toLocal();

    String two(int value) {
      return value.toString().padLeft(2, '0');
    }

    return '${two(local.hour)}:'
        '${two(local.minute)}:'
        '${two(local.second)}';
  }
}

/// [All 876] [● Online 876] [● Stale 0] - bam de loc; bam lai de bo loc.
class _StatusSegment extends StatelessWidget {
  final CatalogSummary summary;
  final String? selected;
  final ValueChanged<String?> onChanged;

  const _StatusSegment({
    required this.summary,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget item(String? value, String label, int count, Color? dot) {
      final active = selected == value;
      // Stale > 0 ma chua chon: to cam de gay chu y.
      final alert = value == 'Stale' && count > 0;

      return InkWell(
        onTap: () => onChanged(active && value != null ? null : value),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: active ? Ucs.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: active ? Border.all(color: Ucs.border) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot != null) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
                ),
                const SizedBox(width: 7),
              ],
              Text(
                label,
                style: Ucs.t13(
                  color: active ? Ucs.text : Ucs.muted,
                  w: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: Ucs.t15(
                  color: alert ? Ucs.warn : (active ? Ucs.text : Ucs.muted),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item(null, 'All', summary.signals, null),
          item('Online', 'Online', summary.online, Ucs.good),
          item('Stale', 'Stale', summary.stale, Ucs.warn),
        ],
      ),
    );
  }
}

/// Thanh loc gon: o tim kiem (chinh) + Facility + Category. SCADA / Box da
/// co o cot dieu huong ben trai nen bo dropdown trung lap.
class _SignalMonitorFilters extends StatelessWidget {
  final TextEditingController searchController;
  final FocusNode searchFocus;

  final List<String> facilityOptions;
  final List<String> categoryOptions;

  final String? selectedFacility;
  final String? selectedCategory;

  final bool hasActiveFilter;

  /// "12 devices · 40 signals match" khi dang loc.
  final String? resultLabel;

  final ValueChanged<String?> onFacilityChanged;
  final ValueChanged<String?> onCategoryChanged;

  final VoidCallback onClearFilters;

  const _SignalMonitorFilters({
    required this.searchController,
    required this.searchFocus,
    required this.facilityOptions,
    required this.categoryOptions,
    required this.selectedFacility,
    required this.selectedCategory,
    required this.hasActiveFilter,
    required this.resultLabel,
    required this.onFacilityChanged,
    required this.onCategoryChanged,
    required this.onClearFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Ucs.bg,
        border: Border(bottom: BorderSide(color: Ucs.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _CatalogSearchField(
              controller: searchController,
              focusNode: searchFocus,
            ),
          ),
          const SizedBox(width: 10),
          _FilterDropdown(
            width: 170,
            label: 'Facility',
            icon: Icons.factory_outlined,
            value: selectedFacility,
            items: facilityOptions,
            onChanged: onFacilityChanged,
          ),
          const SizedBox(width: 8),
          _FilterDropdown(
            width: 190,
            label: 'Category',
            icon: Icons.category_outlined,
            value: selectedCategory,
            items: categoryOptions,
            onChanged: onCategoryChanged,
          ),
          if (hasActiveFilter) ...[
            const SizedBox(width: 12),
            if (resultLabel != null)
              Text(resultLabel!, style: Ucs.t13(color: Ucs.muted)),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: onClearFilters,
              style: TextButton.styleFrom(foregroundColor: Ucs.text),
              icon: const Icon(Icons.close_rounded, size: 16),
              label: Text('Clear', style: Ucs.t13(w: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }
}

class _DevicePaginationBar extends StatelessWidget {
  final int totalItems;
  final int currentPage;
  final int pageSize;

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<int> onPageSelected;

  const _DevicePaginationBar({
    required this.totalItems,
    required this.currentPage,
    required this.pageSize,
    required this.onPrevious,
    required this.onNext,
    required this.onPageSelected,
  });

  int get pageCount {
    if (totalItems <= 0) return 1;

    return (totalItems / pageSize).ceil();
  }

  @override
  Widget build(BuildContext context) {
    final start = totalItems == 0 ? 0 : currentPage * pageSize + 1;

    final end = totalItems == 0
        ? 0
        : ((currentPage + 1) * pageSize).clamp(0, totalItems);

    final visiblePages = <int>[];

    final firstPage = (currentPage - 2).clamp(0, pageCount - 1);

    final lastPage = (firstPage + 4).clamp(0, pageCount - 1);

    for (var page = firstPage; page <= lastPage; page++) {
      visiblePages.add(page);
    }

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Ucs.bg,
        border: Border(top: BorderSide(color: Ucs.border)),
      ),
      child: Row(
        children: [
          Text(
            'Devices $start–$end of $totalItems',
            style: Ucs.t13(color: Ucs.muted),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Previous page',
            onPressed: onPrevious,
            color: Ucs.text,
            disabledColor: Ucs.border,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          for (final page in visiblePages)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _PageButton(
                page: page,
                selected: page == currentPage,
                onTap: () => onPageSelected(page),
              ),
            ),
          IconButton(
            tooltip: 'Next page',
            onPressed: onNext,
            color: Ucs.text,
            disabledColor: Ucs.border,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  final int page;
  final bool selected;
  final VoidCallback onTap;

  const _PageButton({
    required this.page,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 30,
      child: Material(
        color: selected ? Ucs.surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: selected ? Ucs.border : Colors.transparent),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Center(
            child: Text(
              '${page + 1}',
              style: Ucs.t13(
                color: selected ? Ucs.text : Ucs.muted,
                w: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CatalogSearchField extends StatelessWidget {
  final TextEditingController controller;

  final FocusNode focusNode;

  const _CatalogSearchField({required this.controller, required this.focusNode});

  @override
  Widget build(BuildContext context) {
    // ValueListenableBuilder: nut × hien / an ngay khi go (truoc chi doi khi
    // widget cha rebuild).
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => SizedBox(
        height: 36,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          style: Ucs.t15(w: FontWeight.w500),
          cursorColor: Ucs.water,
          decoration: InputDecoration(
            hintText: 'Search device, box, PLC address or signal name…',
            hintStyle: Ucs.t13(color: Ucs.muted.withValues(alpha: .7)),
            prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Ucs.muted),
            // O trong: goi y phim tat `/`; co chu: nut × (Esc).
            suffixIcon: value.text.isEmpty
                ? const _KeyHint('/')
                : IconButton(
                    tooltip: 'Clear search (Esc)',
                    onPressed: controller.clear,
                    icon: const Icon(Icons.close_rounded, size: 16, color: Ucs.muted),
                  ),
            filled: true,
            fillColor: Ucs.surface,
            contentPadding: EdgeInsets.zero,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              borderSide: const BorderSide(color: Ucs.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              borderSide: const BorderSide(color: Ucs.water),
            ),
          ),
        ),
      ),
    );
  }
}

/// Phim tat nho dang "phim ban phim" (vd `/`) trong o tim kiem.
class _KeyHint extends StatelessWidget {
  final String label;

  const _KeyHint(this.label);

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Press  to search, Esc to clear, Up / Down to switch device',
      child: Center(
        widthFactor: 1,
        child: Container(
          margin: const EdgeInsets.only(right: 10),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Ucs.border),
          ),
          child: Text(label, style: Ucs.t11(w: FontWeight.w600)),
        ),
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  static const String allValue = '__ALL__';

  final double width;
  final String label;
  final IconData icon;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  const _FilterDropdown({
    required this.width,
    required this.label,
    required this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final active = value != null;

    return SizedBox(
      width: width,
      height: 36,
      child: DropdownButtonFormField<String>(
        // Key theo gia tri: Clear / doi Facility thi o nay cap nhat ngay.
        key: ValueKey('$label-${value ?? allValue}'),
        initialValue: value ?? allValue,
        isExpanded: true,
        dropdownColor: Ucs.surface,
        iconEnabledColor: Ucs.muted,
        style: Ucs.t13(w: FontWeight.w600),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, size: 16, color: active ? Ucs.water : Ucs.muted),
          prefixIconConstraints: const BoxConstraints(minWidth: 34),
          filled: true,
          fillColor: active ? Ucs.water.withValues(alpha: .08) : Ucs.surface,
          contentPadding: const EdgeInsets.only(right: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
            borderSide: BorderSide(
              color: active ? Ucs.water.withValues(alpha: .5) : Ucs.border,
            ),
          ),
        ),
        items: [
          DropdownMenuItem<String>(
            value: allValue,
            child: Text('All ${label.toLowerCase()}'),
          ),
          ...items.map(
            (item) => DropdownMenuItem<String>(
              value: item,
              child: Text(item, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
        onChanged: (selected) {
          onChanged(selected == allValue ? null : selected);
        },
      ),
    );
  }
}

// ============================================================
// STATES
// ============================================================

class _CatalogLoadingState extends StatelessWidget {
  const _CatalogLoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox.square(
        dimension: 34,
        child: CircularProgressIndicator(strokeWidth: 2.8),
      ),
    );
  }
}

class _CatalogErrorState extends StatelessWidget {
  final Object error;
  final Future<void> Function() onRetry;

  const _CatalogErrorState({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.redAccent.withValues(alpha: .30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: Colors.redAccent,
              size: 38,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load utility table',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: .52),
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

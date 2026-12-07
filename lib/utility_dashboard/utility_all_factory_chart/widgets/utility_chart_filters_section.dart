import 'package:flutter/material.dart';

import '../../../utility_api/dio_client.dart';
import '../../utility_dashboard_common/chart_theme.dart';
import '../../utility_dashboard_fac_details/api/box_current_api.dart';
import '../../utility_dashboard_fac_details/models/box_current_info.dart';
import '../controllers/utility_chart_catalog_controller.dart';
import '../controllers/utility_chart_controller.dart';
import 'utility_chart_filters.dart';
import 'utility_glass_tab_row.dart';

// Màu nhãn điện áp: dịu, khác hẳn màu trạng thái (không đỏ/cam).
const _kVolt200 = Color(0xFF7DD3FC); // xanh băng nhạt
const _kVolt380 = Color(0xFFC4B5FD); // tím lavender nhạt

/// Immutable snapshot of everything [UtilityChartFilters] renders.
///
/// Value equality is what lets the section skip rebuilding the filter row when
/// an unrelated controller change (most importantly `changeView`) fires.
@immutable
class _FiltersVm {
  final bool expanded;

  final List<String> scadaTabs;
  final List<String> boxIdTabs;
  final List<String> boxDeviceTabs;

  final bool initialLoading;

  /// False while the stored catalog still belongs to a previous request
  /// (e.g. Water options during a Water -> Electricity switch).
  final bool catalogMatches;

  final int selectedCateIndex;
  final int selectedFacIndex;
  final int selectedScadaIndex;
  final int selectedBoxIdIndex;
  final int selectedBoxDeviceIndex;

  final bool selectedAllDevices;

  const _FiltersVm({
    required this.expanded,
    required this.scadaTabs,
    required this.boxIdTabs,
    required this.boxDeviceTabs,
    required this.initialLoading,
    required this.catalogMatches,
    required this.selectedCateIndex,
    required this.selectedFacIndex,
    required this.selectedScadaIndex,
    required this.selectedBoxIdIndex,
    required this.selectedBoxDeviceIndex,
    required this.selectedAllDevices,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is _FiltersVm &&
        other.expanded == expanded &&
        // Catalog lists are rebuilt as new unmodifiable instances only when the
        // catalog actually changes, so identity is the correct (and cheap)
        // comparison here.
        identical(other.scadaTabs, scadaTabs) &&
        identical(other.boxIdTabs, boxIdTabs) &&
        identical(other.boxDeviceTabs, boxDeviceTabs) &&
        other.initialLoading == initialLoading &&
        other.catalogMatches == catalogMatches &&
        other.selectedCateIndex == selectedCateIndex &&
        other.selectedFacIndex == selectedFacIndex &&
        other.selectedScadaIndex == selectedScadaIndex &&
        other.selectedBoxIdIndex == selectedBoxIdIndex &&
        other.selectedBoxDeviceIndex == selectedBoxDeviceIndex &&
        other.selectedAllDevices == selectedAllDevices;
  }

  @override
  int get hashCode => Object.hash(
    expanded,
    identityHashCode(scadaTabs),
    identityHashCode(boxIdTabs),
    identityHashCode(boxDeviceTabs),
    initialLoading,
    catalogMatches,
    selectedCateIndex,
    selectedFacIndex,
    selectedScadaIndex,
    selectedBoxIdIndex,
    selectedBoxDeviceIndex,
    selectedAllDevices,
  );
}

/// Rebuild boundary around [UtilityChartFilters].
///
/// The filter row depends on no view-related state, so a `changeView`
/// notification must not rebuild it. This widget listens to the controller but
/// only rebuilds its child when the filter-relevant snapshot actually changes.
class UtilityChartFiltersSection extends StatefulWidget {
  final UtilityChartController controller;
  final ChartTheme theme;

  const UtilityChartFiltersSection({
    super.key,
    required this.controller,
    required this.theme,
  });

  @override
  State<UtilityChartFiltersSection> createState() =>
      _UtilityChartFiltersSectionState();
}

class _UtilityChartFiltersSectionState
    extends State<UtilityChartFiltersSection> {
  late _FiltersVm _vm;

  // ---- Điện áp tủ (F2_Utility_Box_Master) - master tĩnh, cache theo fac ----
  static final Map<String, Future<Map<String, BoxCurrentInfo>>> _boxCache = {};
  static final _boxApi = BoxCurrentApi(DioClient.dio);

  Map<String, BoxCurrentInfo> _boxes = const {};
  String? _boxesFac;

  void _ensureBoxes(String fac) {
    if (_boxesFac == fac) return;
    _boxesFac = fac;
    _boxes = const {};

    final future = _boxCache.putIfAbsent(
      fac,
      () => _boxApi.getBoxCurrents(fac),
    );
    future
        .then((data) {
          if (!mounted || _boxesFac != fac) return;
          setState(() => _boxes = data);
        })
        .catchError((Object _) {
          // Lỗi API: bỏ cache để lần sau thử lại; chip vẫn hiển thị bình thường.
          _boxCache.remove(fac);
        });
  }

  BoxCurrentInfo? _boxOf(String label) {
    final key = label.trim().toUpperCase();
    final exact = _boxes[key];
    if (exact != null) return exact;

    // Device "P-1.6_ES35-SW" -> tủ "P-1.6".
    final cut = key.indexOf('_');
    return cut > 0 ? _boxes[key.substring(0, cut)] : null;
  }

  UtilityChipNote? _voltNote(String label) {
    final info = _boxOf(label);
    final v = info?.voltageV;
    if (info == null || v == null) return null;

    final rated = info.ratedCurrentA;
    return UtilityChipNote(
      text: '${v}V',
      color: v >= 300 ? _kVolt380 : _kVolt200,
      tooltip: [
        '${info.boxName.isEmpty ? info.boxId : info.boxName} · $v V',
        if (rated != null) 'Rated ${rated.toStringAsFixed(0)} A',
      ].join('\n'),
    );
  }

  @override
  void initState() {
    super.initState();

    _vm = _readVm();
    _ensureBoxes(widget.controller.selectedFac);
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant UtilityChartFiltersSection oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);

      widget.controller.addListener(_handleControllerChanged);
    }

    // Re-read on every parent rebuild as well as on notifications. The
    // listener already keeps _vm current, but refreshing here removes any
    // dependency on listener-vs-rebuild ordering, so the filter row can never
    // render a stale snapshot. Assigning outside setState is safe: we are
    // already inside a build pass triggered by the parent.
    _vm = _readVm();
  }

  _FiltersVm _readVm() {
    final controller = widget.controller;
    final catalog = controller.catalog;

    /*
     * Options SCADA/BOX/DEVICE được dựng từ catalog nên phụ thuộc request.
     * Khi đổi category, catalog cũ vẫn còn cho tới khi response mới về,
     * vì vậy phải so signature trước khi dùng.
     */
    final catalogMatches =
        catalog.loadedRequestSignature ==
        UtilityChartCatalogController.buildRequestSignature(
          facId: controller.selectedFac,
          cate: controller.selectedCate,
          importantOnly: controller.importantValue,
        );

    // Không dùng list cũ khi request đã đổi.
    final scadaTabs = catalogMatches ? catalog.scadaIds : const <String>[];
    final boxIdTabs = catalogMatches ? catalog.boxIds : const <String>[];
    final boxDeviceTabs = catalogMatches
        ? catalog.boxDeviceIds
        : const <String>[];

    final hasCatalog =
        scadaTabs.isNotEmpty ||
        boxIdTabs.isNotEmpty ||
        boxDeviceTabs.isNotEmpty;

    return _FiltersVm(
      expanded: controller.filtersExpanded,
      scadaTabs: scadaTabs,
      boxIdTabs: boxIdTabs,
      boxDeviceTabs: boxDeviceTabs,
      // Mismatch cũng là trạng thái "chưa có dữ liệu cho request này".
      initialLoading: !catalogMatches || (catalog.loading && !hasCatalog),
      catalogMatches: catalogMatches,
      selectedCateIndex: controller.selectedCateIndex,
      selectedFacIndex: controller.selectedFacIndex,
      // Index chỉ có nghĩa khi list thuộc đúng request.
      selectedScadaIndex: catalogMatches
          ? controller.safeIndex(
              controller.selectedScadaIndex,
              scadaTabs.length,
            )
          : 0,
      selectedBoxIdIndex: catalogMatches
          ? controller.safeIndex(
              controller.selectedBoxIdIndex,
              boxIdTabs.length,
            )
          : 0,
      selectedBoxDeviceIndex: catalogMatches
          ? controller.safeIndex(
              controller.selectedBoxDeviceIndex,
              boxDeviceTabs.length,
            )
          : 0,
      selectedAllDevices: controller.selectedAllDevices,
    );
  }

  void _handleControllerChanged() {
    if (!mounted) return;

    _ensureBoxes(widget.controller.selectedFac);

    final next = _readVm();
    if (next == _vm) return;

    setState(() {
      _vm = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return UtilityChartFilters(
      expanded: _vm.expanded,

      cateTabs: UtilityChartController.cateTabs,
      facTabs: UtilityChartController.facTabs,

      scadaTabs: _vm.scadaTabs,
      boxIdTabs: _vm.boxIdTabs,
      boxDeviceTabs: _vm.boxDeviceTabs,

      loadingScadas: _vm.initialLoading,
      loadingBoxes: _vm.initialLoading,

      selectedCateIndex: _vm.selectedCateIndex,
      selectedFacIndex: _vm.selectedFacIndex,
      selectedScadaIndex: _vm.selectedScadaIndex,
      selectedBoxIdIndex: _vm.selectedBoxIdIndex,
      selectedBoxDeviceIndex: _vm.selectedBoxDeviceIndex,

      selectedAllDevices: _vm.selectedAllDevices,

      onCateChanged: controller.changeCate,
      onFacChanged: controller.changeFacility,
      onScadaChanged: controller.changeScada,
      onBoxIdChanged: controller.changeBoxId,
      onBoxDeviceChanged: controller.changeDevice,

      onAllDevicesSelected: controller.selectAllDevices,

      theme: widget.theme,

      // Chỉ điện mới có khái niệm 200V / 380V.
      boxNoteOf: controller.selectedCateIndex == 0 && _boxes.isNotEmpty
          ? _voltNote
          : null,
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);

    super.dispose();
  }
}

import 'package:flutter/material.dart';

import '../../utility_dashboard_common/chart_theme.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../controllers/box_profile_store.dart';
import '../controllers/device_freshness_store.dart';
import '../controllers/utility_chart_catalog_controller.dart';
import '../controllers/utility_chart_controller.dart';
import '../models/signal_group.dart';
import 'utility_chart_filters.dart';
import 'utility_glass_tab_row.dart';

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

  final List<SignalGroup> signalGroups;
  final Map<SignalGroup, int> signalCounts;
  final int selectedSignalIndex;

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
    required this.signalGroups,
    required this.signalCounts,
    required this.selectedSignalIndex,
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
        identical(other.signalGroups, signalGroups) &&
        identical(other.signalCounts, signalCounts) &&
        other.selectedSignalIndex == selectedSignalIndex &&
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
    identityHashCode(signalGroups),
    identityHashCode(signalCounts),
    selectedSignalIndex,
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

  // Điện áp tủ (F2_Utility_Box_Master), dùng chung với thẻ chart.
  final _boxes = BoxProfileStore.instance;

  // Lần ghi gần nhất theo tủ / thiết bị -> nhãn NO DATA.
  final _fresh = DeviceFreshnessStore.instance;

  void _onBoxesChanged() {
    if (mounted) setState(() {});
  }

  UtilityChipNote? _voltNote(String label) {
    final info = _boxes.lookup(widget.controller.selectedFac, label);
    final v = info?.voltageV;
    if (info == null || v == null) return null;

    final rated = info.ratedCurrentA;
    return UtilityChipNote(
      text: '${v}V',
      color: voltClassColor(v),
      tooltip: [
        '${info.boxName.isEmpty ? info.boxId : info.boxName} · $v V',
        if (rated != null) 'Rated ${rated.toStringAsFixed(0)} A',
      ].join('\n'),
    );
  }

  /// Nhãn trạng thái data của chip; null = data bình thường / chưa biết.
  UtilityChipNote? _freshNote(String label) {
    final f = _fresh.lookup(widget.controller.selectedFac, label);
    if (f == null) return null;

    final now = DateTime.now();
    final since = _sinceText(f.lastAt, now);

    if (f.total > 1 && f.down > 0 && f.down < f.total) {
      return UtilityChipNote(
        text: '${f.down}/${f.total} NO DATA',
        color: Ucs.warn,
        tooltip:
            '${f.down} of ${f.total} devices in $label send no data '
            '(> ${DeviceFreshness.noDataAfter.inMinutes} min).\n'
            'Open DEVICE to see which one.',
      );
    }

    return switch (DeviceFreshness.stateOf(f.lastAt, now)) {
      FreshState.noData => UtilityChipNote(
        text: 'NO DATA',
        color: Ucs.limit,
        tooltip: '$label: no data $since.\nCheck the meter / SCADA link.',
      ),
      FreshState.late => UtilityChipNote(
        text: 'LATE ${_ageText(now.difference(f.lastAt!))}',
        color: Ucs.warn,
        tooltip: '$label: last data $since.',
      ),
      FreshState.ok => null,
    };
  }

  @override
  void initState() {
    super.initState();

    _vm = _readVm();
    _boxes.ensure(widget.controller.selectedFac);
    _boxes.addListener(_onBoxesChanged);
    _fresh.addListener(_onBoxesChanged);
    _fresh.watch(widget.controller.selectedFac);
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

    final signalGroups = catalogMatches
        ? catalog.signalGroups
        : const <SignalGroup>[];
    final selectedGroup = catalog.selectedSignalGroup;

    return _FiltersVm(
      signalGroups: signalGroups,
      signalCounts: catalogMatches
          ? catalog.signalGroupCounts
          : const <SignalGroup, int>{},
      selectedSignalIndex: selectedGroup == null
          ? -1
          : signalGroups.indexOf(selectedGroup),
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

    _boxes.ensure(widget.controller.selectedFac);
    _fresh.watch(widget.controller.selectedFac);

    final next = _readVm();
    if (next == _vm) return;

    setState(() {
      _vm = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final hasFresh = _fresh.hasFac(controller.selectedFac);

    final filters = UtilityChartFilters(
      expanded: _vm.expanded,

      cateTabs: UtilityChartController.cateTabs,
      facTabs: UtilityChartController.facTabs,

      scadaTabs: _vm.scadaTabs,
      boxIdTabs: _vm.boxIdTabs,
      boxDeviceTabs: _vm.boxDeviceTabs,

      signalTabs: [
        for (final g in _vm.signalGroups)
          SignalSegment(
            short: g.short,
            label: g.label,
            count: _vm.signalCounts[g] ?? 0,
          ),
      ],
      selectedSignalIndex: _vm.selectedSignalIndex,
      onSignalChanged: controller.changeSignalGroup,
      onAllSignalsSelected: controller.selectAllSignalGroups,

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
      boxNoteOf:
          controller.selectedCateIndex == 0 &&
              _boxes.hasFac(controller.selectedFac)
          ? _voltNote
          : null,
      boxAlertOf: hasFresh ? _freshNote : null,
    );

    final banner = hasFresh ? _banner() : null;
    if (banner == null) return filters;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [filters, const SizedBox(height: 8), banner],
    );
  }

  /// Thông báo ngay trên lưới chart khi tủ / thiết bị đang chọn mất data,
  /// để người xem hiểu vì sao chart trống (vẫn hiện khi ẩn filter).
  Widget? _banner() {
    final vm = _vm;
    if (!vm.catalogMatches) return null;

    final String? label;
    if (!vm.selectedAllDevices &&
        vm.selectedBoxDeviceIndex < vm.boxDeviceTabs.length) {
      label = vm.boxDeviceTabs[vm.selectedBoxDeviceIndex];
    } else if (vm.selectedBoxIdIndex < vm.boxIdTabs.length) {
      label = vm.boxIdTabs[vm.selectedBoxIdIndex];
    } else {
      label = null;
    }
    if (label == null) return null;

    final f = _fresh.lookup(widget.controller.selectedFac, label);
    if (f == null || f.down == 0) return null;

    final now = DateTime.now();
    final all = f.down == f.total;
    final color = all ? Ucs.limit : Ucs.warn;
    final text = all
        ? '$label sends no data ${_sinceText(f.lastAt, now)}. '
              'Charts stay empty until the meter / SCADA link is back.'
        : '${f.down} of ${f.total} devices in $label send no data. '
              'Pick a device to see which one.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .55)),
      ),
      child: Row(
        children: [
          Icon(
            all ? Icons.portable_wifi_off_rounded : Icons.warning_amber_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: .88),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _boxes.removeListener(_onBoxesChanged);
    _fresh.removeListener(_onBoxesChanged);

    super.dispose();
  }
}

String _two(int v) => v.toString().padLeft(2, '0');

String _ageText(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 48) return '${d.inHours}h';
  return '${d.inDays}d';
}

/// "since 08:12 · 10/12 (3h ago)" / "received yet".
String _sinceText(DateTime? at, DateTime now) {
  if (at == null) return 'received yet';
  final t = at.toLocal();
  return 'since ${_two(t.hour)}:${_two(t.minute)} · '
      '${_two(t.day)}/${_two(t.month)} (${_ageText(now.difference(at))} ago)';
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../utility_api/dio_client.dart';
import '../../utility_catalog/providers/latest_provider.dart';
import '../../shared/polling/dashboard_polling_intervals.dart';
import '../../shared/polling/polling_coordinator.dart';
import '../../shared/polling/polling_scope.dart';
import '../../shared/polling/polling_task_ids.dart';
import '../api/utility_period_api.dart';
import '../controllers/fac_detail_edit_controller.dart';
import '../helpers/fac_detail_formatters.dart';
import '../layout/fac_overlay_map.dart';
import '../layout/overlay_layout_store.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import '../mappers/fac_box_group_mapper.dart';
import '../mappers/latest_tree_device_mapper.dart';
import '../models/fac_box_view_data.dart';
import '../models/group_frame_types.dart';
import '../models/panel_rank_info.dart';
import '../models/period/utility_period_dashboard.dart';
import '../period/utility_period_overview_panel.dart';
import '../widgets/color_picker_dialog.dart';
import '../widgets/top_header.dart';

// ============================================================
// FAC DETAIL BODY
// ============================================================

class FacDetailBody extends StatefulWidget {
  final String facId;

  const FacDetailBody({super.key, required this.facId});

  @override
  State<FacDetailBody> createState() {
    return _FacDetailBodyState();
  }
}

// ============================================================
// STATE
// ============================================================

class _FacDetailBodyState extends State<FacDetailBody> {
  /// Id polling theo instance (xem PollingTaskIds.facilityLatestOf).
  late final String _pollTaskId = PollingTaskIds.facilityLatestOf(this);

  // ============================================================
  // UTILITY TYPE
  // ============================================================

  static const String _electricity = 'ELECTRICITY';

  String _utilityType = _electricity;

  // ============================================================
  // PERIOD API
  //
  // Tạo 1 lần.
  // Không new UtilityPeriodApi trong build().
  // ============================================================

  late final UtilityPeriodApi _periodApi;
  late final LatestProvider _latestProvider;
  late final PollingCoordinator _pollingCoordinator;

  // ============================================================
  // STORE
  // ============================================================

  OverlayGroupLayoutStore get _layoutStore {
    return context.read<OverlayGroupLayoutStore>();
  }

  FacDetailEditController get _editController {
    return context.read<FacDetailEditController>();
  }

  UtilityPeriodDashboard? _periodDashboard;
  Future<void> _latestRefreshQueue = Future<void>.value();

  // ============================================================
  // INIT
  // ============================================================

  void _onPeriodDashboardChanged(UtilityPeriodDashboard? data) {
    if (!mounted) {
      return;
    }

    setState(() {
      _periodDashboard = data;
    });
  }

  Map<String, PanelRankInfo> _buildPanelRanks(UtilityPeriodDashboard? data) {
    if (data == null || data.byBox.isEmpty) {
      return const {};
    }

    final sorted = [...data.byBox]
      ..removeWhere((item) => item.boxId.trim().isEmpty || item.total <= 0)
      ..sort((a, b) => b.total.compareTo(a.total));

    final result = <String, PanelRankInfo>{};

    for (var index = 0; index < sorted.length; index++) {
      final item = sorted[index];

      final key = _normalizeBoxId(item.boxId);

      result[key] = PanelRankInfo(
        rank: index + 1,
        boxId: item.boxId.trim(),
        value: item.total,
        unit: data.unit,
      );
    }

    return result;
  }

  String _normalizeBoxId(String? value) {
    return value?.trim().toUpperCase() ?? '';
  }

  @override
  void initState() {
    super.initState();

    _periodApi = UtilityPeriodApi(DioClient.dio);
    _latestProvider = context.read<LatestProvider>();
    _pollingCoordinator = context.read<PollingCoordinator>();
    _pollingCoordinator.register(
      id: _pollTaskId,
      scope: PollingScope.facilityDetail,
      interval: DashboardPollingIntervals.facilityLatest,
      action: () => _latestProvider.refreshFacility(widget.facId, silent: true),
    );
    _pollingCoordinator.activateScope(PollingScope.facilityDetail);

    _refreshFacility();
  }

  // ============================================================
  // FAC CHANGE
  // ============================================================

  @override
  void didUpdateWidget(covariant FacDetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.facId == widget.facId) {
      return;
    }

    _editController.reset();

    // Khi đổi FAC:
    // mặc định quay lại Electricity.
    _utilityType = _electricity;

    _refreshFacility();
  }

  // ============================================================
  // REFRESH LATEST FACILITY
  // ============================================================

  void _refreshFacility() {
    final facId = widget.facId;
    _pollingCoordinator.stop(_pollTaskId);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      _latestRefreshQueue = _latestRefreshQueue.then((_) async {
        if (!mounted || widget.facId != facId) return;

        await _latestProvider.refreshFacility(facId, silent: false);

        if (!mounted || widget.facId != facId) return;

        _pollingCoordinator.start(_pollTaskId);
      });
    });
  }

  @override
  void dispose() {
    _pollingCoordinator.stop(_pollTaskId);
    _pollingCoordinator.deactivateScope(PollingScope.facilityDetail);
    _pollingCoordinator.unregister(_pollTaskId);
    super.dispose();
  }

  // ============================================================
  // SET UTILITY
  // ============================================================

  void _setUtility(String value) {
    if (_utilityType == value) {
      return;
    }

    setState(() {
      _utilityType = value;

      // Không cho data utility cũ hiện tạm
      _periodDashboard = null;
    });

    _editController.clearSelection();
  }

  Map<String, FacBoxViewData> _filterBoxesByUtility(
    Map<String, FacBoxViewData> source,
  ) {
    final result = <String, FacBoxViewData>{};

    for (final entry in source.entries) {
      final box = entry.value;

      if (_isBoxForUtility(box: box, utilityType: _utilityType)) {
        result[entry.key] = box;
      }
    }

    return result;
  }

  bool _isBoxForUtility({
    required FacBoxViewData box,
    required String utilityType,
  }) {
    return (box.primaryCategory ?? '').trim().toUpperCase() ==
        utilityType.trim().toUpperCase();
  }

  // ============================================================
  // COLOR
  //
  // Controller / Store vẫn dùng tên boxDeviceId,
  // nhưng key thực tế hiện tại là boxId.
  // ============================================================

  Future<void> _pickColor() async {
    final boxId = _editController.editingBoxDeviceId;

    if (boxId == null || boxId.trim().isEmpty) {
      return;
    }

    final color = await showDialog<Color>(
      context: context,

      builder: (_) {
        return const ColorPickerDialog();
      },
    );

    if (!mounted || color == null) {
      return;
    }

    await _layoutStore.setGroupColor(
      facId: widget.facId,

      boxDeviceId: boxId.trim(),

      color: color,
    );
  }

  // ============================================================
  // SAVE DIRECTION
  // ============================================================

  Future<void> _saveDirection({
    required String boxId,
    required ArrowDirection direction,
  }) async {
    final normalizedBoxId = boxId.trim();

    if (normalizedBoxId.isEmpty) {
      return;
    }

    // Local update trước
    _editController.setLocalDirection(normalizedBoxId, direction);

    final position = _layoutStore.groupLayoutOf(widget.facId)[normalizedBoxId];

    // Chưa từng save position:
    // chỉ giữ direction local.
    if (position == null) {
      return;
    }

    await _savePosition(
      boxId: normalizedBoxId,
      position: position,
      direction: direction,
    );
  }

  // ============================================================
  // SAVE POSITION
  // ============================================================

  Future<void> _savePosition({
    required String boxId,
    required Offset position,
    required ArrowDirection direction,
  }) {
    final normalizedBoxId = boxId.trim();

    if (normalizedBoxId.isEmpty) {
      return Future<void>.value();
    }

    return _layoutStore.setGroupPos(
      facId: widget.facId,

      // Store vẫn tên boxDeviceId,
      // nhưng key hiện tại = boxId.
      boxDeviceId: normalizedBoxId,

      pos01: position,

      direction: direction,
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    // ==========================================================
    // PROVIDERS
    // ==========================================================

    final latestProvider = context.watch<LatestProvider>();

    final layoutStore = context.watch<OverlayGroupLayoutStore>();

    final editController = context.watch<FacDetailEditController>();

    final panelRanks = _buildPanelRanks(_periodDashboard);
    // ==========================================================
    // LATEST FACILITY
    // ==========================================================

    final facility = latestProvider.facilityOf(widget.facId);

    // ==========================================================
    // TREE -> DEVICES
    // ==========================================================

    final devicesById = LatestTreeDeviceMapper.mapFacility(facility);

    // ==========================================================
    // DEVICE -> BOX
    //
    // Ví dụ:
    //
    // DB-01_ES35-SW
    // DB-01_TEMP
    // DB-01_POWER
    //
    // => DB-01
    // ==========================================================
    final allBoxesById = FacBoxGroupMapper.groupDevices(devicesById);

    // ============================================================
    // FILTER THEO UTILITY ĐANG CHỌN
    // ============================================================

    final boxesById = _filterBoxesByUtility(allBoxesById);

    final boxIds = FacBoxGroupMapper.sortedKeys(boxesById);

    // ==========================================================
    // LAST UPDATED
    // ==========================================================

    final lastUpdated = LatestTreeDeviceMapper.latestRecordedAt(
      devicesById.values,
    );

    // ==========================================================
    // LAYOUT
    // ==========================================================

    final savedDirections = layoutStore.groupDirectionOf(widget.facId);

    final directions = <String, ArrowDirection>{
      ...savedDirections,
      ...editController.localDirections,
    };

    final groupLayout = layoutStore.groupLayoutOf(widget.facId);

    final groupColors = layoutStore.groupColorOf(widget.facId);

    // ==========================================================
    // EDIT SELECT
    // ==========================================================

    _ensureEditingBox(controller: editController, boxIds: boxIds);

    final editingBoxId = editController.editingBoxDeviceId;

    // ==========================================================
    // SCREEN
    // ==========================================================

    return UcsTypography(
      child: Scaffold(
        backgroundColor: Ucs.bg,
        // ========================================================
        // APP BAR
        // ========================================================
        appBar: AppBar(
          backgroundColor: Ucs.bg,

          surfaceTintColor: Colors.transparent,

          elevation: 0,

          scrolledUnderElevation: 0,

          toolbarHeight: 64,

          titleSpacing: 0,

          shape: const Border(bottom: BorderSide(color: Ucs.border)),

          leading: IconButton(
            tooltip: 'Back',

            icon: const Icon(Icons.arrow_back_rounded, color: Ucs.muted),

            onPressed: () {
              Navigator.of(context).pop();
            },
          ),

          title: TopHeader(
            // =========================================================
            // FAC
            // =========================================================
            facId: widget.facId,

            lastText: FacDetailFormatters.time(lastUpdated),

            // =========================================================
            // UTILITY
            // =========================================================
            utilityType: _utilityType,

            onUtilityChanged: _setUtility,

            // =========================================================
            // EDIT
            // =========================================================
            editMode: editController.editMode,

            onToggleEdit: editController.toggleEditMode,

            selectedDirection: editingBoxId == null
                ? ArrowDirection.right
                : directions[editingBoxId] ?? ArrowDirection.right,

            onPickColor: _pickColor,

            onChangeDirection: (direction) {
              final currentBoxId = editController.editingBoxDeviceId;

              if (currentBoxId == null) {
                return;
              }

              unawaited(
                _saveDirection(boxId: currentBoxId, direction: direction),
              );
            },
          ),
        ),

        // ========================================================
        // BODY
        //
        // Không còn utility selector ở đây.
        // ========================================================
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Ucs.gap),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;

                // ================================================
                // FACTORY MAP = 50%
                // ================================================

                final mapWidth = (width - Ucs.gap) * .5;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    // ===========================================
                    // LEFT
                    // FACTORY LAYOUT
                    // ===========================================
                    SizedBox(
                      width: mapWidth,

                      child: _MapCard(
                        panelCount: boxIds.length,

                        editMode: editController.editMode,

                        utilityType: _utilityType,

                        child: FacOverlayMap(
                          facId: widget.facId,

                          boxIds: boxIds,

                          boxesById: boxesById,

                          // ✅ thêm
                          panelRanks: panelRanks,

                          groupLayout: groupLayout,

                          directions: directions,

                          colors: groupColors,

                          editMode: editController.editMode,

                          editingBoxId: editingBoxId,

                          onPickEditingBox: (boxId) {
                            editController.selectDevice(boxId);
                          },

                          onUpdateGroupPosition:
                              ({required boxDeviceId, required position}) {
                                final boxId = boxDeviceId.trim();

                                final direction =
                                    directions[boxId] ?? ArrowDirection.right;

                                return _savePosition(
                                  boxId: boxId,
                                  position: position,
                                  direction: direction,
                                );
                              },
                        ),
                      ),
                    ),

                    // ===========================================
                    // GAP
                    // ===========================================
                    const SizedBox(width: Ucs.gap),

                    // ===========================================
                    // RIGHT
                    // UTILITY OVERVIEW
                    // ===========================================
                    Expanded(
                      child: UtilityPeriodOverviewPanel(
                        facId: widget.facId,

                        utilityType: _utilityType,

                        // Không tạo API mới mỗi build.
                        api: _periodApi,
                        onDataChanged: _onPeriodDashboardChanged,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // AUTO SELECT BOX KHI BẬT EDIT
  // ============================================================

  void _ensureEditingBox({
    required FacDetailEditController controller,

    required List<String> boxIds,
  }) {
    if (!controller.editMode) {
      return;
    }

    if (controller.editingBoxDeviceId != null) {
      return;
    }

    if (boxIds.isEmpty) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      controller.ensureSelected(boxIds);
    });
  }
}

// ============================================================
// MAP CARD
//
// Khung ban do theo style Overview: tieu de + so panel + goi y thao tac
// (che do edit: goi y keo tha, mau cam).
// ============================================================

class _MapCard extends StatelessWidget {
  final int panelCount;
  final bool editMode;
  final String utilityType;
  final Widget child;

  const _MapCard({
    required this.panelCount,
    required this.editMode,
    required this.utilityType,
    required this.child,
  });

  Color get _accent {
    final v = utilityType.trim().toUpperCase();
    if (v.contains('WATER')) return Ucs.water;
    if (v.contains('AIR')) return Ucs.air;
    return Ucs.elec;
  }

  @override
  Widget build(BuildContext context) {
    final hint = editMode
        ? 'Drag a label to move it · pick color / arrow in the top bar'
        : 'Click a label for live signals · scroll to zoom';

    return Container(
      decoration: Ucs.card(
        borderColor: editMode ? Ucs.warn.withValues(alpha: .55) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Ucs.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: _accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Text('Factory layout', style: Ucs.t15()),
                const SizedBox(width: 8),
                Text(
                  '· $panelCount panel${panelCount == 1 ? '' : 's'}',
                  style: Ucs.t13(color: Ucs.muted),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Icon(
                        editMode
                            ? Icons.open_with_rounded
                            : Icons.touch_app_outlined,
                        size: 14,
                        color: editMode ? Ucs.warn : Ucs.muted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Ucs.t11(
                            color: editMode ? Ucs.warn : Ucs.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

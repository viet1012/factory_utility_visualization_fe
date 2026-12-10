import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../utility_api/dio_client.dart';
import '../../utility_catalog/providers/latest_provider.dart';
import '../../shared/polling/dashboard_polling_intervals.dart';
import '../../shared/polling/polling_coordinator.dart';
import '../../shared/polling/polling_scope.dart';
import '../../shared/polling/polling_task_ids.dart';
import '../api/box_current_api.dart';
import '../api/utility_period_api.dart';
import '../controllers/fac_detail_edit_controller.dart';
import '../helpers/fac_detail_formatters.dart';
import '../layout/fac_overlay_map.dart';
import '../layout/overlay_layout_store.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../utility_dashboard_overview/main_layout/ucs_widgets.dart';
import '../mappers/fac_box_group_mapper.dart';
import '../mappers/latest_tree_device_mapper.dart';
import '../models/box_current_info.dart';
import '../models/fac_box_view_data.dart';
import '../models/group_frame_types.dart';
import '../models/panel_rank_info.dart';
import '../models/period/utility_period_dashboard.dart';
import '../period/utility_period_overview_panel.dart';
import '../widgets/box_current_table.dart';
import '../widgets/color_picker_dialog.dart';
import '../widgets/fac_detail_skeleton.dart';
import '../widgets/hover_box_panel.dart';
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
  // BOX CURRENT (dòng điện hiện tại / % tải theo tủ)
  //
  // Key = box_id upper-case. Lỗi API: giữ giá trị cũ, map vẫn chạy.
  // ============================================================

  late final BoxCurrentApi _boxCurrentApi;
  Map<String, BoxCurrentInfo> _boxCurrents = const {};

  Future<void> _loadBoxCurrents(String facId) async {
    try {
      final data = await _boxCurrentApi.getBoxCurrents(facId);

      if (!mounted || widget.facId != facId) return;

      setState(() {
        _boxCurrents = data;
      });
    } catch (e) {
      debugPrint('box-current $facId: $e');
    }
  }

  Future<void> _refreshLatestAndCurrents(String facId, {required bool silent}) {
    return Future.wait([
      _latestProvider.refreshFacility(facId, silent: silent),
      _loadBoxCurrents(facId),
    ]);
  }

  // ============================================================
  // LOADING LAN DAU
  //
  // Noi dung that van build ngam (de tai data + anh map) nhung an di; phu
  // skeleton len tren. Du 3 phan (live, current, report) -> fade sang data
  // that 1 lan, khong con hien tung phan / nhay layout. Toi da 12s.
  // ============================================================

  int _loadGen = 0;
  bool _latestSettled = false;
  bool _currentsSettled = false;
  bool _periodSettled = false;
  bool _ready = false;
  bool _revealScheduled = false;
  bool _skeletonGone = false;
  Timer? _readyTimeout;

  void _beginInitialLoad() {
    _loadGen++;
    _latestSettled = false;
    _currentsSettled = false;
    _periodSettled = false;
    _ready = false;
    _revealScheduled = false;
    _skeletonGone = false;

    final gen = _loadGen;
    _readyTimeout?.cancel();
    _readyTimeout = Timer(const Duration(seconds: 12), () => _reveal(gen));
  }

  Future<void> _settle(Future<void> future, VoidCallback mark, int gen) async {
    try {
      await future;
    } catch (e) {
      debugPrint('fac detail init: $e');
    }
    if (!mounted || gen != _loadGen) return;
    setState(mark);
  }

  void _onPeriodSettled() {
    if (_periodSettled || !mounted) return;
    setState(() => _periodSettled = true);
  }

  void _maybeReveal({required bool liveDone}) {
    if (_ready || _revealScheduled) return;
    if (!liveDone || !_currentsSettled || !_periodSettled) return;

    _revealScheduled = true;
    final gen = _loadGen;
    // cho map / label kip layout xong roi moi hien
    Future<void>.delayed(const Duration(milliseconds: 250), () => _reveal(gen));
  }

  void _reveal(int gen) {
    if (!mounted || gen != _loadGen || _ready) return;
    _readyTimeout?.cancel();
    setState(() => _ready = true);
  }

  Widget _withLoading({required Widget content, required bool liveDone}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: !_ready,
          child: AnimatedSlide(
            offset: _ready ? Offset.zero : const Offset(0, .006),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: _ready ? 1 : 0,
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              child: content,
            ),
          ),
        ),
        if (!_skeletonGone)
          IgnorePointer(
            ignoring: _ready,
            child: AnimatedOpacity(
              opacity: _ready ? 0 : 1,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOut,
              onEnd: () {
                if (_ready && mounted) setState(() => _skeletonGone = true);
              },
              child: FacDetailSkeleton(
                facId: widget.facId,
                liveDone: liveDone,
                currentsDone: _currentsSettled,
                reportDone: _periodSettled,
              ),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // FOCUS PANEL
  //
  // Click hàng By panel / heatmap / Top panel / bảng current
  // -> map mở box tương ứng. _selectedPanel (upper-case) do map báo lại,
  // dùng để tô sáng hàng ở mọi list.
  // ============================================================

  String? _focusBoxId;
  int _focusSerial = 0;
  String? _selectedPanel;

  /// Box id (upper-case) đang có trên map, cập nhật mỗi lần build.
  Set<String> _mapBoxKeys = const {};

  void _focusPanel(String boxId) {
    final key = _normalizeBoxId(boxId);
    if (key.isEmpty) return;

    if (_editController.editMode) return;

    if (!_mapBoxKeys.contains(key)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${boxId.trim()} is not on the factory layout'),
            behavior: SnackBarBehavior.floating,
            width: 360,
            duration: const Duration(seconds: 2),
          ),
        );
      return;
    }

    setState(() {
      _focusBoxId = key;
      _focusSerial++;
      _selectedPanel = key;
    });
  }

  /// Nút X trên panel chi tiết: báo map đóng (focusBoxId null + serial mới).
  void _closeDetail() {
    setState(() {
      _focusBoxId = null;
      _focusSerial++;
      _selectedPanel = null;
    });
  }

  FacBoxViewData? _detailBoxOf(Map<String, FacBoxViewData> boxesById) {
    final key = _selectedPanel;
    if (key == null || _editController.editMode) return null;

    for (final entry in boxesById.entries) {
      if (_normalizeBoxId(entry.key) == key) {
        return entry.value.signals.isEmpty ? null : entry.value;
      }
    }
    return null;
  }

  void _onMapSelectionChanged(String? boxId) {
    final key = boxId == null ? null : _normalizeBoxId(boxId);
    if (key == _selectedPanel) return;

    setState(() {
      _selectedPanel = key;
    });
  }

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
    _boxCurrentApi = BoxCurrentApi(DioClient.dio);
    _latestProvider = context.read<LatestProvider>();
    _pollingCoordinator = context.read<PollingCoordinator>();
    _pollingCoordinator.register(
      id: _pollTaskId,
      scope: PollingScope.facilityDetail,
      interval: DashboardPollingIntervals.facilityLatest,
      action: () => _refreshLatestAndCurrents(widget.facId, silent: true),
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
    _boxCurrents = const {};
    _focusBoxId = null;
    _selectedPanel = null;

    _refreshFacility();
  }

  // ============================================================
  // REFRESH LATEST FACILITY
  // ============================================================

  void _refreshFacility() {
    final facId = widget.facId;
    _pollingCoordinator.stop(_pollTaskId);
    _beginInitialLoad();
    final gen = _loadGen;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      _latestRefreshQueue = _latestRefreshQueue.then((_) async {
        if (!mounted || widget.facId != facId) return;

        await Future.wait([
          _settle(
            _latestProvider.refreshFacility(facId, silent: false),
            () => _latestSettled = true,
            gen,
          ),
          _settle(_loadBoxCurrents(facId), () => _currentsSettled = true, gen),
        ]);

        if (!mounted || widget.facId != facId) return;

        _pollingCoordinator.start(_pollTaskId);
      });
    });
  }

  @override
  void dispose() {
    _readyTimeout?.cancel();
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
      _focusBoxId = null;
      _selectedPanel = null;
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

    final liveDone = facility != null || _latestSettled;
    _maybeReveal(liveDone: liveDone);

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

    _mapBoxKeys = boxIds.map(_normalizeBoxId).toSet();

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
            child: _withLoading(
              liveDone: liveDone,
              content: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;

                  // ================================================
                  // PANEL CHI TIẾT (live signal) nằm giữa map và report
                  // khi đang chọn 1 box; map + report chia đôi phần còn lại.
                  // ================================================

                  final detailBox = _detailBoxOf(boxesById);

                  final detailWidth = detailBox == null
                      ? 0.0
                      : (width * .22).clamp(360.0, 440.0);

                  final mapWidth =
                      (width -
                          Ucs.gap -
                          (detailBox == null ? 0 : detailWidth + Ucs.gap)) *
                      .5;

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,

                    children: [
                      // ===========================================
                      // LEFT
                      // FACTORY LAYOUT
                      // ===========================================
                      SizedBox(
                        width: mapWidth,

                        child: _withCurrentTable(
                          height: constraints.maxHeight,
                          boxIds: boxIds,
                          map: _MapCard(
                            panelCount: boxIds.length,

                            editMode: editController.editMode,

                            utilityType: _utilityType,

                            child: FacOverlayMap(
                              facId: widget.facId,

                              boxIds: boxIds,

                              boxesById: boxesById,

                              // ✅ thêm
                              panelRanks: panelRanks,

                              boxCurrents: _boxCurrents,

                              groupLayout: groupLayout,

                              directions: directions,

                              colors: groupColors,

                              editMode: editController.editMode,

                              editingBoxId: editingBoxId,

                              focusBoxId: _focusBoxId,

                              focusSerial: _focusSerial,

                              onSelectedBoxChanged: _onMapSelectionChanged,

                              // Bảng signal hiện ở cột giữa, không đè map.
                              inlineDetail: false,

                              onPickEditingBox: (boxId) {
                                editController.selectDevice(boxId);
                              },

                              onUpdateGroupPosition:
                                  ({required boxDeviceId, required position}) {
                                    final boxId = boxDeviceId.trim();

                                    final direction =
                                        directions[boxId] ??
                                        ArrowDirection.right;

                                    return _savePosition(
                                      boxId: boxId,
                                      position: position,
                                      direction: direction,
                                    );
                                  },
                            ),
                          ),
                        ),
                      ),

                      // ===========================================
                      // MIDDLE: LIVE SIGNALS CỦA BOX ĐANG CHỌN
                      // ===========================================
                      if (detailBox != null) ...[
                        const SizedBox(width: Ucs.gap),
                        SizedBox(
                          width: detailWidth,
                          child: HoverBoxPanel(
                            docked: true,
                            boxId: detailBox.boxId,
                            scadaId: detailBox.scadaText,
                            rows: detailBox.signals,
                            category: detailBox.primaryCategory,
                            onClose: _closeDetail,
                          ),
                        ),
                      ],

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

                          selectedBoxId: _selectedPanel,

                          onPanelTap: _focusPanel,
                          onSettled: _onPeriodSettled,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // MAP + BẢNG DÒNG ĐIỆN
  //
  // Chỉ các tủ đang hiện trên map (theo utility đang chọn) và có trong
  // F2_Utility_Box_Master. Không có tủ nào / đang edit layout -> chỉ map.
  // ============================================================

  Widget _withCurrentTable({
    required double height,
    required List<String> boxIds,
    required Widget map,
  }) {
    final visible = boxIds.map(_normalizeBoxId).toSet();

    final items = _boxCurrents.entries
        .where((e) => visible.contains(e.key))
        .map((e) => e.value)
        .toList();

    if (items.isEmpty || _editController.editMode) {
      return map;
    }

    // header 44 + column header 30 + row 30 / tủ, tối đa ~40% chiều cao
    final maxHeight = height * .4 < 140.0 ? 140.0 : height * .4;

    final tableHeight = (74.0 + items.length * 30 + 2).clamp(140.0, maxHeight);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: map),
        const SizedBox(height: Ucs.gap),
        SizedBox(
          height: tableHeight,
          child: BoxCurrentTable(
            items: items,
            selectedBoxId: _selectedPanel,
            onPanelTap: _focusPanel,
          ),
        ),
      ],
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
        : 'Click a label or any panel row for live signals · scroll to zoom';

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

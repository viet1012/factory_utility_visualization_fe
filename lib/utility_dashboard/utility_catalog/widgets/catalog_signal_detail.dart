import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

import '../../shared/charts/value_format.dart';
import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../catalog_view_models.dart';
import '../providers/filter_chart_controller.dart';
import '../providers/signal_history_controller.dart';
import 'filter_results/catalog_filter_results_grid.dart';
import 'filter_results/chart/filter_chart_groups.dart' show pluralize;
import 'filter_results/chart/filter_chart_view.dart';
import 'filter_results/filter_header_status.dart';
import 'filter_results/filter_result_cells.dart';
import 'signal_chart/signal_chart_controls.dart';
import 'signal_chart/signal_chart_view.dart';
import 'signal_chart/signal_status_chips.dart';

class CatalogSignalDetail extends StatelessWidget {
  final CatalogDeviceGroup? device;
  final CatalogDataSource dataSource;

  /// Dang hien thi ket qua loc toan cuc thay vi mot device.
  final bool globalMode;

  /// Moi dong khop filter, dung de tinh badge trong global mode.
  final List<CatalogTableRow> rows;

  /// Dong cua cac device tren trang hien tai: noi dung bang Filter results.
  final List<CatalogTableRow> pageRows;

  /// So device khop filter / so device cua trang hien tai.
  final int deviceCount;
  final int pageDeviceCount;

  /// Khac null khi dang xem mot device mo tu Filter results.
  final VoidCallback? onBackToResults;

  /// Dang loc va da chon mot nhom tree: nhan chip (vd "Box: X") va ham
  /// bo chon de quay ve moi device khop filter.
  final String? groupFilterLabel;
  final VoidCallback? onClearGroupFilter;

  /// Mo panel device tu Filter results (legend cua che do Chart).
  final ValueChanged<String>? onOpenDevice;

  const CatalogSignalDetail({
    required this.device,
    required this.dataSource,
    this.globalMode = false,
    this.rows = const <CatalogTableRow>[],
    this.pageRows = const <CatalogTableRow>[],
    this.deviceCount = 0,
    this.pageDeviceCount = 0,
    this.onBackToResults,
    this.groupFilterLabel,
    this.onClearGroupFilter,
    this.onOpenDevice,
  });

  @override
  Widget build(BuildContext context) {
    final selectedDevice = device;

    if (!globalMode && selectedDevice == null) {
      return const _NoDeviceSelected();
    }

    final now = DateTime.now();

    final signalCount = globalMode ? rows.length : selectedDevice!.signalCount;

    final onlineCount = globalMode
        ? rows.where((row) => !row.isStaleAt(now)).length
        : selectedDevice!.onlineCount;

    final staleCount = globalMode
        ? rows.where((row) => row.isStaleAt(now)).length
        : selectedDevice!.staleCount;

    final titleText = globalMode
        ? 'Filter results'
        : selectedDevice!.boxDeviceId;

    /*
     * Chart chi co nghia cho mot device: global filter mode luon hien bang
     * (toggle bi an), nhung lua chon cua nguoi dung van duoc giu trong
     * controller cho lan quay lai normal mode.
     */
    final viewMode = context
        .select<SignalHistoryController, CatalogDetailViewMode>(
          (controller) => controller.viewMode,
        );

    final showChart = !globalMode && viewMode == CatalogDetailViewMode.chart;

    // Filter results co toggle Table | Chart rieng (nhieu device / nhom).
    final filterViewMode = context
        .select<FilterChartController, CatalogDetailViewMode>(
          (controller) => controller.viewMode,
        );

    final showFilterChart =
        globalMode && filterViewMode == CatalogDetailViewMode.chart;

    // Moi dong cung mot SCADA: an cot SCADA, ghi SCADA o header.
    final pageScadas = {for (final row in pageRows) row.scadaId};
    final singleScada = pageScadas.length == 1 ? pageScadas.first : null;

    // Filter results: "Water › SCADA A5 · 9 devices · 19 signals".
    final categories = {for (final row in rows) row.category};
    final scadas = {for (final row in rows) row.scadaId};

    final subtitleText = globalMode
        ? [
            [
              if (categories.length == 1) categories.first,
              if (scadas.length == 1) 'SCADA ${scadas.first}',
            ].join('  ›  '),
            pluralize(deviceCount, 'device'),
            pluralize(signalCount, 'signal'),
            if (!showFilterChart && pageDeviceCount < deviceCount)
              'showing $pageDeviceCount on this page',
          ].where((part) => part.isNotEmpty).join('  ·  ')
        : [
            selectedDevice!.facility,
            selectedDevice.category,
            selectedDevice.scadaId,
            selectedDevice.boxId,
          ].where((part) => part.trim().isNotEmpty).join('  ›  ');

    final isEmpty = globalMode ? rows.isEmpty : selectedDevice!.signals.isEmpty;

    return Container(
      color: Ucs.bg,
      child: Column(
        children: [
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: Ucs.bg,
              border: Border(bottom: BorderSide(color: Ucs.border)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final headerWidth = constraints.maxWidth;

                return Row(
                  children: [
                    if (onBackToResults != null) ...[
                      IconButton(
                        tooltip: 'Back to filter results',
                        onPressed: onBackToResults,
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Ucs.muted,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  titleText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Ucs.t18(),
                                ),
                              ),
                              // Signal STATUS (vd Slave ID): chip thay cho the.
                              if (!globalMode)
                                Flexible(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: DeviceStatusChips(
                                      device: selectedDevice!,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Ucs.t13(color: Ucs.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Phan dieu khien ben phai: toi da 70% be ngang, cuon ngang
                    // khi panel hep.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: headerWidth * .7),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        child: Row(
                          children: [
                            if (globalMode &&
                                groupFilterLabel != null &&
                                onClearGroupFilter != null) ...[
                              _GroupFilterChip(
                                label: groupFilterLabel!,
                                onClear: onClearGroupFilter!,
                              ),
                              const SizedBox(width: 10),
                            ],
                            // Device: "Updated 12s ago" chay theo giay.
                            if (!globalMode) ...[
                              _LiveAge(time: selectedDevice!.lastUpdated),
                              const SizedBox(width: 12),
                            ],
                            HeaderPill(
                              label: '$onlineCount/$signalCount online',
                              color: kOnlinePillColor,
                            ),
                            if (staleCount > 0)
                              HeaderPill(
                                label: '$staleCount stale',
                                color: kStalePillColor,
                              ),
                            if (globalMode) FilterThresholdPills(rows: rows),
                            const SizedBox(width: 6),
                            if (showChart) ...[
                              const SignalChartHeaderControls(),
                              const SizedBox(width: 8),
                            ],
                            if (showFilterChart) ...[
                              const FilterChartRangeChips(),
                              const SizedBox(width: 8),
                            ],
                            if (globalMode)
                              _DetailViewToggle(
                                value: filterViewMode,
                                onChanged: context
                                    .read<FilterChartController>()
                                    .setViewMode,
                              )
                            else
                              _DetailViewToggle(
                                value: viewMode,
                                onChanged: context
                                    .read<SignalHistoryController>()
                                    .setViewMode,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: isEmpty
                ? const _CatalogEmptyState()
                : showChart
                // Chart tu lam moi theo range (xem SignalChartView), khong
                // reload theo moi lan /latest cap nhat.
                ? SignalChartView(device: selectedDevice!)
                : showFilterChart
                ? FilterChartView(
                    rows: rows,
                    onOpenDevice: onOpenDevice ?? (_) {},
                  )
                : globalMode
                ? CatalogFilterResultsGrid(
                    rows: pageRows,
                    showScada: singleScada == null,
                  )
                : CatalogSignalGrid(source: dataSource),
          ),
        ],
      ),
    );
  }
}

class CatalogSignalGrid extends StatelessWidget {
  final CatalogDataSource source;

  /// Trong global mode can them cot nguon goc de phan biet cac device.
  final bool globalMode;

  const CatalogSignalGrid({required this.source, this.globalMode = false});

  // Cot co dinh; SIGNAL lay phan con lai (bang tran het be ngang, khong con
  // khoang trong ben phai nhu truoc).
  static const double _plc = 104;
  static const double _value = 170;
  static const double _updated = 150;
  static const double _status = 120;
  static const double _origin = 150;
  static const double _signalMin = 280;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fixed = _plc + _value + _updated + _status + (globalMode ? _origin * 3 : 0);
        final signalWidth = (constraints.maxWidth - fixed - 2).clamp(_signalMin, double.infinity);

        return SfDataGrid(
          source: source,
          allowSorting: true,
          allowMultiColumnSorting: true,
          rowHeight: 52,
          headerRowHeight: 40,
          /*
           * Normal mode: dong bang PLC (cot dau tien).
           * Global mode: dong bang ca khoi nguon goc SCADA + BOX + DEVICE
           * de van biet moi dong thuoc thiet bi nao khi cuon ngang.
           */
          frozenColumnsCount: globalMode ? 3 : 1,
          columnWidthMode: ColumnWidthMode.none,
          // Khong ke luoi: phan dong bang nen xen ke (gon, khong vien trang).
          gridLinesVisibility: GridLinesVisibility.none,
          headerGridLinesVisibility: GridLinesVisibility.none,
          horizontalScrollPhysics: const ClampingScrollPhysics(),
          verticalScrollPhysics: const ClampingScrollPhysics(),
          columns: [
            if (globalMode) ...[
              GridColumn(
                columnName: 'scadaId',
                width: _origin,
                label: const _GridHeader(label: 'SCADA'),
              ),
              GridColumn(
                columnName: 'boxId',
                width: _origin,
                label: const _GridHeader(label: 'BOX'),
              ),
              GridColumn(
                columnName: 'boxDeviceId',
                width: _origin,
                label: const _GridHeader(label: 'DEVICE'),
              ),
            ],
            GridColumn(
              columnName: 'plcAddress',
              width: _plc,
              label: const _GridHeader(label: 'PLC'),
            ),
            GridColumn(
              columnName: 'signalName',
              width: signalWidth,
              label: const _GridHeader(label: 'SIGNAL'),
            ),
            GridColumn(
              columnName: 'value',
              width: _value,
              label: const _GridHeader(label: 'VALUE', alignRight: true),
            ),
            GridColumn(
              columnName: 'updated',
              width: _updated,
              label: const _GridHeader(label: 'UPDATED'),
            ),
            GridColumn(
              columnName: 'status',
              width: _status,
              label: const _GridHeader(label: 'STATUS'),
            ),
          ],
        );
      },
    );
  }
}

/// Chip nhom tree dang chon trong Filter results; bam × de bo chon.
class _GroupFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onClear;

  const _GroupFilterChip({required this.label, required this.onClear});

  @override
  Widget build(BuildContext context) {
    const color = Ucs.water;

    return Container(
      height: 30,
      padding: const EdgeInsets.only(left: 10, right: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: .30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: Ucs.t13(color: color, w: FontWeight.w600)),
          IconButton(
            tooltip: 'Show all matching devices',
            onPressed: onClear,
            iconSize: 15,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 26, height: 26),
            icon: const Icon(Icons.close_rounded, color: color),
          ),
        ],
      ),
    );
  }
}

/// Toggle Table | Chart o header panel chi tiet (kieu UcsSegmented).
class _DetailViewToggle extends StatelessWidget {
  final CatalogDetailViewMode value;
  final ValueChanged<CatalogDetailViewMode> onChanged;

  const _DetailViewToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DetailViewButton(
            icon: Icons.table_rows_rounded,
            label: 'Table',
            selected: value == CatalogDetailViewMode.table,
            onTap: () => onChanged(CatalogDetailViewMode.table),
          ),
          _DetailViewButton(
            icon: Icons.show_chart_rounded,
            label: 'Chart',
            selected: value == CatalogDetailViewMode.chart,
            onTap: () => onChanged(CatalogDetailViewMode.chart),
          ),
        ],
      ),
    );
  }
}

class _DetailViewButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DetailViewButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? Ucs.text : Ucs.muted;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? Ucs.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: selected ? Border.all(color: Ucs.border) : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: Ucs.t13(color: color, w: selected ? FontWeight.w600 : FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// DATA GRID
// ============================================================

/// Nen header bang (dam hon nen trang mot bac).
const Color _kHeadBg = Color(0xFF10161D);

/// Nen dong le (xen ke voi Ucs.bg).
const Color _kRowAlt = Color(0xFF0E1319);

class _GridHeader extends StatelessWidget {
  final String label;
  final bool alignRight;

  const _GridHeader({required this.label, this.alignRight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const BoxDecoration(
        color: _kHeadBg,
        border: Border(bottom: BorderSide(color: Ucs.border)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Ucs.t11(w: FontWeight.w600).copyWith(letterSpacing: .6),
      ),
    );
  }
}

// ============================================================
// DATA SOURCE
// ============================================================

class CatalogDataSource extends DataGridSource {
  final List<CatalogTableRow> rowsData;

  /// Co them cot SCADA / BOX / DEVICE hay khong.
  final bool globalMode;

  late final List<DataGridRow> _rows;

  final Map<DataGridRow, CatalogTableRow> _modelByGridRow =
      <DataGridRow, CatalogTableRow>{};

  CatalogDataSource({
    required List<CatalogTableRow> rows,
    this.globalMode = false,
  }) : rowsData = List<CatalogTableRow>.unmodifiable(rows) {
    _rows = rowsData.map(_createGridRow).toList(growable: false);
  }

  DataGridRow _createGridRow(CatalogTableRow model) {
    final gridRow = DataGridRow(
      cells: [
        if (globalMode) ...[
          DataGridCell<String>(columnName: 'scadaId', value: model.scadaId),
          DataGridCell<String>(columnName: 'boxId', value: model.boxId),
          DataGridCell<String>(
            columnName: 'boxDeviceId',
            value: model.boxDeviceId,
          ),
        ],
        DataGridCell<String>(columnName: 'plcAddress', value: model.plcAddress),
        DataGridCell<String>(
          columnName: 'signalName',
          value: model.displaySignalName,
        ),
        DataGridCell<double>(
          columnName: 'value',
          value: model.value ?? double.negativeInfinity,
        ),
        DataGridCell<int>(
          columnName: 'updated',
          value: model.recordedAt?.millisecondsSinceEpoch ?? -1,
        ),
        DataGridCell<int>(columnName: 'status', value: model.isStale ? 1 : 0),
      ],
    );

    _modelByGridRow[gridRow] = model;

    return gridRow;
  }

  @override
  List<DataGridRow> get rows => _rows;

  @override
  DataGridRowAdapter buildRow(DataGridRow gridRow) {
    final model = _modelByGridRow[gridRow];

    if (model == null) {
      return DataGridRowAdapter(
        cells: gridRow
            .getCells()
            .map((cell) => _textCell(cell.value?.toString() ?? '--'))
            .toList(growable: false),
      );
    }

    final index = _rows.indexOf(gridRow);

    final background = index.isEven ? Ucs.bg : _kRowAlt;

    return DataGridRowAdapter(
      color: background,
      cells: gridRow
          .getCells()
          .map((cell) {
            switch (cell.columnName) {
              case 'scadaId':
                return _textCell(model.scadaId);

              case 'boxId':
                return _textCell(model.boxId);

              case 'boxDeviceId':
                return _textCell(model.boxDeviceId);

              case 'plcAddress':
                return _plcCell(model);

              case 'signalName':
                return _signalCell(model);

              case 'value':
                return _valueCell(model);

              case 'updated':
                return _updatedCell(model);

              case 'status':
                return _statusCell(model);

              default:
                return _textCell(cell.value?.toString() ?? '--');
            }
          })
          .toList(growable: false),
    );
  }

  Widget _textCell(String text) {
    final displayText = text.trim().isEmpty ? '--' : text.trim();

    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Text(
        displayText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Ucs.t13(),
      ),
    );
  }

  /// Dia chi PLC: chu nho mau theo utility, nen chip trung tinh (truoc la
  /// khoi vang sang - qua noi so voi gia tri).
  Widget _plcCell(CatalogTableRow row) {
    final color = _categoryColor(row.category);

    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Ucs.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Ucs.border),
        ),
        child: Text(
          row.plcAddress.trim().isEmpty ? '--' : row.plcAddress.trim(),
          style: Ucs.t13(color: color, w: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _signalCell(CatalogTableRow row) {
    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            row.displaySignalName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t15(w: FontWeight.w500),
          ),
          if (row.cateId.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                row.cateId.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t11(),
              ),
            ),
        ],
      ),
    );
  }

  /// Gia tri: so trang canh phai (de so sanh cot so); cu thi cam.
  /// Truoc to xanh la - de nham voi trang thai Online.
  Widget _valueCell(CatalogTableRow row) {
    final value = row.value;

    // STATUS (kind tu /latest): badge "Code N" giong Filter results.
    if (row.isStatus) {
      return Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: value != null && value.isFinite
            ? StatusCodeBadge(code: value.round(), stale: row.isStale)
            : Text(kMissingValue, style: Ucs.t13(color: Ucs.muted)),
      );
    }

    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Text(
        row.displayValue,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Ucs.t15(color: row.isStale ? Ucs.warn : Ucs.text),
      ),
    );
  }

  /// Hom nay: chi gio (11:18:09); ngay khac: ngay + gio. Tooltip day du.
  Widget _updatedCell(CatalogTableRow row) {
    final time = row.recordedAt?.toLocal();
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');

    final text = time == null
        ? '--'
        : (time.year == now.year && time.month == now.month && time.day == now.day)
        ? '${two(time.hour)}:${two(time.minute)}:${two(time.second)}'
        : '${two(time.day)}/${two(time.month)} ${two(time.hour)}:${two(time.minute)}';

    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Tooltip(
        message: row.displayTime,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Ucs.t13(color: Ucs.muted),
        ),
      ),
    );
  }

  Widget _statusCell(CatalogTableRow row) {
    final color = row.isStale ? Ucs.warn : Ucs.good;

    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 7),
          Text(row.statusLabel, style: Ucs.t13(color: color, w: FontWeight.w600)),
        ],
      ),
    );
  }

  Color _categoryColor(String category) {
    final value = category.trim().toUpperCase();

    if (value.contains('ELECTRIC')) return Ucs.elec;
    if (value.contains('WATER')) return Ucs.water;
    if (value.contains('AIR') || value.contains('COMPRESSED')) return Ucs.air;
    return Ucs.muted;
  }
}

class _NoDeviceSelected extends StatelessWidget {
  const _NoDeviceSelected();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Ucs.bg,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.touch_app_outlined, color: Ucs.muted, size: 36),
            const SizedBox(height: 12),
            Text('Select a device on the left', style: Ucs.t15()),
            const SizedBox(height: 4),
            Text('Its live signals will appear here', style: Ucs.t13(color: Ucs.muted)),
          ],
        ),
      ),
    );
  }
}

class _CatalogEmptyState extends StatelessWidget {
  const _CatalogEmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_off_rounded, color: Ucs.muted, size: 36),
          const SizedBox(height: 12),
          Text('No signals found', style: Ucs.t15()),
          const SizedBox(height: 4),
          Text('Try another keyword or clear the filters', style: Ucs.t13(color: Ucs.muted)),
        ],
      ),
    );
  }
}

/// "Updated 12s ago" - tu dem moi giay (chi widget nho nay rebuild, bang
/// khong bi ve lai). Xanh < 2 phut, cam khi du lieu da cu.
class _LiveAge extends StatefulWidget {
  final DateTime? time;

  const _LiveAge({required this.time});

  @override
  State<_LiveAge> createState() => _LiveAgeState();
}

class _LiveAgeState extends State<_LiveAge> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String _ago(Duration d) {
    if (d.isNegative || d.inSeconds < 5) return 'just now';
    if (d.inSeconds < 60) return '${d.inSeconds}s ago';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final time = widget.time?.toLocal();
    if (time == null) {
      return Text('No data yet', style: Ucs.t13(color: Ucs.muted));
    }

    final age = DateTime.now().difference(time);
    final stale = age > const Duration(minutes: 2);

    return Tooltip(
      message: 'Newest sample of this device',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 14,
            color: stale ? Ucs.warn : Ucs.muted,
          ),
          const SizedBox(width: 5),
          Text('Updated ', style: Ucs.t13(color: Ucs.muted)),
          Text(
            _ago(age),
            style: Ucs.t13(color: stale ? Ucs.warn : Ucs.text, w: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
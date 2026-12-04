import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../shared/charts/value_format.dart';
import '../../../shared/clipboard/web_clipboard.dart';
import '../../../shared/widgets/cell_selection.dart';
import '../../electricity/widgets/electricity_style.dart';
import '../model/electric_consumption.dart';
import 'consumption_chart.dart';

/// Bang so lieu duoi chart nhu sheet Excel: "Consumption [MWh]" (dong 28–35)
/// va "Amount [K$]" (dong 38–45). Cot trai co dinh (Description, Unit /
/// U.P), phan con lai cuon ngang: cac ky truoc (trung binh / ngay), tung
/// ngay cua ky, Total va Avg / day.
///
/// Chon o nhu Excel (nhan + keo tren o so, Shift+click mo rong): duoi bang
/// hien Sum / Average / Count / Min / Max; Ctrl+C copy vung chon, Esc bo
/// chon. Keo chuot dung de chon o -> cuon ngang bang thanh cuon, nut < >,
/// Shift + con lan hoac trackpad.
class ConsumptionDetailTable extends StatefulWidget {
  final ConsumptionScope scope;
  final ConsumptionUnit unit;
  final bool tariffAvailable;
  final UnitPrices? unitPrices;
  final String billLabel;
  final String? partialDate;

  /// Nguong ngay du (response.minCoveragePct), cho chu thich `*`.
  final double? minCoveragePct;

  /// Cac bang cung nhom cuon ngang cung nhau (cot ngay luon thang hang).
  final ScrollSyncGroup? scrollGroup;

  /// Hien `[Today] < >` tren dau bang. Bang thu 2 trong nhom tat di: dieu
  /// khien bang tren la bang duoi chay theo.
  final bool showNavigation;

  const ConsumptionDetailTable({
    super.key,
    required this.scope,
    required this.unit,
    required this.tariffAvailable,
    required this.unitPrices,
    required this.billLabel,
    required this.partialDate,
    this.minCoveragePct,
    this.scrollGroup,
    this.showNavigation = true,
  });

  @override
  State<ConsumptionDetailTable> createState() => _ConsumptionDetailTableState();
}

class _RowDef {
  final String label;

  /// Cot "Unit" (MWh) hoac "U.P [$/kWh]" (K$).
  final String unitText;
  final double? Function(EnergyValues v) pick;
  final bool emphasis;

  /// O mau trung voi series tren chart (null: dong tong).
  final Color? swatch;

  const _RowDef(
    this.label,
    this.unitText,
    this.pick, {
    this.emphasis = false,
    this.swatch,
  });
}

class _ConsumptionDetailTableState extends State<ConsumptionDetailTable> {
  /// Cot ten dong (kem don gia o bang K$), giong nhau o 2 bang.
  static const double _descWidth = 230;
  static const double _monthWidth = 68;
  static const double _dayWidth = 62;
  static const double _sumWidth = 88;
  static const double _rowHeight = 34;
  static const double _headHeight = 22;

  /// Nen vung tieu de bang (dai header toi hon than bang) - kieu bao cao.
  static const Color _headBg = Color(0xFF0F141A);

  static Color _onHead(Color? bg) =>
      bg == null ? _headBg : Color.alphaBlend(bg, _headBg);

  static final NumberFormat _price = NumberFormat('0.0000');

  final ScrollController _hScroll = ScrollController();
  bool _initialScrollDone = false;

  /// Vung o dang chon. Cot logic: cac ky truoc | tung ngay | Total | Avg.
  final CellSelection _selection = CellSelection();

  @override
  void initState() {
    super.initState();
    _selection.addListener(_onSelectionChanged);
    widget.scrollGroup?.attach(_hScroll);
  }

  void _onSelectionChanged() {
    if (mounted) setState(() {});
  }

  ConsumptionScope get scope => widget.scope;
  ConsumptionUnit get unit => widget.unit;
  bool get _isMwh => unit == ConsumptionUnit.mwh;

  /// Bo cac ky truoc rong o dau (giong chart).
  List<ConsumptionPoint> get _monthly =>
      scope.monthly.skipWhile((p) => p.isNoData).toList();

  @override
  void didUpdateWidget(covariant ConsumptionDetailTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollGroup != widget.scrollGroup) {
      oldWidget.scrollGroup?.detach(_hScroll);
      widget.scrollGroup?.attach(_hScroll);
    }
    // Doi ky (vd Nov -> Oct): cuon lai toi ngay moi nhat cua ky moi.
    final oldFirst = oldWidget.scope.daily.firstOrNull?.key;
    final newFirst = widget.scope.daily.firstOrNull?.key;
    if (oldFirst != newFirst) _initialScrollDone = false;
    // Doi ky / don vi / so cot: vung chon cu khong con dung o.
    if (oldFirst != newFirst ||
        oldWidget.unit != widget.unit ||
        oldWidget.scope.monthly.length != widget.scope.monthly.length ||
        oldWidget.scope.daily.length != widget.scope.daily.length) {
      _selection.clear();
    }
  }

  @override
  void dispose() {
    _selection
      ..removeListener(_onSelectionChanged)
      ..dispose();
    widget.scrollGroup?.detach(_hScroll);
    _hScroll.dispose();
    super.dispose();
  }

  // ============================================================
  // CHON O (nhu Excel)
  // ============================================================

  int get _totalCol => _monthly.length + scope.daily.length;
  int get _avgCol => _totalCol + 1;

  /// Gia tri cua o (hang [row] trong [_rows], cot logic [col]).
  double? _cellValue(List<_RowDef> rows, int row, int col) {
    if (row < 0 || row >= rows.length) return null;
    final r = rows[row];
    final monthly = _monthly;
    final daily = scope.daily;
    if (col < monthly.length) return _valueOf(monthly[col], r);
    final day = col - monthly.length;
    if (day < daily.length) return _valueOf(daily[day], r);
    if (col == _totalCol) return _total(r);
    if (col == _avgCol) return _average(r);
    return null;
  }

  Future<void> _copySelection(CellRange range) async {
    final rows = _rows;
    String num(double? v) => v == null ? '' : v.toStringAsFixed(3);
    final tsv = [
      for (var row = range.top; row <= range.bottom; row++)
        [
          for (var col = range.left; col <= range.right; col++)
            num(_cellValue(rows, row, col)),
        ].join('\t'),
    ].join('\n');
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await copyTextToClipboard(tsv);
    if (!mounted) return;
    messenger?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          ok
              ? 'Copied selection (paste into Excel)'
              : 'Copy failed: browser blocked clipboard access',
        ),
      ),
    );
  }

  Widget _statsBar(List<_RowDef> rows) {
    final range = _selection.range!;
    final values = <double>[
      for (var row = range.top; row <= range.bottom; row++)
        for (var col = range.left; col <= range.right; col++)
          if (_cellValue(rows, row, col) case final v?) v,
    ];
    return SelectionStatsBar(
      cellCount: range.cellCount,
      values: values,
      format: (v) =>
          '${ConsumptionFormat.fixed(v, ConsumptionFormat.total(unit))} ${unit.label}',
      labelStyle: const TextStyle(color: ConsumptionColors.muted, fontSize: 12),
      valueStyle: const TextStyle(
        color: ElectricityColors.text,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      hintStyle: const TextStyle(color: ConsumptionColors.muted, fontSize: 12),
      iconColor: ConsumptionColors.muted,
    );
  }

  /// Ngay "hien tai" cua bang: ngay dang chay; khong co (ky da qua) thi ngay
  /// cuoi cung co du lieu. -1 khi ky chua co du lieu.
  int get _focusDayIndex {
    final daily = scope.daily;
    final running = daily.indexWhere((p) => p.key == widget.partialDate);
    if (running >= 0) return running;
    return daily.lastIndexWhere((p) => p.hasData);
  }

  bool _isToday(ConsumptionPoint p) =>
      !p.isMonthly && p.key == widget.partialDate && p.hasData;

  /// Vi tri cuon de ngay [_focusDayIndex] nam gan mep phai (con thay 2 ngay
  /// toi va cac ngay truoc do), nhu dang xem phan moi nhat cua sheet.
  double? _focusOffset() {
    if (!_hScroll.hasClients) return null;
    final position = _hScroll.position;
    if (!position.hasViewportDimension || !position.hasContentDimensions) {
      return null;
    }
    final index = _focusDayIndex;
    if (index < 0) return position.minScrollExtent;

    final dayEnd = _monthly.length * _monthWidth + (index + 1) * _dayWidth;
    final target = dayEnd + 2 * _dayWidth - position.viewportDimension;
    return target.clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  void _scrollToFocusOnce() {
    if (_initialScrollDone) return;
    _initialScrollDone = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _focusOffset();
      if (target != null) _hScroll.jumpTo(target);
    });
  }

  void _animateToFocus() {
    final target = _focusOffset();
    if (target == null) return;
    _hScroll.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  // ============================================================
  // ROWS
  // ============================================================

  String _priceText(double? price) =>
      _isMwh ? unit.label : (price == null ? '' : _price.format(price));

  List<_RowDef> get _rows {
    final prices = widget.unitPrices;
    final unitText = _isMwh ? unit.label : '';
    return [
      if (widget.tariffAvailable) ...[
        _RowDef(
          'Normal time',
          _priceText(prices?.gridNormal),
          (v) => v.normal,
          swatch: ConsumptionColors.normal,
        ),
        _RowDef(
          'High-peak time',
          _priceText(prices?.gridHighPeak),
          (v) => v.highPeak,
          swatch: ConsumptionColors.highPeak,
        ),
        _RowDef(
          'Low-peak time',
          _priceText(prices?.gridLowPeak),
          (v) => v.lowPeak,
          swatch: ConsumptionColors.lowPeak,
        ),
      ],
      _RowDef(
        scope.includesSolar ? 'Total Electricity' : 'Total',
        unitText,
        (v) => v.totalElectricity,
        emphasis: !scope.includesSolar,
        swatch: widget.tariffAvailable ? null : ConsumptionColors.grid,
      ),
      if (scope.includesSolar) ...[
        _RowDef(
          'Total Solar',
          unitText,
          (v) => v.solar,
          swatch: ConsumptionColors.solar,
        ),
        _RowDef(
          'Total ( Electric + Solar )',
          unitText,
          (v) => v.total,
          emphasis: true,
        ),
      ],
    ];
  }

  /// Avg / day: backend moi (official / co completeDays) da tinh san; backend
  /// cu thi tu tinh tren cac ngay du.
  double? _average(_RowDef row) {
    if (scope.hasOfficial || scope.completeDays != null) {
      final avg = scope.averageOf(unit);
      return avg == null ? null : row.pick(avg);
    }
    var sum = 0.0;
    var count = 0;
    for (final p in scope.fullDays(widget.partialDate)) {
      final v = p.valuesOf(unit);
      final value = v == null ? null : row.pick(v);
      if (value == null) continue;
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  double? _total(_RowDef row) {
    final total = scope.totalOf(unit);
    return total == null ? null : row.pick(total);
  }

  // ============================================================
  // LABELS
  // ============================================================

  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _monthLabel(ConsumptionPoint p) {
    final month = parseBillMonth(p.key);
    if (month == null) return p.key;
    final yy = (month.year % 100).toString().padLeft(2, '0');
    return "${_monthNames[month.month - 1]}'$yy";
  }

  String _dayLabel(ConsumptionPoint p) {
    final date = DateTime.tryParse(p.key);
    if (date == null) return p.key;
    // Ngay dau ky / dau thang: kem thang nhu Excel (8/21, 9/1).
    final first = p == scope.daily.first || date.day == 1;
    return first ? '${date.month}/${date.day}' : '${date.day}';
  }

  bool _isSunday(ConsumptionPoint p) => p.label.toLowerCase().startsWith('sun');

  // ============================================================
  // COPY (dan vao Excel)
  // ============================================================

  Future<void> _copy() async {
    final rows = _rows;
    // Copy giu du 3 so le (so goc), khong lam tron theo hien thi.
    String num(double? v) => v == null ? '' : v.toStringAsFixed(3);

    final lines = <String>[
      [
        'Description',
        _isMwh ? 'Unit' : r'U.P [$/kWh]',
        for (final p in _monthly) _monthLabel(p),
        for (final p in scope.daily) p.key,
        'Total',
        'Avg/day',
      ].join('\t'),
      for (final row in rows)
        [
          row.label,
          row.unitText,
          for (final p in [..._monthly, ...scope.daily]) num(_valueOf(p, row)),
          num(_total(row)),
          num(_average(row)),
        ].join('\t'),
    ];

    final ok = await copyTextToClipboard(lines.join('\n'));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          ok
              ? '${scope.name} [${unit.label}] copied (paste into Excel)'
              : 'Copy failed: browser blocked clipboard access',
        ),
      ),
    );
  }

  double? _valueOf(ConsumptionPoint p, _RowDef row) {
    final v = p.valuesOf(unit);
    return v == null ? null : row.pick(v);
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    if (!_isMwh && !widget.tariffAvailable) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
          r'Amount [K$]: tariff not available for this bill period.',
          style: TextStyle(color: ConsumptionColors.subtle, fontSize: 13),
        ),
      );
    }

    _scrollToFocusOnce();
    final rows = _rows;
    final showCoverage = _isMwh;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              _isMwh ? 'Consumption [MWh]' : r'Amount [K$]',
              style: const TextStyle(
                color: ElectricityColors.text,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            if (widget.showNavigation)
              _ScrollButtons(
                controller: _hScroll,
                onLatest: _focusDayIndex >= 0 ? _animateToFocus : null,
                latestLabel: widget.partialDate == null ? 'Latest' : 'Today',
              ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Copy table (paste into Excel)',
              onPressed: _copy,
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              color: ConsumptionColors.subtle,
              icon: const Icon(Icons.copy_rounded),
            ),
          ],
        ),
        SelectableCellArea(
          selection: _selection,
          onCopy: _copySelection,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: ElectricityColors.cardBorder),
              borderRadius: BorderRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _frozenColumns(rows, showCoverage),
                Expanded(
                  // Keo CHUOT dung de chon o (nhu Excel) -> khong keo de cuon;
                  // cuon bang thanh cuon, nut < >, Shift + con lan, trackpad.
                  // Cam ung / but van keo de cuon.
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      // tu ve thanh cuon ben duoi, khong de behavior them
                      // thanh thu 2 (chi hien khi hover, mau theme mo)
                      scrollbars: false,
                      dragDevices: const {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.stylus,
                      },
                    ),
                    child: MouseRegion(
                      cursor: MouseCursor.defer,
                      // Thanh cuon luon hien, co ranh + mau ro (Scrollbar
                      // mac dinh dung mau theme nen gan nhu vo hinh).
                      child: RawScrollbar(
                        controller: _hScroll,
                        thumbVisibility: true,
                        trackVisibility: true,
                        interactive: true,
                        thickness: 8,
                        radius: const Radius.circular(4),
                        trackRadius: const Radius.circular(4),
                        crossAxisMargin: 2,
                        mainAxisMargin: 4,
                        thumbColor: ConsumptionColors.subtle.withValues(
                          alpha: .75,
                        ),
                        trackColor: ElectricityColors.track,
                        trackBorderColor: Colors.transparent,
                        child: SingleChildScrollView(
                          controller: _hScroll,
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _scrollColumns(rows, showCoverage),
                        ),
                      ),
                    ),
                  ),
                ),
                // Total / Avg per day ghim ben phai, khong cuon theo.
                _pinnedColumns(rows, showCoverage),
              ],
            ),
          ),
        ),
        if (_selection.hasSelection)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 2),
            child: SizedBox(height: 20, child: _statsBar(rows)),
          ),
        // Chu thich `*` ngay duoi dong "Data coverage".
        if (showCoverage)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 2),
            child: Text(
              _incompleteNote(),
              style: const TextStyle(
                color: ConsumptionColors.muted,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
    );
  }

  String _incompleteNote() {
    final pct = widget.minCoveragePct;
    final threshold = pct == null
        ? ''
        : ' (coverage < ${formatValue(pct, decimals: 0)}%)';
    return '* incomplete day$threshold – values under-counted, '
        'excluded from Avg / day';
  }

  // ---------------- pinned right (Total / Avg per day) ----------------

  Widget _pinnedColumns(List<_RowDef> rows, bool showCoverage) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ElectricityColors.cardBg,
        border: const Border(
          left: BorderSide(color: ElectricityColors.cardBorder),
        ),
        // Bong nhe ve phia trai: cho thay phan giua dang cuon "duoi" khoi nay.
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .35),
            blurRadius: 8,
            offset: const Offset(-3, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: _sumWidth * 2,
            height: _headHeight,
            alignment: Alignment.center,
            color: _headBg,
            child: const Text(
              'This period',
              style: TextStyle(
                color: ConsumptionColors.subtle,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Row(
            children: [
              _columnHeader('Total', 'to date', _sumWidth),
              _columnHeader('Avg / day', 'full days', _sumWidth),
            ],
          ),
          for (final (index, row) in rows.indexed)
            _rowBox(
              index: index,
              emphasis: row.emphasis,
              child: Row(
                children: [
                  _valueCell(
                    _total(row),
                    _sumWidth,
                    bold: true,
                    decimals: ConsumptionFormat.total(unit),
                    cell: (index, _totalCol),
                  ),
                  _valueCell(
                    _average(row),
                    _sumWidth,
                    bold: true,
                    cell: (index, _avgCol),
                  ),
                ],
              ),
            ),
          if (showCoverage)
            _rowBox(
              index: rows.length,
              child: _coverageCell(_scopeCoverage(), _sumWidth * 2),
            ),
        ],
      ),
    );
  }

  // ---------------- frozen (Description [+ $/kWh]) ----------------

  /// Cot trai co dinh, cung do rong o ca 2 bang de cot so thang hang.
  /// Don vi da nam o tieu de bang ("Consumption [MWh]" / "Amount [K$]")
  /// nen khong lap "MWh" moi dong; bang K$ ghi don gia mo, can phai ngay
  /// trong o ten dong.
  Widget _frozenColumns(List<_RowDef> rows, bool showCoverage) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ElectricityColors.cardBg,
        border: Border(right: BorderSide(color: ElectricityColors.cardBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _headerCell('', _descWidth, _headHeight),
          Container(
            width: _descWidth,
            height: _headHeight * 2,
            color: _headBg,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Description',
                      style: TextStyle(
                        color: ConsumptionColors.subtle,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!_isMwh)
                    const Text(
                      r'$/kWh',
                      style: TextStyle(
                        color: ConsumptionColors.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (final (index, row) in rows.indexed)
            _rowBox(
              index: index,
              emphasis: row.emphasis,
              child: _labelCell(row),
            ),
          if (showCoverage)
            _rowBox(
              index: rows.length,
              child: _textCell(
                'Data coverage (days / %)',
                _descWidth,
                align: TextAlign.left,
                color: ConsumptionColors.muted,
                italic: true,
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- group header (nhan dinh) ----------------

  /// Hang nhom tren cung cua phan cuon ngang. Nen cua moi nhom phu het
  /// chieu rong nhom; nhan thi chi nam trong phan nhom DANG NHIN THAY (theo
  /// vi tri cuon), nen khong bi cat giua chu (vd "y bill period") khi bang
  /// mo o phan daily. Phan nhin thay qua hep thi an nhan.
  Widget _groupRow(List<(String, double, Color?)> groups) {
    final total = groups.fold(0.0, (sum, g) => sum + g.$2);

    return SizedBox(
      width: total,
      height: _headHeight,
      child: AnimatedBuilder(
        animation: _hScroll,
        builder: (context, _) {
          final position = _hScroll.hasClients ? _hScroll.position : null;
          final ready =
              position != null &&
              position.hasPixels &&
              position.hasViewportDimension;
          final visibleStart = ready ? position.pixels : 0.0;
          final visibleEnd = ready
              ? visibleStart + position.viewportDimension
              : total;

          final children = <Widget>[];
          var start = 0.0;
          for (final (text, width, bg) in groups) {
            final end = start + width;
            children.add(
              Positioned(
                left: start,
                width: width,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _onHead(bg),
                    border: start == 0
                        ? null
                        : const Border(
                            left: BorderSide(
                              color: ElectricityColors.cardBorder,
                            ),
                          ),
                  ),
                ),
              ),
            );

            final left = math.max(start, visibleStart);
            final right = math.min(end, visibleEnd);
            if (right - left >= 48) {
              children.add(
                Positioned(
                  left: left,
                  width: right - left,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ConsumptionColors.subtle,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
            start = end;
          }

          return Stack(children: children);
        },
      ),
    );
  }

  // ---------------- scrollable (periods / days) ----------------

  Widget _scrollColumns(List<_RowDef> rows, bool showCoverage) {
    final monthly = _monthly;
    final daily = scope.daily;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hang nhom: "Avg / day" (cac ky truoc) | ky dang xem.
        _groupRow([
          if (monthly.isNotEmpty)
            (
              'Avg / day',
              monthly.length * _monthWidth,
              ConsumptionColors.monthBand,
            ),
          (widget.billLabel, daily.length * _dayWidth, null),
        ]),
        // Header 2 dong: nhan + thu.
        Row(
          children: [
            for (final p in monthly)
              _columnHeader(
                _monthLabel(p),
                'avg',
                _monthWidth,
                bg: ConsumptionColors.monthBand,
                faded: p.isNoData,
              ),
            for (final p in daily)
              _isToday(p)
                  // Hom nay: nhan cyan "Today", vach nhan tren dau cot.
                  ? _columnHeader(
                      _dayLabel(p),
                      'Today',
                      _dayWidth,
                      accent: true,
                      bg: ConsumptionColors.todayBand,
                    )
                  : _columnHeader(
                      _dayLabel(p) +
                          (p.isPartial(widget.partialDate) ? '*' : ''),
                      p.label,
                      _dayWidth,
                      color: p.isPartial(widget.partialDate)
                          ? ConsumptionColors.partial
                          : null,
                      italic: p.isPartial(widget.partialDate),
                      bg: _isSunday(p) ? ConsumptionColors.sundayBand : null,
                    ),
          ],
        ),
        for (final (index, row) in rows.indexed)
          _rowBox(
            index: index,
            emphasis: row.emphasis,
            child: Row(
              children: [
                for (final (col, p) in monthly.indexed)
                  _valueCell(
                    _valueOf(p, row),
                    _monthWidth,
                    bg: ConsumptionColors.monthBand,
                    bold: row.emphasis,
                    cell: (index, col),
                  ),
                for (final (day, p) in daily.indexed)
                  _valueCell(
                    _valueOf(p, row),
                    _dayWidth,
                    bold: row.emphasis,
                    cell: (index, monthly.length + day),
                    partial: p.isPartial(widget.partialDate),
                    bg: _isToday(p)
                        ? ConsumptionColors.todayBand
                        : _isSunday(p)
                        ? ConsumptionColors.sundayBand
                        : null,
                  ),
              ],
            ),
          ),
        if (showCoverage)
          _rowBox(
            index: rows.length,
            child: Row(
              children: [
                for (final p in monthly)
                  _coverageCell(_monthCoverage(p), _monthWidth, bg: true),
                for (final p in daily)
                  _coverageCell(
                    _dayCoverage(p),
                    _dayWidth,
                    // Hom nay chua het ngay: thieu la binh thuong, khong bao.
                    warn: p.isPartial(widget.partialDate) && !_isToday(p),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  String _monthCoverage(ConsumptionPoint p) {
    if (p.isNoData) return '';
    if (p.completeDays == null) return '';
    return '${p.completeDays}/${p.days ?? '?'}';
  }

  String _dayCoverage(ConsumptionPoint p) {
    if (p.isNoData) return '';
    final pct = p.coveragePct;
    return pct == null ? '' : '${formatValue(pct, decimals: 0)}%';
  }

  String _scopeCoverage() {
    final full = scope.fullDays(widget.partialDate).length;
    final partial = scope.partialDays(widget.partialDate).length;
    return partial == 0 ? '$full full days' : '$full full + $partial partial';
  }

  // ============================================================
  // CELLS
  // ============================================================

  /// Dong xen ke nen nhe de do theo hang; dong tong dam hon.
  Widget _rowBox({
    required Widget child,
    required int index,
    bool emphasis = false,
  }) {
    return Container(
      height: _rowHeight,
      decoration: BoxDecoration(
        color: emphasis
            ? Colors.white.withValues(alpha: .05)
            : index.isOdd
            ? Colors.white.withValues(alpha: .02)
            : null,
        border: Border(
          top: BorderSide(
            color: emphasis
                ? Colors.white.withValues(alpha: .18)
                : Colors.white.withValues(alpha: .05),
          ),
        ),
      ),
      child: child,
    );
  }

  Widget _headerCell(String text, double width, double height) {
    return Container(
      width: width,
      height: height,
      color: _headBg,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: ConsumptionColors.subtle,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _columnHeader(
    String top,
    String bottom,
    double width, {
    Color? color,
    Color? bg,
    bool faded = false,
    bool italic = false,
    bool accent = false,
  }) {
    final base = faded
        ? ConsumptionColors.muted
        : (color ?? ElectricityColors.text);
    // Moi dong 1 line, khong xuong dong; thieu cho thi co lai (scaleDown)
    // de khong tran chieu cao o tieu de.
    Widget line(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    );

    return Container(
      width: width,
      height: _headHeight * 2,
      decoration: BoxDecoration(
        color: _onHead(bg),
        // Cot noi bat (hom nay): vach amber tren dau cot.
        border: accent
            ? const Border(
                top: BorderSide(color: ConsumptionColors.titleAccent, width: 2),
              )
            : null,
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          line(
            top,
            TextStyle(
              color: base,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            ),
          ),
          if (bottom.isNotEmpty)
            line(
              bottom,
              accent
                  ? const TextStyle(
                      color: ConsumptionColors.titleAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    )
                  : TextStyle(
                      color: color ?? ConsumptionColors.muted,
                      fontSize: 11,
                    ),
            ),
        ],
      ),
    );
  }

  /// Ten dong + o mau cua series (dong tong khong co o mau).
  Widget _labelCell(_RowDef row) {
    return SizedBox(
      width: _descWidth,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              child: row.swatch == null
                  ? null
                  : Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: row.swatch,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
            ),
            Expanded(
              child: Text(
                row.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ElectricityColors.text,
                  fontSize: 13,
                  fontWeight: row.emphasis ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            // Bang K$: don gia cua dong (khung gio), mo + can phai.
            if (!_isMwh && row.unitText.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                row.unitText,
                style: const TextStyle(
                  color: ConsumptionColors.muted,
                  fontSize: 13,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _textCell(
    String text,
    double width, {
    TextAlign align = TextAlign.center,
    Color? color,
    bool bold = false,
    bool italic = false,
  }) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          text,
          textAlign: align,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color ?? ElectricityColors.text,
            fontSize: 13,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          ),
        ),
      ),
    );
  }

  Widget _valueCell(
    double? value,
    double width, {
    Color? bg,
    bool bold = false,
    bool partial = false,
    int? decimals,
    // (hang, cot logic) de chon o nhu Excel; null = khong chon duoc.
    (int, int)? cell,
  }) {
    final missing = value == null;
    final selected = cell != null && _selection.isSelected(cell.$1, cell.$2);
    final box = Container(
      width: width,
      color: bg,
      foregroundDecoration: selected
          ? SelectableCell.selectedDecoration(ConsumptionColors.normal)
          : null,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      // So dai (1,172.0) trong o hep: thu nho thay vi bi cat.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(
          ConsumptionFormat.fixed(
            value,
            decimals ?? ConsumptionFormat.value(unit),
          ),
          maxLines: 1,
          style: TextStyle(
            color: missing
                ? ConsumptionColors.muted
                : partial
                ? ConsumptionColors.partial
                : ElectricityColors.text,
            fontSize: 15,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
            fontStyle: partial ? FontStyle.italic : FontStyle.normal,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
    return cell == null
        ? box
        : SelectableCell(row: cell.$1, col: cell.$2, child: box);
  }

  Widget _coverageCell(
    String text,
    double width, {
    bool bg = false,
    bool warn = false,
  }) {
    return Container(
      width: width,
      color: bg ? ConsumptionColors.monthBand : null,
      alignment: Alignment.center,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: warn ? ConsumptionColors.warning : ConsumptionColors.muted,
          fontSize: 13,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

/// ◀ ▶ cuon bang ngang ~80% khung nhin moi lan; mo nut khi da o dau / cuoi.
/// `[⦿ Today] ◀ ▶`: ve ngay hien tai / cuon trang trai, phai.
class _ScrollButtons extends StatelessWidget {
  final ScrollController controller;

  /// Cuon ve ngay hien tai (null: an nut, ky chua co du lieu).
  final VoidCallback? onLatest;

  /// `Today` (ky dang chay) hoac `Latest` (ky da qua).
  final String latestLabel;

  const _ScrollButtons({
    required this.controller,
    this.onLatest,
    this.latestLabel = 'Today',
  });

  static const String _hint =
      'Both tables scroll together: Shift + mouse wheel, '
      'drag the scrollbar, or these buttons';

  void _page(int direction) {
    if (!controller.hasClients) return;
    final position = controller.position;
    final target =
        (position.pixels + direction * position.viewportDimension * .8).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
    controller.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final position = controller.hasClients ? controller.position : null;
        final ready =
            position != null &&
            position.hasPixels &&
            position.hasContentDimensions;
        final canBack = ready && position.pixels > position.minScrollExtent;
        final canForward =
            ready && position.pixels < position.maxScrollExtent - .5;

        Widget button(IconData icon, String tooltip, int direction, bool on) =>
            IconButton(
              tooltip: '$tooltip\n$_hint',
              onPressed: on ? () => _page(direction) : null,
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: ConsumptionColors.subtle,
              disabledColor: ElectricityColors.textFaint,
              icon: Icon(icon),
            );

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onLatest != null)
              TextButton.icon(
                onPressed: onLatest,
                style: TextButton.styleFrom(
                  foregroundColor: ConsumptionColors.titleAccent,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.my_location_rounded, size: 14),
                label: Text(latestLabel),
              ),
            button(Icons.chevron_left_rounded, 'Scroll left', -1, canBack),
            button(Icons.chevron_right_rounded, 'Scroll right', 1, canForward),
          ],
        );
      },
    );
  }
}

/// Nhom cuon ngang: cuon 1 bang (chuot, thanh cuon, nut, trackpad) thi cac
/// bang con lai nhay theo cung offset.
class ScrollSyncGroup {
  final Map<ScrollController, VoidCallback> _members = {};
  bool _syncing = false;

  void attach(ScrollController controller) {
    if (_members.containsKey(controller)) return;
    void listener() => _follow(controller);
    _members[controller] = listener;
    controller.addListener(listener);
    // Bang vao sau (vd bang K$ hien sau) bat kip vi tri hien tai.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lead = _members.keys.where((c) => c != controller && c.hasClients);
      if (lead.isNotEmpty) _jump(controller, lead.first.offset);
    });
  }

  void detach(ScrollController controller) {
    final listener = _members.remove(controller);
    if (listener != null) controller.removeListener(listener);
  }

  void _follow(ScrollController source) {
    if (_syncing || !source.hasClients) return;
    _syncing = true;
    try {
      for (final other in _members.keys) {
        if (other != source) _jump(other, source.offset);
      }
    } finally {
      _syncing = false;
    }
  }

  static void _jump(ScrollController c, double offset) {
    if (!c.hasClients) return;
    final pos = c.position;
    if (!pos.hasContentDimensions) return;
    final target = offset.clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if ((pos.pixels - target).abs() > .5) c.jumpTo(target);
  }
}

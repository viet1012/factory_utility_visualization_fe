import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/clipboard/web_clipboard.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../electricity/widgets/electricity_style.dart';
import '../model/fy_monthly.dart';

/// Bang "Monthly by use" cua nam tai chinh, bo cuc nhu bao cao Electric
/// saving PJ:
///
/// ```
/// Description      Unit  Apr  May  Jun ... Dec*  Jan  Feb  Mar  FY26-ave
/// Air Conditioner  MWh    -   -   453 ...  151    -    -    -     445
/// ...
/// Total KVH        MWh  1,509 ...                               1,491
/// ```
/// - Ky dang chay: nghieng + `*` (chua du ky, khong tinh vao trung binh).
/// - Ky chua toi: `-`. Total KVH w700 + mau dien, Total Infra w600, Solar
///   (chi tham khao) nghieng + muted; cot ave nen nhat, chu so tabular.
/// - Hep hon bang thi cuon ngang (cot Description co dinh ben trai).
/// - Chon o nhu Excel: nhan + keo tren cac o so (Shift+click mo rong) ->
///   thanh duoi bang hien Sum / Average / Count / Min / Max; Ctrl+C copy
///   vung chon (TSV), Esc bo chon.
class FyMonthlyCard extends StatefulWidget {
  final FyMonthly? data;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;

  const FyMonthlyCard({
    super.key,
    required this.data,
    required this.loading,
    this.error,
    this.onRetry,
  });

  /// Bang dang TSV (tab giua cot, xuong dong giua hang) de dan thang vao
  /// Excel: MWh lam tron, khong dau phan cach (Excel nhan la so), o trong =
  /// khong co du lieu.
  /// Chu so deu do rong: cot so thang hang nhu bao cao.
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  /// Giai thich tung dong (tooltip o ten dong), thay cho chu thich dai.
  static const Map<String, String> _rowTooltips = {
    'OTHER': 'Meters not in sheet ElectricBoxUse (WWTS, to be checked...)',
    'INFRA': 'Air Conditioner + Light + WWTS / Other',
    'MACHINE': 'Machining + compressed air + heat furnace meters',
    'LOSS':
        'Total KVH − Total Infra − Machine\n'
        'Energy on the EVN meter that the sub-meters do not see '
        '(transformer loss, unmetered loads). 0 when no EVN day is imported.',
    'TOTAL':
        'Same number as "Period to date" of TTL KVH: EVN grid + solar on days '
        'with EVN data, else the sub-meter sum. Outlier hours removed.',
    'SOLAR':
        'Energy from the solar panels. Already counted in the rows above '
        '(sub-meters measure grid + solar), not added again.',
  };

  static String toTsv(FyMonthly d) {
    String mwh(double? kwh) =>
        kwh == null ? '' : (kwh / 1000).round().toString();
    final header = [
      'Description',
      'Unit',
      for (final m in d.months)
        m.status == FyMonthStatus.running ? '${m.label}*' : m.label,
      '${d.label}-ave',
    ];
    final lines = [
      header.join('\t'),
      for (final r in d.rows)
        [
          r.name,
          'MWh',
          for (var i = 0; i < d.months.length; i++)
            mwh(i < r.kwh.length ? r.kwh[i] : null),
          mwh(r.avgKwh),
        ].join('\t'),
    ];
    return lines.join('\n');
  }

  @override
  State<FyMonthlyCard> createState() => _FyMonthlyCardState();
}

class _FyMonthlyCardState extends State<FyMonthlyCard> {
  static const double _descWidth = 150;
  static const double _unitWidth = 48;
  static const double _cellWidth = 64;
  static const double _rowHeight = 30;

  /// Vua copy xong: doi icon thanh dau tick ~1.5s.
  bool _copied = false;
  Timer? _copiedTimer;

  // ---- chon o (nhu Excel) ----
  // (hang trong d.rows, cot: 0..months-1 = thang, months = cot ave)
  (int, int)? _anchor;
  (int, int)? _focus;
  bool _dragging = false;
  final FocusNode _focusNode = FocusNode(debugLabel: 'fy-monthly-table');

  FyMonthly? get data => widget.data;
  bool get loading => widget.loading;
  String? get error => widget.error;
  VoidCallback? get onRetry => widget.onRetry;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FyMonthlyCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Bang doi so hang / cot (doi nam, du lieu moi): vung chon cu khong con dung.
    final d = widget.data;
    final old = oldWidget.data;
    if (d == null ||
        old == null ||
        d.rows.length != old.rows.length ||
        d.months.length != old.months.length) {
      _clearSelection();
    }
  }

  // ============================================================
  // CHON O
  // ============================================================

  bool get _hasSelection => _anchor != null && _focus != null;

  void _clearSelection() {
    _anchor = null;
    _focus = null;
    _dragging = false;
  }

  /// Vung chon: (hang dau, hang cuoi, cot dau, cot cuoi).
  (int, int, int, int)? get _range {
    final a = _anchor;
    final f = _focus;
    if (a == null || f == null) return null;
    return (
      a.$1 < f.$1 ? a.$1 : f.$1,
      a.$1 < f.$1 ? f.$1 : a.$1,
      a.$2 < f.$2 ? a.$2 : f.$2,
      a.$2 < f.$2 ? f.$2 : a.$2,
    );
  }

  bool _isSelected(int row, int col) {
    final r = _range;
    return r != null &&
        row >= r.$1 &&
        row <= r.$2 &&
        col >= r.$3 &&
        col <= r.$4;
  }

  /// kWh cua o (null = o trong).
  static double? _valueAt(FyMonthly d, int row, int col) {
    final r = d.rows[row];
    if (col == d.months.length) return r.avgKwh;
    return col < r.kwh.length ? r.kwh[col] : null;
  }

  /// O so tai vi tri [pos] trong bang rong [width]; null = ngoai vung so
  /// (header, Description, Unit). [clamp]: dang keo ra ngoai -> o gan nhat.
  (int, int)? _cellAt(
    FyMonthly d,
    Offset pos,
    double width, {
    bool clamp = false,
  }) {
    final cols = d.months.length + 1;
    final cellW = (width - _descWidth - _unitWidth) / cols;
    var row = (pos.dy / _rowHeight).floor() - 1; // -1: hang header
    var col = ((pos.dx - _descWidth - _unitWidth) / cellW).floor();
    if (clamp) {
      row = row.clamp(0, d.rows.length - 1);
      col = col.clamp(0, cols - 1);
      return (row, col);
    }
    if (row < 0 || row >= d.rows.length || col < 0 || col >= cols) return null;
    return (row, col);
  }

  void _onPointerDown(FyMonthly d, PointerDownEvent e, double width) {
    if (e.buttons != kPrimaryMouseButton) return;
    final cell = _cellAt(d, e.localPosition, width);
    _focusNode.requestFocus();
    setState(() {
      if (cell == null) {
        _clearSelection();
        return;
      }
      final shift = HardwareKeyboard.instance.isShiftPressed;
      if (!(shift && _anchor != null)) _anchor = cell;
      _focus = cell;
      _dragging = true;
    });
  }

  void _onPointerMove(FyMonthly d, PointerMoveEvent e, double width) {
    if (!_dragging) return;
    final cell = _cellAt(d, e.localPosition, width, clamp: true);
    if (cell != null && cell != _focus) setState(() => _focus = cell);
  }

  void _onPointerUp() {
    if (_dragging) setState(() => _dragging = false);
  }

  KeyEventResult _onKey(FyMonthly d, KeyEvent e) {
    if (e is! KeyDownEvent || !_hasSelection) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      setState(_clearSelection);
      return KeyEventResult.handled;
    }
    final ctrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (ctrl && e.logicalKey == LogicalKeyboardKey.keyC) {
      _copySelection(d);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Vung chon dang TSV (MWh lam tron, o trong = rong) - dan thang vao Excel.
  Future<void> _copySelection(FyMonthly d) async {
    final r = _range;
    if (r == null) return;
    String mwh(double? kwh) =>
        kwh == null ? '' : (kwh / 1000).round().toString();
    final tsv = [
      for (var row = r.$1; row <= r.$2; row++)
        [
          for (var col = r.$3; col <= r.$4; col++) mwh(_valueAt(d, row, col)),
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
              : 'Copy failed: the browser blocked the clipboard',
        ),
      ),
    );
  }

  /// Thanh tong ket vung chon (nhu status bar Excel): bo qua o trong.
  Widget _selectionBar(FyMonthly d) {
    final r = _range!;
    final values = <double>[
      for (var row = r.$1; row <= r.$2; row++)
        for (var col = r.$3; col <= r.$4; col++)
          if (_valueAt(d, row, col) case final v?) v,
    ];
    final cells = (r.$2 - r.$1 + 1) * (r.$4 - r.$3 + 1);

    Widget stat(String label, String value) => Padding(
      padding: const EdgeInsets.only(left: 14),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label  ',
              style: Ucs.t11(color: Ucs.muted),
            ),
            TextSpan(
              text: value,
              style: Ucs.t13(
                w: FontWeight.w600,
              ).copyWith(fontFeatures: FyMonthlyCard._tabular),
            ),
          ],
        ),
      ),
    );

    String mwh(double kwh) => '${_mwh(kwh)} MWh';
    final sum = values.fold<double>(0, (a, b) => a + b);

    return Row(
      children: [
        const Icon(Icons.select_all_rounded, size: 14, color: Ucs.muted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$cells cell${cells == 1 ? '' : 's'} selected  ·  Ctrl+C copy  ·  Esc clear',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t11(color: Ucs.chartRef),
          ),
        ),
        const SizedBox(width: 8),
        if (values.isEmpty)
          stat('Count', '0')
        else ...[
          stat('Sum', mwh(sum)),
          stat('Average', mwh(sum / values.length)),
          stat('Count', '${values.length}'),
          stat('Min', mwh(values.reduce((a, b) => a < b ? a : b))),
          stat('Max', mwh(values.reduce((a, b) => a > b ? a : b))),
        ],
      ],
    );
  }

  // Goi ngay trong onPressed, truoc moi await (clipboard web can user gesture).
  Future<void> _copy(FyMonthly d) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await copyTextToClipboard(FyMonthlyCard.toTsv(d));
    if (!mounted) return;
    if (ok) {
      setState(() => _copied = true);
      _copiedTimer?.cancel();
      _copiedTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _copied = false);
      });
    } else {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Copy failed: the browser blocked the clipboard'),
        ),
      );
    }
  }

  Widget? _trailing(FyMonthly? d) {
    final spinner = loading && d != null
        ? const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: Ucs.muted),
          )
        : null;
    if (d == null) return spinner;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?spinner,
        if (spinner != null) const SizedBox(width: 10),
        Tooltip(
          message: 'Copy table (paste into Excel)',
          child: TextButton.icon(
            onPressed: () => _copy(d),
            style: TextButton.styleFrom(
              foregroundColor: _copied ? Ucs.good : Ucs.text,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 28),
              side: BorderSide(color: _copied ? Ucs.good : Ucs.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Ucs.radiusControl),
              ),
            ),
            icon: Icon(
              _copied ? Icons.check_rounded : Icons.copy_rounded,
              size: 15,
            ),
            label: Text(
              _copied ? 'Copied' : 'Copy',
              style: Ucs.t13(color: _copied ? Ucs.good : Ucs.text),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;

    return ElectricityCard(
      title: 'Monthly by use',
      subtitle: d == null
          ? 'fiscal year · bill periods'
          : '${d.label} (Apr–Mar) · bill periods 21–20 · MWh',
      accent: ElectricityColors.facA,
      trailing: _trailing(d),
      child: d == null
          ? _placeholder()
          : LayoutBuilder(
              builder: (context, box) {
                final minWidth =
                    _descWidth +
                    _unitWidth +
                    _cellWidth * (d.months.length + 1);
                final width = box.maxWidth > minWidth ? box.maxWidth : minWidth;
                final table = SizedBox(width: width, child: _table(d, width));
                return box.maxWidth >= minWidth
                    ? table
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: table,
                      );
              },
            ),
    );
  }

  Widget _placeholder() {
    if (error != null && !loading) {
      return Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 16, color: Ucs.warn),
          const SizedBox(width: 8),
          Expanded(
            child: Text(error!, maxLines: 2, style: Ucs.t13(color: Ucs.muted)),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text('Retry', style: Ucs.t13()),
            ),
        ],
      );
    }
    return SizedBox(
      height: _rowHeight * 4,
      child: Center(
        child: Text('Loading fiscal year…', style: Ucs.t13(color: Ucs.muted)),
      ),
    );
  }

  Widget _table(FyMonthly d, double width) {
    final header = Ucs.t11(
      color: Ucs.muted,
      w: FontWeight.w600,
    ).copyWith(letterSpacing: .4);

    Widget cell(
      String text, {
      TextStyle? style,
      TextAlign align = TextAlign.right,
      String? tooltip,
      bool selected = false,
    }) {
      final t = Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: align,
        style: style,
      );
      return Container(
        height: _rowHeight,
        alignment: align == TextAlign.right
            ? Alignment.centerRight
            : Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: selected
            ? BoxDecoration(
                color: Ucs.water.withValues(alpha: .16),
                border: Border.all(
                  color: Ucs.water.withValues(alpha: .55),
                  width: .8,
                ),
              )
            : null,
        // Dang keo chon: tat tooltip cho do nhay.
        child: tooltip == null || _dragging
            ? t
            : Tooltip(message: tooltip, child: t),
      );
    }

    final avgLabel = '${d.label}-ave';

    TableRow headerRow() => TableRow(
      decoration: const BoxDecoration(color: Ucs.bg),
      children: [
        cell('Description', style: header, align: TextAlign.left),
        cell('Unit', style: header, align: TextAlign.left),
        for (final m in d.months)
          cell(
            m.status == FyMonthStatus.running ? '${m.label}*' : m.label,
            style: header.copyWith(
              color: m.status == FyMonthStatus.running ? Ucs.elec : Ucs.muted,
            ),
            tooltip:
                'Bill period ${m.from} – ${m.to} (excl.)'
                '${m.status == FyMonthStatus.running ? ' · running' : ''}',
          ),
        cell(avgLabel, style: header.copyWith(color: Ucs.text)),
      ],
    );

    TableRow dataRow(int rowIndex, FyRow r) {
      final isKvh = r.code == 'TOTAL';
      // info only (already inside the rows above): muted, italic
      final isInfo = r.code == 'SOLAR';
      // Total KVH w700 + elec, subtotal (Total Infra) w600, rest regular
      final base =
          (isKvh
                  ? Ucs.t13(color: Ucs.elec, w: FontWeight.w700)
                  : r.total
                  ? Ucs.t13(w: FontWeight.w600)
                  : isInfo
                  ? Ucs.t13(
                      color: Ucs.muted,
                    ).copyWith(fontStyle: FontStyle.italic)
                  : Ucs.t13())
              .copyWith(fontFeatures: FyMonthlyCard._tabular);
      final avgStyle = r.total
          ? base
          : base.copyWith(fontWeight: FontWeight.w500);

      return TableRow(
        decoration: BoxDecoration(
          color: isKvh ? Ucs.elec.withValues(alpha: .06) : null,
          border: Border(
            top: BorderSide(
              color: r.total || isInfo
                  ? Ucs.muted.withValues(alpha: .5)
                  : ElectricityColors.cardBorder,
            ),
          ),
        ),
        children: [
          cell(
            r.name,
            style: base,
            align: TextAlign.left,
            tooltip: FyMonthlyCard._rowTooltips[r.code],
          ),
          cell('MWh', style: Ucs.t11(), align: TextAlign.left),
          for (var i = 0; i < d.months.length; i++)
            () {
              final m = d.months[i];
              final v = i < r.kwh.length ? r.kwh[i] : null;
              final running = m.status == FyMonthStatus.running;
              return cell(
                v == null ? '–' : _mwh(v),
                style: v == null
                    ? Ucs.t13(color: Ucs.chartRef)
                    : running
                    ? base.copyWith(
                        fontStyle: FontStyle.italic,
                        color: Ucs.muted,
                      )
                    : base,
                tooltip: v == null
                    ? null
                    : '${fmtKwh(v)} kWh${running ? ' (running)' : ''}',
                selected: _isSelected(rowIndex, i),
              );
            }(),
          Container(
            color: Ucs.bg.withValues(alpha: .6),
            child: cell(
              r.avgKwh == null ? '–' : _mwh(r.avgKwh!),
              style: avgStyle,
              tooltip: r.avgKwh == null
                  ? null
                  : 'Average of closed bill periods since history start',
              selected: _isSelected(rowIndex, d.months.length),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Chon o nhu Excel: nhan + keo tren o so, Shift+click mo rong.
        Focus(
          focusNode: _focusNode,
          onKeyEvent: (node, e) => _onKey(d, e),
          child: Listener(
            onPointerDown: (e) => _onPointerDown(d, e, width),
            onPointerMove: (e) => _onPointerMove(d, e, width),
            onPointerUp: (_) => _onPointerUp(),
            onPointerCancel: (_) => _onPointerUp(),
            child: MouseRegion(
              cursor: SystemMouseCursors.cell,
              child: Table(
                columnWidths: {
                  0: const FixedColumnWidth(_descWidth),
                  1: const FixedColumnWidth(_unitWidth),
                  for (var i = 0; i <= d.months.length; i++)
                    i + 2: const FlexColumnWidth(),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  headerRow(),
                  for (var i = 0; i < d.rows.length; i++) dataRow(i, d.rows[i]),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 20,
          child: _hasSelection
              ? _selectionBar(d)
              : Text(
                  '* running bill period (not in the average)  ·  Total KVH = TTL KVH '
                  'period to date  ·  drag across cells to see Sum / Average  ·  '
                  'hover a row name for details',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(color: Ucs.chartRef),
                ),
        ),
      ],
    );
  }

  /// MWh khong so le, co dau phan cach (nhu bao cao: 1,491).
  static String _mwh(double kwh) => fmtKwh(kwh / 1000);
}

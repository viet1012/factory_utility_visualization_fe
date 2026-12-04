import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Chon o kieu Excel cho bang so: nhan + keo tren cac [SelectableCell],
/// Shift+click mo rong, Esc bo chon, Ctrl+C copy (qua [SelectableCellArea.onCopy]).
///
/// O duoc tim bang hit-test (khong tinh theo toa do), nen dung duoc cho bang
/// nhieu vung (cot co dinh / phan cuon ngang / cot ghim) va khi dang cuon.

/// Vung chon hinh chu nhat (chi so hang / cot logic cua bang, ca 2 dau).
@immutable
class CellRange {
  final int top;
  final int bottom;
  final int left;
  final int right;

  const CellRange(this.top, this.bottom, this.left, this.right);

  int get cellCount => (bottom - top + 1) * (right - left + 1);

  bool contains(int row, int col) =>
      row >= top && row <= bottom && col >= left && col <= right;
}

/// Trang thai vung chon cua mot bang.
class CellSelection extends ChangeNotifier {
  (int, int)? _anchor;
  (int, int)? _focus;
  bool _dragging = false;

  bool get dragging => _dragging;
  bool get hasSelection => _anchor != null && _focus != null;

  CellRange? get range {
    final a = _anchor;
    final f = _focus;
    if (a == null || f == null) return null;
    return CellRange(
      a.$1 < f.$1 ? a.$1 : f.$1,
      a.$1 < f.$1 ? f.$1 : a.$1,
      a.$2 < f.$2 ? a.$2 : f.$2,
      a.$2 < f.$2 ? f.$2 : a.$2,
    );
  }

  bool isSelected(int row, int col) => range?.contains(row, col) ?? false;

  void start((int, int) cell, {bool extend = false}) {
    if (!(extend && _anchor != null)) _anchor = cell;
    _focus = cell;
    _dragging = true;
    notifyListeners();
  }

  void extendTo((int, int) cell) {
    if (!_dragging || cell == _focus) return;
    _focus = cell;
    notifyListeners();
  }

  void end() {
    if (!_dragging) return;
    _dragging = false;
    notifyListeners();
  }

  void clear() {
    if (_anchor == null && _focus == null && !_dragging) return;
    _anchor = null;
    _focus = null;
    _dragging = false;
    notifyListeners();
  }
}

class _CellRef {
  final int row;
  final int col;

  const _CellRef(this.row, this.col);
}

/// Danh dau o so (hang [row], cot [col]) de [SelectableCellArea] tim thay.
class SelectableCell extends StatelessWidget {
  final int row;
  final int col;
  final Widget child;

  const SelectableCell({
    super.key,
    required this.row,
    required this.col,
    required this.child,
  });

  /// Nen + vien cua o dang duoc chon (dung chung cac bang).
  static BoxDecoration selectedDecoration(Color accent) => BoxDecoration(
    color: accent.withValues(alpha: .16),
    border: Border.all(color: accent.withValues(alpha: .55), width: .8),
  );

  @override
  Widget build(BuildContext context) {
    return MetaData(
      metaData: _CellRef(row, col),
      behavior: HitTestBehavior.opaque,
      child: MouseRegion(cursor: SystemMouseCursors.cell, child: child),
    );
  }
}

/// Bao quanh ca bang: nghe chuot / phim va cap nhat [selection].
class SelectableCellArea extends StatefulWidget {
  final CellSelection selection;
  final Widget child;

  /// Ctrl+C khi dang co vung chon.
  final void Function(CellRange range)? onCopy;

  const SelectableCellArea({
    super.key,
    required this.selection,
    required this.child,
    this.onCopy,
  });

  @override
  State<SelectableCellArea> createState() => _SelectableCellAreaState();
}

class _SelectableCellAreaState extends State<SelectableCellArea> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'selectable-cells');
  final GlobalKey _listenerKey = GlobalKey();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  _CellRef? _hit(Offset localPosition) {
    final box = _listenerKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final result = BoxHitTestResult();
    if (!box.hitTest(result, position: localPosition)) return null;
    for (final entry in result.path) {
      final target = entry.target;
      if (target is RenderMetaData && target.metaData is _CellRef) {
        return target.metaData as _CellRef;
      }
    }
    return null;
  }

  void _onDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryMouseButton) {
      return;
    }
    final cell = _hit(e.localPosition);
    if (cell == null) {
      widget.selection.clear();
      return;
    }
    _focusNode.requestFocus();
    widget.selection.start((
      cell.row,
      cell.col,
    ), extend: HardwareKeyboard.instance.isShiftPressed);
  }

  void _onMove(PointerMoveEvent e) {
    if (!widget.selection.dragging) return;
    final cell = _hit(e.localPosition);
    if (cell != null) widget.selection.extendTo((cell.row, cell.col));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final range = widget.selection.range;
    if (e is! KeyDownEvent || range == null) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      widget.selection.clear();
      return KeyEventResult.handled;
    }
    final ctrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (ctrl &&
        e.logicalKey == LogicalKeyboardKey.keyC &&
        widget.onCopy != null) {
      widget.onCopy!(range);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _onKey,
      child: Listener(
        key: _listenerKey,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: (_) => widget.selection.end(),
        onPointerCancel: (_) => widget.selection.end(),
        child: widget.child,
      ),
    );
  }
}

/// Thanh tong ket vung chon nhu status bar Excel: Sum / Average / Count /
/// Min / Max cua cac o co so (o trong bo qua).
class SelectionStatsBar extends StatelessWidget {
  final int cellCount;
  final List<double> values;

  /// Dinh dang mot gia tri (kem don vi).
  final String Function(double value) format;
  final TextStyle labelStyle;
  final TextStyle valueStyle;
  final TextStyle hintStyle;
  final Color iconColor;

  const SelectionStatsBar({
    super.key,
    required this.cellCount,
    required this.values,
    required this.format,
    required this.labelStyle,
    required this.valueStyle,
    required this.hintStyle,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value) => Padding(
      padding: const EdgeInsets.only(left: 14),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label  ', style: labelStyle),
            TextSpan(text: value, style: valueStyle),
          ],
        ),
      ),
    );

    final sum = values.fold<double>(0, (a, b) => a + b);

    return Row(
      children: [
        Icon(Icons.select_all_rounded, size: 14, color: iconColor),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$cellCount cell${cellCount == 1 ? '' : 's'} selected  ·  '
            'Ctrl+C copy  ·  Esc clear',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: hintStyle,
          ),
        ),
        const SizedBox(width: 8),
        if (values.isEmpty)
          stat('Count', '0')
        else ...[
          stat('Sum', format(sum)),
          stat('Average', format(sum / values.length)),
          stat('Count', '${values.length}'),
          stat('Min', format(values.reduce((a, b) => a < b ? a : b))),
          stat('Max', format(values.reduce((a, b) => a > b ? a : b))),
        ],
      ],
    );
  }
}

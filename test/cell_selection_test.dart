import 'package:factory_utility_visualization/utility_dashboard/shared/widgets/cell_selection.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bang 2 hang giong bang chi tiet: cot 0..19 trong vung cuon ngang, cot 20
/// ghim ben phai. Gia tri o (r, c) = (r + 1) * 100 + c.
class _Grid extends StatefulWidget {
  final ScrollController scroll;

  const _Grid({required this.scroll});

  @override
  State<_Grid> createState() => _GridState();
}

class _GridState extends State<_Grid> {
  final selection = CellSelection();
  String? copied;

  static double value(int r, int c) => (r + 1) * 100.0 + c;

  @override
  void initState() {
    super.initState();
    selection.addListener(() => setState(() {}));
  }

  Widget cell(int r, int c) => SelectableCell(
    row: r,
    col: c,
    child: Container(
      key: ValueKey('cell-$r-$c'),
      width: 60,
      height: 30,
      color: selection.isSelected(r, c) ? Colors.blue : null,
      child: Text('${value(r, c).toInt()}'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final range = selection.range;
    final values = <double>[
      if (range != null)
        for (var r = range.top; r <= range.bottom; r++)
          for (var c = range.left; c <= range.right; c++) value(r, c),
    ];
    return Column(
      children: [
        SelectableCellArea(
          selection: selection,
          onCopy: (r) => copied = '${r.top},${r.bottom},${r.left},${r.right}',
          child: Row(
            children: [
              const SizedBox(width: 100, height: 60, child: Text('Description')),
              Expanded(
                child: SingleChildScrollView(
                  controller: widget.scroll,
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    children: [
                      for (var r = 0; r < 2; r++)
                        Row(children: [for (var c = 0; c < 20; c++) cell(r, c)]),
                    ],
                  ),
                ),
              ),
              Column(children: [for (var r = 0; r < 2; r++) cell(r, 20)]),
            ],
          ),
        ),
        if (range != null)
          SelectionStatsBar(
            cellCount: range.cellCount,
            values: values,
            format: (v) => v.toStringAsFixed(0),
            labelStyle: const TextStyle(),
            valueStyle: const TextStyle(),
            hintStyle: const TextStyle(),
            iconColor: Colors.grey,
          ),
      ],
    );
  }
}

void main() {
  late ScrollController scroll;

  Future<_GridState> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: _Grid(scroll: scroll))),
    );
    return tester.state<_GridState>(find.byType(_Grid));
  }

  Future<void> drag(WidgetTester tester, Finder from, Finder to) async {
    final g = await tester.startGesture(
      tester.getCenter(from),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await g.moveTo(tester.getCenter(to));
    await tester.pump();
    await g.up();
    await tester.pump();
  }

  testWidgets('keo qua vung dang cuon den cot ghim: dung o + Sum', (tester) async {
    final grid = await pump(tester);
    // cuon di 5 o (300 px): o hien dau tien la cot 5
    scroll.jumpTo(300);
    await tester.pump();

    await drag(tester, find.byKey(const ValueKey('cell-0-6')), find.byKey(const ValueKey('cell-1-20')));

    final range = grid.selection.range!;
    expect((range.top, range.bottom, range.left, range.right), (0, 1, 6, 20));
    // 2 hang x 15 cot
    expect(find.textContaining('30 cells selected'), findsOneWidget);
    // Sum = sum((r+1)*100 + c) voi r in 0..1, c in 6..20
    //     = 15*100 + 15*200 + 2*(6+...+20) = 1500 + 3000 + 2*195 = 4890
    expect(find.textContaining('Sum  4890', findRichText: true), findsOneWidget);
  });

  testWidgets('Shift+click mo rong, Ctrl+C copy, Esc / click ngoai bo chon', (tester) async {
    final grid = await pump(tester);

    await tester.tap(find.byKey(const ValueKey('cell-0-1')), kind: PointerDeviceKind.mouse);
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(find.byKey(const ValueKey('cell-1-3')), kind: PointerDeviceKind.mouse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(grid.selection.range!.cellCount, 6);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(grid.copied, '0,1,1,3');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(grid.selection.hasSelection, isFalse);

    // chon lai roi click vao cot Description -> bo chon
    await tester.tap(find.byKey(const ValueKey('cell-0-1')), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.tap(find.text('Description'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(grid.selection.hasSelection, isFalse);
  });
}

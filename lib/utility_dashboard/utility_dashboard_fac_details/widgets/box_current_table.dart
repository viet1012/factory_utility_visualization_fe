import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../models/box_current_info.dart';

// ============================================================
// BOX CURRENT TABLE
//
// Bảng dòng điện hiện tại của các tủ (/api/utility/box-current):
// Panel | V | Rated | L1 | L2 | L3 | Max | Load % | Imbal.
// Sắp theo % tải giảm dần; lọc All / 200V / 380V.
// ============================================================

class BoxCurrentTable extends StatefulWidget {
  final List<BoxCurrentInfo> items;

  /// Box đang chọn (upper-case) -> tô sáng hàng.
  final String? selectedBoxId;

  /// Click hàng -> hiện box tương ứng trên map.
  final ValueChanged<String>? onPanelTap;

  const BoxCurrentTable({
    super.key,
    required this.items,
    this.selectedBoxId,
    this.onPanelTap,
  });

  @override
  State<BoxCurrentTable> createState() => _BoxCurrentTableState();
}

class _BoxCurrentTableState extends State<BoxCurrentTable> {
  /// null = tất cả điện áp.
  int? _voltage;

  static const double _rowHeight = 30;

  static const Map<int, String> _tooltips = {
    1: 'Voltage (V)',
    2: 'Rated current of the breaker (A)',
    6: 'MAX A = highest of L1, L2, L3',
    7: 'LOAD = MAX A ÷ RATED × 100',
    8: 'Current unbalance (NEMA): biggest gap from average ÷ average × 100',
  };

  // flex của từng cột
  static const List<int> _flex = [5, 2, 3, 3, 3, 3, 3, 6, 3];

  List<int> get _voltages {
    final values =
        widget.items.map((e) => e.voltageV).whereType<int>().toSet().toList()
          ..sort();
    return values;
  }

  List<BoxCurrentInfo> get _rows {
    final rows = widget.items
        .where((e) => _voltage == null || e.voltageV == _voltage)
        .toList();

    rows.sort((a, b) {
      final la = a.loadPct ?? -1;
      final lb = b.loadPct ?? -1;
      final byLoad = lb.compareTo(la);
      if (byLoad != 0) return byLoad;
      return (b.currentA ?? -1).compareTo(a.currentA ?? -1);
    });

    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;

    final alarm = rows.where((e) => e.status == BoxCurrentStatus.alarm).length;
    final warn = rows.where((e) => e.status == BoxCurrentStatus.warn).length;

    return Container(
      decoration: Ucs.card(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(count: rows.length, alarm: alarm, warn: warn),
          _buildColumnHeader(),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Text('No data', style: Ucs.t13(color: Ucs.muted)),
                  )
                : ListView.builder(
                    itemCount: rows.length,
                    itemExtent: _rowHeight,
                    itemBuilder: (context, index) {
                      final info = rows[index];
                      return _BoxCurrentRow(
                        info: info,
                        flex: _flex,
                        striped: index.isOdd,
                        selected:
                            widget.selectedBoxId ==
                            info.boxId.trim().toUpperCase(),
                        onTap: widget.onPanelTap == null
                            ? null
                            : () => widget.onPanelTap!(info.boxId),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // HEADER: tiêu đề + đếm cảnh báo + lọc điện áp
  // ============================================================

  Widget _buildHeader({
    required int count,
    required int alarm,
    required int warn,
  }) {
    return Container(
      height: 44,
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
              color: Ucs.elec,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Text('Panel current', style: Ucs.t15()),
          const SizedBox(width: 8),
          Text('· $count panels · live', style: Ucs.t13(color: Ucs.muted)),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'How it is calculated',
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            splashRadius: 16,
            icon: const Icon(Icons.info_outline_rounded, color: Ucs.muted),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _FormulaDialog(),
            ),
          ),
          IconButton(
            tooltip: 'Copy table (paste into Excel)',
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            splashRadius: 16,
            icon: const Icon(Icons.copy_rounded, color: Ucs.muted),
            onPressed: () => _copyTable(_rows),
          ),
          const SizedBox(width: 6),
          if (alarm > 0) _CountChip(text: '$alarm over', color: Ucs.limit),
          if (warn > 0) ...[
            const SizedBox(width: 6),
            _CountChip(text: '$warn ≥ 80%', color: Ucs.warn),
          ],
          const Spacer(),
          _VoltageChip(
            label: 'All',
            selected: _voltage == null,
            onTap: () => setState(() => _voltage = null),
          ),
          for (final v in _voltages) ...[
            const SizedBox(width: 4),
            _VoltageChip(
              label: '${v}V',
              selected: _voltage == v,
              onTap: () => setState(() => _voltage = v),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // COPY: TSV (tab) -> dán thẳng vào Excel
  // ============================================================

  Future<void> _copyTable(List<BoxCurrentInfo> rows) async {
    String n(double? v) => v == null ? '' : v.toStringAsFixed(1);

    String phase(BoxCurrentInfo info, String name) {
      for (final p in info.phases) {
        if (p.phase.toUpperCase() == name) return n(p.value);
      }
      return '';
    }

    final buffer = StringBuffer()
      ..writeln(
        [
          'Panel',
          'Box ID',
          'Voltage (V)',
          'Rated (A)',
          'L1 (A)',
          'L2 (A)',
          'L3 (A)',
          'Max (A)',
          'Load (%)',
          'Unbalance (%)',
          'Status',
          'Recorded at',
        ].join('\t'),
      );

    for (final info in rows) {
      buffer.writeln(
        [
          info.boxName,
          info.boxId,
          info.voltageV?.toString() ?? '',
          info.ratedCurrentA?.toStringAsFixed(0) ?? '',
          phase(info, 'L1'),
          phase(info, 'L2'),
          phase(info, 'L3'),
          n(info.currentA),
          n(info.loadPct),
          n(info.imbalancePct),
          info.status.name.toUpperCase(),
          info.recordedAt?.toString().split('.').first ?? '',
        ].join('\t'),
      );
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));

    if (!mounted) return;

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text('Copied ${rows.length} panels · paste into Excel'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildColumnHeader() {
    const labels = [
      'PANEL',
      'V',
      'RATED',
      'L1',
      'L2',
      'L3',
      'MAX A',
      'LOAD',
      'UNBAL.',
    ];

    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Ucs.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              flex: _flex[i],
              child: Padding(
                // LOAD: cùng lề trái 12 với thanh % ở hàng
                padding: EdgeInsets.only(left: i == 7 ? 12 : 0),
                child: _withTooltip(
                  _tooltips[i],
                  Text(
                    labels[i],
                    textAlign: i == 0 || i == 7
                        ? TextAlign.left
                        : TextAlign.right,
                    style: Ucs.t11(w: FontWeight.w600),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _withTooltip(String? message, Widget child) {
    if (message == null) return child;

    return Tooltip(
      message: message,
      waitDuration: const Duration(milliseconds: 300),
      child: child,
    );
  }
}

// ============================================================
// ROW
// ============================================================

class _BoxCurrentRow extends StatelessWidget {
  final BoxCurrentInfo info;
  final List<int> flex;
  final bool striped;
  final bool selected;
  final VoidCallback? onTap;

  const _BoxCurrentRow({
    required this.info,
    required this.flex,
    required this.striped,
    this.selected = false,
    this.onTap,
  });

  Color get _statusColor {
    switch (info.status) {
      case BoxCurrentStatus.alarm:
        return Ucs.limit;
      case BoxCurrentStatus.warn:
        return Ucs.warn;
      case BoxCurrentStatus.ok:
        return Ucs.good;
      case BoxCurrentStatus.stale:
      case BoxCurrentStatus.noData:
        return Ucs.muted;
    }
  }

  double? _phase(String name) {
    for (final p in info.phases) {
      if (p.phase.toUpperCase() == name) return p.value;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final max = info.currentA;
    final stale =
        info.status == BoxCurrentStatus.stale ||
        info.status == BoxCurrentStatus.noData;
    final valueColor = stale ? Ucs.muted : Ucs.text;

    final phases = [_phase('L1'), _phase('L2'), _phase('L3')];

    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: selected
            ? Ucs.elec.withValues(alpha: .14)
            : striped
            ? Colors.white.withValues(alpha: .02)
            : null,
      ),
      // viền không chiếm chỗ -> cột vẫn thẳng header
      foregroundDecoration: selected
          ? BoxDecoration(border: Border.all(color: Ucs.elec))
          : null,
      child: Row(
        children: [
          // PANEL
          Expanded(
            flex: flex[0],
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: _statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Tooltip(
                    message: info.boxId == info.boxName
                        ? info.boxId
                        : '${info.boxName} (${info.boxId})',
                    child: Text(
                      info.boxName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t13(w: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _num(flex[1], info.voltageV?.toDouble(), Ucs.muted, decimals: 0),
          _num(flex[2], info.ratedCurrentA, Ucs.muted, decimals: 0),
          for (var i = 0; i < 3; i++)
            _num(
              flex[3 + i],
              phases[i],
              // pha cao nhất tô đậm
              valueColor,
              bold: phases[i] != null && phases[i] == max,
            ),
          _num(flex[6], max, valueColor, bold: true),
          // LOAD bar
          Expanded(
            flex: flex[7],
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: _LoadBar(
                pct: info.loadPct,
                color: stale ? Ucs.muted : _statusColor,
              ),
            ),
          ),
          _num(
            flex[8],
            info.imbalancePct,
            (info.imbalancePct ?? 0) >= 20 ? Ucs.warn : Ucs.muted,
            suffix: '%',
          ),
        ],
      ),
    );

    if (onTap == null) return row;

    return InkWell(onTap: onTap, child: row);
  }

  Widget _num(
    int flex,
    double? value,
    Color color, {
    int decimals = 1,
    bool bold = false,
    String suffix = '',
  }) {
    return Expanded(
      flex: flex,
      child: Text(
        value == null ? '–' : '${_fmt(value, decimals)}$suffix',
        textAlign: TextAlign.right,
        maxLines: 1,
        style: Ucs.t13(
          color: color,
          w: bold ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }

  static String _fmt(double value, int decimals) {
    if (decimals == 0 || value >= 100) return value.toStringAsFixed(0);
    return value.toStringAsFixed(decimals);
  }
}

// ============================================================
// LOAD BAR: thanh % tải (0..100+) + số %
// ============================================================

class _LoadBar extends StatelessWidget {
  final double? pct;
  final Color color;

  const _LoadBar({required this.pct, required this.color});

  @override
  Widget build(BuildContext context) {
    final value = pct;

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Container(
              height: 6,
              color: Ucs.border,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: value == null
                    ? 0
                    : (value / 100).clamp(0.0, 1.0).toDouble(),
                child: Container(color: color),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          child: Text(
            value == null ? '–' : '${value.toStringAsFixed(0)}%',
            textAlign: TextAlign.right,
            style: Ucs.t13(color: color, w: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// FORMULA DIALOG: giải thích cách tính MAX A / LOAD / UNBAL.
// Chọn được chữ (SelectionArea) + nút Copy toàn bộ.
// ============================================================

class _FormulaDialog extends StatelessWidget {
  const _FormulaDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Ucs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ucs.radiusCard),
        side: const BorderSide(color: Ucs.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SelectionArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('How the values are calculated', style: Ucs.t18()),
                    const Spacer(),
                    TextButton.icon(
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy'),
                      style: TextButton.styleFrom(foregroundColor: Ucs.elec),
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(text: _plainText),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          const SnackBar(
                            content: Text('Formulas copied'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded, color: Ucs.muted),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'L1, L2, L3 = live current of each phase, read from the meter.',
                  style: Ucs.t13(color: Ucs.muted),
                ),
                const SizedBox(height: 16),
                const _FormulaBlock(
                  title: 'MAX A',
                  formula: 'MAX A = highest of L1, L2, L3',
                  note:
                      'The breaker trips on the highest phase, '
                      'so the panel is judged by that phase.',
                ),
                const _FormulaBlock(
                  title: 'LOAD',
                  formula: 'LOAD % = MAX A ÷ RATED × 100',
                  note:
                      'How full the panel is compared with its rated current.',
                  legend: [
                    (Ucs.good, '< 80% normal'),
                    (Ucs.warn, '≥ 80% warning'),
                    (Ucs.limit, '≥ 100% over (label blinks on the map)'),
                  ],
                ),
                const _FormulaBlock(
                  title: 'UNBAL. (current unbalance)',
                  formula:
                      'AVG = (L1 + L2 + L3) ÷ 3\n'
                      'UNBAL. % = biggest gap from AVG ÷ AVG × 100',
                  note:
                      'How unequal the 3 phases are. A high value means one '
                      'phase carries much more load: rebalance the loads, or '
                      'check the wiring / meter mapping.',
                  legend: [
                    (Ucs.muted, '< 10% good'),
                    (Ucs.muted, '10–20% check'),
                    (Ucs.warn, '> 20% abnormal'),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Ucs.bg,
                    borderRadius: BorderRadius.circular(Ucs.radiusControl),
                    border: Border.all(color: Ucs.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Example: L1 = 204, L2 = 61, L3 = 62 A · RATED 400 A',
                        style: Ucs.t13(w: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      _exampleLine('MAX A', '204 A'),
                      _exampleLine('LOAD', '204 ÷ 400 × 100 = 51%'),
                      _exampleLine('AVG', '(204 + 61 + 62) ÷ 3 = 109 A'),
                      _exampleLine('Biggest gap', '204 − 109 = 95 A'),
                      _exampleLine(
                        'UNBAL.',
                        '95 ÷ 109 × 100 = 87%  → abnormal',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Grey dot = no new data for 30 minutes.',
                  style: Ucs.t11(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const String _plainText =
      '''Panel current - how the values are calculated
L1, L2, L3 = live current of each phase, read from the meter.

MAX A = highest of L1, L2, L3
  The breaker trips on the highest phase, so the panel is judged by that phase.

LOAD % = MAX A / RATED x 100
  < 80% normal | >= 80% warning | >= 100% over

UNBAL. (current unbalance, NEMA definition)
  AVG = (L1 + L2 + L3) / 3
  UNBAL. % = biggest gap from AVG / AVG x 100
  < 10% good | 10-20% check | > 20% abnormal

Example: L1 = 204, L2 = 61, L3 = 62 A, RATED 400 A
  MAX A       = 204 A
  LOAD        = 204 / 400 x 100 = 51%
  AVG         = (204 + 61 + 62) / 3 = 109 A
  Biggest gap = 204 - 109 = 95 A
  UNBAL.      = 95 / 109 x 100 = 87% -> abnormal
''';

  static Widget _exampleLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: Ucs.t13(color: Ucs.muted)),
          ),
          Expanded(child: Text(value, style: Ucs.t13())),
        ],
      ),
    );
  }
}

class _FormulaBlock extends StatelessWidget {
  final String title;
  final String formula;
  final String note;
  final List<(Color, String)> legend;

  const _FormulaBlock({
    required this.title,
    required this.formula,
    required this.note,
    this.legend = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Ucs.t15(color: Ucs.elec)),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Ucs.elec.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              border: Border.all(color: Ucs.elec.withValues(alpha: .3)),
            ),
            child: Text(
              formula,
              style: Ucs.t15(w: FontWeight.w700).copyWith(height: 1.5),
            ),
          ),
          const SizedBox(height: 6),
          Text(note, style: Ucs.t13(color: Ucs.muted)),
          if (legend.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final (color, text) in legend)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(text, style: Ucs.t11(color: Ucs.text)),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// CHIPS
// ============================================================

class _CountChip extends StatelessWidget {
  final String text;
  final Color color;

  const _CountChip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Text(
        text,
        style: Ucs.t11(color: color, w: FontWeight.w700),
      ),
    );
  }
}

class _VoltageChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _VoltageChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Ucs.radiusControl),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? Ucs.elec.withValues(alpha: .16) : null,
          borderRadius: BorderRadius.circular(Ucs.radiusControl),
          border: Border.all(
            color: selected ? Ucs.elec.withValues(alpha: .6) : Ucs.border,
          ),
        ),
        child: Text(
          label,
          style: Ucs.t11(
            color: selected ? Ucs.elec : Ucs.muted,
            w: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

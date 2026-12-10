import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/signal_health_incident_models.dart';
import '../../signal_health_style.dart';

// ───────────────────────── loai loi ─────────────────────────

/// Muc do theo loai loi (so lon hon = nang hon, o tren cung khi chong nhau).
int ruleRank(String rule) => switch (rule) {
  'NO_DATA' => 4,
  'STUCK' => 3,
  'THRESHOLD' => 2,
  'JUMP' => 1,
  _ => 1,
};

const _rankRule = {4: 'NO_DATA', 3: 'STUCK', 2: 'THRESHOLD', 1: 'JUMP'};

Color ruleColor(String rule) => switch (rule) {
  'NO_DATA' => kRed,
  'STUCK' => kOrange,
  'THRESHOLD' => const Color(0xfffbbf24),
  'JUMP' => const Color(0xffa78bfa),
  _ => const Color(0xffa78bfa),
};

String ruleLabel(String rule) => switch (rule) {
  'NO_DATA' => 'No data',
  'STUCK' => 'Stuck',
  'THRESHOLD' => 'Out of range',
  'JUMP' => 'Jump',
  _ => rule.isEmpty ? 'Other' : rule,
};

// o OK: nen xam rat nhat, chi o loi moi noi mau
const _okColor = Color(0x0fffffff);

String _two(int v) => v.toString().padLeft(2, '0');
String _hm(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';
String _dm(DateTime t) => '${_two(t.day)}/${_two(t.month)}';

String _dur(Duration d) {
  final h = d.inHours;
  if (h == 0) return '0h';
  if (h < 24) return '${h}h';
  final r = h % 24;
  return r == 0 ? '${h ~/ 24}d' : '${h ~/ 24}d ${r}h';
}

Duration _spanSum(List<(DateTime, DateTime)> spans) =>
    mergeSpans(spans).fold(Duration.zero, (a, s) => a + s.$2.difference(s.$1));

Map<String, int> _hoursByRule(Iterable<SignalIncident> incidents) {
  const h = 3600000;
  final worst = <int, int>{};
  for (final i in incidents) {
    final r = ruleRank(i.ruleType);
    final a = i.startAt.millisecondsSinceEpoch ~/ h;
    final b = (i.endAt.millisecondsSinceEpoch + h - 1) ~/ h;
    for (var k = a; k < b; k++) {
      if (r > (worst[k] ?? 0)) worst[k] = r;
    }
  }
  final out = <String, int>{};
  for (final r in worst.values) {
    final rule = _rankRule[r]!;
    out[rule] = (out[rule] ?? 0) + 1;
  }
  return out;
}

// ───────────────────────── sap xep ─────────────────────────

enum _SortBy { errorTime, latest, name }

const _sortLabels = {
  _SortBy.errorTime: 'Longest error',
  _SortBy.latest: 'Most recent',
  _SortBy.name: 'Name A–Z',
};

int _compareBoxes(_SortBy by, _Box a, _Box b) {
  if (a.hasError != b.hasError) return a.hasError ? -1 : 1;
  final c = switch (by) {
    _SortBy.errorTime => b.errorTime.compareTo(a.errorTime),
    _SortBy.latest => (b.lastAt?.millisecondsSinceEpoch ?? 0).compareTo(
      a.lastAt?.millisecondsSinceEpoch ?? 0,
    ),
    _SortBy.name => 0,
  };
  return c != 0 ? c : a.id.compareTo(b.id);
}

const _ruleOrder = ['NO_DATA', 'STUCK', 'THRESHOLD', 'JUMP'];

// ───────────────────────── cay Fac > Box > thanh ghi ─────────────────────────

class _Reg {
  final String plc;
  String name;
  final List<SignalIncident> incidents = [];

  _Reg(this.plc, this.name);

  bool get hasError => incidents.isNotEmpty;
  bool get ongoing => incidents.any((i) => i.ongoing);
  Duration get errorTime =>
      _spanSum([for (final i in incidents) (i.startAt, i.endAt)]);
}

class _Box {
  final String fac;
  final String cate;
  final String scada;
  final String id;
  final Map<String, _Reg> regs = {};

  _Box(this.fac, this.cate, this.scada, this.id);

  Iterable<SignalIncident> get incidents =>
      regs.values.expand((r) => r.incidents);
  int get errorRegs => regs.values.where((r) => r.hasError).length;
  bool get hasError => regs.values.any((r) => r.hasError);
  bool get ongoing => regs.values.any((r) => r.ongoing);

  // chi doc sau khi _buildTree xong (incidents khong doi nua)
  Duration? _errorTime;
  Duration get errorTime => _errorTime ??= _spanSum([
    for (final i in incidents) (i.startAt, i.endAt),
  ]);

  DateTime? get lastAt {
    DateTime? out;
    for (final i in incidents) {
      if (out == null || i.endAt.isAfter(out)) out = i.endAt;
    }
    return out;
  }

  Map<String, int>? _ruleHours;

  /// So gio loi theo loai (moi gio tinh loai nang nhat) - tong = errorTime.
  Map<String, int> get ruleHours => _ruleHours ??= _hoursByRule(incidents);

  List<_Reg> get sortedRegs => regs.values.toList()
    ..sort((a, b) {
      if (a.hasError != b.hasError) return a.hasError ? -1 : 1;
      return a.plc.compareTo(b.plc);
    });
}

class _Fac {
  final String name;
  final List<_Box> boxes = [];

  _Fac(this.name);

  int get errorBoxes => boxes.where((b) => b.hasError).length;
  int get errorRegs => boxes.fold(0, (a, b) => a + b.errorRegs);
  int get ongoingBoxes => boxes.where((b) => b.ongoing).length;
  Duration get boxErrorTime =>
      boxes.fold(Duration.zero, (a, b) => a + b.errorTime);
}

List<_Fac> _buildTree(
  List<Map<String, dynamic>> devices,
  List<SignalIncident> incidents,
  ({String? fac, String? cate, String? scada, String? box}) f,
) {
  bool keep(String fac, String cate, String scada, String box) =>
      (f.fac == null || fac == f.fac) &&
      (f.cate == null || cate == f.cate) &&
      (f.scada == null || scada == f.scada) &&
      (f.box == null || box == f.box);

  final boxes = <String, _Box>{};
  _Box boxOf(String fac, String cate, String scada, String id) =>
      boxes.putIfAbsent(id, () => _Box(fac, cate, scada, id));

  for (final d in devices) {
    final fac = '${d['fac'] ?? ''}'.trim();
    final cate = '${d['cate'] ?? ''}'.trim();
    final scada = '${d['scadaId'] ?? ''}'.trim();
    final id = '${d['boxDeviceId'] ?? ''}'.trim();
    if (id.isEmpty || !keep(fac, cate, scada, id)) continue;
    final box = boxOf(fac, cate, scada, id);
    for (final s in (d['signals'] as List?) ?? const []) {
      if (s is! Map) continue;
      final plc = '${s['plcAddress'] ?? ''}'.trim();
      if (plc.isEmpty) continue;
      final name = '${s['signalName'] ?? s['nameEn'] ?? s['name'] ?? ''}';
      box.regs.putIfAbsent(plc, () => _Reg(plc, name.trim()));
    }
  }

  for (final i in incidents) {
    if (!keep(i.fac, i.cate, i.scadaId, i.boxDeviceId)) continue;
    final box = boxOf(i.fac, i.cate, i.scadaId, i.boxDeviceId);
    final reg = box.regs.putIfAbsent(
      i.plcAddress,
      () => _Reg(i.plcAddress, i.signalName),
    );
    if (reg.name.isEmpty) reg.name = i.signalName;
    reg.incidents.add(i);
  }

  final facs = <String, _Fac>{};
  for (final b in boxes.values) {
    final name = b.fac.isEmpty ? '—' : b.fac;
    facs.putIfAbsent(name, () => _Fac(name)).boxes.add(b);
  }
  for (final f in facs.values) {
    f.boxes.sort((a, b) {
      if (a.ongoing != b.ongoing) return a.ongoing ? -1 : 1;
      if (a.hasError != b.hasError) return a.hasError ? -1 : 1;
      final byRegs = b.errorRegs.compareTo(a.errorRegs);
      return byRegs != 0 ? byRegs : a.id.compareTo(b.id);
    });
  }
  return facs.values.toList()..sort((a, b) => a.name.compareTo(b.name));
}

// ───────────────────────── o thoi gian ─────────────────────────

/// Chia [from, to) thanh n o, moi o [hours] gio.
class _Grid {
  final DateTime from;
  final DateTime to;
  final int hours;
  final int n;
  final int futureFrom;

  _Grid._(this.from, this.to, this.hours, this.n, this.futureFrom);

  factory _Grid(DateTime from, DateTime to, double width) {
    final total = math.max(1, to.difference(from).inHours);
    final maxCols = math.max(12, (width / 7).floor());
    const steps = [1, 2, 3, 4, 6, 8, 12, 24];
    final hours = steps.firstWhere(
      (s) => (total / s).ceil() <= maxCols,
      orElse: () => 24,
    );
    final n = (total / hours).ceil();
    final now = DateTime.now();
    var future = n;
    for (var i = 0; i < n; i++) {
      if (startOf(from, hours, i).isAfter(now)) {
        future = i;
        break;
      }
    }
    return _Grid._(from, to, hours, n, future);
  }

  static DateTime startOf(DateTime from, int hours, int i) =>
      from.add(Duration(hours: hours * i));

  DateTime start(int i) => startOf(from, hours, i);
  DateTime end(int i) {
    final e = start(i + 1);
    return e.isAfter(to) ? to : e;
  }

  String label(int i) {
    final a = start(i), b = end(i);
    return a.day == b.day || (b.hour == 0 && b.minute == 0)
        ? '${_dm(a)} ${_hm(a)}–${_hm(b)}'
        : '${_dm(a)} ${_hm(a)} – ${_dm(b)} ${_hm(b)}';
  }

  /// Rank loai loi nang nhat moi o (0 = khong loi).
  List<int> rank(Iterable<SignalIncident> incidents) {
    final out = List<int>.filled(n, 0);
    final step = hours * 60;
    for (final inc in incidents) {
      final a = (inc.startAt.difference(from).inMinutes / step).floor();
      final b = (inc.endAt.difference(from).inMinutes / step).ceil();
      final r = ruleRank(inc.ruleType);
      for (var k = math.max(0, a); k < math.min(n, b); k++) {
        if (r > out[k]) out[k] = r;
      }
    }
    return out;
  }

  /// Ti le thanh phan (thanh ghi / box) dang loi moi o.
  List<double> share(List<List<int>> parts) {
    final out = List<double>.filled(n, 0);
    if (parts.isEmpty) return out;
    for (var k = 0; k < n; k++) {
      var c = 0;
      for (final p in parts) {
        if (p[k] > 0) c++;
      }
      out[k] = c / parts.length;
    }
    return out;
  }
}

// ───────────────────────── hover ─────────────────────────

@immutable
class _Hover {
  final Key? row;
  final int col;
  final String title;
  final String detail;
  final Color color;

  const _Hover(this.row, this.col, this.title, this.detail, this.color);
}

// ───────────────────────── widget chinh ─────────────────────────

/// Lich su loi dang ma tran: dong = Fac > Box > thanh ghi, cot = thoi gian,
/// o to mau theo loai loi (xanh = binh thuong).
class SignalHealthStatusMatrix extends StatefulWidget {
  final DateTime from;
  final DateTime to;
  final List<SignalIncident> incidents;

  /// Box / thanh ghi cua tab Current (de hien ca thanh ghi khong loi).
  final List<Map<String, dynamic>> devices;

  final String? fac;
  final String? cate;
  final String? scadaId;
  final String? boxDeviceId;

  /// Bam the Fac -> loc theo Fac (null = bo loc).
  final ValueChanged<String?> onFacSelected;

  const SignalHealthStatusMatrix({
    super.key,
    required this.from,
    required this.to,
    required this.incidents,
    required this.devices,
    required this.onFacSelected,
    this.fac,
    this.cate,
    this.scadaId,
    this.boxDeviceId,
  });

  @override
  State<SignalHealthStatusMatrix> createState() =>
      _SignalHealthStatusMatrixState();
}

class _SignalHealthStatusMatrixState extends State<SignalHealthStatusMatrix> {
  static const double _nameW = 300;
  static const double _totalW = 110;

  final _hover = ValueNotifier<_Hover?>(null);
  final _scroll = ScrollController();
  final Set<String> _openBoxes = {};
  final Set<String> _closedFacs = {};
  bool _errorsOnly = true;
  bool _chart = false;
  _SortBy _sort = _SortBy.errorTime;
  List<_Row> _lastRows = const [];

  List<_Fac>? _tree;
  Object? _treeKey;

  @override
  void dispose() {
    _hover.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<_Fac> get _facs {
    final key = Object.hash(
      identityHashCode(widget.incidents),
      identityHashCode(widget.devices),
      widget.fac,
      widget.cate,
      widget.scadaId,
      widget.boxDeviceId,
    );
    if (_tree == null || _treeKey != key) {
      _tree = _buildTree(widget.devices, widget.incidents, (
        fac: widget.fac,
        cate: widget.cate,
        scada: widget.scadaId,
        box: widget.boxDeviceId,
      ));
      _treeKey = key;
    }
    return _tree!;
  }

  @override
  Widget build(BuildContext context) {
    final facs = _facs;
    final cards = [
      for (final f in facs)
        if (!_errorsOnly || f.errorBoxes > 0) f,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cards.isNotEmpty) ...[
          LayoutBuilder(
            builder: (context, c) {
              final grid = _Grid(widget.from, widget.to, 220);
              return Row(
                children: [
                  for (final (i, f) in cards.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _FacCard(
                        fac: f,
                        grid: grid,
                        selected: widget.fac == f.name,
                        onTap: () => widget.onFacSelected(
                          widget.fac == f.name ? null : f.name,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        Expanded(
          child: Container(
            decoration: cardDecoration(),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: LayoutBuilder(
              builder: (context, c) {
                final grid = _Grid(
                  widget.from,
                  widget.to,
                  _chart
                      ? c.maxWidth - _ChartGutter.w
                      : c.maxWidth - _nameW - _totalW,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _toolbar(facs),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _chart
                          ? _chartView(facs, grid)
                          : _tableView(facs, grid),
                    ),
                    const SizedBox(height: 6),
                    _InfoBar(
                      hover: _hover,
                      hint: _chart
                          ? 'Hover a column or a bar for details · '
                                'click a bar to open that box in the table.'
                          : 'Each cell = ${grid.hours}h · click a box to see '
                                'its registers · hover a cell to see what '
                                'failed and when.',
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  // ── toolbar + header ──

  Widget _toolbar(List<_Fac> facs) {
    final errorBoxes = facs.fold(0, (a, f) => a + f.errorBoxes);
    return Row(
      children: [
        const Text(
          'Error history',
          style: TextStyle(
            color: kText,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 12),
        _Toggle(
          labels: const ['Table', 'Chart'],
          icons: const [Icons.view_list_rounded, Icons.bar_chart_rounded],
          selected: _chart ? 1 : 0,
          onSelect: (i) => setState(() {
            _chart = i == 1;
            _hover.value = null;
          }),
        ),
        const SizedBox(width: 8),
        _SortMenu(value: _sort, onChanged: (v) => setState(() => _sort = v)),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.end,
            runSpacing: 4,
            children: [
              for (final r in _ruleOrder)
                _LegendDot(color: ruleColor(r), label: ruleLabel(r)),
              if (!_chart)
                _LegendDot(
                  color: Colors.white.withValues(alpha: .18),
                  label: 'OK',
                ),
            ],
          ),
        ),
        if (!_chart) ...[
          const SizedBox(width: 12),
          _Toggle(
            labels: ['All boxes', 'Only with errors ($errorBoxes)'],
            selected: _errorsOnly ? 1 : 0,
            onSelect: (i) => setState(() => _errorsOnly = i == 1),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Open / close every box with errors',
            onPressed: () => setState(() {
              final all = [
                for (final f in facs)
                  for (final b in f.boxes)
                    if (b.hasError) b.id,
              ];
              if (all.every(_openBoxes.contains)) {
                _openBoxes.clear();
              } else {
                _openBoxes.addAll(all);
              }
            }),
            icon: const Icon(Icons.unfold_more_rounded, size: 18),
            color: kBlue,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ],
    );
  }

  // ── bang ──

  Widget _tableView(List<_Fac> facs, _Grid grid) {
    final rows = _lastRows = _rows(facs, grid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(grid),
        const Divider(height: 8, color: kBorder),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Text(
                    _errorsOnly
                        ? 'No errors in this period.'
                        : 'No box in this filter.',
                    style: const TextStyle(color: kSubText),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  itemCount: rows.length,
                  itemBuilder: (_, i) => rows[i],
                ),
        ),
      ],
    );
  }

  /// Tu chart bam 1 box -> mo bang, mo box do va cuon toi.
  void _openInTable(_Box b) {
    setState(() {
      _chart = false;
      _hover.value = null;
      _openBoxes.add(b.id);
      _closedFacs.remove(b.fac.isEmpty ? '—' : b.fac);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final key = ValueKey('box|${b.id}');
      var y = 0.0;
      for (final r in _lastRows) {
        if (r.key == key) {
          _scroll.animateTo(
            math.min(math.max(0.0, y - 60), _scroll.position.maxScrollExtent),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
          );
          return;
        }
        y += r.height;
      }
    });
  }

  // ── chart ──

  Widget _chartView(List<_Fac> facs, _Grid grid) {
    final boxes = [
      for (final f in facs)
        for (final b in f.boxes)
          if (b.hasError) b,
    ]..sort((a, b) => _compareBoxes(_sort, a, b));

    if (boxes.isEmpty) {
      return const Center(
        child: Text(
          'No errors in this period.',
          style: TextStyle(color: kSubText),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChartTitle(
          'Boxes in error over time',
          'each column = ${grid.hours}h · colour = worst error of each box',
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 150,
          child: _TimelineChart(grid: grid, boxes: boxes, hover: _hover),
        ),
        Row(
          children: [
            const SizedBox(width: _ChartGutter.w),
            Expanded(
              child: SizedBox(
                height: 28,
                child: CustomPaint(painter: _AxisPainter(grid)),
              ),
            ),
          ],
        ),
        const Divider(height: 14, color: kBorder),
        _ChartTitle(
          'Error time by box',
          '${boxes.length} boxes · sorted by ${_sortLabels[_sort]!.toLowerCase()}'
              ' · click a bar to open it in the table',
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _BoxBars(boxes: boxes, hover: _hover, onOpen: _openInTable),
        ),
      ],
    );
  }

  Widget _header(_Grid grid) {
    const style = TextStyle(
      color: kSubText,
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: .4,
    );
    return Row(
      children: [
        const SizedBox(
          width: _nameW,
          child: Text('FACTORY / BOX / REGISTER', style: style),
        ),
        Expanded(
          child: SizedBox(
            height: 30,
            child: CustomPaint(painter: _AxisPainter(grid)),
          ),
        ),
        const SizedBox(
          width: _totalW,
          child: Padding(
            padding: EdgeInsets.only(right: 12),
            child: Text('ERROR TIME', textAlign: TextAlign.right, style: style),
          ),
        ),
      ],
    );
  }

  // ── dong ──

  List<_Row> _rows(List<_Fac> facs, _Grid grid) {
    final out = <_Row>[];
    for (final f in facs) {
      final boxes = [
        for (final b in f.boxes)
          if (!_errorsOnly || b.hasError) b,
      ]..sort((a, b) => _compareBoxes(_sort, a, b));
      if (boxes.isEmpty) continue;

      final boxRanks = {for (final b in f.boxes) b.id: grid.rank(b.incidents)};
      final facClosed = _closedFacs.contains(f.name);

      out.add(
        _Row(
          key: ValueKey('fac|${f.name}'),
          height: 44,
          grid: grid,
          hover: _hover,
          ranks: _maxRanks(grid.n, boxRanks.values),
          share: grid.share(boxRanks.values.toList()),
          name: _NameCell(
            depth: 0,
            open: !facClosed,
            title: f.name,
            sub: '${f.errorBoxes}/${f.boxes.length} boxes had errors',
            bold: true,
          ),
          total: _TotalCell(time: f.boxErrorTime, ongoing: f.ongoingBoxes > 0),
          describe: (k) {
            final bad = [
              for (final b in f.boxes)
                if (boxRanks[b.id]![k] > 0) b.id,
            ];
            return (
              f.name,
              bad.isEmpty
                  ? 'All ${f.boxes.length} boxes OK'
                  : '${bad.length}/${f.boxes.length} boxes in error: '
                        '${bad.take(6).join(', ')}'
                        '${bad.length > 6 ? ' +${bad.length - 6} more' : ''}',
            );
          },
          onTap: () => setState(() {
            if (!_closedFacs.remove(f.name)) _closedFacs.add(f.name);
          }),
        ),
      );
      if (facClosed) continue;

      for (final b in boxes) {
        final regs = b.sortedRegs;
        final regRanks = {for (final r in regs) r.plc: grid.rank(r.incidents)};
        final open = _openBoxes.contains(b.id);

        out.add(
          _Row(
            key: ValueKey('box|${b.id}'),
            height: 42,
            grid: grid,
            hover: _hover,
            ranks: boxRanks[b.id]!,
            share: grid.share(regRanks.values.toList()),
            name: _NameCell(
              depth: 1,
              open: open,
              title: b.id,
              sub:
                  '${b.scada} · ${b.cate} · '
                  '${b.errorRegs}/${regs.length} registers with errors',
              bold: b.hasError,
            ),
            total: _TotalCell(time: b.errorTime, ongoing: b.ongoing),
            describe: (k) {
              final count = <String, int>{};
              for (final r in regs) {
                final rk = regRanks[r.plc]![k];
                if (rk > 0) {
                  final rule = _rankRule[rk]!;
                  count[rule] = (count[rule] ?? 0) + 1;
                }
              }
              final n = count.values.fold(0, (a, v) => a + v);
              return (
                b.id,
                n == 0
                    ? 'All ${regs.length} registers OK'
                    : '$n/${regs.length} registers in error · '
                          '${count.entries.map((e) => '${ruleLabel(e.key)} ${e.value}').join(' · ')}',
              );
            },
            onTap: () => setState(() {
              if (!_openBoxes.remove(b.id)) _openBoxes.add(b.id);
            }),
          ),
        );
        if (!open) continue;

        for (final r in regs) {
          if (_errorsOnly && !r.hasError) continue;
          out.add(
            _Row(
              key: ValueKey('reg|${b.id}|${r.plc}'),
              height: 26,
              grid: grid,
              hover: _hover,
              ranks: regRanks[r.plc]!,
              name: _NameCell(
                depth: 2,
                title: r.plc,
                sub: r.name,
                bold: r.hasError,
                inline: true,
              ),
              total: _TotalCell(time: r.errorTime, ongoing: r.ongoing),
              describe: (k) {
                final a = grid.start(k), e = grid.end(k);
                final hit = [
                  for (final i in r.incidents)
                    if (i.startAt.isBefore(e) && i.endAt.isAfter(a)) i,
                ];
                return (
                  '${b.id} · ${r.plc} ${r.name}',
                  hit.isEmpty
                      ? 'OK'
                      : hit
                            .map(
                              (i) =>
                                  '${ruleLabel(i.ruleType)} '
                                  '${_dm(i.startAt)} ${_hm(i.startAt)} → '
                                  '${i.ongoing ? 'now' : '${_dm(i.endAt)} ${_hm(i.endAt)}'}'
                                  '${i.description.isEmpty ? '' : ' · ${i.description}'}',
                            )
                            .join('   |   '),
                );
              },
            ),
          );
        }
      }
    }
    return out;
  }

  static List<int> _maxRanks(int n, Iterable<List<int>> parts) {
    final out = List<int>.filled(n, 0);
    for (final p in parts) {
      for (var k = 0; k < n; k++) {
        if (p[k] > out[k]) out[k] = p[k];
      }
    }
    return out;
  }
}

// ───────────────────────── 1 dong ma tran ─────────────────────────

class _Row extends StatelessWidget {
  final double height;
  final _Grid grid;
  final ValueNotifier<_Hover?> hover;
  final List<int> ranks;
  final List<double>? share;
  final Widget name;
  final Widget total;
  final (String, String) Function(int col) describe;
  final VoidCallback? onTap;

  const _Row({
    super.key,
    required this.height,
    required this.grid,
    required this.hover,
    required this.ranks,
    required this.name,
    required this.total,
    required this.describe,
    this.share,
    this.onTap,
  });

  void _onHover(Offset local, double width) {
    if (width <= 0) return;
    final k = (local.dx / width * grid.n).floor().clamp(0, grid.n - 1);
    final cur = hover.value;
    if (cur != null && cur.col == k && cur.row == key) return;
    final (title, detail) = describe(k);
    final r = ranks[k];
    hover.value = _Hover(
      key,
      k,
      '$title  ·  ${grid.label(k)}',
      detail,
      r == 0 ? kSubText : ruleColor(_rankRule[r]!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final row = SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(width: _SignalHealthStatusMatrixState._nameW, child: name),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => MouseRegion(
                onHover: (e) => _onHover(e.localPosition, c.maxWidth),
                onExit: (_) => hover.value = null,
                child: CustomPaint(
                  size: Size(c.maxWidth, height),
                  painter: _StripPainter(
                    grid: grid,
                    ranks: ranks,
                    share: share,
                    hover: hover,
                    pad: height > 30 ? 6 : 4,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _SignalHealthStatusMatrixState._totalW,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: total,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: row,
    );
  }
}

class _StripPainter extends CustomPainter {
  final _Grid grid;
  final List<int> ranks;
  final List<double>? share;
  final ValueNotifier<_Hover?> hover;
  final double pad;

  _StripPainter({
    required this.grid,
    required this.ranks,
    required this.share,
    required this.hover,
    required this.pad,
  }) : super(repaint: hover);

  @override
  void paint(Canvas canvas, Size size) {
    final n = grid.n;
    final w = size.width / n;
    final gap = w >= 5 ? 1.0 : 0.0;
    final top = pad / 2, h = size.height - pad;

    // vach ngay
    final dayLine = Paint()
      ..color = Colors.white.withValues(alpha: .10)
      ..strokeWidth = 1;
    for (var k = 1; k < n; k++) {
      final t = grid.start(k);
      if (t.hour == 0 && grid.hours < 24) {
        canvas.drawLine(Offset(k * w, 0), Offset(k * w, size.height), dayLine);
      }
    }

    for (var k = 0; k < n; k++) {
      if (k >= grid.futureFrom) break;
      final r = ranks[k];
      final Color c;
      if (r == 0) {
        c = _okColor;
      } else {
        // dong tong (fac / box): dam nhat khi tat ca thanh phan cung loi
        final s = share?[k] ?? 1;
        c = ruleColor(_rankRule[r]!).withValues(alpha: .45 + .55 * s);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(k * w + gap / 2, top, math.max(1, w - gap), h),
          const Radius.circular(2),
        ),
        Paint()..color = c,
      );
    }

    // cot dang re chuot (ke ca dong khac)
    final hv = hover.value;
    if (hv != null && hv.col < n) {
      canvas.drawRect(
        Rect.fromLTWH(hv.col * w, 0, math.max(w, 2), size.height),
        Paint()
          ..color = Colors.white.withValues(alpha: .55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StripPainter old) =>
      old.ranks != ranks || old.share != share || old.grid != grid;
}

class _AxisPainter extends CustomPainter {
  final _Grid grid;

  _AxisPainter(this.grid);

  @override
  void paint(Canvas canvas, Size size) {
    final n = grid.n;
    final w = size.width / n;
    final totalH = grid.n * grid.hours;
    // nhan gio: <= 2 ngay moi 3h, <= 7 ngay moi 12h, dai hon: chi ngay
    final tickEvery = totalH <= 48 ? 3 : (totalH <= 7 * 24 ? 12 : 0);

    void text(String s, double x, double y, {bool bold = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: bold ? kText : kSubText,
            fontSize: 10.5,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final left = x
          .clamp(0.0, math.max(0.0, size.width - tp.width))
          .toDouble();
      tp.paint(canvas, Offset(left, y));
    }

    var lastDayX = -999.0;
    var lastHourX = -999.0;
    for (var k = 0; k < n; k++) {
      final t = grid.start(k);
      final x = k * w;
      if ((k == 0 || t.hour < grid.hours) && x - lastDayX > 40) {
        text(_dm(t), x, 0, bold: true);
        lastDayX = x;
      }
      if (tickEvery > 0 &&
          t.hour % tickEvery == 0 &&
          t.minute == 0 &&
          x - lastHourX > 30) {
        text(_two(t.hour), x, 15);
        lastHourX = x;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AxisPainter old) => old.grid != grid;
}

// ───────────────────────── o ten / tong ─────────────────────────

class _NameCell extends StatelessWidget {
  final int depth;
  final bool? open;
  final String title;
  final String sub;
  final bool bold;
  final bool inline;

  const _NameCell({
    required this.depth,
    required this.title,
    required this.sub,
    this.open,
    this.bold = false,
    this.inline = false,
  });

  @override
  Widget build(BuildContext context) {
    final titleStyle = TextStyle(
      color: bold ? kText : kSubText,
      fontSize: depth == 0 ? 14.5 : (depth == 1 ? 13 : 12),
      fontWeight: depth == 0
          ? FontWeight.w900
          : (bold ? FontWeight.w800 : FontWeight.w600),
      height: 1.2,
    );
    const subStyle = TextStyle(color: kSubText, fontSize: 11, height: 1.2);

    return Padding(
      padding: EdgeInsets.only(left: depth * 16.0, right: 8),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: open == null
                ? null
                : Icon(
                    open!
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    size: 18,
                    color: kSubText,
                  ),
          ),
          Expanded(
            child: inline
                ? Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: title, style: titleStyle),
                        TextSpan(text: '  $sub', style: subStyle),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: subStyle,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TotalCell extends StatelessWidget {
  final Duration time;
  final bool ongoing;
  const _TotalCell({required this.time, required this.ongoing});

  @override
  Widget build(BuildContext context) {
    final none = time == Duration.zero;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (ongoing)
          const Tooltip(
            message: 'Still in error now',
            child: Padding(
              padding: EdgeInsets.only(right: 6),
              child: Icon(Icons.circle, size: 9, color: kRed),
            ),
          ),
        Text(
          none ? '—' : _dur(time),
          style: TextStyle(
            color: none ? kSubText.withValues(alpha: .5) : kText,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── the Fac ─────────────────────────

final _noHover = ValueNotifier<_Hover?>(null);

class _FacCard extends StatelessWidget {
  final _Fac fac;
  final _Grid grid;
  final bool selected;
  final VoidCallback onTap;

  const _FacCard({
    required this.fac,
    required this.grid,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ranks = [for (final b in fac.boxes) grid.rank(b.incidents)];
    final merged = List<int>.filled(grid.n, 0);
    for (final r in ranks) {
      for (var k = 0; k < grid.n; k++) {
        if (r[k] > merged[k]) merged[k] = r[k];
      }
    }
    final bad = fac.errorBoxes;
    final color = fac.ongoingBoxes > 0 ? kRed : (bad > 0 ? kOrange : kGreen);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? kBlue : color.withValues(alpha: .45),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  fac.name,
                  style: const TextStyle(
                    color: kText,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                if (fac.ongoingBoxes > 0)
                  _Pill(text: '${fac.ongoingBoxes} still in error', color: kRed)
                else if (bad == 0)
                  const _Pill(text: 'All OK', color: kGreen),
              ],
            ),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$bad',
                    style: TextStyle(
                      color: color,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  TextSpan(
                    text: ' / ${fac.boxes.length} boxes had errors',
                    style: const TextStyle(color: kSubText, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Text(
              '${fac.errorRegs} registers · ${_dur(fac.boxErrorTime)} box-hours',
              style: const TextStyle(color: kSubText, fontSize: 11.5),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 12,
              width: double.infinity,
              child: CustomPaint(
                painter: _StripPainter(
                  grid: grid,
                  ranks: merged,
                  share: grid.share(ranks),
                  hover: _noHover,
                  pad: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── phu ─────────────────────────

class _InfoBar extends StatelessWidget {
  final ValueNotifier<_Hover?> hover;
  final String hint;

  const _InfoBar({required this.hover, required this.hint});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_Hover?>(
      valueListenable: hover,
      builder: (context, h, _) => Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: kCard2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: (h?.color ?? kBorder).withValues(alpha: .6),
          ),
        ),
        child: Row(
          children: [
            Icon(
              h == null ? Icons.touch_app_outlined : Icons.info_outline_rounded,
              size: 16,
              color: h?.color ?? kSubText,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                h == null
                    ? TextSpan(text: hint)
                    : TextSpan(
                        children: [
                          TextSpan(
                            text: h.title,
                            style: const TextStyle(
                              color: kText,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextSpan(text: '   ${h.detail}'),
                        ],
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kSubText, fontSize: 12.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: kSubText, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;

  const _Pill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: .6)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final List<String> labels;
  final List<IconData>? icons;
  final int selected;
  final ValueChanged<int> onSelect;

  const _Toggle({
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.icons,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: kCard2,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: kBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, l) in labels.indexed)
            InkWell(
              onTap: i == selected ? null : () => onSelect(i),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == selected
                      ? kBlue.withValues(alpha: .2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icons != null) ...[
                      Icon(
                        icons![i],
                        size: 15,
                        color: i == selected ? kBlue : kSubText,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      l,
                      style: TextStyle(
                        color: i == selected ? kBlue : kSubText,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── chart ─────────────────────────

abstract final class _ChartGutter {
  /// Cot nhan truc Y ben trai chart theo thoi gian.
  static const double w = 36;
}

class _ChartTitle extends StatelessWidget {
  final String title;
  final String sub;

  const _ChartTitle(this.title, this.sub);

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: title,
            style: const TextStyle(
              color: kText,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(
            text: '   $sub',
            style: const TextStyle(color: kSubText, fontSize: 11.5),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _SortMenu extends StatelessWidget {
  final _SortBy value;
  final ValueChanged<_SortBy> onChanged;

  const _SortMenu({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_SortBy>(
      tooltip: 'Sort boxes',
      initialValue: value,
      onSelected: onChanged,
      color: kCard2,
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [
        for (final e in _sortLabels.entries)
          PopupMenuItem(
            value: e.key,
            height: 36,
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: e.key == value
                      ? const Icon(Icons.check_rounded, size: 16, color: kBlue)
                      : null,
                ),
                Text(
                  e.value,
                  style: const TextStyle(color: kText, fontSize: 12.5),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: kCard2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: kBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort_rounded, size: 16, color: kSubText),
            const SizedBox(width: 6),
            Text(
              'Sort: ${_sortLabels[value]}',
              style: const TextStyle(
                color: kText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: kSubText,
            ),
          ],
        ),
      ),
    );
  }
}

/// Cot chong: moi cot = so box dang loi trong o thoi gian, chia theo loai loi.
class _TimelineChart extends StatelessWidget {
  static const _rowKey = ValueKey('chart|timeline');

  final _Grid grid;
  final List<_Box> boxes;
  final ValueNotifier<_Hover?> hover;

  const _TimelineChart({
    required this.grid,
    required this.boxes,
    required this.hover,
  });

  @override
  Widget build(BuildContext context) {
    final n = grid.n;
    final ranks = [for (final b in boxes) grid.rank(b.incidents)];
    final counts = List.generate(n, (_) => List<int>.filled(5, 0));
    for (final r in ranks) {
      for (var k = 0; k < n; k++) {
        if (r[k] > 0) counts[k][r[k]]++;
      }
    }
    final maxC = counts.fold(
      0,
      (a, c) => math.max(a, c.fold(0, (x, v) => x + v)),
    );

    void onHover(Offset p, double width) {
      final plotW = width - _ChartGutter.w;
      final x = p.dx - _ChartGutter.w;
      if (plotW <= 0 || x < 0) {
        hover.value = null;
        return;
      }
      final k = (x / plotW * n).floor().clamp(0, n - 1);
      final cur = hover.value;
      if (cur != null && cur.row == _rowKey && cur.col == k) return;

      final c = counts[k];
      final total = c.fold(0, (a, v) => a + v);
      final worst = [4, 3, 2, 1].firstWhere((r) => c[r] > 0, orElse: () => 0);
      final names = [
        for (final (i, b) in boxes.indexed)
          if (ranks[i][k] > 0) b.id,
      ];
      hover.value = _Hover(
        _rowKey,
        k,
        grid.label(k),
        total == 0
            ? 'No box in error'
            : '$total box${total > 1 ? 'es' : ''} in error · '
                  '${[
                    for (final r in [4, 3, 2, 1])
                      if (c[r] > 0) '${ruleLabel(_rankRule[r]!)} ${c[r]}',
                  ].join(' · ')}'
                  '   —   ${names.take(6).join(', ')}'
                  '${names.length > 6 ? ' +${names.length - 6} more' : ''}',
        worst == 0 ? kSubText : ruleColor(_rankRule[worst]!),
      );
    }

    return LayoutBuilder(
      builder: (context, c) => MouseRegion(
        onHover: (e) => onHover(e.localPosition, c.maxWidth),
        onExit: (_) => hover.value = null,
        child: CustomPaint(
          size: Size(c.maxWidth, c.maxHeight),
          painter: _StackPainter(
            grid: grid,
            counts: counts,
            maxCount: maxC,
            hover: hover,
          ),
        ),
      ),
    );
  }
}

class _StackPainter extends CustomPainter {
  final _Grid grid;
  final List<List<int>> counts;
  final int maxCount;
  final ValueNotifier<_Hover?> hover;

  _StackPainter({
    required this.grid,
    required this.counts,
    required this.maxCount,
    required this.hover,
  }) : super(repaint: hover);

  @override
  void paint(Canvas canvas, Size size) {
    const gutter = _ChartGutter.w;
    const top = 8.0;
    final plotW = size.width - gutter;
    final plotH = size.height - top;
    if (plotW <= 0 || plotH <= 0) return;

    // truc Y: 0, nua, dinh (so nguyen)
    final yMax = math.max(2, maxCount + (maxCount.isOdd ? 1 : 0));
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .07)
      ..strokeWidth = 1;
    for (final v in [0, yMax ~/ 2, yMax]) {
      final y = top + plotH - v / yMax * plotH;
      canvas.drawLine(Offset(gutter, y), Offset(size.width, y), line);
      final tp = TextPainter(
        text: TextSpan(
          text: '$v',
          style: const TextStyle(color: kSubText, fontSize: 10.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(gutter - 6 - tp.width, y - tp.height / 2));
    }

    final n = grid.n;
    final w = plotW / n;
    final gap = w >= 5 ? 1.0 : 0.0;
    final hv = hover.value;
    final hoverCol = hv?.row == _TimelineChart._rowKey ? hv!.col : -1;

    if (hoverCol >= 0) {
      canvas.drawRect(
        Rect.fromLTWH(gutter + hoverCol * w, top, w, plotH),
        Paint()..color = Colors.white.withValues(alpha: .07),
      );
    }

    for (var k = 0; k < n && k < grid.futureFrom; k++) {
      var y = top + plotH;
      // nang nhat o duoi cung
      for (final r in [4, 3, 2, 1]) {
        final c = counts[k][r];
        if (c == 0) continue;
        final h = c / yMax * plotH;
        canvas.drawRect(
          Rect.fromLTWH(
            gutter + k * w + gap / 2,
            y - h,
            math.max(1.0, w - gap),
            h,
          ),
          Paint()
            ..color = ruleColor(
              _rankRule[r]!,
            ).withValues(alpha: k == hoverCol ? 1 : .85),
        );
        y -= h;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StackPainter old) =>
      old.counts != counts || old.grid != grid || old.maxCount != maxCount;
}

/// Thanh ngang: tong gio loi moi box, chia theo loai loi.
class _BoxBars extends StatelessWidget {
  final List<_Box> boxes;
  final ValueNotifier<_Hover?> hover;
  final ValueChanged<_Box> onOpen;

  const _BoxBars({
    required this.boxes,
    required this.hover,
    required this.onOpen,
  });

  static const double _nameW = 290;
  static const double _totalW = 96;

  @override
  Widget build(BuildContext context) {
    final maxH = boxes.fold(
      1,
      (a, b) => math.max(a, b.ruleHours.values.fold(0, (x, v) => x + v)),
    );

    return ListView.builder(
      itemCount: boxes.length,
      itemExtent: 30,
      itemBuilder: (context, i) {
        final b = boxes[i];
        final parts = [
          for (final r in _ruleOrder)
            if ((b.ruleHours[r] ?? 0) > 0) (r, b.ruleHours[r]!),
        ];
        final worst = parts.isEmpty ? 'JUMP' : parts.first.$1;
        final key = ValueKey('bar|${b.id}');
        final last = b.lastAt;

        return MouseRegion(
          onEnter: (_) => hover.value = _Hover(
            key,
            -1,
            '${b.fac} · ${b.id}',
            '${b.errorRegs}/${b.regs.length} registers in error · '
                '${parts.map((p) => '${ruleLabel(p.$1)} ${p.$2}h').join(' · ')}'
                '${b.ongoing
                    ? ' · still in error'
                    : last == null
                    ? ''
                    : ' · last ${_dm(last)} ${_hm(last)}'}',
            ruleColor(worst),
          ),
          onExit: (_) {
            if (hover.value?.row == key) hover.value = null;
          },
          child: InkWell(
            onTap: () => onOpen(b),
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                SizedBox(
                  width: _nameW,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 26,
                        child: Text(
                          '${i + 1}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(color: kSubText, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 50,
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kCard2,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: kBorder),
                        ),
                        child: Text(
                          b.fac.replaceFirst('Fac_', ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kSubText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          b.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
                Expanded(
                  child: CustomPaint(
                    size: const Size(double.infinity, 30),
                    painter: _BarPainter(parts: parts, max: maxH),
                  ),
                ),
                SizedBox(
                  width: _totalW,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _TotalCell(time: b.errorTime, ongoing: b.ongoing),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BarPainter extends CustomPainter {
  final List<(String, int)> parts;
  final int max;

  _BarPainter({required this.parts, required this.max});

  @override
  void paint(Canvas canvas, Size size) {
    const barH = 14.0;
    final y = (size.height - barH) / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, y, size.width, barH),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white.withValues(alpha: .035),
    );
    var x = 0.0;
    for (final (rule, h) in parts) {
      final w = h / max * size.width;
      canvas.drawRect(
        Rect.fromLTWH(x, y, math.max(2.0, w - 1), barH),
        Paint()..color = ruleColor(rule).withValues(alpha: .9),
      );
      x += w;
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) =>
      old.max != max || old.parts != parts;
}

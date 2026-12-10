import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'power_usage_header.dart' show SegmentToggle;
import 'purpose_table_card.dart'
    show OpenMeterCallback, PurposeIcon, purposeColor;

/// Mở mind map tổng thể: All factories → Purpose → Fac → Box.
/// Độ dày nhánh = kWh (cùng thang cho mọi cấp) -> nhìn là thấy điện đi đâu.
Future<void> showPurposeMindMap(
  BuildContext context, {
  required PowerUsageResponse data,
  required (String, String) labels,
  OpenMeterCallback? onOpenMeter,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (_) =>
        _MindMapDialog(data: data, labels: labels, onOpenMeter: onOpenMeter),
  );
}

// ============================================================
// TREE
// ============================================================

enum _Depth { factories, boxes }

enum _Kind { root, purpose, fac, box, more }

class _Node {
  final String key;
  final _Kind kind;
  final String label;
  final String? detail;
  final double kwh;
  final double? prevKwh;
  final double? changePct;

  /// % trong nút cha (root: null).
  final double? sharePct;
  final Color color;
  final PurposeSlot? slot;
  final String? facId;
  final String? boxDeviceId;
  final List<_Node> children;

  /// Tâm dọc (tính khi xếp chỗ).
  double y = 0;

  _Node({
    required this.key,
    required this.kind,
    required this.label,
    required this.kwh,
    required this.color,
    this.detail,
    this.prevKwh,
    this.changePct,
    this.sharePct,
    this.slot,
    this.facId,
    this.boxDeviceId,
    this.children = const [],
  });
}

/// Số box tối đa mỗi fac; còn lại gộp thành `+N more`.
const int _maxBoxes = 6;

double? _pct(double part, double whole) =>
    whole > 0 ? part / whole * 100 : null;

double? _change(double now, double? prev) =>
    prev == null || prev == 0 ? null : (now - prev) / prev * 100;

_Node _buildTree(PowerUsageResponse data) {
  final rows = [
    for (final r in resolvePurposeRows(data.byPurpose))
      if (r.purpose != null && (r.purpose!.kwh ?? 0) > 0) r,
  ];
  final total = rows.fold<double>(0, (s, r) => s + (r.purpose!.kwh ?? 0));
  final prev = rows.fold<double>(0, (s, r) => s + (r.purpose!.prevKwh ?? 0));

  _Node box(
    String parent,
    PowerPurposeMeter m,
    double facKwh,
    Color c,
    String fac,
  ) {
    final kwh = m.kwh ?? 0;
    return _Node(
      key: '$parent/${m.boxDeviceId}',
      kind: _Kind.box,
      label: m.label.isEmpty ? m.boxDeviceId : m.label,
      detail: m.costCenter,
      kwh: kwh,
      prevKwh: m.prevKwh,
      changePct: m.changePct,
      sharePct: _pct(kwh, facKwh),
      color: c,
      facId: fac,
      boxDeviceId: m.boxDeviceId,
    );
  }

  _Node fac(String parent, PowerPurposeFactory pf, double purposeKwh, Color c) {
    final kwh = pf.kwh ?? 0;
    final key = '$parent/${normalizeFacId(pf.facId)}';
    final meters = [...pf.meters.where((m) => (m.kwh ?? 0) > 0)]
      ..sort((a, b) => (b.kwh ?? 0).compareTo(a.kwh ?? 0));
    final shown = meters.take(_maxBoxes).toList();
    final rest = meters.skip(_maxBoxes).toList();
    final restKwh = rest.fold<double>(0, (s, m) => s + (m.kwh ?? 0));
    return _Node(
      key: key,
      kind: _Kind.fac,
      label: ElectricityColors.label(pf.facId),
      kwh: kwh,
      prevKwh: pf.prevKwh,
      changePct: pf.changePct,
      sharePct: _pct(kwh, purposeKwh),
      color: c,
      facId: pf.facId,
      children: [
        for (final m in shown) box(key, m, kwh, c, pf.facId),
        if (rest.isNotEmpty)
          _Node(
            key: '$key/+more',
            kind: _Kind.more,
            label: '+${rest.length} more',
            kwh: restKwh,
            sharePct: _pct(restKwh, kwh),
            color: c,
          ),
      ],
    );
  }

  return _Node(
    key: 'root',
    kind: _Kind.root,
    label: 'All factories',
    kwh: total,
    prevKwh: prev,
    changePct: _change(total, prev),
    color: Ucs.elec,
    children: [
      for (final r in rows)
        () {
          final p = r.purpose!;
          final c = purposeColor(r.slot);
          final kwh = p.kwh ?? 0;
          final facs = [...p.byFactory.where((f) => (f.kwh ?? 0) > 0)]
            ..sort((a, b) => (b.kwh ?? 0).compareTo(a.kwh ?? 0));
          return _Node(
            key: r.slot.name,
            kind: _Kind.purpose,
            label: r.slot.label,
            kwh: kwh,
            prevKwh: p.prevKwh,
            changePct: p.changePct,
            sharePct: _pct(kwh, total),
            color: c,
            slot: r.slot,
            children: [for (final f in facs) fac(r.slot.name, f, kwh, c)],
          );
        }(),
    ],
  );
}

// ============================================================
// GEOMETRY
// ============================================================

const List<double> _colWidth = [200, 250, 190, 240];

double _nodeHeight(_Kind k) => switch (k) {
  _Kind.root => 92,
  _Kind.purpose => 60,
  _Kind.fac => 48,
  _Kind.box => 40,
  _Kind.more => 30,
};

double _siblingGap(_Kind k) => switch (k) {
  _Kind.purpose => 16,
  _Kind.fac => 8,
  _ => 5,
};

int _level(_Kind k) => switch (k) {
  _Kind.root => 0,
  _Kind.purpose => 1,
  _Kind.fac => 2,
  _ => 3,
};

class _Link {
  final Offset from;
  final Offset to;
  final double width;
  final Color color;

  const _Link(this.from, this.to, this.width, this.color);
}

// ============================================================
// DIALOG
// ============================================================

class _MindMapDialog extends StatefulWidget {
  final PowerUsageResponse data;
  final (String, String) labels;
  final OpenMeterCallback? onOpenMeter;

  const _MindMapDialog({
    required this.data,
    required this.labels,
    this.onOpenMeter,
  });

  @override
  State<_MindMapDialog> createState() => _MindMapDialogState();
}

class _MindMapDialogState extends State<_MindMapDialog> {
  late final _Node _root = _buildTree(widget.data);

  /// Fac đang mở box.
  final Set<String> _openFacs = {};

  /// Purpose đang thu gọn (ẩn fac).
  final Set<String> _closedPurposes = {};

  _Depth get _depth {
    final all = _allFacKeys();
    return all.isNotEmpty && all.every(_openFacs.contains)
        ? _Depth.boxes
        : _Depth.factories;
  }

  Iterable<String> _allFacKeys() sync* {
    for (final p in _root.children) {
      for (final f in p.children) {
        if (f.children.isNotEmpty) yield f.key;
      }
    }
  }

  List<_Node> _visible(_Node n) => switch (n.kind) {
    _Kind.root => n.children,
    _Kind.purpose => _closedPurposes.contains(n.key) ? const [] : n.children,
    _Kind.fac => _openFacs.contains(n.key) ? n.children : const [],
    _ => const [],
  };

  void _toggle(_Node n) => setState(() {
    switch (n.kind) {
      case _Kind.purpose:
        if (!_closedPurposes.remove(n.key)) _closedPurposes.add(n.key);
      case _Kind.fac:
        if (!_openFacs.remove(n.key)) _openFacs.add(n.key);
      case _Kind.box:
        if (widget.onOpenMeter != null && n.boxDeviceId != null) {
          Navigator.of(context).pop();
          widget.onOpenMeter!(n.facId ?? '', n.boxDeviceId!);
        }
      case _Kind.root:
      case _Kind.more:
        break;
    }
  });

  void _setDepth(_Depth d) => setState(() {
    _closedPurposes.clear();
    _openFacs.clear();
    if (d == _Depth.boxes) _openFacs.addAll(_allFacKeys());
  });

  /// Chiều cao cây con (đã tính nhánh đang mở).
  double _span(_Node n) {
    final kids = _visible(n);
    final own = _nodeHeight(n.kind);
    if (kids.isEmpty) return own;
    final sum =
        kids.fold<double>(0, (s, c) => s + _span(c)) +
        _siblingGap(kids.first.kind) * (kids.length - 1);
    return math.max(own, sum);
  }

  void _place(_Node n, double top) {
    final span = _span(n);
    n.y = top + span / 2;
    final kids = _visible(n);
    if (kids.isEmpty) return;
    final gap = _siblingGap(kids.first.kind);
    final sum =
        kids.fold<double>(0, (s, c) => s + _span(c)) + gap * (kids.length - 1);
    var y = top + (span - sum) / 2;
    for (final c in kids) {
      _place(c, y);
      y += _span(c) + gap;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final data = widget.data;
    final root = _root;

    final purposes = root.children;
    final biggest = purposes.isEmpty
        ? null
        : purposes.reduce((a, b) => a.kwh >= b.kwh ? a : b);
    _Node? rise;
    for (final p in purposes) {
      if ((p.changePct ?? 0) > (rise?.changePct ?? 0)) rise = p;
    }
    final boxCount = {
      for (final p in purposes)
        for (final f in p.children)
          for (final b in f.children)
            if (b.kind == _Kind.box) b.boxDeviceId,
    }.length;
    final facCount = {
      for (final p in purposes)
        for (final f in p.children) normalizeFacId(f.facId ?? ''),
    }.length;

    return Dialog(
      backgroundColor: Ucs.surface,
      insetPadding: const EdgeInsets.all(12),
      shape: const RoundedRectangleBorder(),
      child: SizedBox(
        width: size.width - 24,
        height: size.height - 24,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(width: 4, height: 20, color: Ucs.elec),
                  const SizedBox(width: 10),
                  Text('Purpose map', style: Ucs.t18()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${formatPlantSpan(data.from, data.to)}  vs  '
                      '${formatPlantSpan(data.prevFrom, data.prevTo)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t13(color: Ucs.muted),
                    ),
                  ),
                  Text('Show', style: electricityCaps()),
                  const SizedBox(width: 8),
                  SegmentToggle<_Depth>(
                    values: _Depth.values,
                    selected: _depth,
                    labelOf: (d) => switch (d) {
                      _Depth.factories => 'Purpose → Factory',
                      _Depth.boxes => '→ Box',
                    },
                    onChanged: _setDepth,
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Ucs.muted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _Facts(
                facts: [
                  ('Purposes', '${purposes.length}', null),
                  ('Factories', '$facCount', null),
                  ('Boxes', '$boxCount', null),
                  if (biggest != null)
                    (
                      'Biggest',
                      '${biggest.label} · ${fmtPct(biggest.sharePct)}',
                      biggest.color,
                    ),
                  if (rise != null)
                    (
                      'Biggest rise',
                      '${rise.label} · ${fmtSignedPct(rise.changePct)}',
                      ElectricityColors.up,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  color: Ucs.bg.withValues(alpha: .5),
                  child: LayoutBuilder(builder: (context, c) => _canvas(c)),
                ),
              ),
              const SizedBox(height: 6),
              const _Legend(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _canvas(BoxConstraints c) {
    final root = _root;
    const pad = 20.0;

    // Cột box chỉ chiếm chỗ khi có fac đang mở.
    final cols = _openFacs.isEmpty ? 3 : 4;
    final used = _colWidth.take(cols).fold<double>(0, (s, w) => s + w);
    final gap = ((c.maxWidth - pad * 2 - used) / (cols - 1)).clamp(70.0, 220.0);
    final width = used + gap * (cols - 1) + pad * 2;
    final left = math.max(pad, (c.maxWidth - width) / 2 + pad);
    final xs = <double>[];
    var x = left;
    for (var i = 0; i < cols; i++) {
      xs.add(x);
      x += _colWidth[i] + gap;
    }

    final span = _span(root);
    final height = math.max(c.maxHeight, span + pad * 2);
    _place(root, (height - span) / 2);

    final nodes = <Widget>[];
    final links = <_Link>[];
    final total = root.kwh <= 0 ? 1.0 : root.kwh;

    void walk(_Node n) {
      final lv = _level(n.kind);
      final h = _nodeHeight(n.kind);
      nodes.add(
        Positioned(
          key: ValueKey(n.key),
          left: xs[lv],
          top: n.y - h / 2,
          width: _colWidth[lv],
          height: h,
          child: _NodeCard(
            node: n,
            open: _visible(n).isNotEmpty,
            canOpen: switch (n.kind) {
              _Kind.purpose || _Kind.fac => n.children.isNotEmpty,
              _Kind.box => widget.onOpenMeter != null,
              _ => false,
            },
            labels: widget.labels,
            onTap: () => _toggle(n),
          ),
        ),
      );
      for (final k in _visible(n)) {
        final kl = _level(k.kind);
        links.add(
          _Link(
            Offset(xs[lv] + _colWidth[lv], n.y),
            Offset(xs[kl], k.y),
            // Cùng 1 thang cho mọi cấp: 100% = 26px.
            (k.kwh / total * 26).clamp(1.2, 26.0),
            k.kind == _Kind.purpose ? k.color : n.color,
          ),
        );
        walk(k);
      }
    }

    walk(root);

    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: math.max(c.maxWidth, width),
          height: height,
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _LinkPainter(links))),
              ...nodes,
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// PIECES
// ============================================================

class _LinkPainter extends CustomPainter {
  final List<_Link> links;

  _LinkPainter(this.links);

  @override
  void paint(Canvas canvas, Size size) {
    for (final l in links) {
      final dx = (l.to.dx - l.from.dx) / 2;
      final path = Path()
        ..moveTo(l.from.dx, l.from.dy)
        ..cubicTo(
          l.from.dx + dx,
          l.from.dy,
          l.to.dx - dx,
          l.to.dy,
          l.to.dx,
          l.to.dy,
        );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = l.width
          ..strokeCap = StrokeCap.butt
          ..color = l.color.withValues(alpha: .38),
      );
    }
  }

  @override
  bool shouldRepaint(_LinkPainter old) => true;
}

class _NodeCard extends StatefulWidget {
  final _Node node;
  final bool open;
  final bool canOpen;
  final (String, String) labels;
  final VoidCallback onTap;

  const _NodeCard({
    required this.node,
    required this.open,
    required this.canOpen,
    required this.labels,
    required this.onTap,
  });

  @override
  State<_NodeCard> createState() => _NodeCardState();
}

class _NodeCardState extends State<_NodeCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.node;
    final up = (n.changePct ?? 0) > 5;
    final tip = [
      n.label,
      '${fmtKwh(n.kwh)} kWh'
          '${n.sharePct == null ? '' : ' · ${fmtPct(n.sharePct)} of parent'}',
      if (n.prevKwh != null)
        '${widget.labels.$2}: ${fmtKwh(n.prevKwh)} kWh '
            '(${fmtSignedPct(n.changePct)})',
      if (widget.canOpen)
        switch (n.kind) {
          _Kind.purpose =>
            widget.open ? 'Click to hide factories' : 'Click to show factories',
          _Kind.fac =>
            widget.open ? 'Click to hide boxes' : 'Click to show boxes',
          _Kind.box => 'Click to open trend chart',
          _ => '',
        },
    ].join('\n');

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: n.kind == _Kind.root
            ? Ucs.elec.withValues(alpha: .12)
            : _hover
            ? Color.alphaBlend(n.color.withValues(alpha: .10), Ucs.surface)
            : Ucs.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: up
              ? ElectricityColors.up.withValues(alpha: .8)
              : n.kind == _Kind.root || _hover
              ? n.color.withValues(alpha: .8)
              : Ucs.border,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Row(
          children: [
            if (n.kind != _Kind.root) Container(width: 3, color: n.color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _content(n),
              ),
            ),
            if (widget.canOpen && n.kind != _Kind.box)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  widget.open
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: 18,
                  color: _hover ? Ucs.text : Ucs.muted,
                ),
              ),
          ],
        ),
      ),
    );

    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 300),
      child: MouseRegion(
        cursor: widget.canOpen
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.canOpen ? widget.onTap : null,
          child: card,
        ),
      ),
    );
  }

  Widget _content(_Node n) {
    final num = Ucs.t13(
      w: FontWeight.w800,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    switch (n.kind) {
      case _Kind.root:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ALL FACTORIES', style: electricityCaps()),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: fmtKwh(n.kwh),
                    style: Ucs.t18(
                      color: Ucs.elec,
                    ).copyWith(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  TextSpan(
                    text: '  kWh',
                    style: Ucs.t11(color: Ucs.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Flexible(
                  child: Text(
                    'vs ${fmtKwh(n.prevKwh)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ucs.t11(color: Ucs.muted),
                  ),
                ),
                const SizedBox(width: 6),
                ChangeBadge(changePct: n.changePct, fontSize: 10.5),
              ],
            ),
          ],
        );
      case _Kind.purpose:
        return Row(
          children: [
            PurposeIcon(slot: n.slot!, size: 28),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ucs.t13(w: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: fmtKwh(n.kwh), style: num),
                        TextSpan(
                          text: '  kWh · ${fmtPct(n.sharePct)}',
                          style: Ucs.t11(color: Ucs.muted),
                        ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            ChangeBadge(changePct: n.changePct, fontSize: 10.5),
          ],
        );
      case _Kind.fac:
        return Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: ElectricityColors.factory(normalizeFacId(n.facId ?? '')),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.label, style: Ucs.t13(w: FontWeight.w700)),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: fmtKwh(n.kwh),
                          style: num.copyWith(fontSize: 12),
                        ),
                        TextSpan(
                          text: ' · ${fmtPct(n.sharePct)}',
                          style: Ucs.t11(color: Ucs.muted),
                        ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            ChangeBadge(changePct: n.changePct, fontSize: 10),
          ],
        );
      case _Kind.box:
        return Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ucs.t13(w: FontWeight.w600).copyWith(fontSize: 12.5),
                  ),
                  if (n.detail != null)
                    Text(
                      n.detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t11(color: Ucs.muted).copyWith(fontSize: 10.5),
                    ),
                ],
              ),
            ),
            Text(fmtKwh(n.kwh), style: num.copyWith(fontSize: 12)),
            const SizedBox(width: 6),
            ChangeBadge(changePct: n.changePct, fontSize: 10),
          ],
        );
      case _Kind.more:
        return Row(
          children: [
            Expanded(
              child: Text(
                n.label,
                style: Ucs.t11(color: Ucs.muted, w: FontWeight.w600),
              ),
            ),
            Text('${fmtKwh(n.kwh)} kWh', style: Ucs.t11(color: Ucs.muted)),
          ],
        );
    }
  }
}

/// Dòng số nhanh dưới tiêu đề.
class _Facts extends StatelessWidget {
  final List<(String, String, Color?)> facts;

  const _Facts({required this.facts});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      children: [
        for (final (label, value, color) in facts)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Ucs.bg,
              border: Border(
                left: BorderSide(color: color ?? Ucs.border, width: 3),
              ),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${label.toUpperCase()}  ',
                    style: electricityCaps(),
                  ),
                  TextSpan(
                    text: value,
                    style: Ucs.t13(
                      color: color ?? Ucs.text,
                      w: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final style = Ucs.t11(color: Ucs.muted);
    return Wrap(
      spacing: 18,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final w in const [2.0, 5.0, 10.0]) ...[
              Container(
                width: 18,
                height: w,
                color: Ucs.elec.withValues(alpha: .5),
              ),
              const SizedBox(width: 3),
            ],
            const SizedBox(width: 3),
            Text('thicker branch = more kWh', style: style),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 10,
              decoration: BoxDecoration(
                border: Border.all(color: ElectricityColors.up),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 6),
            Text('up more than 5%', style: style),
          ],
        ),
        Text(
          '% = share of the parent node  ·  '
          'click a purpose / factory to fold, a box to open its chart',
          style: style,
        ),
      ],
    );
  }
}

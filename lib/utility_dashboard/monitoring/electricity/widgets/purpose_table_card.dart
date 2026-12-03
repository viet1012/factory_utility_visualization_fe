import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'factory_cards.dart';
import 'power_usage_header.dart';

typedef OpenMeterCallback = void Function(String facId, String boxDeviceId);

enum _CompareMode { volume, change }

/// Dong co changePct > nguong nay duoc danh dau cam.
const double _highlightPct = 5;

const int _flexPurpose = 24;
const int _flexValues = 18;
const int _flexBars = 26;
const int _flexLast7 = 16;
const int _flexChange = 12;

/// Padding ngang chung cho header + moi dong -> cot thang hang tuyet doi.
const double _padLeft = 12;
const double _padRight = 12;

/// Vach trai (danh dau dong tang manh) luon chiem cho, chi doi mau.
const double _markerWidth = 2;

class PurposeTableCard extends StatefulWidget {
  final PowerUsageResponse data;
  final PowerPeriod period;
  final OpenMeterCallback? onOpenMeter;

  /// true (bo cuc 1 trang): card lap day chieu cao cha, cac dong gian deu;
  /// neu mo chi tiet Compressed air ma khong du cho thi chi bang cuon.
  final bool expand;

  const PurposeTableCard({
    super.key,
    required this.data,
    required this.period,
    this.onOpenMeter,
    this.expand = false,
  });

  @override
  State<PurposeTableCard> createState() => _PurposeTableCardState();
}

class _PurposeTableCardState extends State<PurposeTableCard> {
  _CompareMode _mode = _CompareMode.volume;

  /// Mac dinh dong: trang tong quan gon trong 1 man; bam dong de xem tu.
  bool _compressedExpanded = false;

  String get _subtitle => switch (widget.period) {
    PowerPeriod.day => 'today vs yesterday',
    PowerPeriod.week => 'this week vs last week',
    PowerPeriod.month => 'this month vs last month',
  };

  String get _valuesHeader => switch (widget.period) {
    PowerPeriod.day => 'Today / yest.',
    PowerPeriod.week => 'This wk / last',
    PowerPeriod.month => 'This mo / last',
  };

  @override
  Widget build(BuildContext context) {
    final rows = resolvePurposeRows(widget.data.byPurpose);

    var maxVolume = 0.0;
    var maxChange = 0.0;
    for (final row in rows) {
      final p = row.purpose;
      if (p == null) continue;
      maxVolume = math.max(maxVolume, math.max(p.kwh ?? 0, p.prevKwh ?? 0));
      maxChange = math.max(maxChange, (p.changePct ?? 0).abs());
    }

    final expand = widget.expand;
    final body = <Widget>[
      for (final row in rows) ...[
        () {
          final purposeRow = _PurposeRow(
            row: row,
            mode: _mode,
            maxVolume: maxVolume,
            maxChange: maxChange,
            expandable: row.slot == PurposeSlot.compressedAir && row.mapped,
            expanded: _compressedExpanded,
            onToggle: () =>
                setState(() => _compressedExpanded = !_compressedExpanded),
          );
          // Che do 1 trang: cac dong chia deu phan cao con lai.
          return expand ? Expanded(child: purposeRow) : purposeRow;
        }(),
        if (row.slot == PurposeSlot.compressedAir &&
            row.mapped &&
            _compressedExpanded)
          _CompressedAirDetail(
            purpose: row.purpose!,
            factories: widget.data.byFactory,
            maxVolume: maxVolume,
            onOpenMeter: widget.onOpenMeter,
          ),
      ],
    ];

    return ElectricityCard(
      title: 'Change by purpose',
      subtitle: _subtitle,
      expand: expand,
      trailing: SegmentToggle<_CompareMode>(
        values: _CompareMode.values,
        selected: _mode,
        labelOf: (m) => m == _CompareMode.volume ? 'Volume' : 'Change',
        onChanged: (m) => setState(() => _mode = m),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.data.purposeConfigured)
            const _Notice(text: 'Purposes are not configured yet'),
          _HeaderRow(valuesHeader: _valuesHeader, mode: _mode),
          if (expand)
            Expanded(child: _FillOrScroll(children: body))
          else
            ...body,
          const SizedBox(height: 10),
          _Footer(mode: _mode),
        ],
      ),
    );
  }
}

/// Du cho: cac con Expanded gian ra lap day; khong du (vd mo chi tiet tren
/// man thap): giu chieu cao tu nhien va chi vung nay cuon.
class _FillOrScroll extends StatelessWidget {
  final List<Widget> children;

  const _FillOrScroll({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;

  const _Notice({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, size: 14, color: Ucs.muted),
          const SizedBox(width: 6),
          Text(text, style: Ucs.t13(color: Ucs.muted)),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  final String valuesHeader;
  final _CompareMode mode;

  const _HeaderRow({required this.valuesHeader, required this.mode});

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, int flex, {TextAlign align = TextAlign.left}) {
      return Expanded(
        flex: flex,
        child: Text(
          text.toUpperCase(),
          textAlign: align,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: electricityCaps(),
        ),
      );
    }

    // Dai nen toi hon card: tach header khoi du lieu ma khong can ke vien.
    return Container(
      padding: const EdgeInsets.fromLTRB(
        _padLeft + _markerWidth,
        9,
        _padRight,
        9,
      ),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
      ),
      child: Row(
        children: [
          cell('Purpose', _flexPurpose),
          cell('$valuesHeader kWh', _flexValues),
          cell(
            mode == _CompareMode.volume ? 'Volume compared' : 'Change compared',
            _flexBars,
          ),
          cell('Last 7 days', _flexLast7),
          cell('Change', _flexChange, align: TextAlign.right),
        ],
      ),
    );
  }
}

/// Nen sang nhe khi re chuot -> mat bam dung dong dang doc.
class _Hoverable extends StatefulWidget {
  final Widget Function(bool hover) builder;
  final VoidCallback? onTap;
  final String? tooltip;

  const _Hoverable({required this.builder, this.onTap, this.tooltip});

  @override
  State<_Hoverable> createState() => _HoverableState();
}

class _HoverableState extends State<_Hoverable> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    Widget child = MouseRegion(
      cursor: widget.onTap == null
          ? MouseCursor.defer
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: widget.builder(_hover),
      ),
    );
    final tip = widget.tooltip;
    if (tip != null) {
      child = Tooltip(
        message: tip,
        waitDuration: const Duration(milliseconds: 400),
        child: child,
      );
    }
    return child;
  }
}

class _PurposeRow extends StatelessWidget {
  final PurposeRowData row;
  final _CompareMode mode;
  final double maxVolume;
  final double maxChange;
  final bool expandable;
  final bool expanded;
  final VoidCallback onToggle;

  const _PurposeRow({
    required this.row,
    required this.mode,
    required this.maxVolume,
    required this.maxChange,
    required this.expandable,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final p = row.purpose;
    final color = purposeColor(row.slot);
    final highlight = (p?.changePct ?? 0) > _highlightPct;

    Widget compare;
    if (p == null) {
      compare = Text(
        'No meter mapped yet',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Ucs.t11(
          color: Ucs.chartRef,
        ).copyWith(fontStyle: FontStyle.italic),
      );
    } else if (mode == _CompareMode.volume) {
      compare = CompareBars(
        current: p.kwh,
        previous: p.prevKwh,
        max: maxVolume,
        color: color,
      );
    } else {
      compare = _DivergingBar(value: p.changePct, max: maxChange);
    }

    Widget content(bool hover) {
      final base = highlight
          ? ElectricityColors.up.withValues(alpha: .06)
          : Colors.transparent;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.fromLTRB(_padLeft, 8, _padRight, 8),
        decoration: BoxDecoration(
          color: hover
              ? Color.alphaBlend(Ucs.text.withValues(alpha: .035), base)
              : base,
          border: Border(
            left: BorderSide(
              color: highlight ? ElectricityColors.up : Colors.transparent,
              width: _markerWidth,
            ),
            bottom: const BorderSide(color: ElectricityColors.cardBorder),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              flex: _flexPurpose,
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      row.slot.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t13(w: FontWeight.w600),
                    ),
                  ),
                  if (expandable) ...[
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: expanded ? .5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: hover ? Ucs.text : Ucs.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              flex: _flexValues,
              child: _ValuesText(current: p?.kwh, previous: p?.prevKwh),
            ),
            Expanded(
              flex: _flexBars,
              child: Padding(
                padding: const EdgeInsets.only(right: 20),
                child: compare,
              ),
            ),
            Expanded(
              flex: _flexLast7,
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: p == null || p.last7.isEmpty
                    ? Text('—', style: Ucs.t13(color: Ucs.chartRef))
                    // SizedBox: IntrinsicHeight cua bang can chieu cao that.
                    : SizedBox(
                        height: 24,
                        child: Sparkline(values: p.last7, color: color),
                      ),
              ),
            ),
            Expanded(
              flex: _flexChange,
              child: Align(
                alignment: Alignment.centerRight,
                child: ChangeBadge(changePct: p?.changePct),
              ),
            ),
          ],
        ),
      );
    }

    final body = _Hoverable(
      onTap: expandable ? onToggle : null,
      tooltip: expandable
          ? (expanded ? 'Hide breakdown' : 'Show breakdown by factory')
          : null,
      builder: content,
    );

    return row.mapped ? body : Opacity(opacity: .45, child: body);
  }
}

class _ValuesText extends StatelessWidget {
  final double? current;
  final double? previous;
  final bool strong;

  const _ValuesText({
    required this.current,
    required this.previous,
    this.strong = true,
  });

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: fmtKwh(current),
            style: Ucs.t13(w: strong ? FontWeight.w600 : FontWeight.w500),
          ),
          TextSpan(
            text: '  /  ${fmtKwh(previous)}',
            style: Ucs.t13(color: Ucs.muted),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Thanh lech tam: duong = cam (sang phai), am = xanh (sang trai).
class _DivergingBar extends StatelessWidget {
  final double? value;
  final double max;

  const _DivergingBar({required this.value, required this.max});

  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    final fraction = max <= 0 ? 0.0 : (v.abs() / max).clamp(0.0, 1.0);
    final color = v >= 0 ? ElectricityColors.up : ElectricityColors.down;

    Widget half(bool active, bool right) => Expanded(
      child: Container(
        height: 6,
        decoration: BoxDecoration(
          color: ElectricityColors.track,
          borderRadius: BorderRadius.horizontal(
            left: right ? Radius.zero : const Radius.circular(3),
            right: right ? const Radius.circular(3) : Radius.zero,
          ),
        ),
        alignment: right ? Alignment.centerLeft : Alignment.centerRight,
        child: active
            ? FractionallySizedBox(
                widthFactor: fraction,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.horizontal(
                      left: right ? Radius.zero : const Radius.circular(3),
                      right: right ? const Radius.circular(3) : Radius.zero,
                    ),
                  ),
                ),
              )
            : null,
      ),
    );

    return SizedBox(
      height: 14,
      child: Row(
        children: [
          half(v < 0, false),
          Container(width: 1, height: 14, color: Ucs.chartRef),
          half(v > 0, true),
        ],
      ),
    );
  }
}

/// Chu giai duoi bang: doc thanh the nao + nguong danh dau.
class _Footer extends StatelessWidget {
  final _CompareMode mode;

  const _Footer({required this.mode});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 18,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (mode == _CompareMode.volume) ...[
          const _BarKey(label: 'Current', height: 6, color: Ucs.muted),
          const _BarKey(
            label: 'Previous',
            height: 3,
            color: ElectricityColors.prevBar,
          ),
        ] else ...[
          const LegendDot(
            color: ElectricityColors.up,
            label: 'Increase',
            square: true,
          ),
          const LegendDot(
            color: ElectricityColors.down,
            label: 'Decrease',
            square: true,
          ),
        ],
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 2, height: 12, color: ElectricityColors.up),
            const SizedBox(width: 6),
            Text(
              'Up more than ${_highlightPct.toStringAsFixed(0)}%',
              style: Ucs.t11(),
            ),
          ],
        ),
      ],
    );
  }
}

/// Mau thanh nho trong chu giai (thanh day = hien tai, mong = ky truoc).
class _BarKey extends StatelessWidget {
  final String label;
  final double height;
  final Color color;

  const _BarKey({
    required this.label,
    required this.height,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Ucs.t11()),
      ],
    );
  }
}

// ============================================================
// COMPRESSED AIR DETAIL
// ============================================================

class _CompressedAirDetail extends StatelessWidget {
  final PowerPurposeUsage purpose;
  final List<PowerFactoryUsage> factories;
  final double maxVolume;
  final OpenMeterCallback? onOpenMeter;

  const _CompressedAirDetail({
    required this.purpose,
    required this.factories,
    required this.maxVolume,
    this.onOpenMeter,
  });

  @override
  Widget build(BuildContext context) {
    final facIds = <String>[
      for (final f in factories) normalizeFacId(f.facId),
      for (final pf in purpose.byFactory)
        if (!factories.any((f) => _sameFac(f.facId, pf.facId))) pf.facId,
    ];

    // Cung padding ngang voi dong chinh -> cot thang hang; vach tim ben trai
    // noi khoi chi tiet voi dong Compressed air.
    return Container(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .55),
        border: Border(
          left: BorderSide(
            color: ElectricityColors.compressedAir.withValues(alpha: .7),
            width: _markerWidth,
          ),
          bottom: const BorderSide(color: ElectricityColors.cardBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final facId in facIds) ..._factoryBlock(facId)],
      ),
    );
  }

  List<Widget> _factoryBlock(String facId) {
    PowerPurposeFactory? pf;
    for (final item in purpose.byFactory) {
      if (_sameFac(item.facId, facId)) pf = item;
    }
    PowerFactoryUsage? facTotal;
    for (final f in factories) {
      if (_sameFac(f.facId, facId)) facTotal = f;
    }

    final facColor = ElectricityColors.factory(facId);

    if (pf == null || pf.meters.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(_padLeft + 18, 8, _padRight, 8),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: facColor.withValues(alpha: .5),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$facId has no compressor meter',
                style: Ucs.t11(
                  color: Ucs.chartRef,
                ).copyWith(fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ];
    }

    final facKwh = facTotal?.kwh;
    final shareOfFac = (pf.kwh != null && facKwh != null && facKwh > 0)
        ? pf.kwh! / facKwh * 100
        : null;

    return [
      _DetailRow(
        indent: 18,
        dotColor: facColor,
        title: facId,
        subtitle: '${fmtPct(shareOfFac)} of fac total',
        current: pf.kwh,
        previous: pf.prevKwh,
        changePct: pf.changePct,
        maxVolume: maxVolume,
        barColor: facColor,
        bold: true,
      ),
      for (final meter in pf.meters)
        _DetailRow(
          indent: 36,
          dotColor: ElectricityColors.compressedAir,
          title: meter.label.isEmpty ? meter.boxDeviceId : meter.label,
          subtitle: meter.label == meter.boxDeviceId ? null : meter.boxDeviceId,
          current: meter.kwh,
          previous: meter.prevKwh,
          changePct: meter.changePct,
          maxVolume: maxVolume,
          barColor: ElectricityColors.compressedAir,
          onTap: onOpenMeter == null
              ? null
              : () => onOpenMeter!(facId, meter.boxDeviceId),
        ),
    ];
  }
}

bool _sameFac(String a, String b) =>
    normalizeFacId(a).toUpperCase() == normalizeFacId(b).toUpperCase();

class _DetailRow extends StatelessWidget {
  final double indent;
  final Color dotColor;
  final String title;
  final String? subtitle;
  final double? current;
  final double? previous;
  final double? changePct;
  final double maxVolume;
  final Color barColor;
  final bool bold;
  final VoidCallback? onTap;

  const _DetailRow({
    required this.indent,
    required this.dotColor,
    required this.title,
    required this.current,
    required this.previous,
    required this.changePct,
    required this.maxVolume,
    required this.barColor,
    this.subtitle,
    this.bold = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget content(bool hover) => AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      color: hover ? Ucs.text.withValues(alpha: .035) : Colors.transparent,
      padding: const EdgeInsets.fromLTRB(_padLeft, 7, _padRight, 7),
      child: Row(
        children: [
          Expanded(
            flex: _flexPurpose,
            child: Padding(
              padding: EdgeInsets.only(left: indent),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: title,
                            style: Ucs.t13(
                              color: bold
                                  ? Ucs.text
                                  : Ucs.text.withValues(alpha: .9),
                              w: bold ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                          if (subtitle != null)
                            TextSpan(
                              text: '  $subtitle',
                              style: Ucs.t11(color: Ucs.chartRef),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 140),
                      opacity: hover ? 1 : 0,
                      child: const Icon(
                        Icons.open_in_new_rounded,
                        size: 13,
                        color: Ucs.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            flex: _flexValues,
            child: _ValuesText(
              current: current,
              previous: previous,
              strong: bold,
            ),
          ),
          Expanded(
            flex: _flexBars,
            child: Padding(
              padding: const EdgeInsets.only(right: 20),
              child: CompareBars(
                current: current,
                previous: previous,
                max: maxVolume,
                color: barColor,
              ),
            ),
          ),
          const Spacer(flex: _flexLast7),
          Expanded(
            flex: _flexChange,
            child: Align(
              alignment: Alignment.centerRight,
              child: ChangeBadge(changePct: changePct, fontSize: 11),
            ),
          ),
        ],
      ),
    );

    return _Hoverable(
      onTap: onTap,
      tooltip: onTap == null ? null : 'Open in CHARTS › Hourly',
      builder: content,
    );
  }
}

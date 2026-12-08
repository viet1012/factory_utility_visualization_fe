import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'power_usage_header.dart';

typedef OpenMeterCallback = void Function(String facId, String boxDeviceId);

enum _CompareMode { volume, change }

/// Dong co changePct > nguong nay duoc danh dau cam.
const double _highlightPct = 5;

const int _flexPurpose = 26;
const int _flexValues = 15;
const int _flexChange = 9;
const int _flexBars = 48;

/// Một màu cho mọi thanh khối lượng (màu hạng mục chỉ ở icon).
const Color _barColor = Ucs.chartFacA;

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

  /// Nhom dang mo chi tiet fac -> meter (moi luc 1 nhom); mac dinh dong.
  PurposeSlot? _expandedSlot;

  /// Ghi rõ khung giờ so sánh: `Dec 8 00:00–08:00 vs Dec 7 00:00–08:00`.
  String get _subtitle {
    final d = widget.data;
    return '${formatPlantSpan(d.from, d.to)}  vs  '
        '${formatPlantSpan(d.prevFrom, d.prevTo)}';
  }

  /// (ky nay, ky truoc) cho header cot so: ngay that ('Dec 4', 'Dec 3')
  /// neu ngan, khong thi nhan chung (tuan / thang dai qua).
  (String, String) get _valuesHeader {
    final d = widget.data;
    final cur = formatPlantRange(d.from, d.to);
    final prev = formatPlantRange(d.prevFrom, d.prevTo);
    bool short(String s) => s != kMissingValue && s.length <= 8;
    if (short(cur) && short(prev)) return (cur, prev);
    return switch (widget.period) {
      PowerPeriod.day => ('Today', 'Yesterday'),
      PowerPeriod.week => ('This week', 'Last week'),
      PowerPeriod.month => ('This month', 'Last month'),
    };
  }

  /// Co cay fac -> meter thi cho mo chi tiet.
  bool _hasDetail(PurposeRowData row) =>
      row.mapped && row.purpose!.byFactory.any((f) => f.meters.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final rows = resolvePurposeRows(widget.data.byPurpose);

    var maxVolume = 0.0;
    var maxChange = 0.0;
    var sumKwh = 0.0;
    for (final row in rows) {
      final p = row.purpose;
      if (p == null) continue;
      maxVolume = math.max(maxVolume, math.max(p.kwh ?? 0, p.prevKwh ?? 0));
      maxChange = math.max(maxChange, (p.changePct ?? 0).abs());
      sumKwh += p.kwh ?? 0;
    }
    double? shareOf(PowerPurposeUsage? p) =>
        p?.kwh == null || sumKwh <= 0 ? null : p!.kwh! / sumKwh * 100;

    final expand = widget.expand;
    final body = <Widget>[
      for (final row in rows) ...[
        // Dong luon cao theo noi dung (khong gian ra lap day -> het khoang
        // trong); cho du cua cot trai danh cho card Top meters.
        _PurposeRow(
          row: row,
          mode: _mode,
          maxVolume: maxVolume,
          maxChange: maxChange,
          share: shareOf(row.purpose),
          expandable: _hasDetail(row),
          expanded: _expandedSlot == row.slot,
          onToggle: () => setState(
            () => _expandedSlot = _expandedSlot == row.slot ? null : row.slot,
          ),
        ),
        if (_hasDetail(row) && _expandedSlot == row.slot)
          _PurposeDetail(
            purpose: row.purpose!,
            color: purposeColor(row.slot),
            factories: widget.data.byFactory,
            maxVolume: maxVolume,
            onOpenMeter: widget.onOpenMeter,
          ),
      ],
    ];

    return ElectricityCard(
      title: 'Change by purpose',
      subtitle: _subtitle,
      // Bo cuc 1 trang: cao theo noi dung, cha gioi han -> vung dong tu cuon.
      shrinkWrap: expand,
      trailing: SegmentToggle<_CompareMode>(
        values: _CompareMode.values,
        selected: _mode,
        labelOf: (m) => m == _CompareMode.volume ? 'Volume' : 'Change',
        onChanged: (m) => setState(() => _mode = m),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.data.purposeConfigured)
            const _Notice(text: 'Purposes are not configured yet'),
          _HeaderRow(valuesHeader: _valuesHeader, mode: _mode),
          if (expand)
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body,
                ),
              ),
            )
          else
            ...body,
          const SizedBox(height: 8),
          _Footer(mode: _mode, labels: _valuesHeader),
        ],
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
  /// (ky nay, ky truoc): `DEC 4 / DEC 3 · kWh` - cung kieu dam / nhat voi
  /// so trong dong (13,341 / 13,440).
  final (String, String) valuesHeader;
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
          Expanded(
            flex: _flexValues,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: valuesHeader.$1.toUpperCase(),
                    style: electricityCaps(color: Ucs.text),
                  ),
                  TextSpan(
                    text: '  /  ${valuesHeader.$2.toUpperCase()}',
                    style: electricityCaps(),
                  ),
                  TextSpan(
                    text: '   kWh',
                    style: Ucs.t11(color: Ucs.muted),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          cell('Change', _flexChange),
          const SizedBox(width: 16),
          // Cùng cấu trúc với ô thanh của dòng (Expanded + cột % rộng cố
          // định) -> tiêu đề thẳng hàng tuyệt đối với thanh và số %.
          Expanded(
            flex: _flexBars,
            child: Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: mode == _CompareMode.volume
                        ? 'Bar = this period, tick = previous period '
                              '(same scale).'
                        : 'Change vs the previous period: '
                              'right = up, left = down.',
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: mode == _CompareMode.volume
                                ? 'VOLUME COMPARED'
                                : 'CHANGE COMPARED',
                            style: electricityCaps(),
                          ),
                          if (mode == _CompareMode.volume)
                            TextSpan(
                              text: '   bar = now · tick = prev',
                              style: Ucs.t11(color: Ucs.chartRef),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (mode == _CompareMode.volume)
                  SizedBox(
                    width: _VolumeBar._shareWidth,
                    child: Tooltip(
                      message: 'Share of the total grid usage of this period',
                      child: Text(
                        'SHARE',
                        textAlign: TextAlign.right,
                        style: electricityCaps(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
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

  /// % tinh o FE khi BE cu chua tra sharePct.
  final double? share;

  const _PurposeRow({
    required this.row,
    required this.mode,
    required this.maxVolume,
    required this.maxChange,
    required this.share,
    required this.expandable,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final p = row.purpose;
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
      compare = _VolumeBar(
        current: p.kwh,
        previous: p.prevKwh,
        max: maxVolume,
        color: _barColor,
        share: p.sharePct ?? share,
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
                  PurposeIcon(slot: row.slot),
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
              flex: _flexChange,
              child: Align(
                alignment: Alignment.centerLeft,
                child: ChangeBadge(changePct: p?.changePct),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(flex: _flexBars, child: compare),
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

/// Bullet bar cho cot "Volume compared":
/// - Thanh day (gradient mau nhom) = ky nay, chieu dai theo [max] chung.
/// - Vach doc sang = ky truoc -> nhin vach nam truoc / sau dau thanh la biet
///   tang hay giam.
/// - Ben phai: % dien luoi ([share]); null -> giu cho trong de cot thang hang.
class _VolumeBar extends StatelessWidget {
  final double? current;
  final double? previous;
  final double max;
  final Color color;
  final double? share;

  /// Dong chi tiet (fac / meter): thanh mong hon.
  final bool compact;

  const _VolumeBar({
    required this.current,
    required this.previous,
    required this.max,
    required this.color,
    this.share,
    this.compact = false,
  });

  static const double _shareWidth = 60;

  @override
  Widget build(BuildContext context) {
    double frac(double? v) =>
        max <= 0 || v == null ? 0 : (v / max).clamp(0.0, 1.0);

    final cur = frac(current);
    final prev = frac(previous);
    final barH = compact ? 6.0 : 10.0;
    final tickH = barH + (compact ? 6 : 8);

    // KHONG dung LayoutBuilder: dong bang nam trong IntrinsicHeight (LayoutBuilder
    // khong ho tro do intrinsic -> assert). Chi dung widget theo ty le.
    final bar = SizedBox(
      height: tickH,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: cur),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (_, f, _) {
          // Co kWh thi luon thay mot mau (vd Other rat nho).
          final fill = (current ?? 0) > 0 ? math.max(f, .01) : 0.0;
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              // Ray nen.
              Container(
                width: double.infinity,
                height: barH,
                decoration: BoxDecoration(
                  color: ElectricityColors.track,
                  borderRadius: BorderRadius.circular(barH / 2),
                ),
              ),
              // Ky nay.
              if (fill > 0)
                FractionallySizedBox(
                  widthFactor: fill,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: barH,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(barH / 2),
                      color: color,
                    ),
                  ),
                ),
              // Ky truoc: vach doc (Alignment -1..1 theo ty le).
              if ((previous ?? 0) > 0)
                Align(
                  alignment: Alignment(prev * 2 - 1, 0),
                  child: Container(
                    width: 2,
                    height: tickH,
                    decoration: BoxDecoration(
                      color: Ucs.text.withValues(alpha: .8),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );

    return Tooltip(
      message:
          'Current ${fmtKwh(current)} kWh · previous ${fmtKwh(previous)} kWh'
          '${share == null ? '' : ' · ${fmtPct(share)} of grid'}',
      child: Row(
        children: [
          Expanded(child: bar),
          SizedBox(
            width: _shareWidth,
            child: share == null
                ? null
                : Text(
                    fmtPct(share),
                    textAlign: TextAlign.right,
                    style: compact
                        ? Ucs.t11(color: Ucs.muted, w: FontWeight.w600)
                        : Ucs.t13(w: FontWeight.w600),
                  ),
          ),
        ],
      ),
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

  /// (ky nay, ky truoc) - ngay that ('Dec 7', 'Dec 6') de doc chu giai ngay.
  final (String, String) labels;

  const _Footer({required this.mode, required this.labels});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 18,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (mode == _CompareMode.volume) ...[
          _BarKey(label: labels.$1, height: 8, color: Ucs.muted),
          // Ky truoc = vach doc tren thanh.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 2,
                height: 14,
                decoration: BoxDecoration(
                  color: Ucs.text.withValues(alpha: .8),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
              const SizedBox(width: 6),
              Text(labels.$2, style: Ucs.t11()),
            ],
          ),
          Text('%  = share of total usage', style: Ucs.t11()),
          Text(
            'Click a purpose to see factories & meters',
            style: Ucs.t11(color: Ucs.chartRef),
          ),
        ] else ...[
          const LegendDot(
            color: ElectricityColors.up,
            label: 'Used more',
            square: true,
          ),
          const LegendDot(
            color: ElectricityColors.down,
            label: 'Used less',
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
// PURPOSE DETAIL (fac -> meter)
// ============================================================

/// Mau cham / thanh cua tung nhom trong khoi chi tiet.
IconData purposeIcon(PurposeSlot slot) => switch (slot) {
  PurposeSlot.machining => Icons.precision_manufacturing_outlined,
  PurposeSlot.heatFurnace => Icons.local_fire_department_outlined,
  PurposeSlot.airConditioning => Icons.ac_unit_rounded,
  PurposeSlot.compressedAir => Icons.propane_tank_outlined,
  PurposeSlot.lighting => Icons.lightbulb_outline_rounded,
  PurposeSlot.other => Icons.more_horiz_rounded,
};

/// Icon hạng mục trong ô vuông bo góc nhuộm màu hạng mục.
class PurposeIcon extends StatelessWidget {
  final PurposeSlot slot;
  final double size;

  const PurposeIcon({super.key, required this.slot, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final color = purposeColor(slot);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Icon(purposeIcon(slot), size: size * .62, color: color),
    );
  }
}

Color purposeColor(PurposeSlot slot) => switch (slot) {
  PurposeSlot.machining => Ucs.chartFacA,
  PurposeSlot.heatFurnace => Ucs.chartFacC,
  PurposeSlot.airConditioning => Ucs.water,
  PurposeSlot.compressedAir => ElectricityColors.compressedAir,
  PurposeSlot.lighting => Ucs.elec,
  PurposeSlot.other => ElectricityColors.other,
};

class _PurposeDetail extends StatelessWidget {
  final PowerPurposeUsage purpose;
  final Color color;
  final List<PowerFactoryUsage> factories;
  final double maxVolume;
  final OpenMeterCallback? onOpenMeter;

  const _PurposeDetail({
    required this.purpose,
    required this.color,
    required this.factories,
    required this.maxVolume,
    this.onOpenMeter,
  });

  @override
  Widget build(BuildContext context) {
    // Chi cac fac co meter trong nhom (BE da loc), theo thu tu BE tra.
    final facIds = <String>[
      for (final pf in purpose.byFactory)
        if (pf.meters.isNotEmpty) normalizeFacId(pf.facId),
    ];

    // Cung padding ngang voi dong chinh -> cot thang hang; vach mau ben trai
    // noi khoi chi tiet voi dong nhom.
    return Container(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .55),
        border: Border(
          left: BorderSide(
            color: color.withValues(alpha: .7),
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

  /// Thang rieng cho khoi chi tiet = fac lon nhat cua nhom (khong dung thang
  /// cua bang chinh, neu khong thanh meter qua ngan de doc).
  double get _detailMax {
    var m = 0.0;
    for (final pf in purpose.byFactory) {
      m = math.max(m, math.max(pf.kwh ?? 0, pf.prevKwh ?? 0));
    }
    return m > 0 ? m : maxVolume;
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

    // Chi 1 mau = mau nhom: fac dam, meter nhat. Khong dung mau rieng tung fac
    // (cam cua Fac_C trung mau "tang", xanh Fac_A trung mau Air cond).
    final facColor = color;
    final meterColor = color.withValues(alpha: .55);
    final facLabel = ElectricityColors.label(facId);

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
                '$facLabel has no meter in this group',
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
        title: facLabel,
        subtitle: shareOfFac == null
            ? null
            : '${fmtPct(shareOfFac)} of $facLabel usage',
        current: pf.kwh,
        previous: pf.prevKwh,
        changePct: pf.changePct,
        maxVolume: _detailMax,
        barColor: _barColor,
        bold: true,
      ),
      for (final meter in pf.meters)
        _DetailRow(
          indent: 36,
          dotColor: meterColor,
          title: meter.label.isEmpty ? meter.boxDeviceId : meter.label,
          subtitle: _meterSubtitle(meter),
          current: meter.kwh,
          previous: meter.prevKwh,
          changePct: meter.changePct,
          maxVolume: _detailMax,
          barColor: _barColor.withValues(alpha: .55),
          onTap: onOpenMeter == null
              ? null
              : () => onOpenMeter!(facId, meter.boxDeviceId),
        ),
    ];
  }
}

/// Cost center (PRESS / GUIDE / MOLD...) + ma meter neu khac ten; rong -> null.
String? _meterSubtitle(PowerPurposeMeter meter) {
  final parts = [
    ?meter.costCenter,
    if (meter.label != meter.boxDeviceId) meter.boxDeviceId,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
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
            flex: _flexChange,
            child: Align(
              alignment: Alignment.centerRight,
              child: ChangeBadge(changePct: changePct, fontSize: 11),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: _flexBars,
            child: _VolumeBar(
              current: current,
              previous: previous,
              max: maxVolume,
              color: barColor,
              compact: true,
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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'factory_analysis_dialog.dart';
import 'purpose_mind_map.dart';
import 'tou_bar.dart';
import 'power_usage_header.dart';

typedef OpenMeterCallback = void Function(String facId, String boxDeviceId);

/// volume: nay vs truoc; change: % lech; tou: kWh theo khung gia.
enum _CompareMode { volume, change, tou }

/// Dong co changePct > nguong nay duoc danh dau cam.
const double _highlightPct = 5;

/// Bảng 1 cột purpose chung, 2 khu:
/// PURPOSE | [nay / trước: 2 thanh] CHANGE SHARE ‖ FAC A | FAC B | FAC C
const int _flexPurpose = 20;
const int _flexBars = 30;
const int _flexFacs = 50;
const double _changeWidth = 86;
const double _shareWidth = 60;

/// Rộng tối thiểu để hiện khu Fac A/B/C; hẹp hơn -> chỉ khu so sánh.
const double _facsMinWidth = 860;

const double _headerHeight = 40;
const double _rowHeight = 48;
const double _totalHeight = 44;

/// Thứ tự cột fac.
const List<String> _facOrder = ['Fac_A', 'Fac_B', 'Fac_C'];

/// Kỳ này = màu điện; kỳ trước = xám.
const Color _nowColor = Ucs.elec;
const Color _prevColor = Color(0xFF5B6573);

/// Ô số ở cuối mỗi thanh.
const double _valueWidth = 64;

/// Padding ngang chung cho header + moi dong -> cot thang hang tuyet doi.
const double _padLeft = 12;
const double _padRight = 12;

/// Vach trai (danh dau dong tang manh) luon chiem cho, chi doi mau.
const double _markerWidth = 2;

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

/// "By purpose": mỗi hạng mục 1 dòng, đọc trái -> phải:
/// - so kỳ này vs kỳ trước (2 thanh cùng thang + số), % thay đổi, tỉ trọng;
/// - chia theo Fac A / B / C (kWh, kỳ trước, %; nền = tỉ trọng fac).
/// Bấm dòng -> mở fac -> meter; bấm 1 ô fac -> chỉ meter của fac đó.
class PurposeTableCard extends StatefulWidget {
  final PowerUsageResponse data;
  final PowerPeriod period;
  final OpenMeterCallback? onOpenMeter;

  /// true (bo cuc 1 trang): cao theo noi dung, cha gioi han -> vung dong
  /// tu cuon.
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

/// (kỳ này, kỳ trước) ngắn gọn: ngày thật ('Dec 8', 'Dec 7') nếu ngắn,
/// không thì nhãn chung.
(String, String) purposePeriodLabels(PowerUsageResponse d, PowerPeriod p) {
  final cur = formatPlantRange(d.from, d.to);
  final prev = formatPlantRange(d.prevFrom, d.prevTo);
  bool short(String s) => s != kMissingValue && s.length <= 8;
  if (short(cur) && short(prev)) return (cur, prev);
  return switch (p) {
    PowerPeriod.day => ('Today', 'Yesterday'),
    PowerPeriod.week => ('This week', 'Last week'),
    PowerPeriod.month => ('This month', 'Last month'),
  };
}

/// Nút `Mind map` cạnh bộ chọn chế độ.
class _MapButton extends StatelessWidget {
  final VoidCallback onTap;

  const _MapButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Whole picture: purpose → factory → box',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Ucs.elec.withValues(alpha: .10),
            border: Border.all(color: Ucs.elec.withValues(alpha: .5)),
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.account_tree_outlined,
                size: 15,
                color: Ucs.elec,
              ),
              const SizedBox(width: 6),
              Text(
                'Mind map',
                style: Ucs.t11(color: Ucs.elec, w: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ô đang mở chi tiết: nhóm + (tuỳ chọn) 1 fac.
typedef _Open = ({PurposeSlot slot, String? fac});

class _PurposeTableCardState extends State<PurposeTableCard> {
  _CompareMode _mode = _CompareMode.volume;

  /// Nhom dang mo chi tiet (moi luc 1 nhom); fac != null -> chi fac do.
  _Open? _open;

  bool _hasDetail(PurposeRowData row) =>
      row.mapped && row.purpose!.byFactory.any((f) => f.meters.isNotEmpty);

  void _toggle(PurposeSlot slot, String? fac) => setState(() {
    final same = _open?.slot == slot && _open?.fac == fac;
    _open = same ? null : (slot: slot, fac: fac);
  });

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final rows = resolvePurposeRows(data.byPurpose);
    final labels = purposePeriodLabels(data, widget.period);

    var maxVolume = 0.0;
    var maxChange = 0.0;
    var sumNow = 0.0;
    var sumPrev = 0.0;
    final facNow = <String, double>{};
    final facPrev = <String, double>{};
    final facBands = <String, List<PowerBandKwh?>>{};
    var maxBand = 0.0;
    for (final row in rows) {
      final p = row.purpose;
      if (p == null) continue;
      maxBand = math.max(maxBand, p.bands?.total ?? 0);
      maxVolume = math.max(maxVolume, math.max(p.kwh ?? 0, p.prevKwh ?? 0));
      maxChange = math.max(maxChange, (p.changePct ?? 0).abs());
      sumNow += p.kwh ?? 0;
      sumPrev += p.prevKwh ?? 0;
      for (final pf in p.byFactory) {
        final id = normalizeFacId(pf.facId);
        facNow[id] = (facNow[id] ?? 0) + (pf.kwh ?? 0);
        facPrev[id] = (facPrev[id] ?? 0) + (pf.prevKwh ?? 0);
        facBands.putIfAbsent(id, () => []).add(pf.bands);
      }
    }
    final totalBands = sumBands(rows.map((r) => r.purpose?.bands));
    double? shareOf(PowerPurposeUsage? p) => p == null
        ? null
        : p.sharePct ??
              (p.kwh == null || sumNow <= 0 ? null : p.kwh! / sumNow * 100);

    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= _facsMinWidth;

        final body = <Widget>[
          for (final row in rows) ...[
            _PurposeRow(
              row: row,
              mode: _mode,
              wide: wide,
              labels: labels,
              maxVolume: maxVolume,
              maxChange: maxChange,
              maxBand: maxBand,
              share: shareOf(row.purpose),
              expandable: _hasDetail(row),
              open: _open?.slot == row.slot ? _open : null,
              onToggle: (fac) => _toggle(row.slot, fac),
            ),
            if (_hasDetail(row) && _open?.slot == row.slot)
              _PurposeDetail(
                purpose: row.purpose!,
                onlyFac: _open!.fac,
                wide: wide,
                color: purposeColor(row.slot),
                factories: data.byFactory,
                onOpenMeter: widget.onOpenMeter,
              ),
          ],
        ];

        return ElectricityCard(
          title: 'By purpose',
          subtitle:
              '${formatPlantSpan(data.from, data.to)}  vs  '
              '${formatPlantSpan(data.prevFrom, data.prevTo)}',
          shrinkWrap: widget.expand,
          trailingMaxWidth: 520,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MapButton(
                onTap: () => showPurposeMindMap(
                  context,
                  data: data,
                  labels: labels,
                  onOpenMeter: widget.onOpenMeter,
                ),
              ),
              const SizedBox(width: 8),
              SegmentToggle<_CompareMode>(
                values: _CompareMode.values,
                selected: _mode,
                labelOf: (m) => switch (m) {
                  _CompareMode.volume => 'Volume',
                  _CompareMode.change => 'Change',
                  _CompareMode.tou => 'Peak hours',
                },
                onChanged: (m) => setState(() => _mode = m),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!data.purposeConfigured)
                const _Notice(text: 'Purposes are not configured yet'),
              _HeaderRow(
                labels: labels,
                mode: _mode,
                wide: wide,
                onFacTap: (fac) => showFactoryAnalysis(
                  context,
                  data: data,
                  facId: fac,
                  labels: labels,
                  period: widget.period,
                  onOpenMeter: widget.onOpenMeter,
                ),
              ),
              if (widget.expand)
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
              _TotalRow(
                wide: wide,
                tou: _mode == _CompareMode.tou,
                bands: totalBands,
                facBands: {
                  for (final e in facBands.entries) e.key: sumBands(e.value),
                },
                now: sumNow,
                prev: sumPrev,
                facNow: facNow,
                facPrev: facPrev,
              ),
              const SizedBox(height: 8),
              _Footer(mode: _mode, labels: labels, wide: wide, data: data),
            ],
          ),
        );
      },
    );
  }
}

double? _pctChange(double? now, double? prev) {
  if (now == null || prev == null || prev <= 0) return null;
  return (now - prev) / prev * 100;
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

/// Khung cột dùng chung cho header / dòng / tổng -> thẳng hàng tuyệt đối.
class _Columns extends StatelessWidget {
  final Widget purpose;
  final Widget compare;
  final Widget change;
  final Widget share;

  /// null khi bảng hẹp (ẩn khu fac).
  final List<Widget>? facs;

  const _Columns({
    required this.purpose,
    required this.compare,
    required this.change,
    required this.share,
    this.facs,
  });

  @override
  Widget build(BuildContext context) {
    final f = facs;
    return Row(
      children: [
        Expanded(flex: _flexPurpose, child: purpose),
        Expanded(
          flex: _flexBars,
          child: Row(
            children: [
              Expanded(child: compare),
              SizedBox(
                width: _changeWidth,
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Align(alignment: Alignment.centerLeft, child: change),
                ),
              ),
              SizedBox(
                width: _shareWidth,
                child: Align(alignment: Alignment.centerRight, child: share),
              ),
            ],
          ),
        ),
        if (f != null) ...[
          const SizedBox(width: 14),
          Container(width: 1, color: Ucs.border),
          const SizedBox(width: 6),
          Expanded(
            flex: _flexFacs,
            child: Row(children: [for (final w in f) Expanded(child: w)]),
          ),
        ],
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  final (String, String) labels;
  final _CompareMode mode;
  final bool wide;
  final ValueChanged<String> onFacTap;

  const _HeaderRow({
    required this.labels,
    required this.mode,
    required this.wide,
    required this.onFacTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget swatch(Color c) => Container(
      width: 14,
      height: 6,
      margin: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(3),
      ),
    );

    // Chữ tiêu đề: trắng đậm, to hơn chữ caps thường -> nổi trên nền vàng.
    TextStyle head({Color color = Ucs.text}) => Ucs.t11(
      color: color,
      w: FontWeight.w700,
    ).copyWith(fontSize: 12, letterSpacing: .8);
    final unit = Ucs.t11(color: Ucs.muted);

    return Container(
      height: _headerHeight,
      padding: const EdgeInsets.fromLTRB(
        _padLeft + _markerWidth,
        0,
        _padRight,
        0,
      ),
      decoration: BoxDecoration(
        color: Ucs.elec.withValues(alpha: .10),
        border: Border(
          bottom: BorderSide(color: Ucs.elec.withValues(alpha: .55), width: 2),
        ),
      ),
      child: _Columns(
        purpose: Text('PURPOSE', style: head()),
        compare: mode == _CompareMode.tou
            // 4 nhãn: hẹp thì thu nhỏ cả cụm, không tràn.
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    for (final t in touParts(const PowerBandKwh())) ...[
                      swatch(t.color),
                      Text(t.label.toUpperCase(), style: head(color: t.color)),
                      const SizedBox(width: 12),
                    ],
                    Text('kWh', style: unit),
                  ],
                ),
              )
            : mode == _CompareMode.volume
            ? Row(
                children: [
                  swatch(_nowColor),
                  Text(labels.$1.toUpperCase(), style: head(color: Ucs.elec)),
                  const SizedBox(width: 14),
                  swatch(_prevColor),
                  Text(labels.$2.toUpperCase(), style: head(color: Ucs.muted)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'kWh',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: unit,
                    ),
                  ),
                ],
              )
            : Text('CHANGE COMPARED', style: head()),
        change: Text('CHANGE', style: head()),
        share: Tooltip(
          message: 'Share of the total grid usage of this period',
          child: Text('SHARE', style: head()),
        ),
        facs: wide
            ? [
                for (final fac in _facOrder)
                  // Ô vuông kiểu báo cáo; bấm -> phân tích xưởng.
                  _FacHeader(
                    label: ElectricityColors.label(fac).toUpperCase(),
                    style: head(),
                    onTap: () => onFacTap(fac),
                  ),
              ]
            : null,
      ),
    );
  }
}

class _FacHeader extends StatefulWidget {
  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  const _FacHeader({
    required this.label,
    required this.style,
    required this.onTap,
  });

  @override
  State<_FacHeader> createState() => _FacHeaderState();
}

class _FacHeaderState extends State<_FacHeader> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Tooltip(
          message: 'Click for ${widget.label} analysis',
          waitDuration: const Duration(milliseconds: 400),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: const EdgeInsets.only(left: 8),
            height: _headerHeight,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.centerLeft,
            color: Ucs.elec.withValues(alpha: _hover ? .32 : .16),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: widget.label, style: widget.style),
                  if (_hover)
                    TextSpan(
                      text: '   ANALYSIS ›',
                      style: widget.style.copyWith(
                        color: Ucs.elec,
                        fontSize: 10.5,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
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
        waitDuration: const Duration(milliseconds: 500),
        child: child,
      );
    }
    return child;
  }
}

class _PurposeRow extends StatelessWidget {
  final PurposeRowData row;
  final _CompareMode mode;
  final bool wide;
  final (String, String) labels;
  final double maxVolume;
  final double maxChange;
  final double maxBand;
  final double? share;
  final bool expandable;

  /// != null: dòng này đang mở (fac = ô đang chọn, null = cả dòng).
  final _Open? open;
  final ValueChanged<String?> onToggle;

  const _PurposeRow({
    required this.row,
    required this.mode,
    required this.wide,
    required this.labels,
    required this.maxVolume,
    required this.maxChange,
    required this.maxBand,
    required this.share,
    required this.expandable,
    required this.open,
    required this.onToggle,
  });

  PowerPurposeFactory? _facOf(String fac) {
    for (final pf in row.purpose?.byFactory ?? const <PowerPurposeFactory>[]) {
      if (normalizeFacId(pf.facId).toUpperCase() == fac.toUpperCase()) {
        return pf;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = row.purpose;
    final highlight = (p?.changePct ?? 0) > _highlightPct;
    final expanded = open != null;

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
    } else if (mode == _CompareMode.tou) {
      compare = _TouCompare(bands: p.bands, max: maxBand);
    } else if (mode == _CompareMode.volume) {
      compare = _PairBars(current: p.kwh, previous: p.prevKwh, max: maxVolume);
    } else {
      compare = _DivergingBar(value: p.changePct, max: maxChange);
    }

    // Fac dùng nhiều nhất của hạng mục -> chữ màu điện.
    String? top;
    var topKwh = 0.0;
    for (final fac in _facOrder) {
      final k = _facOf(fac)?.kwh ?? 0;
      if (k > topKwh) {
        topKwh = k;
        top = fac;
      }
    }

    Widget content(bool hover) {
      final base = highlight
          ? ElectricityColors.up.withValues(alpha: .06)
          : expanded
          ? Ucs.text.withValues(alpha: .03)
          : Colors.transparent;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: _rowHeight,
        padding: const EdgeInsets.fromLTRB(_padLeft, 0, _padRight, 0),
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
        child: _Columns(
          purpose: Row(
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
                    color: hover || expanded ? Ucs.text : Ucs.muted,
                  ),
                ),
              ],
            ],
          ),
          compare: compare,
          change: ChangeBadge(changePct: p?.changePct),
          share: Text(fmtPct(share), style: Ucs.t13(w: FontWeight.w600)),
          facs: wide
              ? [
                  for (final fac in _facOrder)
                    _FacCell(
                      fac: fac,
                      pf: _facOf(fac),
                      rowTotal: p?.kwh ?? 0,
                      isTop: fac == top,
                      selected: open?.fac == fac,
                      labels: labels,
                      purpose: row.slot.label,
                      tou: mode == _CompareMode.tou,
                      onTap:
                          expandable &&
                              (_facOf(fac)?.meters.isNotEmpty ?? false)
                          ? () => onToggle(fac)
                          : null,
                    ),
                ]
              : null,
        ),
      );
    }

    final body = _Hoverable(
      onTap: expandable ? () => onToggle(null) : null,
      tooltip: null,
      builder: content,
    );

    return row.mapped ? body : Opacity(opacity: .45, child: body);
  }
}

/// Ô hạng mục × fac: kWh kỳ này (đậm), kỳ trước, %; nền vàng nhạt = tỉ
/// trọng fac trong hạng mục. Bấm -> mở meter của fac đó.
class _FacCell extends StatefulWidget {
  final String fac;
  final PowerPurposeFactory? pf;
  final double rowTotal;
  final bool isTop;
  final bool selected;
  final (String, String) labels;
  final String purpose;
  final bool tou;
  final VoidCallback? onTap;

  const _FacCell({
    required this.fac,
    required this.pf,
    required this.rowTotal,
    required this.isTop,
    required this.selected,
    required this.labels,
    required this.purpose,
    this.tou = false,
    this.onTap,
  });

  @override
  State<_FacCell> createState() => _FacCellState();
}

class _FacCellState extends State<_FacCell> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final pf = widget.pf;
    final now = pf?.kwh;
    final prev = pf?.prevKwh;
    final hasData = now != null && now > 0;
    final share = (!hasData || widget.rowTotal <= 0)
        ? 0.0
        : (now / widget.rowTotal).clamp(0.0, 1.0);
    final active = widget.selected || (_hover && widget.onTap != null);
    final b = pf?.bands;
    final touBands = widget.tou && b != null && b.total > 0 ? b : null;

    if (!hasData) {
      return Container(
        margin: const EdgeInsets.fromLTRB(8, 5, 0, 5),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: ElectricityColors.cardBorder),
        ),
        child: Text('Not used', style: Ucs.t11(color: Ucs.chartRef)),
      );
    }

    final cell = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      margin: const EdgeInsets.fromLTRB(8, 5, 0, 5),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: widget.selected
              ? Ucs.elec
              : active
              ? Ucs.elec.withValues(alpha: .45)
              : Colors.transparent,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Nền = tỉ trọng fac trong hạng mục.
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: share,
                heightFactor: 1,
                child: ColoredBox(
                  color: Ucs.elec.withValues(alpha: widget.isTop ? .22 : .12),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fmtKwh(now),
                        maxLines: 1,
                        style:
                            Ucs.t13(
                              color: widget.isTop ? Ucs.elec : Ucs.text,
                              w: FontWeight.w700,
                            ).copyWith(
                              fontSize: 14,
                              height: 1.1,
                              fontFeatures: _tabular,
                            ),
                      ),
                      if (touBands != null) ...[
                        const SizedBox(height: 5),
                        TouStackBar(
                          bands: touBands,
                          height: 6,
                          showValues: false,
                        ),
                      ] else ...[
                        const SizedBox(height: 2),
                        Text(
                          'vs ${fmtKwh(prev)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Ucs.t11(
                            color: Ucs.muted,
                          ).copyWith(height: 1.1, fontFeatures: _tabular),
                        ),
                      ],
                    ],
                  ),
                ),
                if (touBands != null) ...[
                  const SizedBox(width: 10),
                  _PeakFigure(bands: touBands),
                ] else
                  ChangeBadge(changePct: pf?.changePct, fontSize: 11),
              ],
            ),
          ),
        ],
      ),
    );

    final labels = widget.labels;
    return MouseRegion(
      cursor: widget.onTap == null
          ? MouseCursor.defer
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Tooltip(
          message:
              '${widget.purpose} · ${ElectricityColors.label(widget.fac)}\n'
              '${labels.$1}: ${fmtKwh(now)} kWh  '
              '(${fmtPct(share * 100)} of ${widget.purpose})\n'
              '${labels.$2}: ${fmtKwh(prev)} kWh'
              '${touBands == null ? '' : '\n${_touTip(touBands)}'}'
              '${widget.onTap == null ? '' : '\nClick to see its meters'}',
          waitDuration: const Duration(milliseconds: 400),
          child: cell,
        ),
      ),
    );
  }
}

/// Dòng tổng (luôn nằm dưới, không cuộn theo).
class _TotalRow extends StatelessWidget {
  final bool wide;
  final bool tou;
  final PowerBandKwh? bands;
  final Map<String, PowerBandKwh?> facBands;
  final double now;
  final double prev;
  final Map<String, double> facNow;
  final Map<String, double> facPrev;

  const _TotalRow({
    required this.wide,
    required this.tou,
    required this.bands,
    required this.facBands,
    required this.now,
    required this.prev,
    required this.facNow,
    required this.facPrev,
  });

  @override
  Widget build(BuildContext context) {
    final big = Ucs.t13(
      w: FontWeight.w700,
    ).copyWith(fontSize: 14, fontFeatures: _tabular);
    final small = Ucs.t11(color: Ucs.muted).copyWith(fontFeatures: _tabular);

    Widget pair(double? n, double? p) => Text.rich(
      TextSpan(
        children: [
          TextSpan(text: fmtKwh(n), style: big),
          TextSpan(text: '  vs ${fmtKwh(p)}', style: small),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return Container(
      height: _totalHeight,
      padding: const EdgeInsets.fromLTRB(
        _padLeft + _markerWidth,
        0,
        _padRight,
        0,
      ),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Ucs.border)),
      ),
      child: _Columns(
        purpose: Text('TOTAL', style: electricityCaps(color: Ucs.text)),
        compare: tou && bands != null
            ? _TouTotals(bands: bands!)
            : Align(alignment: Alignment.centerRight, child: pair(now, prev)),
        change: ChangeBadge(changePct: _pctChange(now, prev)),
        share: Text('100%', style: Ucs.t13(color: Ucs.muted)),
        facs: wide
            ? [
                for (final fac in _facOrder)
                  Padding(
                    padding: const EdgeInsets.only(left: 18, right: 10),
                    child: Row(
                      children: [
                        Expanded(child: pair(facNow[fac], facPrev[fac])),
                        if (tou && (facBands[fac]?.total ?? 0) > 0)
                          _PeakFigure(bands: facBands[fac]!)
                        else
                          ChangeBadge(
                            changePct: _pctChange(facNow[fac], facPrev[fac]),
                            fontSize: 11,
                          ),
                      ],
                    ),
                  ),
              ]
            : null,
      ),
    );
  }
}

String _touTip(PowerBandKwh b) => [
  for (final t in touParts(b))
    '${t.label}: ${fmtKwh(t.kwh)} kWh'
        '${b.total > 0 ? ' (${fmtPct(t.kwh / b.total * 100)})' : ''}',
].join('\n');

/// Cột so sánh ở chế độ Peak hours: thanh High | Normal | Low (cùng thang
/// giữa các dòng, số kWh trong đoạn) + % cao điểm ở cuối.
class _TouCompare extends StatelessWidget {
  final PowerBandKwh? bands;
  final double max;

  const _TouCompare({required this.bands, required this.max});

  @override
  Widget build(BuildContext context) {
    final b = bands;
    if (b == null || b.total <= 0) {
      return Text(
        'No tariff data',
        style: Ucs.t11(
          color: Ucs.chartRef,
        ).copyWith(fontStyle: FontStyle.italic),
      );
    }
    return Tooltip(
      message: _touTip(b),
      waitDuration: const Duration(milliseconds: 300),
      child: Row(
        children: [
          Expanded(
            child: TouStackBar(bands: b, max: max, height: 18),
          ),
          SizedBox(
            width: _valueWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  fmtPct(highPeakPct(b)),
                  style: Ucs.t13(
                    color: ElectricityColors.highPeak,
                    w: FontWeight.w700,
                  ).copyWith(fontSize: 13.5, height: 1.1),
                ),
                Text(
                  'peak',
                  style: Ucs.t11(color: Ucs.muted).copyWith(height: 1.1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Số kWh cao điểm (+ %) gọn cho ô fac / dòng tổng.
class _PeakFigure extends StatelessWidget {
  final PowerBandKwh bands;

  const _PeakFigure({required this.bands});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'PEAK ${fmtPct(highPeakPct(bands))}',
          style: Ucs.t11(
            color: Ucs.muted,
            w: FontWeight.w600,
          ).copyWith(fontSize: 10, letterSpacing: .4, height: 1.1),
        ),
        Text(
          fmtKwh(bands.highPeak),
          style: Ucs.t13(
            color: ElectricityColors.highPeak,
            w: FontWeight.w700,
          ).copyWith(height: 1.15, fontFeatures: _tabular),
        ),
      ],
    );
  }
}

/// Dòng tổng chế độ Peak hours: H / N / L kWh.
class _TouTotals extends StatelessWidget {
  final PowerBandKwh bands;

  const _TouTotals({required this.bands});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          for (final t in touParts(bands)) ...[
            TextSpan(
              text: '${t.short} ',
              style: Ucs.t11(color: t.color, w: FontWeight.w700),
            ),
            TextSpan(
              text: '${fmtKwh(t.kwh)}   ',
              style: Ucs.t13(
                w: FontWeight.w700,
              ).copyWith(fontFeatures: _tabular),
            ),
          ],
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// 2 thanh cùng thang: trên = kỳ này (màu điện), dưới = kỳ trước (xám);
/// số kWh ghi ngay cuối mỗi thanh.
class _PairBars extends StatelessWidget {
  final double? current;
  final double? previous;
  final double max;

  /// Dòng chi tiết: thanh mảnh, chữ nhỏ.
  final bool compact;
  final Color nowColor;

  const _PairBars({
    required this.current,
    required this.previous,
    required this.max,
    this.compact = false,
    this.nowColor = _nowColor,
  });

  @override
  Widget build(BuildContext context) {
    double frac(double? v) =>
        max <= 0 || v == null ? 0 : (v / max).clamp(0.0, 1.0);

    Widget line(double? v, Color c, bool strong) {
      final h = compact ? 5.0 : (strong ? 9.0 : 7.0);
      final f = frac(v);
      return Row(
        children: [
          Expanded(
            child: Container(
              height: h,
              decoration: BoxDecoration(
                color: ElectricityColors.track,
                borderRadius: BorderRadius.circular(h / 2),
              ),
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: (v ?? 0) > 0 ? math.max(f, .01) : 0.0),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (_, w, _) => FractionallySizedBox(
                  widthFactor: w,
                  child: Container(
                    decoration: BoxDecoration(
                      color: c,
                      borderRadius: BorderRadius.circular(h / 2),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _valueWidth,
            child: Text(
              fmtKwh(v),
              textAlign: TextAlign.right,
              maxLines: 1,
              style:
                  (strong
                          ? Ucs.t13(w: FontWeight.w700)
                          : Ucs.t13(color: Ucs.muted))
                      .copyWith(
                        fontSize: compact ? 11.5 : (strong ? 13.5 : 12.5),
                        height: 1.1,
                        fontFeatures: _tabular,
                      ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        line(current, nowColor, true),
        SizedBox(height: compact ? 2 : 4),
        line(previous, _prevColor, false),
      ],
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
        height: 8,
        decoration: BoxDecoration(
          color: ElectricityColors.track,
          borderRadius: BorderRadius.horizontal(
            left: right ? Radius.zero : const Radius.circular(4),
            right: right ? const Radius.circular(4) : Radius.zero,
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
                      left: right ? Radius.zero : const Radius.circular(4),
                      right: right ? const Radius.circular(4) : Radius.zero,
                    ),
                  ),
                ),
              )
            : null,
      ),
    );

    return SizedBox(
      height: 16,
      child: Row(
        children: [
          half(v < 0, false),
          Container(width: 1, height: 16, color: Ucs.chartRef),
          half(v > 0, true),
          const SizedBox(width: _valueWidth),
        ],
      ),
    );
  }
}

/// Chu giai duoi bang.
class _Footer extends StatelessWidget {
  final _CompareMode mode;
  final (String, String) labels;
  final bool wide;
  final PowerUsageResponse data;

  const _Footer({
    required this.mode,
    required this.labels,
    required this.wide,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    Widget key(Color c, String label, double h) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: h,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(h / 2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Ucs.t11()),
      ],
    );

    return Wrap(
      spacing: 18,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (mode == _CompareMode.tou) ...[
          if (data.touWindows.isEmpty)
            const TouLegend()
          else
            TouWindowsNote(data: data),
          Text(
            'Grid bands = load minus solar (same as Bill period) · PEAK = high-peak kWh (share of load)',
            style: Ucs.t11(color: Ucs.chartRef),
          ),
        ] else if (mode == _CompareMode.volume) ...[
          key(_nowColor, labels.$1, 8),
          key(_prevColor, labels.$2, 6),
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
        if (wide) ...[
          key(Ucs.elec.withValues(alpha: .25), 'Factory share of purpose', 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Yellow number',
                  style: Ucs.t11(color: Ucs.elec, w: FontWeight.w700),
                ),
                TextSpan(text: ' = biggest factory', style: Ucs.t11()),
              ],
            ),
          ),
        ],
        Text(
          wide
              ? 'Click a row or a factory cell for its meters'
              : 'Click a purpose for its meters',
          style: Ucs.t11(color: Ucs.chartRef),
        ),
      ],
    );
  }
}

// ============================================================
// PURPOSE ICON / COLOR (dùng chung)
// ============================================================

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

// ============================================================
// PURPOSE DETAIL (fac -> meter)
// ============================================================

class _PurposeDetail extends StatelessWidget {
  final PowerPurposeUsage purpose;

  /// != null: chỉ hiện fac này.
  final String? onlyFac;
  final bool wide;
  final Color color;
  final List<PowerFactoryUsage> factories;
  final OpenMeterCallback? onOpenMeter;

  const _PurposeDetail({
    required this.purpose,
    required this.color,
    required this.factories,
    required this.wide,
    this.onlyFac,
    this.onOpenMeter,
  });

  @override
  Widget build(BuildContext context) {
    final facIds = <String>[
      for (final pf in purpose.byFactory)
        if (pf.meters.isNotEmpty &&
            (onlyFac == null || _sameFac(pf.facId, onlyFac!)))
          normalizeFacId(pf.facId),
    ];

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

  /// Thang riêng cho khối chi tiết = fac lớn nhất của nhóm.
  double get _detailMax {
    var m = 0.0;
    for (final pf in purpose.byFactory) {
      m = math.max(m, math.max(pf.kwh ?? 0, pf.prevKwh ?? 0));
    }
    return m;
  }

  List<Widget> _factoryBlock(String facId) {
    PowerPurposeFactory? pf;
    for (final item in purpose.byFactory) {
      if (_sameFac(item.facId, facId)) pf = item;
    }
    if (pf == null) return const [];
    PowerFactoryUsage? facTotal;
    for (final f in factories) {
      if (_sameFac(f.facId, facId)) facTotal = f;
    }

    final facLabel = ElectricityColors.label(facId);
    final facKwh = facTotal?.kwh;
    final shareOfFac = (pf.kwh != null && facKwh != null && facKwh > 0)
        ? pf.kwh! / facKwh * 100
        : null;

    return [
      _DetailRow(
        wide: wide,
        indent: 18,
        title: facLabel,
        subtitle: shareOfFac == null
            ? null
            : '${fmtPct(shareOfFac)} of $facLabel usage',
        current: pf.kwh,
        previous: pf.prevKwh,
        changePct: pf.changePct,
        maxVolume: _detailMax,
        bold: true,
      ),
      for (final meter in pf.meters)
        _DetailRow(
          wide: wide,
          indent: 36,
          title: meter.label.isEmpty ? meter.boxDeviceId : meter.label,
          subtitle: _meterSubtitle(meter),
          current: meter.kwh,
          previous: meter.prevKwh,
          changePct: meter.changePct,
          maxVolume: _detailMax,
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

/// Dòng chi tiết: tên rộng (purpose + khu so sánh), 2 thanh, change.
class _DetailRow extends StatelessWidget {
  final double indent;
  final String title;
  final String? subtitle;
  final double? current;
  final double? previous;
  final double? changePct;
  final double maxVolume;
  final bool bold;
  final bool wide;
  final VoidCallback? onTap;

  const _DetailRow({
    required this.wide,
    required this.indent,
    required this.title,
    required this.current,
    required this.previous,
    required this.changePct,
    required this.maxVolume,
    this.subtitle,
    this.bold = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget content(bool hover) => AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      color: hover ? Ucs.text.withValues(alpha: .035) : Colors.transparent,
      padding: const EdgeInsets.fromLTRB(_padLeft, 6, _padRight, 6),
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
                      color: _nowColor.withValues(alpha: bold ? 1 : .55),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ucs.t13(
                        color: bold ? Ucs.text : Ucs.text.withValues(alpha: .9),
                        w: bold ? FontWeight.w600 : FontWeight.w500,
                      ),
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
            flex: _flexBars,
            child: Row(
              children: [
                Expanded(
                  child: _PairBars(
                    current: current,
                    previous: previous,
                    max: maxVolume,
                    compact: true,
                    nowColor: _nowColor.withValues(alpha: bold ? 1 : .6),
                  ),
                ),
                SizedBox(
                  width: _changeWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ChangeBadge(changePct: changePct, fontSize: 11),
                    ),
                  ),
                ),
                const SizedBox(width: _shareWidth),
              ],
            ),
          ),
          // Khu fac: ghi chú phụ (cost center / mã meter).
          if (wide) ...[
            const SizedBox(width: 21),
            Expanded(
              flex: _flexFacs,
              child: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(
                  subtitle ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(color: Ucs.chartRef),
                ),
              ),
            ),
          ],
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

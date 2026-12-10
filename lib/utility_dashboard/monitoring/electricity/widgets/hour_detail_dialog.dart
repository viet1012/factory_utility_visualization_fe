import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import 'electricity_style.dart';
import 'hourly_usage_card.dart' show HourContext;
import 'purpose_table_card.dart' show OpenMeterCallback;

/// Một nguồn góp vào ô giờ: 1 box (meter), 1 fac (BE cũ) hoặc 1 hạng mục
/// (dòng Total).
class HourSource {
  final String label;

  /// Dòng phụ: `Fac A · PRESS`.
  final String? detail;
  final String? facId;

  /// Có -> bấm để mở chart của box.
  final String? boxDeviceId;
  final List<double?> values;

  const HourSource({
    required this.label,
    required this.values,
    this.detail,
    this.facId,
    this.boxDeviceId,
  });
}

/// Mở bảng "Tại sao giờ này cao / thấp?" khi bấm 1 ô của Hourly profile.
Future<void> showHourDetail(
  BuildContext context, {
  required String rowLabel,
  required Widget lead,
  required int hour,
  required HourContext hours,
  required String span,
  required List<double?> values,
  required double? usual,
  required List<HourSource> sources,

  /// `box` / `factory` / `purpose` -> tiêu đề bảng nguồn.
  required String sourceKind,
  String? note,
  OpenMeterCallback? onOpenMeter,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (_) => _HourDetailDialog(
      rowLabel: rowLabel,
      lead: lead,
      hour: hour,
      hours: hours,
      span: span,
      values: values,
      usual: usual,
      sources: sources,
      sourceKind: sourceKind,
      note: note,
      onOpenMeter: onOpenMeter,
    ),
  );
}

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

String _hh(int h) => '${h.toString().padLeft(2, '0')}:00';

String _signedKwh(double v) => '${v >= 0 ? '+' : '−'}${fmtKwh(v.abs())}';

double? _median(List<double> xs) {
  if (xs.isEmpty) return null;
  final s = [...xs]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}

Color _bandColor(String band) => switch (band) {
  'HIGH_PEAK' => ElectricityColors.highPeak,
  'LOW_PEAK' => ElectricityColors.lowPeak,
  'NORMAL' => ElectricityColors.normal,
  _ => Ucs.muted,
};

/// 1 nguồn đã tính: giờ đang xem vs mức thường của chính nó.
class _Delta {
  final HourSource src;
  final double value;
  final double usual;

  const _Delta(this.src, this.value, this.usual);

  double get diff => value - usual;
}

class _HourDetailDialog extends StatelessWidget {
  final String rowLabel;
  final Widget lead;
  final int hour;
  final HourContext hours;
  final String span;
  final List<double?> values;
  final double? usual;
  final List<HourSource> sources;
  final String sourceKind;
  final String? note;
  final OpenMeterCallback? onOpenMeter;

  const _HourDetailDialog({
    required this.rowLabel,
    required this.lead,
    required this.hour,
    required this.hours,
    required this.span,
    required this.values,
    required this.usual,
    required this.sources,
    required this.sourceKind,
    this.note,
    this.onOpenMeter,
  });

  /// Giờ đã có số của dòng (cùng tập giờ tính "usual").
  List<int> get _seen => [
    for (var h = 0; h < 24 && h < values.length; h++)
      if (!hours.isFuture(h) && (values[h] ?? 0) > 0) h,
  ];

  @override
  Widget build(BuildContext context) {
    final value = values[hour] ?? 0;
    final base = usual;
    final diff = base == null ? null : value - base;
    final pct = base == null || base <= 0 ? null : diff! / base * 100;
    final rising = (diff ?? 0) >= 0;

    final seen = _seen;
    final deltas =
        <_Delta>[
          for (final s in sources)
            if (_deltaOf(s, seen) case final d?) d,
        ]..sort(
          (a, b) =>
              rising ? b.diff.compareTo(a.diff) : a.diff.compareTo(b.diff),
        );

    // Tổng phần tăng (hoặc giảm) cùng chiều -> % đóng góp từng nguồn.
    final sameWay = deltas
        .map((d) => d.diff)
        .where((d) => rising ? d > 0 : d < 0)
        .fold<double>(0, (s, d) => s + d.abs());

    final band = hours.bandOf(hour);
    final bandLabel = hours.bandLabel(hour);
    final noun = switch (sourceKind) {
      'purpose' => 'purpose',
      'factory' => 'factory',
      _ => 'box',
    };

    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Ucs.surface,
      insetPadding: const EdgeInsets.all(12),
      shape: const RoundedRectangleBorder(),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(1100, size.width - 24),
          maxHeight: size.height - 24,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _TitleBar(
                lead: lead,
                title: '$rowLabel · ${_hh(hour)}–${_hh(hour + 1)}',
                subtitle: [
                  span,
                  if (bandLabel.isNotEmpty) '$bandLabel hour',
                  if (hours.days > 1) 'sum of ${hours.days} days',
                ].join(' · '),
              ),
              const SizedBox(height: 8),
              _KpiRow(
                items: [
                  _Kpi(
                    'THIS HOUR',
                    fmtKwh(value),
                    'kWh',
                    color: pct == null || pct.abs() < 10
                        ? Ucs.elec
                        : rising
                        ? Ucs.warn
                        : Ucs.water,
                    accent: true,
                  ),
                  _Kpi(
                    'USUAL HOUR',
                    base == null ? '–' : fmtKwh(base),
                    'kWh',
                    tooltip:
                        'Middle value of this row\'s hours so far '
                        '(half the hours above, half below)',
                  ),
                  _Kpi(
                    'DIFFERENCE',
                    diff == null ? '–' : _signedKwh(diff),
                    pct == null ? 'kWh' : 'kWh · ${fmtSignedPct(pct)}',
                    color: pct == null || pct.abs() < 10
                        ? null
                        : rising
                        ? Ucs.warn
                        : Ucs.water,
                  ),
                  _Kpi(
                    'PRICE BAND',
                    bandLabel.isEmpty ? '–' : bandLabel,
                    '',
                    color: _bandColor(band),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _Insight(
                text: _insight(deltas, diff, pct, sameWay, noun),
                color: pct == null || pct.abs() < 10
                    ? Ucs.elec
                    : rising
                    ? Ucs.warn
                    : Ucs.water,
              ),
              const SizedBox(height: 10),
              _Section(
                title: '$rowLabel · kWh by hour',
                trailing: base == null
                    ? null
                    : Text(
                        '- - usual ${fmtKwh(base)} kWh',
                        style: Ucs.t11(color: Ucs.muted),
                      ),
                child: _DayBars(
                  values: values,
                  hour: hour,
                  usual: base,
                  hours: hours,
                  color: pct == null || pct.abs() < 10
                      ? Ucs.elec
                      : rising
                      ? Ucs.warn
                      : Ucs.water,
                ),
              ),
              const SizedBox(height: 10),
              _Section(
                title: rising
                    ? 'Which $noun made it higher?'
                    : 'Which $noun made it lower?',
                trailing: Text(
                  'sorted by change vs its own usual hour',
                  style: Ucs.t11(color: Ucs.muted),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(note!, style: Ucs.t11(color: Ucs.muted)),
                      ),
                    _SourceTable(
                      deltas: deltas,
                      hour: hour,
                      hours: hours,
                      sameWay: sameWay,
                      rising: rising,
                      noun: noun,
                      onOpen: onOpenMeter == null
                          ? null
                          : (d) {
                              Navigator.of(context).pop();
                              onOpenMeter!(
                                d.src.facId ?? '',
                                d.src.boxDeviceId!,
                              );
                            },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _Delta? _deltaOf(HourSource s, List<int> seen) {
    final v = hour < s.values.length ? (s.values[hour] ?? 0) : 0.0;
    final u =
        _median([
          for (final h in seen) h < s.values.length ? (s.values[h] ?? 0) : 0.0,
        ]) ??
        0;
    if (v <= 0 && u <= 0) return null;
    return _Delta(s, v, u);
  }

  String _insight(
    List<_Delta> deltas,
    double? diff,
    double? pct,
    double sameWay,
    String noun,
  ) {
    if (diff == null || pct == null) {
      return 'Not enough hours yet to know the usual level of this row.';
    }
    if (pct.abs() < 10) {
      return 'This hour is close to usual (${fmtSignedPct(pct)}). '
          'Nothing stands out.';
    }
    final rising = diff >= 0;
    final movers = deltas
        .where((d) => rising ? d.diff > 0 : d.diff < 0)
        .toList();
    final head = '${fmtSignedPct(pct)} vs usual (${_signedKwh(diff)} kWh). ';
    if (movers.isEmpty || sameWay <= 0) {
      return '$head No single $noun explains it.';
    }
    final top = movers.first;
    final share = top.diff.abs() / sameWay * 100;
    final b = StringBuffer(head)
      ..write(share >= 50 ? 'Mostly from ' : 'Largest part from ')
      ..write(top.src.label);
    if (top.src.detail != null) b.write(' (${top.src.detail})');
    b.write(
      ': ${fmtKwh(top.value)} kWh vs its usual ${fmtKwh(top.usual)} '
      '(${_signedKwh(top.diff)}), ${fmtPct(share)} of the '
      '${rising ? 'rise' : 'drop'}.',
    );
    if (movers.length > 1) {
      final second = movers[1];
      final s2 = second.diff.abs() / sameWay * 100;
      if (s2 >= 15) {
        b.write(
          ' Then ${second.src.label} (${_signedKwh(second.diff)}, ${fmtPct(s2)}).',
        );
      }
    }
    if (!rising && top.value <= 0) {
      b.write(' It read 0 kWh: stopped or missing data?');
    }
    return b.toString();
  }
}

class _TitleBar extends StatelessWidget {
  final Widget lead;
  final String title;
  final String subtitle;

  const _TitleBar({
    required this.lead,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 4, height: 20, color: Ucs.elec),
        const SizedBox(width: 10),
        lead,
        const SizedBox(width: 10),
        Text(title, style: Ucs.t18()),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t13(color: Ucs.muted),
          ),
        ),
        IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, color: Ucs.muted),
        ),
      ],
    );
  }
}

class _Kpi {
  final String label;
  final String value;
  final String unit;
  final Color? color;
  final bool accent;
  final String? tooltip;

  const _Kpi(
    this.label,
    this.value,
    this.unit, {
    this.color,
    this.accent = false,
    this.tooltip,
  });
}

class _KpiRow extends StatelessWidget {
  final List<_Kpi> items;

  const _KpiRow({required this.items});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Tooltip(
              message: items[i].tooltip ?? '',
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                color: items[i].accent
                    ? (items[i].color ?? Ucs.elec).withValues(alpha: .12)
                    : Ucs.bg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(items[i].label, style: electricityCaps()),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: items[i].value,
                            style: Ucs.t18(color: items[i].color ?? Ucs.text)
                                .copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: _tabular,
                                ),
                          ),
                          if (items[i].unit.isNotEmpty)
                            TextSpan(
                              text: '  ${items[i].unit}',
                              style: Ucs.t11(color: Ucs.muted),
                            ),
                        ],
                      ),
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Insight extends StatelessWidget {
  final String text;
  final Color color;

  const _Insight({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Ucs.t13())),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _Section({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Ucs.bg.withValues(alpha: .5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: Ucs.elec.withValues(alpha: .10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: Ucs.t11(
                      w: FontWeight.w700,
                    ).copyWith(fontSize: 12, letterSpacing: .8),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(10), child: child),
        ],
      ),
    );
  }
}

/// 24 cột kWh của dòng: giờ đang xem tô đậm, đường gạch = mức thường.
class _DayBars extends StatelessWidget {
  final List<double?> values;
  final int hour;
  final double? usual;
  final HourContext hours;
  final Color color;

  const _DayBars({
    required this.values,
    required this.hour,
    required this.usual,
    required this.hours,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final vals = [
      for (var h = 0; h < 24; h++)
        h < values.length && !hours.isFuture(h) ? (values[h] ?? 0) : 0.0,
    ];
    final maxV = math.max(vals.fold<double>(0, math.max), usual ?? 0) * 1.12;
    const chartH = 150.0;

    return Column(
      children: [
        SizedBox(
          height: chartH,
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var h = 0; h < 24; h++)
                      Expanded(
                        child: Tooltip(
                          message: hours.isFuture(h)
                              ? '${_hh(h)} · not yet'
                              : '${_hh(h)} · ${fmtKwh(vals[h])} kWh',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (h == hour)
                                  Text(
                                    fmtKwh(vals[h]),
                                    style: Ucs.t11(
                                      color: color,
                                      w: FontWeight.w800,
                                    ),
                                  ),
                                Container(
                                  height: maxV <= 0
                                      ? 0
                                      : (chartH - 18) * vals[h] / maxV,
                                  decoration: BoxDecoration(
                                    color: h == hour
                                        ? color
                                        : Ucs.elec.withValues(alpha: .32),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(2),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (usual != null && maxV > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: (chartH - 18) * usual! / maxV,
                    child: CustomPaint(
                      size: Size(c.maxWidth, 1.5),
                      painter: const _DashPainter(Ucs.text),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Container(height: 1, color: Ucs.border),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var h = 0; h < 24; h++)
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 3,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      color: _bandColor(hours.bandOf(h)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$h',
                      textAlign: TextAlign.center,
                      style: Ucs.t11(
                        color: h == hour ? color : Ucs.muted,
                        w: h == hour ? FontWeight.w800 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DashPainter extends CustomPainter {
  final Color color;

  const _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: .7)
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + 5, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Bảng nguồn: mỗi box một dòng, có 24 cột nhỏ để thấy box đó bình thường
/// cao sẵn hay chỉ vọt lên đúng giờ này. Tiêu đề và các dòng dùng chung
/// [_layout] -> cột luôn thẳng hàng.
class _SourceTable extends StatelessWidget {
  final List<_Delta> deltas;
  final int hour;
  final HourContext hours;
  final double sameWay;
  final bool rising;
  final String noun;
  final ValueChanged<_Delta>? onOpen;

  const _SourceTable({
    required this.deltas,
    required this.hour,
    required this.hours,
    required this.sameWay,
    required this.rising,
    required this.noun,
    this.onOpen,
  });

  static const int _max = 12;
  static const double _numW = 84;
  static const double _pctW = 56;

  @override
  Widget build(BuildContext context) {
    if (deltas.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No $noun data for this hour',
            style: Ucs.t13(color: Ucs.muted),
          ),
        ),
      );
    }
    final shown = deltas.take(_max).toList();
    final more = deltas.length - shown.length;
    final head = electricityCaps();
    Widget right(String t) => Text(t, textAlign: TextAlign.right, style: head);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: _layout(
            no: const SizedBox.shrink(),
            box: Text(noun.toUpperCase(), style: head),
            spark: Text('TODAY BY HOUR', style: head),
            now: right('THIS HOUR'),
            usual: right('USUAL'),
            change: right('CHANGE'),
            share: Text(
              rising ? '% OF THE RISE' : '% OF THE DROP',
              style: head,
            ),
            open: const SizedBox.shrink(),
          ),
        ),
        Container(height: 1, color: Ucs.border),
        for (final (i, d) in shown.indexed) _row(i, d),
        if (more > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 8, 0, 0),
            child: Text(
              '+$more more with smaller changes',
              style: Ucs.t11(color: Ucs.muted),
            ),
          ),
      ],
    );
  }

  /// Khung cột chung của tiêu đề và mọi dòng.
  Widget _layout({
    required Widget no,
    required Widget box,
    required Widget spark,
    required Widget now,
    required Widget usual,
    required Widget change,
    required Widget share,
    required Widget open,
  }) {
    return Row(
      children: [
        SizedBox(width: 28, child: no),
        Expanded(flex: 30, child: box),
        const SizedBox(width: 12),
        Expanded(flex: 26, child: spark),
        SizedBox(width: _numW, child: now),
        SizedBox(width: _numW, child: usual),
        SizedBox(width: _numW, child: change),
        const SizedBox(width: 28),
        Expanded(flex: 30, child: share),
        SizedBox(width: 32, child: open),
      ],
    );
  }

  Widget _row(int i, _Delta d) {
    final same = rising ? d.diff > 0 : d.diff < 0;
    final share = same && sameWay > 0 ? d.diff.abs() / sameWay * 100 : null;
    final dc = d.diff >= 0 ? Ucs.warn : Ucs.water;
    final strong = share != null && share >= 30;
    final canOpen = onOpen != null && d.src.boxDeviceId != null;
    final num = Ucs.t13(w: FontWeight.w700).copyWith(fontFeatures: _tabular);
    final top = deltas.isEmpty || sameWay <= 0
        ? 0.0
        : deltas.first.diff.abs() / sameWay * 100;

    return InkWell(
      onTap: canOpen ? () => onOpen!(d) : null,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: strong ? dc.withValues(alpha: .07) : null,
          border: const Border(
            bottom: BorderSide(color: Ucs.border, width: .5),
          ),
        ),
        child: _layout(
          no: Text(
            '${i + 1}',
            style: Ucs.t11(color: Ucs.muted, w: FontWeight.w700),
          ),
          box: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                d.src.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t13(w: FontWeight.w600),
              ),
              if (d.src.detail != null)
                Text(
                  d.src.detail!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ucs.t11(color: Ucs.muted),
                ),
            ],
          ),
          spark: _MicroBars(
            values: d.src.values,
            hour: hour,
            hours: hours,
            color: dc,
          ),
          now: Text(fmtKwh(d.value), textAlign: TextAlign.right, style: num),
          usual: Text(
            fmtKwh(d.usual),
            textAlign: TextAlign.right,
            style: num.copyWith(color: Ucs.muted, fontWeight: FontWeight.w500),
          ),
          change: Text(
            _signedKwh(d.diff),
            textAlign: TextAlign.right,
            style: num.copyWith(
              color: d.diff.abs() < .5 ? Ucs.muted : dc,
              fontWeight: FontWeight.w800,
            ),
          ),
          share: Row(
            children: [
              Expanded(
                child: Container(
                  height: 8,
                  color: ElectricityColors.track,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    // Dòng lớn nhất = đầy thanh.
                    widthFactor: share == null || top <= 0
                        ? 0
                        : (share / top).clamp(0.0, 1.0),
                    child: Container(color: dc.withValues(alpha: .85)),
                  ),
                ),
              ),
              SizedBox(
                width: _pctW,
                child: Text(
                  share == null ? '–' : fmtPct(share),
                  textAlign: TextAlign.right,
                  style: num.copyWith(
                    color: share == null
                        ? Ucs.muted
                        : strong
                        ? dc
                        : Ucs.text,
                  ),
                ),
              ),
            ],
          ),
          open: canOpen
              ? const Tooltip(
                  message: 'Open trend chart of this box',
                  child: Icon(
                    Icons.show_chart_rounded,
                    size: 16,
                    color: Ucs.muted,
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// 24 cột nhỏ của 1 nguồn, giờ đang xem tô màu.
class _MicroBars extends StatelessWidget {
  final List<double?> values;
  final int hour;
  final HourContext hours;
  final Color color;

  const _MicroBars({
    required this.values,
    required this.hour,
    required this.hours,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final vals = [
      for (var h = 0; h < 24; h++)
        h < values.length && !hours.isFuture(h) ? (values[h] ?? 0) : 0.0,
    ];
    final maxV = vals.fold<double>(0, math.max);
    return SizedBox(
      height: 22,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var h = 0; h < 24; h++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: .5),
                child: Container(
                  height: maxV <= 0 ? 0 : math.max(1, 22 * vals[h] / maxV),
                  color: h == hour
                      ? color
                      : hours.isFuture(h)
                      ? Colors.transparent
                      : Ucs.muted.withValues(alpha: .35),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

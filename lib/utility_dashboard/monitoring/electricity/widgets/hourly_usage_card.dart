import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'purpose_table_card.dart' show PurposeIcon;

/// "Hourly profile": bản đồ nhiệt kWh theo giờ trong ngày (0..23), mỗi dòng
/// là một hạng mục. Ô càng đậm = giờ đó dùng càng nhiều (so trong chính dòng
/// đó). Giờ đêm (khung thấp điểm) tô nền riêng -> thấy ngay tải nền chạy
/// suốt đêm.
///
/// Tuần / tháng: mỗi ô = tổng các ngày của kỳ ở giờ đó.
class HourlyUsageCard extends StatelessWidget {
  final PowerUsageResponse data;
  final PowerPeriod period;

  const HourlyUsageCard({super.key, required this.data, required this.period});

  @override
  Widget build(BuildContext context) {
    final hours = HourContext.of(data, period);
    final rows = _purposeRows(data);
    final total = rows.isEmpty ? null : _totalOf(rows);
    final flags = [for (final r in rows) _detectUnusual(r.values, hours)];
    final totalFlags = total == null
        ? const <_Flag?>[]
        : _detectUnusual(total.values, hours);

    // Danh sách bất thường cho dòng tóm tắt (nặng nhất trước).
    final found = <(String, int, _Flag)>[
      for (final (i, r) in rows.indexed)
        for (var h = 0; h < 24; h++)
          if (flags[i][h] case final f?) (r.label, h, f),
    ]..sort((a, b) => b.$3.severity.compareTo(a.$3.severity));

    final subtitle = StringBuffer('kWh by hour · ')
      ..write(formatPlantSpan(data.from, data.to));
    if (hours.days > 1) {
      subtitle.write(' · each cell = sum of ${hours.days} days');
    }

    return ElectricityCard(
      title: 'Hourly profile',
      subtitle: subtitle.toString(),
      accent: _cellColor,
      trailing: rows.isEmpty ? null : _UnusualBadge(count: found.length),
      child: rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No hourly data yet (backend without hourOfDay)',
                style: Ucs.t13(color: Ucs.muted),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (found.isNotEmpty) ...[
                  _UnusualStrip(found: found),
                  const SizedBox(height: 6),
                ],
                _AxisRow(hours: hours),
                for (final (i, r) in rows.indexed)
                  _HeatRow(row: r, hours: hours, flags: flags[i]),
                _HeatRow(
                  row: total!,
                  hours: hours,
                  total: true,
                  flags: totalFlags,
                ),
                const SizedBox(height: 8),
                _Legend(
                  hours: hours,
                  kinds: {for (final (_, _, f) in found) f.kind},
                ),
              ],
            ),
    );
  }

  static List<_RowData> _purposeRows(PowerUsageResponse data) => [
    for (final r in resolvePurposeRows(data.byPurpose))
      if (r.mapped && r.purpose!.hourOfDay.length == 24)
        _RowData(
          label: r.slot.label,
          lead: PurposeIcon(slot: r.slot, size: 22),
          color: _cellColor,
          values: r.purpose!.hourOfDay,
        ),
  ];

  static _RowData _totalOf(List<_RowData> rows) {
    final values = List<double>.filled(24, 0);
    for (final r in rows) {
      for (var h = 0; h < 24; h++) {
        values[h] += r.values[h] ?? 0;
      }
    }
    return _RowData(
      label: 'Total',
      lead: const SizedBox(width: 22),
      color: Ucs.text,
      values: values,
    );
  }
}

/// Màu khung giá: dùng chung ElectricityColors (cùng Supply mix / Bill
/// period / Peak hours).
const Color _peakMark = ElectricityColors.highPeak;
const Color _normalMark = ElectricityColors.normal;
const Color _lowMark = ElectricityColors.lowPeak;

/// Màu ô của dòng hạng mục: một màu chung.
const Color _cellColor = Ucs.elec; // màu điện

const double _labelWidth = 190;

/// Nền cột giờ đêm (khung thấp điểm).
final Color _nightTint = _lowMark.withValues(alpha: .08);

const double _cellHeight = 26;

/// Khung giá từng giờ, giờ hiện tại (ngày đang chạy), số ngày của kỳ.
class HourContext {
  final List<String> bands;

  /// Ngày đang chạy: giờ >= endHour chưa có số.
  final int? endHour;
  final int days;

  const HourContext({required this.bands, this.endHour, this.days = 1});

  static HourContext of(PowerUsageResponse data, PowerPeriod period) {
    final from = PlantTime.tryParse(data.from);
    final to = PlantTime.tryParse(data.to);
    var days = 1;
    int? endHour;
    if (from != null && to != null) {
      final a = DateTime(from.year, from.month, from.day, from.hour);
      final b = DateTime(to.year, to.month, to.day, to.hour);
      days = math.max(1, (b.difference(a).inHours / 24).ceil());
      if (period == PowerPeriod.day && !to.isMidnight) endHour = to.hour;
    }
    return HourContext(
      bands: data.hourBands.length == 24 ? data.hourBands : const [],
      endHour: endHour,
      days: days,
    );
  }

  String bandOf(int h) => h < bands.length ? bands[h] : '';

  bool isPeak(int h) => bandOf(h) == 'HIGH_PEAK';

  /// Giờ đêm = khung thấp điểm; chưa có bảng giá -> 22h..3h.
  bool isNight(int h) =>
      bands.isEmpty ? (h >= 22 || h < 4) : bandOf(h) == 'LOW_PEAK';

  bool isFuture(int h) => endHour != null && h >= endHour!;

  String bandLabel(int h) => switch (bandOf(h)) {
    'HIGH_PEAK' => 'High-peak',
    'LOW_PEAK' => 'Low-peak',
    'NORMAL' => 'Normal',
    _ => '',
  };
}

class _RowData {
  final String label;
  final Widget lead;
  final Color color;
  final List<double?> values;

  const _RowData({
    required this.label,
    required this.lead,
    required this.color,
    required this.values,
  });
}

/// `312`, `1.2k`, `18k`.
String _compact(double v) {
  if (v >= 10000) return '${(v / 1000).toStringAsFixed(0)}k';
  if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
  return v.toStringAsFixed(0);
}

String _hh(int h) => '${h.toString().padLeft(2, '0')}:00';

class _AxisRow extends StatelessWidget {
  final HourContext hours;

  const _AxisRow({required this.hours});

  @override
  Widget build(BuildContext context) {
    final tick = Ucs.t11(color: Ucs.muted, w: FontWeight.w600);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _labelWidth,
            child: Text('HOUR', style: electricityCaps()),
          ),
          for (var h = 0; h < 24; h++)
            Expanded(
              child: Container(
                color: hours.isNight(h) ? _nightTint : null,
                padding: const EdgeInsets.only(right: 2),
                child: Column(
                  children: [
                    Text(
                      '$h',
                      style: hours.isFuture(h)
                          ? tick.copyWith(color: Ucs.chartRef)
                          : tick,
                    ),
                    const SizedBox(height: 3),
                    Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: switch (hours.bandOf(h)) {
                          'HIGH_PEAK' => _peakMark,
                          'LOW_PEAK' => _lowMark,
                          'NORMAL' => _normalMark,
                          _ => Ucs.border,
                        },
                        borderRadius: BorderRadius.circular(1),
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

class _HeatRow extends StatelessWidget {
  final _RowData row;
  final HourContext hours;
  final bool total;
  final List<_Flag?> flags;

  const _HeatRow({
    required this.row,
    required this.hours,
    required this.flags,
    this.total = false,
  });

  @override
  Widget build(BuildContext context) {
    var max = 0.0;
    var busiest = -1;
    for (var h = 0; h < 24; h++) {
      final v = row.values[h] ?? 0;
      if (v > max) {
        max = v;
        busiest = h;
      }
    }
    final labelStyle = total
        ? Ucs.t13(w: FontWeight.w800)
        : Ucs.t13(w: FontWeight.w600);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border(
          top: total ? const BorderSide(color: Ucs.border) : BorderSide.none,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _labelWidth,
            child: Row(
              children: [
                row.lead,
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    row.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                ),
              ],
            ),
          ),
          for (var h = 0; h < 24; h++)
            Expanded(
              child: Container(
                color: hours.isNight(h) ? _nightTint : null,
                padding: const EdgeInsets.fromLTRB(0, 3, 2, 3),
                child: _Cell(
                  value: row.values[h],
                  max: max,
                  color: total ? _cellColor : row.color,
                  hour: h,
                  hours: hours,
                  busiest: h == busiest,
                  rowLabel: row.label,
                  flag: h < flags.length ? flags[h] : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final double? value;
  final double max;
  final Color color;
  final int hour;
  final HourContext hours;
  final bool busiest;
  final String rowLabel;
  final _Flag? flag;

  const _Cell({
    required this.value,
    required this.max,
    required this.color,
    required this.hour,
    required this.hours,
    required this.busiest,
    required this.rowLabel,
    this.flag,
  });

  @override
  Widget build(BuildContext context) {
    final flag = this.flag;
    final future = hours.isFuture(hour);
    final v = value ?? 0;
    final f = max <= 0 ? 0.0 : (v / max).clamp(0.0, 1.0);
    final empty = future || v <= 0;
    final band = hours.bandLabel(hour);

    final tip = future
        ? '$rowLabel · ${_hh(hour)}–${_hh(hour + 1)} · not yet'
        : [
            '$rowLabel · ${_hh(hour)}–${_hh(hour + 1)}'
                '${band.isEmpty ? '' : ' · $band'}',
            '${fmtKwh(v)} kWh'
                '${hours.days > 1 ? ' in ${hours.days} days '
                          '(≈${fmtKwh(v / hours.days)} kWh/day)' : ''}',
            if (flag case final f?) '${f.kind.icon} ${f.reason}',
            if (busiest) 'Busiest hour of this row',
          ].join('\n');

    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 150),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: _cellHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // Bất thường: màu đặc của loại; còn lại: nhiệt nhạt (lùi về
              // sau) để ô bất thường nổi lên ngay.
              color: empty
                  ? ElectricityColors.track
                  : flag != null
                  ? flag.kind.color
                  : color.withValues(alpha: .06 + .40 * f),
              borderRadius: BorderRadius.circular(3),
              border: flag != null
                  ? Border.all(color: Ucs.text, width: 1.5)
                  : null,
              boxShadow: flag == null
                  ? null
                  : [
                      BoxShadow(
                        color: flag.kind.color.withValues(alpha: .55),
                        blurRadius: 8,
                      ),
                    ],
            ),
            child: empty
                ? null
                : LayoutBuilder(
                    builder: (context, c) => c.maxWidth < 22
                        ? const SizedBox.shrink()
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: Text(
                                flag == null
                                    ? _compact(v)
                                    : '${flag.kind.icon}${_compact(v)}',
                                style: Ucs.t11(
                                  color: flag != null
                                      ? Ucs.bg
                                      : Ucs.text.withValues(
                                          alpha: .6 + .35 * f,
                                        ),
                                  w: flag != null
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ).copyWith(fontSize: 12),
                              ),
                            ),
                          ),
                  ),
          ),
          const SizedBox(height: 2),
          Container(
            height: 2,
            color: hours.isPeak(hour)
                ? _peakMark.withValues(alpha: future ? .3 : .9)
                : Colors.transparent,
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final HourContext hours;

  /// Chỉ chú thích loại bất thường đang có trên bảng.
  final Set<_FlagKind> kinds;

  const _Legend({required this.hours, required this.kinds});

  @override
  Widget build(BuildContext context) {
    final style = Ucs.t11();
    return Wrap(
      spacing: 18,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final a in const [.15, .4, .65, .9])
              Container(
                width: 12,
                height: 10,
                margin: const EdgeInsets.only(right: 2),
                color: _cellColor.withValues(alpha: a),
              ),
            const SizedBox(width: 4),
            Text('darker = more kWh', style: style),
          ],
        ),
        for (final k in _FlagKind.values)
          if (kinds.contains(k))
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 18,
                  height: 12,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: k.color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    k.icon,
                    style: Ucs.t11(
                      color: Ucs.bg,
                      w: FontWeight.w800,
                    ).copyWith(fontSize: 9, height: 1),
                  ),
                ),
                const SizedBox(width: 6),
                Text(k.legend, style: style.copyWith(color: k.color)),
              ],
            ),
        if (hours.bands.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (c, t) in const [
                (_peakMark, 'High peak'),
                (_normalMark, 'Normal'),
                (_lowMark, 'Low peak'),
              ]) ...[
                Container(width: 14, height: 3, color: c),
                const SizedBox(width: 4),
                Text(t, style: style.copyWith(color: c)),
                const SizedBox(width: 10),
              ],
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 10,
              color: _lowMark.withValues(alpha: .35),
            ),
            const SizedBox(width: 6),
            Text('night', style: style),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// UNUSUAL HOURS
// ============================================================

enum _FlagKind {
  /// Giờ cao điểm dùng nhiều hơn giờ thường -> tốn tiền.
  peak('⚡', 'high-peak above normal hours', ElectricityColors.highPeak),

  /// Cao vọt so với giờ điển hình của chính dòng đó.
  spike('▲', 'spike vs typical hour', Ucs.warn),

  /// Tụt mạnh: máy dừng / thiếu dữ liệu?
  drop('▼', 'drop vs typical hour', Ucs.water);

  const _FlagKind(this.icon, this.legend, this.color);

  final String icon;
  final String legend;
  final Color color;
}

class _Flag {
  final _FlagKind kind;

  /// % lệch so với mốc (dùng sắp xếp và hiển thị).
  final double pct;
  final String reason;

  const _Flag(this.kind, this.pct, this.reason);

  /// Cao điểm & tăng vọt xếp trước tụt.
  double get severity => pct.abs() + (kind == _FlagKind.drop ? 0 : 100);
}

/// Lệch tối thiểu so với giờ điển hình (median của dòng).
const double _spikePct = 25;

/// Giờ cao điểm vượt trung bình giờ thường bao nhiêu % thì báo.
const double _peakPct = 10;

/// Lệch tuyệt đối tối thiểu (kWh / ngày) -> dòng nhỏ (Other) không báo nhiễu.
const double _minKwhPerDay = 15;

/// Đánh dấu giờ bất thường của một dòng (chỉ giờ đã có số).
List<_Flag?> _detectUnusual(List<double?> values, HourContext hours) {
  final out = List<_Flag?>.filled(24, null);
  final seen = <double>[];
  final normal = <double>[];
  for (var h = 0; h < 24 && h < values.length; h++) {
    final v = values[h];
    if (hours.isFuture(h) || v == null || v <= 0) continue;
    seen.add(v);
    if (hours.bandOf(h) == 'NORMAL') normal.add(v);
  }
  if (seen.length < 6) return out;

  final sorted = [...seen]..sort();
  final mid = sorted.length ~/ 2;
  final median = sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
  final normalAvg = normal.isEmpty
      ? null
      : normal.reduce((a, b) => a + b) / normal.length;
  final minAbs = _minKwhPerDay * hours.days;

  for (var h = 0; h < 24 && h < values.length; h++) {
    final v = values[h];
    if (hours.isFuture(h) || v == null || v <= 0 || median <= 0) continue;
    final dev = (v - median) / median * 100;
    final abs = (v - median).abs();

    if (dev >= _spikePct && abs >= minAbs) {
      out[h] = _Flag(
        _FlagKind.spike,
        dev,
        '${fmtSignedPct(dev)} vs typical hour (${fmtKwh(median)} kWh)',
      );
    } else if (hours.isPeak(h) &&
        normalAvg != null &&
        normalAvg > 0 &&
        (v - normalAvg) / normalAvg * 100 >= _peakPct &&
        (v - normalAvg) >= minAbs) {
      final d = (v - normalAvg) / normalAvg * 100;
      out[h] = _Flag(
        _FlagKind.peak,
        d,
        'High-peak hour ${fmtSignedPct(d)} vs normal-hour average '
        '(${fmtKwh(normalAvg)} kWh) – costs more',
      );
    } else if (dev <= -_spikePct && abs >= minAbs) {
      out[h] = _Flag(
        _FlagKind.drop,
        dev,
        '${fmtSignedPct(dev)} vs typical hour (${fmtKwh(median)} kWh) – '
        'stopped or missing data?',
      );
    }
  }
  return out;
}

/// Badge tiêu đề: `⚠ 3 unusual hours` / `✓ No unusual hours`.
class _UnusualBadge extends StatelessWidget {
  final int count;

  const _UnusualBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final ok = count == 0;
    final color = ok ? Ucs.good : Ucs.warn;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        border: Border.all(color: color.withValues(alpha: .6)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            ok
                ? 'No unusual hours'
                : '$count unusual hour${count == 1 ? '' : 's'}',
            style: Ucs.t11(color: color, w: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Dòng tóm tắt: mỗi bất thường một chip `▲ Heat furnace 16:00 +45%`.
class _UnusualStrip extends StatelessWidget {
  final List<(String, int, _Flag)> found;

  const _UnusualStrip({required this.found});

  static const int _max = 5;

  @override
  Widget build(BuildContext context) {
    final shown = found.take(_max).toList();
    final more = found.length - shown.length;
    return SizedBox(
      height: 24,
      child: Row(
        children: [
          Expanded(
            child: ClipRect(
              child: Wrap(
                spacing: 6,
                clipBehavior: Clip.hardEdge,
                children: [
                  for (final (label, h, f) in shown)
                    Tooltip(
                      message: '$label · ${_hh(h)}\n${f.reason}',
                      child: Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: f.kind.color.withValues(alpha: .14),
                          border: Border(
                            left: BorderSide(color: f.kind.color, width: 3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              f.kind.icon,
                              style: Ucs.t11(
                                color: f.kind.color,
                                w: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '$label  ${_hh(h)}',
                              style: Ucs.t11(
                                color: Ucs.text,
                                w: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              fmtSignedPct(f.pct),
                              style: Ucs.t11(
                                color: f.kind.color,
                                w: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (more > 0) Text('+$more more', style: Ucs.t11(color: Ucs.muted)),
        ],
      ),
    );
  }
}

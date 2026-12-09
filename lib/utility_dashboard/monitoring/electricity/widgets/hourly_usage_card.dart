import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'hour_detail_dialog.dart';
import 'purpose_table_card.dart' show OpenMeterCallback, PurposeIcon;

/// "Hourly profile": bản đồ nhiệt kWh theo giờ trong ngày (0..23), mỗi dòng
/// là một hạng mục. Ô càng đậm = giờ đó dùng càng nhiều (so trong chính dòng
/// đó). Giờ đêm (khung thấp điểm) tô nền riêng -> thấy ngay tải nền chạy
/// suốt đêm.
///
/// Tuần / tháng: mỗi ô = tổng các ngày của kỳ ở giờ đó.
class HourlyUsageCard extends StatelessWidget {
  final PowerUsageResponse data;
  final PowerPeriod period;

  /// Bấm 1 box trong bảng chi tiết giờ -> mở chart của box.
  final OpenMeterCallback? onOpenMeter;

  /// true: lấp đầy chiều cao cha (bố cục 1 trang) - ô giãn cao theo chỗ
  /// trống, tối đa [_maxCellHeight].
  final bool expand;

  const HourlyUsageCard({
    super.key,
    required this.data,
    required this.period,
    this.onOpenMeter,
    this.expand = false,
  });

  /// Cao tối thiểu khi [expand] (tiêu đề + trục + 8 dòng + chú thích).
  static const double minHeight = 300;

  @override
  Widget build(BuildContext context) {
    final hours = HourContext.of(data, period);
    final rows = _purposeRows(data);
    final total = rows.isEmpty ? null : _totalOf(rows);
    final checks = [for (final r in rows) _detectUnusual(r.values, hours)];
    final totalCheck = total == null
        ? const _RowCheck.none()
        : _detectUnusual(total.values, hours);

    // Danh sách bất thường cho dòng tóm tắt (nặng nhất trước).
    final found = <(String, int, _Flag)>[
      for (final (i, r) in rows.indexed)
        for (var h = 0; h < 24; h++)
          if (checks[i].flags[h] case final f?) (r.label, h, f),
    ]..sort((a, b) => b.$3.severity.compareTo(a.$3.severity));

    final subtitle = StringBuffer('kWh by hour · ')
      ..write(formatPlantSpan(data.from, data.to));
    if (hours.days > 1) {
      subtitle.write(' · each cell = sum of ${hours.days} days');
    }

    // Mọi dòng (hạng mục + Total) cùng 1 chiều cao ô.
    Widget heatRows(double cellHeight) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, r) in rows.indexed)
          _HeatRow(
            row: r,
            hours: hours,
            check: checks[i],
            cellHeight: cellHeight,
            onTap: (h) => _open(context, r, checks[i], hours, h),
          ),
        if (total != null)
          _HeatRow(
            row: total,
            hours: hours,
            total: true,
            check: totalCheck,
            cellHeight: cellHeight,
            onTap: (h) => _open(context, total, totalCheck, hours, h),
          ),
      ],
    );

    return ElectricityCard(
      title: 'Hourly profile',
      subtitle: subtitle.toString(),
      accent: _cellColor,
      expand: expand && rows.isNotEmpty,
      trailingMaxWidth: 760,
      // Bất thường nằm ngay trên dòng tiêu đề (không tốn thêm 1 dòng).
      trailing: rows.isEmpty
          ? null
          : found.isEmpty
          ? const _UnusualBadge(count: 0)
          : _UnusualStrip(
              found: found,
              onTap: (label, h) {
                final i = rows.indexWhere((r) => r.label == label);
                if (i >= 0) _open(context, rows[i], checks[i], hours, h);
              },
            ),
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
                _AxisRow(hours: hours),
                if (expand)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final n = rows.length + 1;
                        final cell = (c.maxHeight / n - _rowChrome).clamp(
                          _cellHeight,
                          _maxCellHeight,
                        );
                        return ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            maxHeight: double.infinity,
                            child: heatRows(cell),
                          ),
                        );
                      },
                    ),
                  )
                else
                  heatRows(_cellHeight),
                const SizedBox(height: 5),
                _Legend(
                  hours: hours,
                  kinds: {for (final (_, _, f) in found) f.kind},
                ),
              ],
            ),
    );
  }

  /// Bấm 1 ô -> bảng "tại sao giờ này cao / thấp, do box nào".
  void _open(
    BuildContext context,
    _RowData row,
    _RowCheck check,
    HourContext hours,
    int h,
  ) {
    showHourDetail(
      context,
      rowLabel: row.label,
      lead: row.lead,
      hour: h,
      hours: hours,
      span: formatPlantSpan(data.from, data.to),
      values: row.values,
      usual: check.usual,
      sources: row.sources,
      sourceKind: row.sourceKind,
      note: row.note,
      onOpenMeter: onOpenMeter,
    );
  }

  static List<_RowData> _purposeRows(PowerUsageResponse data) => [
    for (final r in resolvePurposeRows(data.byPurpose))
      if (r.mapped && r.purpose!.hourOfDay.length == 24)
        _purposeRow(r.slot, r.purpose!),
  ];

  /// Nguồn của 1 hạng mục: từng box nếu BE có kWh theo giờ của meter,
  /// không thì từng fac.
  static _RowData _purposeRow(PurposeSlot slot, PowerPurposeUsage p) {
    final meters = <HourSource>[
      for (final pf in p.byFactory)
        for (final m in pf.meters)
          if (m.hourOfDay.length == 24)
            HourSource(
              label: m.label.isEmpty ? m.boxDeviceId : m.label,
              detail: [
                ElectricityColors.label(pf.facId),
                ?m.costCenter,
              ].join(' · '),
              facId: pf.facId,
              boxDeviceId: m.boxDeviceId,
              values: m.hourOfDay,
            ),
    ];
    final byBox = meters.isNotEmpty;
    return _RowData(
      label: slot.label,
      lead: PurposeIcon(slot: slot, size: 22),
      color: _cellColor,
      values: p.hourOfDay,
      sourceKind: byBox ? 'box' : 'factory',
      note: byBox
          ? null
          : 'Per-box hours need the latest backend; showing factories.',
      sources: byBox
          ? meters
          : [
              for (final pf in p.byFactory)
                if (pf.hourOfDay.length == 24)
                  HourSource(
                    label: ElectricityColors.label(pf.facId),
                    detail: '${pf.meters.length} box(es)',
                    facId: pf.facId,
                    values: pf.hourOfDay,
                  ),
            ],
    );
  }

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
      sourceKind: 'purpose',
      sources: [
        for (final r in rows) HourSource(label: r.label, values: r.values),
      ],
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

/// Cột "USUAL": mức thường của dòng (mốc để so ô bất thường).
const double _usualWidth = 58;

const String _usualTip =
    'Usual = the middle value of this row\'s hours so far '
    '(half the hours are above, half below).\n'
    '▲ cell is ≥25% above it, ▼ cell is ≥50% below it.';

/// Nền cột giờ đêm (khung thấp điểm).
final Color _nightTint = _lowMark.withValues(alpha: .08);

const double _cellHeight = 21;

/// Ô giãn tối đa khi card lấp đầy chiều cao (tránh ô quá to trên TV).
const double _maxCellHeight = 34;

/// Phần cao ngoài ô của 1 dòng: đệm trên/dưới (2 + 1) + vạch cao điểm (2 + 2).
const double _rowChrome = 7;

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

  /// Nguồn góp vào dòng (box / fac / hạng mục) cho bảng chi tiết giờ.
  final List<HourSource> sources;
  final String sourceKind;
  final String? note;

  const _RowData({
    required this.label,
    required this.lead,
    required this.color,
    required this.values,
    required this.sources,
    required this.sourceKind,
    this.note,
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
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 3),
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
          SizedBox(
            width: _usualWidth,
            child: Tooltip(
              message: _usualTip,
              child: Row(
                children: [
                  Text('USUAL', style: electricityCaps()),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 11,
                    color: Ucs.muted,
                  ),
                ],
              ),
            ),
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
  final _RowCheck check;
  final ValueChanged<int> onTap;
  final double cellHeight;

  const _HeatRow({
    required this.row,
    required this.hours,
    required this.check,
    required this.onTap,
    required this.cellHeight,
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
          SizedBox(
            width: _usualWidth,
            child: Tooltip(
              message: check.usual == null
                  ? 'Not enough hours yet to know the usual level'
                  : '${row.label}: usual ${fmtKwh(check.usual!)} kWh per hour'
                        '\n$_usualTip',
              child: Text(
                check.usual == null ? '–' : _compact(check.usual!),
                style: Ucs.t13(
                  color: Ucs.muted,
                  w: total ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
          for (var h = 0; h < 24; h++)
            Expanded(
              child: Container(
                color: hours.isNight(h) ? _nightTint : null,
                padding: const EdgeInsets.fromLTRB(0, 2, 2, 1),
                child: _Cell(
                  value: row.values[h],
                  max: max,
                  color: total ? _cellColor : row.color,
                  hour: h,
                  hours: hours,
                  busiest: h == busiest,
                  rowLabel: row.label,
                  flag: h < check.flags.length ? check.flags[h] : null,
                  onTap: () => onTap(h),
                  height: cellHeight,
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
  final VoidCallback onTap;
  final double height;

  const _Cell({
    required this.height,
    required this.value,
    required this.max,
    required this.color,
    required this.hour,
    required this.hours,
    required this.busiest,
    required this.rowLabel,
    required this.onTap,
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
            'Click to see why (which box)',
          ].join('\n');

    final cell = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: height,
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
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              flag == null
                                  ? _compact(v)
                                  : '${flag.kind.icon}${_compact(v)}',
                              style: Ucs.t11(
                                color: flag != null
                                    ? Ucs.bg
                                    : Ucs.text.withValues(alpha: .6 + .35 * f),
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
    );

    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 150),
      child: future
          ? cell
          : MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(onTap: onTap, child: cell),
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
  peak(
    '⚡',
    'high-peak hour ≥10% above normal hours (costs more)',
    ElectricityColors.highPeak,
  ),

  /// Cao vọt so với mức thường của chính dòng đó.
  spike('▲', '≥25% above usual', Ucs.warn),

  /// Tụt sâu: máy dừng / thiếu dữ liệu?
  drop('▼', '≥50% below usual (stopped?)', Ucs.water);

  const _FlagKind(this.icon, this.legend, this.color);

  final String icon;
  final String legend;
  final Color color;
}

class _Flag {
  final _FlagKind kind;

  /// kWh của giờ đó và mốc đem so (usual, hoặc TB giờ thường với ⚡).
  final double value;
  final double base;

  const _Flag(this.kind, this.value, this.base);

  /// % lệch so với mốc.
  double get pct => (value - base) / base * 100;

  /// Tên mốc so sánh.
  String get baseLabel => kind == _FlagKind.peak ? 'normal-hour avg' : 'usual';

  String get reason => switch (kind) {
    _FlagKind.peak =>
      'High-peak hour: ${fmtKwh(value)} kWh vs normal-hour avg '
          '${fmtKwh(base)} kWh (${fmtSignedPct(pct)}) – costs more',
    _FlagKind.spike =>
      '${fmtKwh(value)} kWh vs usual ${fmtKwh(base)} kWh '
          '(${fmtSignedPct(pct)})',
    _FlagKind.drop =>
      '${fmtKwh(value)} kWh vs usual ${fmtKwh(base)} kWh '
          '(${fmtSignedPct(pct)}) – stopped or missing data?',
  };

  /// Cao điểm & tăng vọt xếp trước tụt.
  double get severity => pct.abs() + (kind == _FlagKind.drop ? 0 : 100);
}

/// Kết quả kiểm tra một dòng: mức thường + cờ từng giờ.
class _RowCheck {
  /// Mức thường (trung vị các giờ đã có số); null = chưa đủ giờ.
  final double? usual;
  final List<_Flag?> flags;

  const _RowCheck(this.usual, this.flags);

  const _RowCheck.none() : usual = null, flags = const [];
}

/// Cao hơn mức thường bao nhiêu % thì báo ▲.
const double _spikePct = 25;

/// Thấp hơn mức thường bao nhiêu % thì báo ▼ (chỉ báo tụt sâu).
const double _dropPct = 50;

/// Giờ cao điểm vượt trung bình giờ thường bao nhiêu % thì báo.
const double _peakPct = 10;

/// Lệch tuyệt đối tối thiểu (kWh / ngày) -> dòng nhỏ (Other) không báo nhiễu.
const double _minKwhPerDay = 15;

/// Đánh dấu giờ bất thường của một dòng (chỉ giờ đã có số).
_RowCheck _detectUnusual(List<double?> values, HourContext hours) {
  final out = List<_Flag?>.filled(24, null);
  final seen = <double>[];
  final normal = <double>[];
  for (var h = 0; h < 24 && h < values.length; h++) {
    final v = values[h];
    if (hours.isFuture(h) || v == null || v <= 0) continue;
    seen.add(v);
    if (hours.bandOf(h) == 'NORMAL') normal.add(v);
  }
  if (seen.length < 6) return _RowCheck(null, out);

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
      out[h] = _Flag(_FlagKind.spike, v, median);
    } else if (hours.isPeak(h) &&
        normalAvg != null &&
        normalAvg > 0 &&
        (v - normalAvg) / normalAvg * 100 >= _peakPct &&
        (v - normalAvg) >= minAbs) {
      out[h] = _Flag(_FlagKind.peak, v, normalAvg);
    } else if (dev <= -_dropPct && abs >= minAbs) {
      out[h] = _Flag(_FlagKind.drop, v, median);
    }
  }
  return _RowCheck(median, out);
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
  final void Function(String label, int hour) onTap;

  const _UnusualStrip({required this.found, required this.onTap});

  /// Nằm trên dòng tiêu đề -> tối đa 2 chip, còn lại `+N more`.
  static const int _max = 2;

  @override
  Widget build(BuildContext context) {
    final shown = found.take(_max).toList();
    final more = found.length - shown.length;
    return SizedBox(
      height: 24,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, (label, h, f)) in shown.indexed)
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                  child: Tooltip(
                    message:
                        '$label · ${_hh(h)}\n${f.reason}\n'
                        'Click to see which box',
                    child: InkWell(
                      onTap: () => onTap(label, h),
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
                              _compact(f.value),
                              style: Ucs.t11(
                                color: Ucs.text,
                                w: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'vs ${f.baseLabel} ${_compact(f.base)}',
                              style: Ucs.t11(color: Ucs.muted),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              fmtSignedPct(f.pct),
                              style: Ucs.t11(
                                color: f.kind.color,
                                w: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 14,
                              color: f.kind.color,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (more > 0) ...[
            const SizedBox(width: 8),
            Text('+$more more', style: Ucs.t11(color: Ucs.muted)),
          ],
        ],
      ),
    );
  }
}

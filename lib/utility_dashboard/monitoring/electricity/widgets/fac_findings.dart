import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import '../model/purpose_catalog.dart';
import 'electricity_style.dart';
import 'hourly_usage_card.dart' show HourContext;
import 'purpose_table_card.dart' show PurposeIcon;

/// "What stands out" của 1 xưởng, dạng báo cáo ngắn:
///
/// ```
/// [ Load by price band (kWh/h)                     ] [ Changes vs Dec 8 ]
///   Lighting  43 ▇▇▇  38 ▇▇  32 ▇  ⚡ 14% more in…    ↓ DB-03  -19.7%
/// ```
///
/// So khung giá bằng **kWh trung bình mỗi giờ** (không phải tổng) -> cao
/// điểm 2 giờ so công bằng với thấp điểm 10 giờ đêm. Câu giải thích dài chỉ
/// nằm trong tooltip.
class FacFindingsPanel extends StatelessWidget {
  final List<(PurposeSlot, PowerPurposeFactory)> slices;
  final HourContext hours;
  final String prevLabel;

  /// true: 2 khối xếp dọc (cột hẹp bên phải dialog); false: cạnh nhau.
  final bool vertical;

  const FacFindingsPanel({
    super.key,
    required this.slices,
    required this.hours,
    required this.prevLabel,
    this.vertical = false,
  });

  @override
  Widget build(BuildContext context) {
    final bandRows = [
      for (final (slot, pf) in slices)
        if (pf.hourOfDay.length == 24 && hours.bands.isNotEmpty)
          (slot, pf.hourOfDay, bandPerHour(pf.hourOfDay, hours)),
    ].where((r) => (r.$3.normal ?? 0) >= _minPerHour).toList();
    final changes = findChanges(slices: slices, prevLabel: prevLabel);

    final usage = _Block(
      title: 'When is power used?',
      note: 'expensive hours should be the lowest',
      child: bandRows.isEmpty
          ? _empty('No hourly data')
          : _BandSparkGrid(rows: bandRows, hours: hours),
    );
    final changeBlock = _Block(
      title: 'Changes vs $prevLabel',
      note:
          'purpose ≥ ${_risePct.toStringAsFixed(0)}% · '
          'box ≥ ${_boxRisePct.toStringAsFixed(0)}%',
      child: changes.isEmpty
          ? _empty('No big changes', good: true)
          : _ChangeList(changes: changes),
    );

    if (vertical) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [usage, const SizedBox(height: 14), changeBlock],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 62, child: usage),
        const SizedBox(width: 12),
        Expanded(flex: 38, child: changeBlock),
      ],
    );
  }

  static Widget _empty(String text, {bool good = false}) => SizedBox(
    height: 60,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (good) ...[
          const Icon(Icons.check_circle_rounded, size: 15, color: Ucs.good),
          const SizedBox(width: 6),
        ],
        Text(text, style: Ucs.t13(color: good ? Ucs.good : Ucs.muted)),
      ],
    ),
  );
}

// ============================================================
// LOGIC
// ============================================================

/// Đêm vượt giờ thường >= 5% -> tag 🌙.
const double _nightRatio = 1.05;

/// Cao điểm vượt giờ thường >= 10% -> tag ⚡.
const double _peakRatio = 1.10;

/// Bỏ qua tải quá nhỏ (kWh/giờ).
const double _minPerHour = 3;

const double _risePct = 5;
const double _boxRisePct = 15;
const double _boxDropPct = -40;
const double _minBoxKwh = 50;

typedef BandPerHour = ({double? high, double? normal, double? low});

/// kWh trung bình mỗi giờ (mỗi ngày) của từng khung, chỉ giờ đã có số.
BandPerHour bandPerHour(List<double?> hourOfDay, HourContext hours) {
  final sum = <String, double>{};
  final n = <String, int>{};
  for (var h = 0; h < 24 && h < hourOfDay.length; h++) {
    final b = hours.bandOf(h);
    if (b.isEmpty || hours.isFuture(h)) continue;
    sum[b] = (sum[b] ?? 0) + (hourOfDay[h] ?? 0);
    n[b] = (n[b] ?? 0) + 1;
  }
  double? avg(String b) =>
      (n[b] ?? 0) == 0 ? null : sum[b]! / n[b]! / hours.days;
  return (high: avg('HIGH_PEAK'), normal: avg('NORMAL'), low: avg('LOW_PEAK'));
}

/// Gợi ý ngắn khi đêm dùng nhiều (chỉ trong tooltip).
String _nightHint(PurposeSlot slot) => switch (slot) {
  PurposeSlot.airConditioning => 'left on after hours?',
  PurposeSlot.lighting => 'lights left on?',
  PurposeSlot.compressedAir => 'leaks or idle compressor?',
  PurposeSlot.machining => 'night shift or idle machines?',
  PurposeSlot.heatFurnace => 'kept hot overnight?',
  PurposeSlot.other => 'expected base load?',
};

class FacChange {
  final String name;
  final PurposeSlot slot;

  /// true: cả hạng mục; false: 1 box.
  final bool isPurpose;
  final double pct;
  final double? kwh;
  final double? prevKwh;

  const FacChange({
    required this.name,
    required this.slot,
    required this.isPurpose,
    required this.pct,
    this.kwh,
    this.prevKwh,
  });
}

/// Hạng mục / box tăng hoặc tụt đáng kể, lệch nhiều nhất trước.
List<FacChange> findChanges({
  required List<(PurposeSlot, PowerPurposeFactory)> slices,
  required String prevLabel,
}) {
  final out = <FacChange>[];
  for (final (slot, pf) in slices) {
    final ch = pf.changePct;
    if (ch != null && ch.abs() >= _risePct) {
      out.add(
        FacChange(
          name: slot.label,
          slot: slot,
          isPurpose: true,
          pct: ch,
          kwh: pf.kwh,
          prevKwh: pf.prevKwh,
        ),
      );
    }
    for (final m in pf.meters) {
      final mc = m.changePct;
      if (mc == null || math.max(m.kwh ?? 0, m.prevKwh ?? 0) < _minBoxKwh) {
        continue;
      }
      if (mc >= _boxRisePct || mc <= _boxDropPct) {
        out.add(
          FacChange(
            name: m.label.isEmpty ? m.boxDeviceId : m.label,
            slot: slot,
            isPurpose: false,
            pct: mc,
            kwh: m.kwh,
            prevKwh: m.prevKwh,
          ),
        );
      }
    }
  }
  out.sort((a, b) => b.pct.abs().compareTo(a.pct.abs()));
  return out;
}

// ============================================================
// UI
// ============================================================

class _Block extends StatelessWidget {
  final String title;
  final String note;
  final Widget child;

  const _Block({required this.title, required this.note, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              title.toUpperCase(),
              style: electricityCaps(color: Ucs.text).copyWith(fontSize: 12.5),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t11(color: Ucs.muted).copyWith(fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

const double _rowH = 32;

/// Dưới mức này (kWh/giờ giờ thường) quá nhỏ để kết luận.
const double _minJudgePerHour = 10;

/// Kết luận 1 hạng mục (dùng cho thẻ + tooltip).
({String text, Color color, bool flagged, String? band}) _verdict(
  PurposeSlot slot,
  BandPerHour b,
) {
  final n = b.normal ?? 0;
  if (n < _minJudgePerHour) {
    return (text: 'Small load', color: Ucs.muted, flagged: false, band: null);
  }
  final high = b.high, low = b.low;
  if (high != null && high / n >= _peakRatio) {
    return (
      text: '⚡ Uses more in expensive hours',
      color: ElectricityColors.highPeak,
      flagged: true,
      band: 'HIGH_PEAK',
    );
  }
  if (low != null && low / n >= _nightRatio) {
    return (
      text: '🌙 Uses more at night',
      color: Ucs.warn,
      flagged: true,
      band: 'LOW_PEAK',
    );
  }
  return (text: '✓ Normal', color: Ucs.good, flagged: false, band: null);
}

Color _bandColor(String band) => switch (band) {
  'HIGH_PEAK' => ElectricityColors.highPeak,
  'LOW_PEAK' => ElectricityColors.lowPeak,
  'NORMAL' => ElectricityColors.normal,
  _ => Ucs.muted,
};

/// Lưới thẻ nhỏ: mỗi hạng mục 1 biểu đồ 24 cột tô màu theo giá điện.
/// Hạng mục có vấn đề đứng trước.
class _BandSparkGrid extends StatelessWidget {
  final List<(PurposeSlot, List<double?>, BandPerHour)> rows;
  final HourContext hours;

  const _BandSparkGrid({required this.rows, required this.hours});

  @override
  Widget build(BuildContext context) {
    final sorted = [...rows]
      ..sort((a, b) {
        final fa = _verdict(a.$1, a.$3).flagged ? 0 : 1;
        final fb = _verdict(b.$1, b.$3).flagged ? 0 : 1;
        return fa.compareTo(fb);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final perRow = c.maxWidth >= 720 ? 3 : 2;
            final w = (c.maxWidth - 8 * (perRow - 1)) / perRow;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (slot, values, b) in sorted)
                  SizedBox(
                    width: w,
                    child: _SparkCard(
                      slot: slot,
                      values: values,
                      bands: b,
                      hours: hours,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        const _PriceLegend(),
      ],
    );
  }
}

class _SparkCard extends StatelessWidget {
  final PurposeSlot slot;
  final List<double?> values;
  final BandPerHour bands;
  final HourContext hours;

  const _SparkCard({
    required this.slot,
    required this.values,
    required this.bands,
    required this.hours,
  });

  @override
  Widget build(BuildContext context) {
    final v = _verdict(slot, bands);
    final vals = [
      for (var h = 0; h < 24; h++)
        h < values.length && !hours.isFuture(h) ? (values[h] ?? 0) : 0.0,
    ];
    final maxV = vals.fold<double>(0, math.max);

    final tip = [
      slot.label,
      'Average kWh per hour:',
      '  expensive (high peak) ${fmtKwh(bands.high)}',
      '  normal ${fmtKwh(bands.normal)}',
      '  night ${fmtKwh(bands.low)}',
      if (v.band == 'HIGH_PEAK')
        'Expensive hours should be the lowest – can some load move?',
      if (v.band == 'LOW_PEAK')
        'Night is higher than daytime – ${_nightHint(slot)}',
    ].join('\n');

    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 200),
      child: Container(
        height: 118,
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 4),
        decoration: BoxDecoration(
          color: v.flagged ? v.color.withValues(alpha: .07) : Ucs.bg,
          border: Border(
            left: BorderSide(color: v.flagged ? v.color : Ucs.border, width: 3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PurposeIcon(slot: slot, size: 20),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    slot.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ucs.t13(w: FontWeight.w700).copyWith(fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            // Kết luận dòng riêng -> tên hạng mục không bị cắt.
            Text(
              v.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ucs.t13(
                color: v.color,
                w: v.flagged ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var h = 0; h < 24; h++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: .7),
                        child: FractionallySizedBox(
                          heightFactor: maxV <= 0
                              ? 0
                              : math.max(.03, vals[h] / maxV),
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            color: hours.isFuture(h)
                                ? Colors.transparent
                                : _bandColor(hours.bandOf(h)).withValues(
                                    // Khung gây vấn đề: đậm; còn lại nhạt.
                                    alpha:
                                        v.band == null ||
                                            hours.bandOf(h) == v.band
                                        ? .9
                                        : .35,
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                for (final t in const ['0h', '6h', '12h', '18h', '23h'])
                  Expanded(
                    child: Text(
                      t,
                      textAlign: t == '0h'
                          ? TextAlign.left
                          : t == '23h'
                          ? TextAlign.right
                          : TextAlign.center,
                      style: Ucs.t11(color: Ucs.muted).copyWith(fontSize: 10.5),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceLegend extends StatelessWidget {
  const _PriceLegend();

  @override
  Widget build(BuildContext context) {
    final style = Ucs.t11(color: Ucs.muted).copyWith(fontSize: 12);
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Bar = kWh each hour · color = electricity price:', style: style),
        for (final (c, t) in const [
          (ElectricityColors.highPeak, 'expensive'),
          (ElectricityColors.normal, 'normal'),
          (ElectricityColors.lowPeak, 'cheap (night)'),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 10, height: 10, color: c),
              const SizedBox(width: 4),
              Text(t, style: style.copyWith(color: c)),
            ],
          ),
      ],
    );
  }
}

/// Danh sách thay đổi: 1 dòng = mũi tên + tên + thanh + %.
class _ChangeList extends StatelessWidget {
  final List<FacChange> changes;

  const _ChangeList({required this.changes});

  static const int _max = 6;

  @override
  Widget build(BuildContext context) {
    final shown = changes.take(_max).toList();
    final more = changes.length - shown.length;
    final maxAbs = shown.fold<double>(0, (m, c) => math.max(m, c.pct.abs()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in shown) _row(c, maxAbs),
        if (more > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 24),
            child: Text('+$more more', style: Ucs.t11(color: Ucs.muted)),
          ),
      ],
    );
  }

  Widget _row(FacChange c, double maxAbs) {
    final up = c.pct > 0;
    final color = up ? Ucs.warn : Ucs.water;
    return Tooltip(
      message:
          '${c.isPurpose ? 'Whole purpose' : '${c.slot.label} box'}: '
          '${fmtKwh(c.kwh)} kWh vs ${fmtKwh(c.prevKwh)} kWh'
          '${!up && c.pct <= _boxDropPct ? '\nstopped or missing data?' : ''}',
      child: SizedBox(
        height: _rowH,
        child: Row(
          children: [
            Icon(
              up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
              size: 14,
              color: color,
            ),
            const SizedBox(width: 6),
            PurposeIcon(slot: c.slot, size: 18),
            const SizedBox(width: 6),
            SizedBox(
              width: 150,
              child: Text(
                c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t11(
                  w: c.isPurpose ? FontWeight.w800 : FontWeight.w600,
                ).copyWith(fontSize: 13.5),
              ),
            ),
            Expanded(
              child: Container(
                height: 6,
                color: ElectricityColors.track,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: maxAbs <= 0
                      ? 0
                      : (c.pct.abs() / maxAbs).clamp(0.0, 1.0),
                  child: Container(color: color.withValues(alpha: .85)),
                ),
              ),
            ),
            SizedBox(
              width: 64,
              child: Text(
                fmtSignedPct(c.pct),
                textAlign: TextAlign.right,
                style: Ucs.t11(color: color, w: FontWeight.w800).copyWith(
                  fontSize: 13.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

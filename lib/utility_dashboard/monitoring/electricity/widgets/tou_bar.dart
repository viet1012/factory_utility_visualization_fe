import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../model/power_usage.dart';
import 'electricity_style.dart';

/// 1 khung giá (TOU) để vẽ: tên, màu, kWh.
class TouPart {
  final String label;
  final String short;
  final Color color;
  final double kwh;

  const TouPart(this.label, this.short, this.color, this.kwh);
}

/// Thứ tự hiển thị: cao điểm (đắt nhất) -> bình thường -> thấp điểm (3
/// khung = điện lưới, đã trừ solar) -> solar.
List<TouPart> touParts(PowerBandKwh b) => [
  TouPart('High peak', 'H', ElectricityColors.highPeak, b.highPeak ?? 0),
  TouPart('Normal', 'N', ElectricityColors.normal, b.normal ?? 0),
  TouPart('Low peak', 'L', ElectricityColors.lowPeak, b.lowPeak ?? 0),
  TouPart('Solar', 'S', ElectricityColors.solar, b.solar ?? 0),
];

/// % cao điểm trong tổng các khung; null khi không có số.
double? highPeakPct(PowerBandKwh? b) {
  if (b == null || b.total <= 0) return null;
  return (b.highPeak ?? 0) / b.total * 100;
}

/// Cộng nhiều [PowerBandKwh] (bỏ null); null nếu không có cái nào.
PowerBandKwh? sumBands(Iterable<PowerBandKwh?> items) {
  double? n, h, l, s;
  var any = false;
  for (final b in items) {
    if (b == null) continue;
    any = true;
    n = (n ?? 0) + (b.normal ?? 0);
    h = (h ?? 0) + (b.highPeak ?? 0);
    l = (l ?? 0) + (b.lowPeak ?? 0);
    s = (s ?? 0) + (b.solar ?? 0);
  }
  return any
      ? PowerBandKwh(normal: n, highPeak: h, lowPeak: l, solar: s)
      : null;
}

/// Thanh xếp chồng High | Normal | Low. Dài = tổng / [max] (max null ->
/// lấp đầy, chỉ thể hiện tỉ lệ). [showValues]: ghi kWh trong đoạn đủ rộng.
class TouStackBar extends StatelessWidget {
  final PowerBandKwh bands;
  final double? max;
  final double height;
  final bool showValues;

  const TouStackBar({
    super.key,
    required this.bands,
    this.max,
    this.height = 16,
    this.showValues = true,
  });

  @override
  Widget build(BuildContext context) {
    final parts = touParts(bands);
    final total = bands.total;
    final m = max ?? total;
    final frac = m <= 0 ? 0.0 : (total / m).clamp(0.0, 1.0);

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth * frac;
        return Container(
          height: height,
          color: ElectricityColors.track,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: w,
            child: Row(
              children: [
                for (final p in parts)
                  if (p.kwh > 0)
                    Expanded(
                      flex: math.max(1, (p.kwh / total * 1000).round()),
                      child: Container(
                        color: p.color,
                        alignment: Alignment.center,
                        child:
                            showValues &&
                                w * p.kwh / total >= _labelMinWidth(p.kwh)
                            ? Text(
                                fmtKwh(p.kwh),
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style:
                                    Ucs.t11(
                                      color: Ucs.bg,
                                      w: FontWeight.w700,
                                    ).copyWith(
                                      fontSize: height >= 16 ? 11.5 : 10,
                                      height: 1,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              )
                            : null,
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Chỗ tối thiểu cho số (ước theo số chữ số).
  static double _labelMinWidth(double kwh) => fmtKwh(kwh).length * 7.0 + 8;
}

/// Chú giải 3 khung giá.
class TouLegend extends StatelessWidget {
  const TouLegend({super.key});

  @override
  Widget build(BuildContext context) {
    Widget key(TouPart p) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 10, color: p.color),
        const SizedBox(width: 6),
        Text(p.label, style: Ucs.t11()),
      ],
    );
    final parts = touParts(const PowerBandKwh());
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [for (final p in parts) key(p)],
    );
  }
}

/// Thanh 24h theo bảng giá: mỗi đoạn tô màu khung (tên khung trong đoạn đủ
/// rộng), mốc giờ chuyển khung ghi dưới thanh. Chủ nhật khác -> thêm 1 thanh.
/// Không có dữ liệu -> rỗng.
class TouWindowsNote extends StatelessWidget {
  final PowerUsageResponse data;

  const TouWindowsNote({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final week = data.touWindows;
    if (week.isEmpty) return const SizedBox.shrink();
    final sun = data.touWindowsSunday;
    final weekSegs = _segments(week);
    final sunSegs = _segments(sun);
    final sundayDiffers = sunSegs.isNotEmpty && !_same(weekSegs, sunSegs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Timeline(label: sundayDiffers ? 'MON–SAT' : 'TARIFF', segs: weekSegs),
        if (sundayDiffers) ...[
          const SizedBox(height: 4),
          _Timeline(label: 'SUNDAY', segs: sunSegs),
        ],
      ],
    );
  }

  static int? _min(String hhmm) {
    final p = hhmm.split(':');
    if (p.length != 2) return null;
    final h = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    return h == null || m == null ? null : h * 60 + m;
  }

  /// Đoạn [from, to) trong 0..1440, sắp theo giờ; khung qua nửa đêm tách 2.
  static List<(int, int, String)> _segments(List<PowerTouWindow> windows) {
    final out = <(int, int, String)>[];
    for (final w in windows) {
      final a = _min(w.from);
      final b = _min(w.to);
      if (a == null || b == null) continue;
      if (b > a) {
        out.add((a, b, w.band));
      } else {
        if (a < 1440) out.add((a, 1440, w.band));
        if (b > 0) out.add((0, b, w.band));
      }
    }
    out.sort((x, y) => x.$1.compareTo(y.$1));
    return out;
  }

  static bool _same(List<(int, int, String)> a, List<(int, int, String)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _Timeline extends StatelessWidget {
  final String label;
  final List<(int, int, String)> segs;

  const _Timeline({required this.label, required this.segs});

  static (Color, String) _style(String band) => switch (band) {
    'HIGH_PEAK' => (ElectricityColors.highPeak, 'High peak'),
    'LOW_PEAK' => (ElectricityColors.lowPeak, 'Low peak'),
    _ => (ElectricityColors.normal, 'Normal'),
  };

  static String _hhmm(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:'
      '${(m % 60).toString().padLeft(2, '0')}';

  static String _fmt(int m) {
    final h = m ~/ 60;
    final mm = m % 60;
    return mm == 0 ? '$h' : '$h:${mm.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    const barH = 16.0;
    final tick = Ucs.t11(color: Ucs.muted).copyWith(
      fontSize: 10.5,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final marks = <int>{
      for (final s in segs) ...[s.$1, s.$2],
    }..removeWhere((m) => m <= 0 || m >= 1440);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 62,
          height: barH,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              style: Ucs.t11(
                color: Ucs.muted,
                w: FontWeight.w700,
              ).copyWith(fontSize: 10.5, letterSpacing: .5),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              return SizedBox(
                height: barH + 14,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final s in segs)
                      Positioned(
                        left: w * s.$1 / 1440,
                        width: w * (s.$2 - s.$1) / 1440,
                        top: 0,
                        height: barH,
                        child: Tooltip(
                          message:
                              '${_style(s.$3).$2}  ${_hhmm(s.$1)}–${_hhmm(s.$2)}',
                          child: Container(
                            margin: const EdgeInsets.only(right: 1),
                            color: _style(s.$3).$1.withValues(alpha: .85),
                            alignment: Alignment.center,
                            child: w * (s.$2 - s.$1) / 1440 >= 56
                                ? Text(
                                    _style(s.$3).$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.clip,
                                    style: Ucs.t11(
                                      color: Ucs.bg,
                                      w: FontWeight.w700,
                                    ).copyWith(fontSize: 10.5, height: 1),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    for (final m in [0, ...marks, 1440])
                      Positioned(
                        left: (w * m / 1440 - 20).clamp(-4.0, w - 36),
                        width: 40,
                        top: barH + 2,
                        child: Text(
                          m == 1440 ? '24' : _fmt(m),
                          textAlign: m == 0
                              ? TextAlign.left
                              : m == 1440
                              ? TextAlign.right
                              : TextAlign.center,
                          style: tick,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

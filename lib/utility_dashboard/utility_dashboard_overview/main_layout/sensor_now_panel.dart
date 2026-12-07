import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'overview_metrics.dart';
import 'ucs_tokens.dart';

/// Bảng "HEADROOM" của nước làm mát / khí nén ở góc phải bản đồ.
///
/// Không lặp lại card "Today · by factory" (đã có thước + lowest–highest
/// hôm nay) hay nhãn trên mái (giá trị + xu hướng): bảng này trả lời
/// "còn cách ngưỡng bao xa, với tốc độ hiện tại bao lâu nữa chạm ngưỡng".
///
/// ```
/// 💧 COOLING WATER · HEADROOM               ● 1 near  ● 0 over
/// [B] 31.7 °C  NEAR                                   ╱‾╲_╱‾
///     3.3 °C to limit · cooling −1.4 °C/h
/// [C] 28.7 °C  OK                                     __╱‾‾
///     6.3 °C to limit · ↑ +1.4 °C/h → limit in ~4.5 h
/// ...
/// Headroom = distance to the limit · ETA at the last-hour rate
/// ```
class SensorNowPanel extends StatelessWidget {
  final UtilityKind utility;
  final Map<FactoryId, ZoneReading> readings;
  final FactoryId? selected;

  /// Khoảng thời gian của chuỗi ('1h' minute, 'today' hourly) - chỉ '1h'
  /// mới tính được tốc độ / giờ.
  final Map<FactoryId, String> windowLabel;

  const SensorNowPanel({
    super.key,
    required this.utility,
    required this.readings,
    required this.selected,
    this.windowLabel = const {},
  });

  bool get _isWater => utility == UtilityKind.water;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final f in FactoryId.values)
        _Item.of(f, utility, readings[f], windowLabel[f] ?? '1h'),
    ]..sort(_Item.compare);

    final over = items.where((i) => i.status == _Status.over).length;
    final near = items.where((i) => i.status == _Status.near).length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              _isWater ? Icons.water_drop_rounded : Icons.air_rounded,
              size: 15,
              color: utility.color,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _isWater
                    ? 'COOLING WATER · HEADROOM'
                    : 'COMPRESSED AIR · HEADROOM',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ucs.t13(
                  color: Ucs.muted,
                  w: FontWeight.w600,
                ).copyWith(letterSpacing: .6),
              ),
            ),
            _CountDot(count: near, label: 'near', color: Ucs.warn),
            const SizedBox(width: 8),
            _CountDot(count: over, label: 'over', color: Ucs.limit),
          ],
        ),
        const SizedBox(height: 8),
        for (final item in items) ...[
          _Row(
            item: item,
            utility: utility,
            selected: item.factory == selected,
          ),
          if (item != items.last)
            Divider(height: 9, color: Ucs.border.withValues(alpha: .6)),
        ],
        const SizedBox(height: 6),
        Text(
          'Headroom = distance to the limit · ETA at the last-hour rate',
          style: Ucs.t11().copyWith(fontSize: 10),
        ),
      ],
    );
  }
}

// ============================================================
// MODEL
// ============================================================

enum _Status {
  ok,
  near,
  over,
  noData;

  String get label => switch (this) {
    ok => 'OK',
    near => 'NEAR',
    over => 'OVER',
    noData => 'NO DATA',
  };

  Color get color => switch (this) {
    ok => Ucs.good,
    near => Ucs.warn,
    over => Ucs.limit,
    noData => Ucs.muted,
  };

  int get rank => switch (this) {
    over => 3,
    near => 2,
    ok => 1,
    noData => 0,
  };
}

class _Item {
  final FactoryId factory;
  final double? value;
  final _Status status;

  /// Khoảng cách tới ngưỡng gần nhất (> 0 = còn trong giới hạn,
  /// < 0 = đã vượt bao nhiêu). null = không có ngưỡng / số.
  final double? headroom;

  /// Tốc độ thay đổi / giờ (chỉ khi chuỗi là 1h), null = không tính được.
  final double? ratePerHour;

  /// Tốc độ đang đi VỀ PHÍA ngưỡng (nước tăng / khí giảm).
  final bool towardLimit;

  final List<double> spark;

  const _Item({
    required this.factory,
    required this.value,
    required this.status,
    required this.headroom,
    required this.ratePerHour,
    required this.towardLimit,
    required this.spark,
  });

  static _Item of(
    FactoryId f,
    UtilityKind utility,
    ZoneReading? reading,
    String window,
  ) {
    final v = reading?.value;
    final bounds = UtilityLimits.bounds(utility, f.facId);

    final status = v == null
        ? _Status.noData
        : bounds.breached(v)
        ? _Status.over
        : bounds.near(v)
        ? _Status.near
        : _Status.ok;

    // Ngưỡng gần nhất: nước = trần (high), khí = sàn (low); có cả 2 -> min.
    double? headroom;
    var limitIsHigh = utility == UtilityKind.water;
    if (v != null) {
      final toHigh = bounds.high == null ? null : bounds.high! - v;
      final toLow = bounds.low == null ? null : v - bounds.low!;
      if (toHigh != null && (toLow == null || toHigh <= toLow)) {
        headroom = toHigh;
        limitIsHigh = true;
      } else if (toLow != null) {
        headroom = toLow;
        limitIsHigh = false;
      }
    }

    final delta = reading?.delta;
    final rate = window == '1h' ? delta : null;
    final toward = rate != null && (limitIsHigh ? rate > 0 : rate < 0);

    return _Item(
      factory: f,
      value: v,
      status: status,
      headroom: headroom,
      ratePerHour: rate,
      towardLimit: toward,
      spark: reading?.spark ?? const [],
    );
  }

  /// Xấu nhất lên đầu; cùng mức -> ít headroom hơn lên trước.
  static int compare(_Item a, _Item b) {
    final s = b.status.rank.compareTo(a.status.rank);
    if (s != 0) return s;
    return (a.headroom ?? double.infinity).compareTo(
      b.headroom ?? double.infinity,
    );
  }

  /// Giờ tới ngưỡng ở tốc độ hiện tại; null khi không đi về phía ngưỡng.
  double? get hoursToLimit {
    final h = headroom;
    final r = ratePerHour;
    if (h == null || r == null || !towardLimit || h <= 0) return null;
    if (r.abs() < 1e-6) return null;
    return h / r.abs();
  }
}

// ============================================================
// ROW
// ============================================================

class _Row extends StatelessWidget {
  final _Item item;
  final UtilityKind utility;
  final bool selected;

  const _Row({
    required this.item,
    required this.utility,
    required this.selected,
  });

  int get _digits => utility == UtilityKind.water ? 1 : 2;
  String get _unit => utility.unit;

  @override
  Widget build(BuildContext context) {
    final v = item.value;
    final status = item.status;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _FacBadge(
            label: item.factory.name.toUpperCase(),
            color: utility.color,
            selected: selected,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: v == null ? '—' : v.toStringAsFixed(_digits),
                            style: Ucs.t15(
                              color: UtilityLimits.valueColor(
                                utility,
                                v,
                                item.factory.facId,
                              ),
                            ),
                          ),
                          if (v != null)
                            TextSpan(text: ' $_unit', style: Ucs.t11()),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(status: status),
                  ],
                ),
                const SizedBox(height: 2),
                _headroomLine(),
              ],
            ),
          ),
          if (item.spark.length >= 2) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: 'Last hour',
              child: SizedBox(
                width: 64,
                height: 24,
                child: CustomPaint(
                  painter: _SparkPainter(
                    values: item.spark,
                    color: status == _Status.ok ? utility.color : status.color,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// "3.3 °C to limit · ↑ +1.4 °C/h → limit in ~4.5 h"
  Widget _headroomLine() {
    final h = item.headroom;
    final base = Ucs.t11();

    if (h == null) {
      return Text(
        item.value == null ? 'No recent reading' : 'No limit set',
        style: base,
      );
    }

    final spans = <InlineSpan>[];

    if (h < 0) {
      spans.add(
        TextSpan(
          text: '${(-h).toStringAsFixed(_digits)} $_unit over limit',
          style: base.copyWith(color: Ucs.limit, fontWeight: FontWeight.w700),
        ),
      );
    } else {
      spans.add(
        TextSpan(
          text: '${h.toStringAsFixed(_digits)} $_unit',
          style: base.copyWith(
            color: item.status == _Status.near ? Ucs.warn : Ucs.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      spans.add(TextSpan(text: ' to limit', style: base));
    }

    final rate = item.ratePerHour;
    if (rate != null) {
      final flat = rate.abs() < (_digits == 1 ? .05 : .005);
      final rateText =
          '${rate >= 0 ? '+' : '−'}${rate.abs().toStringAsFixed(_digits)} $_unit/h';

      if (flat) {
        spans.add(TextSpan(text: ' · steady', style: base));
      } else if (item.towardLimit) {
        final eta = item.hoursToLimit;
        spans.add(
          TextSpan(
            text: ' · ${rate > 0 ? '↑' : '↓'} $rateText',
            style: base.copyWith(color: Ucs.warn),
          ),
        );
        if (eta != null && eta <= 12) {
          spans.add(
            TextSpan(
              text: ' → limit in ~${_eta(eta)}',
              style: base.copyWith(
                color: eta <= 2 ? Ucs.limit : Ucs.warn,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
      } else {
        spans.add(
          TextSpan(
            text: ' · ${rate > 0 ? '↑' : '↓'} $rateText (away)',
            style: base.copyWith(color: Ucs.good),
          ),
        );
      }
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  static String _eta(double hours) {
    if (hours < 1) return '${(hours * 60).round()} min';
    return '${hours.toStringAsFixed(hours < 10 ? 1 : 0)} h';
  }
}

// ============================================================
// SMALL PARTS
// ============================================================

class _StatusPill extends StatelessWidget {
  final _Status status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final c = status.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: c.withValues(alpha: .5)),
      ),
      child: Text(
        status.label,
        style: Ucs.t11(color: c, w: FontWeight.w700).copyWith(fontSize: 10),
      ),
    );
  }
}

class _FacBadge extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;

  const _FacBadge({
    required this.label,
    required this.color,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: selected ? color : Ucs.muted.withValues(alpha: .6),
        ),
      ),
      child: Text(
        label,
        style: Ucs.t13(color: selected ? Ucs.bg : Ucs.text, w: FontWeight.w700),
      ),
    );
  }
}

class _CountDot extends StatelessWidget {
  final int count;
  final String label;
  final Color color;

  const _CountDot({
    required this.count,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: active ? color : Ucs.muted.withValues(alpha: .4),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '$count $label',
          style: Ucs.t11(
            color: active ? color : Ucs.muted,
            w: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;

  _SparkPainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = hi - lo <= 0 ? 1.0 : hi - lo;

    double y(double v) => size.height - (v - lo) / span * (size.height - 4) - 2;

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final px = i / (values.length - 1) * size.width;
      if (i == 0) {
        path.moveTo(px, y(values[i]));
      } else {
        path.lineTo(px, y(values[i]));
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      Offset(size.width, y(values.last)),
      2.2,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.values != values || old.color != color;
}

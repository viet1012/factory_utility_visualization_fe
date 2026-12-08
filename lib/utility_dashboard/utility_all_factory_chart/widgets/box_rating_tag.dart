import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/box_profile_store.dart';

/// Nhãn nhỏ nối giá trị dòng / áp của thẻ chart với cấp điện áp tủ:
///
/// - Current (A): `[200V] ▰▰▰▱ 68% of 400 A · ≈94 kVA`
/// - Voltage (V): `[200V] +0.8% vs nominal`
///
/// Cùng một dòng 270 A nhưng tủ 380V gánh gần gấp đôi công suất tủ 200V,
/// nên quy về % định mức và kVA thì các tủ mới so được với nhau.
class BoxRatingTag extends StatelessWidget {
  final String facId;
  final String boxDeviceId;
  final String unit;
  final double? value;

  const BoxRatingTag({
    super.key,
    required this.facId,
    required this.boxDeviceId,
    required this.unit,
    required this.value,
  });

  static const _warn = Color(0xFFFBBF24);

  /// Chỉ áp cho tín hiệu dòng / áp của điện.
  static bool appliesTo(String unit) {
    final u = unit.trim().toUpperCase();
    return u == 'A' || u == 'V';
  }

  @override
  Widget build(BuildContext context) {
    final store = BoxProfileStore.instance;
    store.ensure(facId);

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final info = store.lookup(facId, boxDeviceId);
        final v = info?.voltageV;
        final x = value;
        if (info == null || v == null || x == null || !x.isFinite) {
          return const SizedBox.shrink();
        }

        final isCurrent = unit.trim().toUpperCase() == 'A';
        final volt = voltClassColor(v);

        if (!isCurrent) return _voltage(v, x, volt);

        final rated = info.ratedCurrentA;
        final kva = math.sqrt(3) * v * x / 1000;
        final pct = rated == null || rated <= 0 ? null : x / rated * 100;
        final hot = pct != null && pct >= 80;

        final tooltip = [
          '${info.boxName.isEmpty ? info.boxId : info.boxName} · $v V'
              '${rated == null ? '' : ' · rated ${rated.toStringAsFixed(0)} A'}',
          if (pct != null)
            'Load = ${x.toStringAsFixed(1)} / ${rated!.toStringAsFixed(0)} A'
                ' = ${pct.toStringAsFixed(0)}%',
          'S ≈ √3 × $v V × ${x.toStringAsFixed(1)} A'
              ' = ${kva.toStringAsFixed(1)} kVA',
        ].join('\n');

        return Tooltip(
          message: tooltip,
          waitDuration: const Duration(milliseconds: 300),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _VoltBadge(voltageV: v, color: volt),
              if (pct != null) ...[
                const SizedBox(width: 8),
                _LoadBar(fraction: pct / 100, color: hot ? _warn : volt),
                const SizedBox(width: 6),
                Text(
                  '${pct.toStringAsFixed(0)}%',
                  style: _strong(hot ? _warn : Colors.white),
                ),
                Text(' of ${rated!.toStringAsFixed(0)} A', style: _soft),
              ],
              Text('  ·  ', style: _soft),
              Text('≈${_kva(kva)}', style: _strong(Colors.white)),
              Text(' kVA', style: _soft),
            ],
          ),
        );
      },
    );
  }

  Widget _voltage(int nominal, double x, Color volt) {
    final dev = (x - nominal) / nominal * 100;
    // Áp pha-trung tính (vd 115 / 220 V) không so với áp dây danh định.
    if (dev.abs() > 25) return const SizedBox.shrink();

    final off = dev.abs() >= 10;
    final sign = dev >= 0 ? '+' : '−';

    return Tooltip(
      message:
          'Nominal $nominal V (line-line)\n'
          '${x.toStringAsFixed(1)} V is $sign${dev.abs().toStringAsFixed(1)}%'
          ' from nominal',
      waitDuration: const Duration(milliseconds: 300),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _VoltBadge(voltageV: nominal, color: volt),
          const SizedBox(width: 8),
          Text(
            '$sign${dev.abs().toStringAsFixed(1)}%',
            style: _strong(off ? _warn : Colors.white),
          ),
          Text(' vs nominal', style: _soft),
        ],
      ),
    );
  }

  static String _kva(double kva) =>
      kva >= 100 ? kva.toStringAsFixed(0) : kva.toStringAsFixed(1);

  static TextStyle _strong(Color c) => TextStyle(
    color: c.withValues(alpha: .9),
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  static final TextStyle _soft = TextStyle(
    color: Colors.white.withValues(alpha: .45),
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    height: 1,
  );
}

class _VoltBadge extends StatelessWidget {
  final int voltageV;
  final Color color;

  const _VoltBadge({required this.voltageV, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color.withValues(alpha: .55), width: .8),
      ),
      child: Text(
        '${voltageV}V',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: .4,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Thanh tải mảnh, vạch mờ ở mốc 80% định mức.
class _LoadBar extends StatelessWidget {
  final double fraction;
  final Color color;

  const _LoadBar({required this.fraction, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      height: 6,
      child: CustomPaint(
        painter: _LoadBarPainter(fraction: fraction, color: color),
      ),
    );
  }
}

class _LoadBarPainter extends CustomPainter {
  final double fraction;
  final Color color;

  const _LoadBarPainter({required this.fraction, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = Colors.white.withValues(alpha: .08),
    );

    final f = fraction.clamp(0.0, 1.0);
    if (f > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * f, size.height),
          r,
        ),
        Paint()..color = color.withValues(alpha: .85),
      );
    }

    // Mốc 80% định mức.
    final x = size.width * .8;
    canvas.drawLine(
      Offset(x, -1),
      Offset(x, size.height + 1),
      Paint()
        ..color = Colors.white.withValues(alpha: .35)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _LoadBarPainter old) =>
      old.fraction != fraction || old.color != color;
}

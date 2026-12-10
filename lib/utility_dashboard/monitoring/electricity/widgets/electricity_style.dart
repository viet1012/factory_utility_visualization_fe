import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/charts/value_format.dart';
import '../../../utility_dashboard_overview/main_layout/ucs_tokens.dart';

/// Mau / format / khung card dung chung cho MONITORING › Electricity.
///
/// Dung chung bo token [Ucs] cua man Overview (nen, vien, chu, mau series)
/// -> moi man cung 1 he mau, chuyen tab khong bi "lech tong".
abstract final class ElectricityColors {
  static const Color cardBg = Ucs.surface;
  static const Color cardBorder = Ucs.border;
  static const Color text = Ucs.text;
  static const Color textDim = Ucs.muted;
  static const Color textFaint = Ucs.chartRef;
  static const Color track = Ucs.bg;
  static const Color prevBar = Color(0xFF4A5462);

  static const Color up = Ucs.warn;
  static const Color down = Ucs.good;

  static const Color facA = Ucs.chartFacA;
  static const Color facB = Ucs.chartFacB;
  static const Color facC = Ucs.chartFacC;
  static const Color compressedAir = Ucs.air;
  static const Color other = Color(0xFF94A3B8);

  /// Khung gio (TOU) - cung mau voi chart Bill period.
  static const Color normal = Ucs.chartFacA;
  static const Color highPeak = Ucs.chartFacC;
  static const Color lowPeak = Ucs.chartFacB;
  static const Color solar = Ucs.solar;

  /// Ten fac hien thi: `Fac_A` / `FAC-A` / `fac a` -> `Fac A`.
  static String label(String facId) {
    final m = RegExp(
      r'^FAC[_\- ]?([A-Z])$',
    ).firstMatch(facId.trim().toUpperCase());
    return m == null ? facId.replaceAll('_', ' ') : 'Fac ${m.group(1)}';
  }

  /// Cung mot mau cho moi fac tren moi card.
  static Color factory(String facId) {
    switch (facId.toUpperCase().replaceAll(' ', '_')) {
      case 'FAC_A':
      case 'A':
        return facA;
      case 'FAC_B':
      case 'B':
        return facB;
      case 'FAC_C':
      case 'C':
        return facC;
      default:
        return other;
    }
  }
}

// ============================================================
// FORMAT
// ============================================================

/// kWh: so nguyen, co dau phan cach.
String fmtKwh(num? kwh) => formatValue(kwh, decimals: 0);

/// MWh: 1 so le.
String fmtMwh(num? kwh) =>
    formatValue(kwh == null ? null : kwh / 1000, decimals: 1);

/// USD: 2 so le.
String fmtUsd(num? usd) {
  final text = formatValue(usd, decimals: 2);
  if (text == kMissingValue) return text;
  return text.startsWith('-') ? '-\$${text.substring(1)}' : '\$$text';
}

/// Don gia USD/kWh (thuong < 0.2): giu 4 so le de khong thanh 0.08.
String fmtRate(num? rate) {
  final text = formatValue(rate, decimals: 4);
  return text == kMissingValue ? text : '\$$text';
}

/// %: 1 so le.
String fmtPct(num? pct) {
  final text = formatValue(pct, decimals: 1);
  return text == kMissingValue ? text : '$text%';
}

String fmtSignedPct(num? pct) {
  if (pct == null || !pct.isFinite) return kMissingValue;
  final text = fmtPct(pct.abs());
  if (pct > 0) return '+$text';
  if (pct < 0) return '-$text';
  return text;
}

// ============================================================
// TIME (chuoi ISO kem offset nha may: doc truc tiep, khong doi mui gio)
// ============================================================

class PlantTime {
  final int year;
  final int month;
  final int day;
  final int hour;
  final int minute;

  const PlantTime(this.year, this.month, this.day, this.hour, this.minute);

  static final RegExp _pattern = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2}))?',
  );

  static PlantTime? tryParse(String? text) {
    final match = _pattern.firstMatch(text?.trim() ?? '');
    if (match == null) return null;
    int g(int i) => int.tryParse(match.group(i) ?? '') ?? 0;
    return PlantTime(g(1), g(2), g(3), g(4), g(5));
  }

  bool get isMidnight => hour == 0 && minute == 0;

  DateTime get date => DateTime(year, month, day);

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String formatDate(DateTime d) => '${_months[d.month - 1]} ${d.day}';

  static String formatHour(int hour) => '${hour.toString().padLeft(2, '0')}:00';
}

/// `Nov 4 18:00` tu chuoi ISO; null / sai dinh dang -> null.
String? formatPlantDateTime(String? iso) {
  final t = PlantTime.tryParse(iso);
  if (t == null) return null;
  final mm = t.minute.toString().padLeft(2, '0');
  final hh = t.hour.toString().padLeft(2, '0');
  return '${PlantTime.formatDate(t.date)} $hh:$mm';
}

/// `Oct 12–Oct 18`; `to` la moc ket thuc (00:00 duoc coi la ngay truoc).
String formatPlantRange(String from, String to) {
  final start = PlantTime.tryParse(from);
  final end = PlantTime.tryParse(to);
  if (start == null) return kMissingValue;
  if (end == null) return PlantTime.formatDate(start.date);

  var endDate = end.date;
  if (end.isMidnight && endDate.isAfter(start.date)) {
    endDate = endDate.subtract(const Duration(days: 1));
  }

  final startText = PlantTime.formatDate(start.date);
  final endText = PlantTime.formatDate(endDate);
  return startText == endText ? startText : '$startText–$endText';
}

/// Khoảng thời gian rõ giờ: `Dec 8 00:00–08:00` (cùng ngày) hoặc
/// `Dec 1 00:00 – Dec 8 08:00`. Mốc kết thúc 00:00 = `24:00` của ngày trước.
String formatPlantSpan(String from, String to) {
  final start = PlantTime.tryParse(from);
  final end = PlantTime.tryParse(to);
  if (start == null || end == null) return formatPlantRange(from, to);

  String hm(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  var endDate = end.date;
  var endTime = hm(end.hour, end.minute);
  if (end.isMidnight && endDate.isAfter(start.date)) {
    endDate = endDate.subtract(const Duration(days: 1));
    endTime = '24:00';
  }

  final startText =
      '${PlantTime.formatDate(start.date)} ${hm(start.hour, start.minute)}';
  return endDate == start.date
      ? '$startText–$endTime'
      : '$startText – ${PlantTime.formatDate(endDate)} $endTime';
}

// ============================================================
// WIDGETS
// ============================================================

/// Khung section kieu bao cao Overview: nen surface, vien manh, tieu de =
/// vach mau nho + chu t15 trang + phu de t13 xam (`Title  ·  subtitle`).
class ElectricityCard extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// Mau vach nhan ben trai tieu de.
  final Color accent;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// true: card lap day chieu cao cha (bo cuc 1 trang), [child] nam trong
  /// Expanded; false: cao theo noi dung.
  final bool expand;

  /// true (khi [expand] = false): cao theo noi dung nhung khong vuot cha -
  /// [child] nam trong Flexible (loose) de child tu cuon phan du.
  final bool shrinkWrap;

  /// Rộng tối đa của [trailing] (vượt thì tự thu nhỏ).
  final double trailingMaxWidth;

  const ElectricityCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.accent = Ucs.elec,
    this.trailing,
    this.expand = false,
    this.shrinkWrap = false,
    this.trailingMaxWidth = 420,
    this.padding = const EdgeInsets.fromLTRB(14, 8, 14, 10),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: Ucs.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          SizedBox(
            height: 28,
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: title, style: Ucs.t15()),
                        if (subtitle != null)
                          TextSpan(
                            text: '  ·  $subtitle',
                            style: Ucs.t13(color: Ucs.muted),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 10),
                  // Trailing dai (vd tom tat gia) tu thu nho, khong tran.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: trailingMaxWidth),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: trailing,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (expand)
            Expanded(child: child)
          else if (shrinkWrap)
            Flexible(child: child)
          else
            child,
        ],
      ),
    );
  }
}

/// Nhan cot / nhan nho chu hoa (giong nhan KPI Overview).
TextStyle electricityCaps({Color color = Ucs.muted}) =>
    Ucs.t11(color: color, w: FontWeight.w600).copyWith(letterSpacing: .8);

/// Dong ghi chu: chu xam, SO LIEU trang dam (giong footnote KPI Overview)
/// -> mat bat ngay vao gia tri, phan chu chi la ngu canh.
List<InlineSpan> emphasizeNumbers(String text, {double size = 13}) {
  final label = Ucs.t13(color: Ucs.muted).copyWith(fontSize: size);
  final value = Ucs.t13(w: FontWeight.w600).copyWith(fontSize: size);
  final out = <InlineSpan>[];
  var i = 0;
  for (final m in _numberPattern.allMatches(text)) {
    if (m.start > i) {
      out.add(TextSpan(text: text.substring(i, m.start), style: label));
    }
    out.add(TextSpan(text: m.group(0), style: value));
    i = m.end;
  }
  if (i < text.length) out.add(TextSpan(text: text.substring(i), style: label));
  return out;
}

/// `$1,234.56`, `+1,111`, `0.0812`, `12.5%`... (bo qua so ngay le nhu `Dec 3`).
final RegExp _numberPattern = RegExp(
  r'[+\-−]?\$?\d{1,3}(?:,\d{3})+(?:\.\d+)?%?|[+\-−]?\$?\d+\.\d+%?|[+\-−]?\$?\d{3,}%?',
);

/// Pill ↑ / ↓ + % (cung kieu UcsDeltaPill cua Overview): tang = cam,
/// giam = xanh, null -> `—`.
class ChangeBadge extends StatelessWidget {
  final double? changePct;
  final String? suffix;
  final double fontSize;

  const ChangeBadge({
    super.key,
    required this.changePct,
    this.suffix,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    final pct = changePct;
    if (pct == null || !pct.isFinite) {
      return Text(
        kMissingValue,
        style: Ucs.t13(color: Ucs.chartRef).copyWith(fontSize: fontSize),
      );
    }

    final color = pct > 0
        ? ElectricityColors.up
        : pct < 0
        ? ElectricityColors.down
        : Ucs.muted;
    final icon = pct > 0
        ? Icons.arrow_upward_rounded
        : pct < 0
        ? Icons.arrow_downward_rounded
        : Icons.remove_rounded;

    // FittedBox: o cha hep hon badge thi badge thu nho, khong bao gio tran
    // (khong gioi han thi giu nguyen kich thuoc).
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: _badge(color, icon, pct),
    );
  }

  Widget _badge(Color color, IconData icon, double pct) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize * .6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: fontSize + 1, color: color),
          const SizedBox(width: 2),
          // Khong boc Flexible: badge hay nam trong FittedBox / Row khong gioi
          // han chieu rong (Flexible se assert).
          Text(
            '${fmtPct(pct.abs())}${suffix == null ? '' : ' $suffix'}',
            maxLines: 1,
            style: Ucs.t13(
              color: color,
              w: FontWeight.w600,
            ).copyWith(fontSize: fontSize),
          ),
        ],
      ),
    );
  }
}

/// Mot thanh ngang, [value] / [max].
class HBar extends StatelessWidget {
  final double? value;
  final double max;
  final Color color;
  final double height;

  const HBar({
    super.key,
    required this.value,
    required this.max,
    required this.color,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    final v = value;
    final fraction = (v == null || max <= 0) ? 0.0 : (v / max).clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: ElectricityColors.track),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fraction.toDouble(),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hai thanh: hien tai (mau, day) / ky truoc (xam, mong) -> mat doc thanh
/// hien tai truoc, thanh ky truoc chi la moc tham chieu.
class CompareBars extends StatelessWidget {
  final double? current;
  final double? previous;
  final double max;
  final Color color;

  const CompareBars({
    super.key,
    required this.current,
    required this.previous,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        HBar(value: current, max: max, color: color),
        const SizedBox(height: 3),
        HBar(
          value: previous,
          max: max,
          color: ElectricityColors.prevBar,
          height: 3,
        ),
      ],
    );
  }
}

/// Cham mau + nhan (legend).
class LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final bool square;

  const LegendDot({
    super.key,
    required this.color,
    required this.label,
    this.square = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: square ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: square ? BorderRadius.circular(2) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Ucs.t11()),
      ],
    );
  }
}

/// Phan con lai cua thang: soc cheo.
class StripePainter extends CustomPainter {
  final Color color;

  const StripePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    const gap = 6.0;
    for (var x = -size.height; x < size.width; x += gap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(StripePainter oldDelegate) => oldDelegate.color != color;
}

class Sparkline extends StatelessWidget {
  final List<double?> values;
  final Color color;

  const Sparkline({super.key, required this.values, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(double.infinity, 24),
      painter: _SparklinePainter(values, color),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double?> values;
  final Color color;

  _SparklinePainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final points = values.whereType<double>().toList();
    if (points.length < 2) return;

    final minV = points.reduce(math.min);
    final maxV = points.reduce(math.max);
    final span = maxV - minV == 0 ? 1.0 : maxV - minV;
    final stepX = size.width / (values.length - 1);

    final path = Path();
    var started = false;
    Offset? first;
    Offset? last;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) continue;
      final p = Offset(
        i * stepX,
        size.height - 3 - (v - minV) / span * (size.height - 6),
      );
      if (started) {
        path.lineTo(p.dx, p.dy);
      } else {
        path.moveTo(p.dx, p.dy);
        started = true;
        first = p;
      }
      last = p;
    }

    // Vung mo duoi duong: nhin "co khoi" ma khong lan at duong chinh.
    if (first != null && last != null) {
      final area = Path.from(path)
        ..lineTo(last.dx, size.height)
        ..lineTo(first.dx, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: .22), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    if (last != null) {
      canvas.drawCircle(last, 3.2, Paint()..color = Ucs.surface);
      canvas.drawCircle(last, 2.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.values != values;
}

class SkeletonBox extends StatelessWidget {
  final double? height;
  final double? width;

  const SkeletonBox({super.key, this.height, this.width});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: ElectricityColors.track,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}

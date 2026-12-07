import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../weather_widgets/weather/model/weather_data.dart';
import '../../shared/formatters/month_formatter.dart';
import '../utility_dashboard_overview_widgets/utility_dashboard_top_bar.dart'
    show showUtilityMonthPicker;
import '../../shared/holiday/vn_holiday.dart';
import 'holiday_decor.dart' show HolidayBadge;
import 'ucs_tokens.dart';

/// Thoi tiet hien tai do ban do lay (polling map.weather), header chi doc.
typedef WeatherSnapshot = ({WeatherData? weather, bool unavailable});

/// Header MAIN: tieu de | site segmented | dong ho + ngay, thoi tiet, thang.
class MainHeader extends StatelessWidget {
  final bool isActive;
  final String site;
  final ValueChanged<String> onSiteChanged;
  final DateTime month;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueListenable<WeatherSnapshot> weather;

  /// Ngay le dang dien ra -> chip loi chuc canh tieu de.
  final VnHoliday? holiday;

  const MainHeader({
    super.key,
    required this.isActive,
    required this.site,
    required this.onSiteChanged,
    required this.month,
    required this.onMonthChanged,
    required this.weather,
    this.holiday,
  });

  /// Duoi chieu rong nay 1 dong khong du cho -> tach 2 dong.
  static const double twoLineBelow = 1100;

  @override
  Widget build(BuildContext context) {
    final titleText = Text(
      'Utility Control System',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Ucs.t18(),
    );
    final holiday = this.holiday;
    final Widget title = holiday == null
        ? titleText
        : Row(
            children: [
              Flexible(child: titleText),
              const SizedBox(width: Ucs.gap),
              Flexible(child: HolidayBadge(holiday: holiday)),
            ],
          );
    final site = _SiteSegmented(value: this.site, onChanged: onSiteChanged);
    final status = <Widget>[
      // Dong ho tick moi giay: lop ve rieng, khong ve lai ca header / Overview.
      RepaintBoundary(child: _Clock(isActive: isActive)),
      const SizedBox(width: Ucs.gapLg),
      const _Divider(),
      const SizedBox(width: Ucs.gapLg),
      ValueListenableBuilder<WeatherSnapshot>(
        valueListenable: weather,
        builder: (_, snap, __) => _Weather(snapshot: snap),
      ),
      const SizedBox(width: Ucs.gapLg),
      _MonthButton(month: month, onChanged: onMonthChanged),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= twoLineBelow) {
          return SizedBox(
            height: 40,
            child: Row(
              children: [
                Flexible(child: title),
                const SizedBox(width: Ucs.gapLg * 2),
                site,
                const Spacer(),
                ...status,
              ],
            ),
          );
        }
        // Man hep: dong 1 = tieu de + site; dong 2 = dong ho / thoi tiet /
        // thang (cuon ngang neu van chat, khong tran).
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: Ucs.gapLg),
                  site,
                ],
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 36,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(children: status),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 20, color: Ucs.border);
}

// ============================================================
// SEGMENTED
// ============================================================

/// Segmented control dung chung (site / range).
class UcsSegmented<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final Color accent;

  const UcsSegmented({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.accent = Ucs.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Ucs.bg,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (item, label) in items)
            _SegmentButton(
              label: label,
              selected: item == value,
              accent: accent,
              onTap: () => onChanged(item),
            ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Ucs.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(Ucs.radiusControl - 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(Ucs.radiusControl - 2),
        onTap: selected ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: selected
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(Ucs.radiusControl - 2),
                  border: Border.all(color: Ucs.border),
                )
              : null,
          child: Text(
            label,
            style: Ucs.t13(
              color: selected ? accent : Ucs.muted,
              w: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _SiteSegmented extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _SiteSegmented({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return UcsSegmented<String>(
      items: [for (final s in SiteOption.all) (s.facId, s.label)],
      value: value,
      onChanged: onChanged,
    );
  }
}

// ============================================================
// CLOCK
// ============================================================

class _Clock extends StatefulWidget {
  final bool isActive;

  const _Clock({required this.isActive});

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  static final _time = DateFormat('HH:mm:ss');
  static final _date = DateFormat('EEE, d MMM yyyy');

  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _Clock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) _sync();
  }

  /// Chi tick khi tab MAIN dang hien.
  void _sync() {
    _timer?.cancel();
    _timer = null;
    if (!widget.isActive) return;

    setStateIfMounted();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setStateIfMounted(),
    );
  }

  void setStateIfMounted() {
    if (!mounted) return;
    setState(() => _now = DateTime.now());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(_time.format(_now), style: Ucs.t18()),
        const SizedBox(width: 8),
        Text(_date.format(_now), style: Ucs.t13(color: Ucs.muted)),
      ],
    );
  }
}

// ============================================================
// WEATHER
// ============================================================

class _Weather extends StatelessWidget {
  final WeatherSnapshot snapshot;

  const _Weather({required this.snapshot});

  static IconData _icon(String condition) {
    final c = condition.toLowerCase();
    if (c.contains('thunder') || c.contains('storm')) {
      return Icons.thunderstorm_outlined;
    }
    if (c.contains('rain') || c.contains('drizzle')) return Icons.grain_rounded;
    if (c.contains('cloud')) return Icons.cloud_outlined;
    if (c.contains('mist') || c.contains('fog') || c.contains('haze')) {
      return Icons.blur_on_rounded;
    }
    return Icons.wb_sunny_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final weather = snapshot.weather;

    if (weather == null) {
      return Tooltip(
        message: snapshot.unavailable
            ? 'Weather API unavailable'
            : 'Loading weather',
        child: Text('— °C', style: Ucs.t13(color: Ucs.muted)),
      );
    }

    final condition = weather.condition.isEmpty
        ? ''
        : '${weather.condition[0].toUpperCase()}${weather.condition.substring(1)}';

    return Tooltip(
      message: snapshot.unavailable
          ? 'Weather API unavailable — showing last value'
          : 'Wind ${weather.windSpeed.toStringAsFixed(1)} m/s',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon(weather.condition), size: 18, color: Ucs.muted),
          const SizedBox(width: 6),
          Text(
            '${weather.temperature.toStringAsFixed(0)} °C',
            style: Ucs.t13(),
          ),
          if (condition.isNotEmpty) ...[
            const SizedBox(width: 6),
            Text(condition, style: Ucs.t13(color: Ucs.muted)),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// MONTH
// ============================================================

class _MonthButton extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  const _MonthButton({required this.month, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final picked = await showUtilityMonthPicker(context, month);
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Ucs.surface,
      borderRadius: BorderRadius.circular(Ucs.radiusControl),
      child: InkWell(
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        onTap: () => _pick(context),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
            border: Border.all(color: Ucs.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 16,
                color: Ucs.muted,
              ),
              const SizedBox(width: 8),
              Text(MonthFormatter.fromDateTime(month), style: Ucs.t13()),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more_rounded, size: 16, color: Ucs.muted),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../weather_widgets/weather/model/weather_data.dart';
import '../../shared/holiday/vn_holiday.dart';
import '../../shared/polling/polling_coordinator.dart';
import '../../shared/theme/light_mode.dart';
import '../../shared/widgets/glyph_spans.dart';
import '../../signal_health/controllers/signal_health_matrix_controller.dart';
import '../../utility_catalog/providers/latest_provider.dart';
import '../../utility_dashboard_fac_details/api/utility_facade_service.dart';
import '../../utility_dashboard_fac_details/screens/utility_fac_detail_screen.dart';
import '../models/energy_monthly_summary.dart';
import '../models/utility_daily_dashboard_response.dart';
import '../providers/monthly_summary_store.dart';
import '../utility_dashboard_overview_widgets/factory_map_with_rain.dart';
import 'factory_zones.dart';
import 'holiday_decor.dart';
import 'holiday_ride.dart';
import 'holiday_props.dart';
import 'map_mascot.dart';
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'sensor_now_panel.dart';
import 'ucs_tokens.dart';
import 'ucs_widgets.dart';
import 'utility_limits_store.dart';
import '../../shared/state/list_snapshot.dart';

const double _kDockHeight = 84;

/// Anh ban do goc (vien cyan in san) -> (anh da khu vien, mat na vien).
/// Tao bang script tach mau (hue cyan); anh khac: null = dung nguyen anh.
(String, String)? _mapVariant(String url) => switch (url) {
  'assets/images/SPC2_AM.png' => (
    'assets/images/SPC2_AM_neutral.png',
    'assets/images/SPC2_AM_glow.png',
  ),
  'assets/images/SPC2_AM_night.png' => (
    'assets/images/SPC2_AM_night_neutral.png',
    'assets/images/SPC2_AM_night_glow.png',
  ),
  _ => null,
};

/// Footer KVH cao hon dock: so lon (18) doc duoc tu xa tren TV.
const double _kFooterHeight = 80;

/// Nut tron "Assistant" o goc phai footer / dock. Tam an (tro ly chua co,
/// mascot tren ban do da dam nhan vai tro nay); bat lai = true.
const bool _kShowAssistantButton = false;

/// Tong solar thang tu daily dien; null = chua co du lieu daily.
double? _solarMtd(List<UtilityDailyElectricityPoint>? rows) {
  if (rows == null || rows.isEmpty) return null;
  return rows.fold<double>(
    0,
    (s, r) => s + (r.solarKwh.isFinite ? r.solarKwh : 0),
  );
}

String _num(double? v, UtilityKind kind) {
  if (v == null || !v.isFinite) return '—';
  return switch (kind) {
    UtilityKind.elec => formatNumber(v),
    UtilityKind.water => v.toStringAsFixed(1),
    UtilityKind.air => v.toStringAsFixed(2),
  };
}

/// Ban do flycam + vung toa nha + chip + dock cua fac dang chon.
class FactoryMapPanel extends StatefulWidget {
  final bool isActive;
  final String mainImageUrl;
  final String nightImageUrl;
  final String monthKey;

  final UtilityKind utility;

  /// null = KVH: 3 khung giong nhau, dock hien so toan khu.
  final FactoryId? selectedFactory;
  final ValueChanged<FactoryId> onFactorySelected;

  final void Function(WeatherData? weather, bool unavailable) onWeatherChanged;
  final VoidCallback onOpenAssistant;

  /// Mascot: bam khi co NG register -> mo tab ALARMS.
  final VoidCallback? onOpenAlarms;

  /// Ngay le dang dien ra (null = ngay thuong): trang tri ban do + mascot.
  final VnHoliday? holiday;

  const FactoryMapPanel({
    super.key,
    required this.isActive,
    required this.mainImageUrl,
    required this.nightImageUrl,
    required this.monthKey,
    required this.utility,
    required this.selectedFactory,
    required this.onFactorySelected,
    required this.onWeatherChanged,
    required this.onOpenAssistant,
    this.onOpenAlarms,
    this.holiday,
  });

  @override
  State<FactoryMapPanel> createState() => _FactoryMapPanelState();
}

class _FactoryMapPanelState extends State<FactoryMapPanel> {
  Size _imageSize = kMapImageFallbackSize;
  ImageStream? _imageStream;
  late final ImageStreamListener _imageListener = ImageStreamListener((
    info,
    _,
  ) {
    final size = Size(
      info.image.width.toDouble(),
      info.image.height.toDouble(),
    );
    if (mounted && size != _imageSize) setState(() => _imageSize = size);
  });

  FactoryId? _hovered;

  /// Mascot dang cuoi tuan loc giao qua (Noel) -> an mascot duoi dat.
  /// ValueNotifier (khong setState): chi mascot rebuild, KHONG rebuild ca
  /// ban do dung khoanh khac dang chay hoat hinh nhay len / xuong.
  final ValueNotifier<bool> _mascotRiding = ValueNotifier(false);

  /// Vua giao qua xong: mascot chuc mung vai giay.
  final ValueNotifier<String?> _rideGreeting = ValueNotifier(null);
  Timer? _rideGreetingTimer;

  void _onRidingChanged(bool riding) {
    if (!mounted || riding == _mascotRiding.value) return;
    _rideGreetingTimer?.cancel();
    _mascotRiding.value = riding;
    if (riding) {
      _rideGreeting.value = null;
    } else {
      final holiday = widget.holiday;
      _rideGreeting.value = holiday == null
          ? null
          : holidayRideGreeting(holiday);
      _rideGreetingTimer = Timer(const Duration(seconds: 12), () {
        _rideGreeting.value = null;
      });
    }
  }

  /// Diem dung cua tuan loc tai xuong [f]: qua roi vao chu cai A/B/C tren
  /// mai; the dung NGOAI mai (khong che so tren mai): B, C phia tren mai,
  /// A phia duoi (tren mai A la xuong B).
  RideStop _rideStop(
    FactoryId f, {
    required Rect imageRect,
    required Size labelBox,
    required Size box,
    required double groundBottom,
    required double heading,
    required OverviewSeriesStore series,
    required String month,
    required double? mtdKwh,
    required double? mtdUsd,
  }) {
    const tagHalfW = 120.0, tagH = 100.0, gap = 8.0;
    final roof = zonePath(f, imageRect).getBounds();
    final label = roofLabelCenter(f, imageRect);
    final below = f == FactoryId.a;
    final anchor = Offset(
      label.dx.clamp(
        tagHalfW + gap,
        math.max(tagHalfW + gap, box.width - tagHalfW - gap),
      ),
      below
          ? math.min(roof.bottom + gap, box.height - groundBottom - tagH - gap)
          : math.max(tagH + gap, roof.top - gap),
    );
    final (caption, kwh, usd) = _rideValues(f, series, month, mtdKwh, mtdUsd);
    return RideStop(
      label: f.label,
      // tam chu cai (32% trai cua khung nhan)
      target: Offset(label.dx - labelBox.width * .34, label.dy),
      heading: heading,
      tagAnchor: anchor,
      tagBelow: below,
      caption: caption,
      kwh: kwh,
      usd: usd,
    );
  }

  /// So "qua": hom nay (hourly tung fac neu da tai; khong thi daily ngay
  /// moi nhat, tien = kWh × don gia TB thang), cuoi cung la MTD.
  (String, double?, double?) _rideValues(
    FactoryId f,
    OverviewSeriesStore series,
    String month,
    double? mtdKwh,
    double? mtdUsd,
  ) {
    final hourly = series.hourly(f.facId)?.electricity ?? const [];
    final hKwh = [for (final r in hourly) r.today].whereType<double>();
    if (hKwh.isNotEmpty) {
      final hUsd = [for (final r in hourly) r.todayUsd].whereType<double>();
      return (
        'Today',
        hKwh.fold<double>(0, (s, v) => s + v),
        hUsd.isEmpty ? null : hUsd.fold<double>(0, (s, v) => s + v),
      );
    }

    final daily = [
      for (final r
          in series.daily(f.facId, month)?.electricity ??
              const <UtilityDailyElectricityPoint>[])
        if (r.displayGridKwh > 0) r,
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (daily.isNotEmpty) {
      final last = daily.last;
      final now = DateTime.now();
      final d = DateTime(last.date.year, last.date.month, last.date.day);
      final today = DateTime(now.year, now.month, now.day);
      final caption = switch (today.difference(d).inDays) {
        0 => 'Today',
        1 => 'Yesterday',
        _ => DateFormat('d MMM').format(d),
      };
      final kwh = last.displayGridKwh;
      final price = mtdKwh != null && mtdKwh > 0 && mtdUsd != null
          ? mtdUsd / mtdKwh
          : null;
      return (caption, kwh, price == null ? null : kwh * price);
    }
    return ('Month to date', mtdKwh, mtdUsd);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImage();
  }

  @override
  void didUpdateWidget(covariant FactoryMapPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mainImageUrl != widget.mainImageUrl) _resolveImage();
  }

  /// Kich thuoc that cua anh -> toa do polygon (theo % anh) khop BoxFit.cover.
  void _resolveImage() {
    final stream = AssetImage(
      widget.mainImageUrl,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _imageStream?.key) return;
    _imageStream?.removeListener(_imageListener);
    _imageStream = stream..addListener(_imageListener);
  }

  @override
  void dispose() {
    _imageStream?.removeListener(_imageListener);
    _rideGreetingTimer?.cancel();
    _mascotRiding.dispose();
    _rideGreeting.dispose();
    super.dispose();
  }

  FactoryId? _hitTest(Offset local, Rect imageRect) {
    for (final id in FactoryId.values) {
      if (zonePath(id, imageRect).contains(local)) return id;
    }
    return null;
  }

  void _openFactory(FactoryId id) {
    final service = context.read<UtilityFacadeService>();
    final latestProvider = context.read<LatestProvider>();
    final polling = context.read<PollingCoordinator>();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<LatestProvider>.value(
          value: latestProvider,
          child: UtilityFacDetailScreen(
            facId: id.facId,
            service: service,
            pollingCoordinator: polling,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final month = widget.monthKey;
    final prev = prevMonthKey(month);

    // Chi rebuild ban do (cay widget lon nhat man TV) khi CHINH du lieu no ve
    // doi - khong phai moi lan store / signal-health notify.
    final seriesKeys = <SeriesKey>{
      const SeriesKey.minute('KVH'),
      for (final f in FactoryId.values) ...[
        SeriesKey.hourly(f.facId),
        SeriesKey.daily(f.facId, month),
        SeriesKey.daily(f.facId, prev),
      ],
    };
    context.select<OverviewSeriesStore, ListSnapshot>(
      (s) => s.snapshotOf(seriesKeys),
    );
    final series = context.read<OverviewSeriesStore>();

    final summaryKeys = [
      for (final fac in ['KVH', for (final f in FactoryId.values) f.facId])
        (fac, month),
    ];
    context.select<MonthlySummaryStore, ListSnapshot>(
      (s) => s.snapshotOf(summaryKeys),
    );
    final summaries = context.read<MonthlySummaryStore>();

    UtilityLimitsStore.watchOf(context);
    // List signal-health la object moi moi lan lam moi (1-5 phut): chi so
    // so NG theo fac (gia tri ban do dung).
    context.select<SignalHealthMatrixController, String>((c) {
      final ng = ngRegistersByFactory(c.data);
      return ng == null
          ? '-'
          : FactoryId.values.map((f) => '${ng[f]}').join(',');
    });
    final ngRows = context.read<SignalHealthMatrixController>().data;
    final kvhMinute = series.minute('KVH');
    final waterByFac = minuteSeriesByFactory(kvhMinute?.water ?? const []);
    // Ap suat khi theo fac: uu tien minute-dashboard KVH (ten "Fac_X - ...").
    // Sensor khi thuong khong co tien to fac -> lay hourly tung fac (TodayCard
    // da watch san) de chip / dock khong bi "—".
    final airMinuteByFac = minuteSeriesByFactory(kvhMinute?.air ?? const []);
    final airFromHourly = <FactoryId>{};
    final airByFac = <FactoryId, List<TrendPoint>>{};
    for (final f in FactoryId.values) {
      final minute = airMinuteByFac[f];
      if (minute != null && minute.isNotEmpty) {
        airByFac[f] = minute;
        continue;
      }
      final hourly = hourlySensorSeries(
        series.hourly(f.facId)?.air ?? const [],
      );
      if (hourly.isNotEmpty) {
        airByFac[f] = hourly;
        airFromHourly.add(f);
      }
    }

    EnergyMonthlySummary? elecOf(String facId) =>
        summaryOf(summaries.rowsOf(facId, month), UtilityKind.elec);

    final facKwh = {
      for (final f in FactoryId.values) f: elecOf(f.facId)?.value,
    };
    final kvhKwh =
        elecOf('KVH')?.value ??
        (facKwh.values.every((v) => v == null)
            ? null
            : facKwh.values.fold<double>(0, (s, v) => s + (v ?? 0)));

    ZoneReading readingOf(FactoryId f) => switch (widget.utility) {
      UtilityKind.elec => electricityZone(
        facSummary: elecOf(f.facId),
        kvhKwh: kvhKwh,
        daily: series.daily(f.facId, month),
        prevDaily: series.daily(f.facId, prev),
        month: month,
      ),
      UtilityKind.water => waterZone(waterByFac[f], facId: f.facId),
      UtilityKind.air => airZone(
        airByFac[f],
        window: airFromHourly.contains(f) ? 'today' : '1h',
        facId: f.facId,
      ),
    };

    final readings = {for (final f in FactoryId.values) f: readingOf(f)};
    final selected = widget.selectedFactory;

    // ---- Dock: fac dang chon, hoac KVH (toan khu) khi chua chon ----
    double? lastOf(List<TrendPoint>? s) =>
        s == null || s.isEmpty ? null : s.last.y;

    final waterNowByFac = [
      for (final f in FactoryId.values) lastOf(waterByFac[f]),
    ];
    final hottestWater = waterNowByFac.whereType<double>().fold<double?>(
      null,
      (a, b) => a == null || b > a ? b : a,
    );
    // KVH: ap suat khi chung cua toan khu (minute-dashboard KVH).
    final kvhAir = lastOf(minuteSeries(kvhMinute?.air ?? const []));

    final dockWater = selected == null
        ? hottestWater
        : lastOf(waterByFac[selected]);
    final dockAir = selected == null ? kvhAir : lastOf(airByFac[selected]);
    final ngTotal = context.select<SignalHealthMatrixController, int?>(
      (c) => c.hasData ? c.totalNgRegister : null,
    );
    final ngByFac = ngRegistersByFactory(ngRows);
    final dockNg = selected == null ? ngTotal : ngByFac?[selected];

    final healthOffline = context.select<SignalHealthMatrixController, bool>(
      (c) => c.error != null,
    );
    final waterNowByFacId = {
      for (final f in FactoryId.values) f: lastOf(waterByFac[f]),
    };
    final mascotStatus = _mascotStatus(
      offline: healthOffline,
      selected: selected,
      ngTotal: ngTotal,
      ngByFac: ngByFac,
      waterNow: waterNowByFacId,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(Ucs.radiusCard),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Ucs.radiusCard),
          border: Border.all(color: Ucs.border),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final box = Size(c.maxWidth, c.maxHeight);
            final imageRect = coverRect(box, _imageSize);
            final labelBox = _commonLabelBox(imageRect);
            final mascotSize = (box.height * .24).clamp(96.0, 150.0);
            final groundBottom = selected != null
                ? _kDockHeight
                : _kFooterHeight;
            final mascotTargetX = selected == null
                ? null
                : _mascotStandX(
                    zonePath(selected, imageRect).getBounds(),
                    box.width,
                    mascotSize * .7,
                  );
            // Co canh bao: mascot gian, chay lan luot toi canh tung xuong
            // dang loi (chi o KVH; dang xem 1 xuong thi dung canh xuong do).
            final angry = mascotStatus.mood == MascotMood.alert;
            final patrol = !angry || selected != null
                ? const <MascotPatrolStop>[]
                : [
                    for (final f in FactoryId.values)
                      if (_warningOf(f, ngByFac, waterNowByFacId)
                          case final msg?)
                        () {
                          final roof = zonePath(f, imageRect).getBounds();
                          return MascotPatrolStop(
                            x: _mascotStandX(roof, box.width, mascotSize * .7),
                            footY: roof.bottom,
                            message: msg,
                          );
                        }(),
                  ];

            return Stack(
              fit: StackFit.expand,
              children: [
                // Anh da khu vien cyan san co + mat na vien to theo mau
                // utility dang chon (dien / nuoc / khi).
                FactoryMapWithRain(
                  isActive: widget.isActive,
                  mainImageUrl:
                      _mapVariant(widget.mainImageUrl)?.$1 ??
                      widget.mainImageUrl,
                  nightImageUrl:
                      _mapVariant(widget.nightImageUrl)?.$1 ??
                      widget.nightImageUrl,
                  dayGlowUrl: _mapVariant(widget.mainImageUrl)?.$2,
                  nightGlowUrl: _mapVariant(widget.nightImageUrl)?.$2,
                  glowColor: _mapVariant(widget.mainImageUrl) == null
                      ? null
                      : widget.utility.color,
                  showWeatherInfo: false,
                  decorated: false,
                  onWeatherChanged: widget.onWeatherChanged,
                ),

                // Lop toi giu chu / chip doc duoc tren anh. Che do sang: lop
                // nay qua bo loc dao mau thanh MAN TRANG phu ca anh -> UI
                // "duc"; chi giu rat nhe (chu da co nen = mat mai).
                IgnorePointer(
                  child: LightModeBuilder(
                    builder: (context, light) => DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: light ? .08 : .45),
                            Colors.black.withValues(alpha: light ? 0 : .15),
                            Colors.black.withValues(alpha: light ? .18 : .75),
                          ],
                          stops: const [0, .5, 1],
                        ),
                      ),
                    ),
                  ),
                ),

                // Ngay le: tuyet / hoa mai / den long... + day trang tri.
                if (widget.holiday case final holiday?)
                  HolidayDecorLayer(
                    holiday: holiday,
                    isActive: widget.isActive,
                  ),

                // Vung toa nha (to + vien) va hit-test.
                MouseRegion(
                  cursor: _hovered == null
                      ? MouseCursor.defer
                      : SystemMouseCursors.click,
                  onHover: (e) {
                    final hit = _hitTest(e.localPosition, imageRect);
                    if (hit != _hovered) setState(() => _hovered = hit);
                  },
                  onExit: (_) {
                    if (_hovered != null) setState(() => _hovered = null);
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTapUp: (d) {
                      final hit = _hitTest(d.localPosition, imageRect);
                      if (hit == null) return;
                      // Bấm lại đúng xưởng đang chọn -> mở trang chi tiết.
                      if (hit == selected) {
                        _openFactory(hit);
                        return;
                      }
                      widget.onFactorySelected(hit);
                    },
                    child: CustomPaint(
                      painter: _ZonesPainter(
                        imageRect: imageRect,
                        color: widget.utility.color,
                        intensities: {
                          for (final e in readings.entries)
                            e.key: e.value.intensity,
                        },
                        selected: selected,
                        hovered: _hovered,
                        light: isLightUi,
                      ),
                    ),
                  ),
                ),

                for (final f in FactoryId.values)
                  _positionedRoofLabel(
                    f,
                    readings[f]!,
                    roofLabelCenter(f, imageRect),
                    labelBox,
                    ngByFac?[f],
                  ),

                Positioned(
                  top: 12,
                  right: 12,
                  child: _RankPanel(
                    utility: widget.utility,
                    selected: selected,
                    readings: readings,
                    windowLabel: {
                      for (final f in FactoryId.values)
                        f:
                            airFromHourly.contains(f) &&
                                widget.utility == UtilityKind.air
                            ? 'today'
                            : '1h',
                    },
                    // Chua co so nao + dang tai -> skeleton thay vi "No data".
                    loading: switch (widget.utility) {
                      UtilityKind.elec =>
                        facKwh.values.every((v) => v == null) &&
                            FactoryId.values.any(
                              (f) => summaries.isLoading(f.facId, month),
                            ),
                      UtilityKind.air =>
                        airByFac.isEmpty &&
                            series.isLoading(SeriesKey.minute('KVH')),
                      _ =>
                        kvhMinute == null &&
                            series.isLoading(SeriesKey.minute('KVH')),
                    },
                    // Dien: solar MTD tung fac = tong solarKwh daily cua thang.
                    solar: widget.utility == UtilityKind.elec
                        ? {
                            for (final f in FactoryId.values)
                              f: _solarMtd(
                                series.daily(f.facId, month)?.electricity,
                              ),
                          }
                        : const {},
                    values: {
                      for (final f in FactoryId.values)
                        f: switch (widget.utility) {
                          UtilityKind.elec => facKwh[f],
                          UtilityKind.water => lastOf(waterByFac[f]),
                          UtilityKind.air => lastOf(airByFac[f]),
                        },
                    },
                  ),
                ),

                // KVH: KHONG hien dock (chi lap lai hang KPI). Chi khi bam 1
                // toa nha moi hien dock chi tiet cua toa do.
                if (selected != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _kDockHeight,
                    child: _Dock(
                      monthKey: month,
                      factory: selected,
                      utility: widget.utility,
                      elec: elecOf(selected.facId),
                      now: widget.utility == UtilityKind.water
                          ? dockWater
                          : dockAir,
                      waterNow: dockWater,
                      airNow: dockAir,
                      ngRegisters: dockNg,
                      onOpenFactory: () => _openFactory(selected),
                      onOpenAssistant: widget.onOpenAssistant,
                    ),
                  )
                else
                  // KVH: footer 3 nha may, chi cac utility KHONG hien tren mai.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _kFooterHeight,
                    child: _SiteFooter(
                      utility: widget.utility,
                      kwh: facKwh,
                      water: {
                        for (final f in FactoryId.values)
                          f: lastOf(waterByFac[f]),
                      },
                      air: {
                        for (final f in FactoryId.values)
                          f: lastOf(airByFac[f]),
                      },
                      ng: ngByFac,
                      onSelect: widget.onFactorySelected,
                      onOpenAssistant: widget.onOpenAssistant,
                    ),
                  ),

                // Ngay le: vat dac trung (cay thong, chau mai...) dung tren
                // mep footer / dock o goc trai, doi xung voi mascot goc phai.
                if (widget.holiday case final holiday?)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    left: 6,
                    bottom:
                        (selected != null ? _kDockHeight : _kFooterHeight) - 1,
                    // ~85% co mascot: trang tri phu, khong lan at so lieu
                    width: mascotSize * .85,
                    height: mascotSize * .85,
                    child: HolidayGroundProp(
                      holiday: holiday,
                      isActive: widget.isActive,
                    ),
                  ),

                // Mascot dung tren mep footer / dock, di toi canh toa dang chon.
                MapMascot.positioned(
                  groundBottom: groundBottom,
                  mascot: MapMascot(
                    isActive: widget.isActive,
                    size: mascotSize,
                    targetX: mascotTargetX,
                    mood: mascotStatus.mood,
                    message: mascotStatus.message,
                    pinMessage: mascotStatus.mood != MascotMood.normal,
                    tooltip: mascotStatus.tapHint,
                    onTap: mascotStatus.onTap,
                    holiday: widget.holiday,
                    hidden: _mascotRiding,
                    greeting: _rideGreeting,
                    angry: angry,
                    patrol: patrol,
                  ),
                ),

                // Ngay le: moi 30 phut mascot cuoi thu cuoi theo le (tuan
                // loc, ca chep, den ong sao, may bay, bong bay, ten lua)
                // bay qua tung xuong, tha qua -> the kWh + USD
                // (xem holiday_ride.dart).
                Positioned.fill(
                  child: HolidayRideLayer(
                    holiday: widget.holiday,
                    // dang di tuan canh bao: khong cuoi thu (vi tri nha sai)
                    enabled: widget.isActive && patrol.isEmpty,
                    home: Offset(
                      _mascotCenterX(box.width, mascotSize, mascotTargetX),
                      box.height - groundBottom - mascotSize * .23,
                    ),
                    riderSize: mascotSize * .7,
                    groundSize: mascotSize,
                    outfit: mascotOutfitFor(widget.holiday),
                    onRidingChanged: _onRidingChanged,
                    // C (phai) -> A (trai duoi) bay sang trai, vong chu U
                    // -> B (trai tren) bay sang phai, roi ve nha.
                    stops: [
                      for (final (f, heading) in const [
                        (FactoryId.c, -1.0),
                        (FactoryId.a, -1.0),
                        (FactoryId.b, 1.0),
                      ])
                        _rideStop(
                          f,
                          imageRect: imageRect,
                          labelBox: labelBox,
                          box: box,
                          groundBottom: groundBottom,
                          heading: heading,
                          series: series,
                          month: month,
                          // so tren mai = MTD cua fac (summary, hoac tong
                          // daily khi chua co summary)
                          mtdKwh: readings[f]?.value,
                          mtdUsd: readings[f]?.cost,
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Tam x (px) cua mascot dang dung: cung phep tinh voi
  /// `MapMascot._alignmentFor` (vi tri nha = Alignment.x 0.97).
  static double _mascotCenterX(double width, double size, double? targetX) {
    final robotW = size * .7;
    final free = width - robotW;
    if (free <= 0) return width / 2;
    final lo = robotW / 2 + free * .015;
    final hi = robotW / 2 + free * .985;
    return targetX == null ? hi : targetX.clamp(lo, hi);
  }

  /// Tam x de mascot dung CANH toa nha (khong che nhan so tren mai): ben
  /// phai toa, het cho thi ben trai.
  static double _mascotStandX(Rect roof, double width, double robotW) {
    final right = roof.right + robotW * .15;
    if (right + robotW / 2 <= width) return right;
    return roof.left - robotW * .15;
  }

  /// Loi thoai khi mascot di tuan toi xuong [f]; null = xuong khong co
  /// canh bao (NG register hoac nuoc lam mat VUOT nguong).
  static String? _warningOf(
    FactoryId f,
    Map<FactoryId, int>? ngByFac,
    Map<FactoryId, double?> waterNow,
  ) {
    final ng = ngByFac?[f] ?? 0;
    final water = waterNow[f];
    final limit = UtilityLimits.primary(UtilityKind.water, f.facId);
    final hot = water != null && limit != null && water >= limit;
    if (ng <= 0 && !hot) return null;

    return [
      '${f.label}:',
      if (ng > 0) '$ng NG register${ng == 1 ? '' : 's'}!',
      if (hot)
        'Cooling water ${water.toStringAsFixed(1)} °C, over '
            '${UtilityLimits.text(limit)} °C!',
      'Tap me to open Alarms.',
    ].join(' ');
  }

  /// Tam trang + loi thoai cua mascot, uu tien: mat ket noi > NG > nuoc gan
  /// nguong > binh thuong.
  ({MascotMood mood, String message, String tapHint, VoidCallback? onTap})
  _mascotStatus({
    required bool offline,
    required FactoryId? selected,
    required int? ngTotal,
    required Map<FactoryId, int>? ngByFac,
    required Map<FactoryId, double?> waterNow,
  }) {
    String regs(int n) => '$n NG register${n == 1 ? '' : 's'}';

    if (offline) {
      return (
        mood: MascotMood.offline,
        message: 'I lost the signal-health feed. Figures may be out of date.',
        tapHint: 'Signal-health feed unavailable',
        onTap: null,
      );
    }

    final total = ngTotal ?? 0;
    if (total > 0) {
      final atSelected = selected == null ? null : ngByFac?[selected];
      final message = switch ((selected, atSelected)) {
        (final FactoryId f, final int n) when n > 0 =>
          '${f.label}: ${regs(n)}. Tap me to open Alarms.',
        (final FactoryId f, _) =>
          '${f.label} looks fine, but ${regs(total)} need attention elsewhere.',
        _ => '${regs(total)} need attention. Tap me to open Alarms.',
      };
      return (
        mood: MascotMood.alert,
        message: message,
        tapHint: 'Open Alarms',
        onTap: widget.onOpenAlarms,
      );
    }

    // Nuoc lam mat gan nguong (cung nguong voi footer / dock).
    // Nguong rieng tung fac (BE), khong co -> KVH.
    double limitOf(FactoryId f) =>
        UtilityLimits.primary(UtilityKind.water, f.facId)!;
    final hot = [
      for (final f in FactoryId.values)
        if ((waterNow[f] ?? double.negativeInfinity) >=
            limitOf(f) - UtilityLimits.waterNearBandOf(f.facId))
          f,
    ];
    if (hot.isNotEmpty) {
      // Uu tien xuong VUOT nguong, roi toi xuong dang chon.
      final over = [
        for (final f in hot)
          if (waterNow[f]! >= limitOf(f)) f,
      ];
      final pool = over.isNotEmpty ? over : hot;
      final f = selected != null && pool.contains(selected)
          ? selected
          : pool.first;
      final value = waterNow[f]!;
      final limit = limitOf(f);
      final isOver = value >= limit;

      return (
        // Vuot nguong = canh bao. Chi GAN nguong = luu y (mood binh thuong),
        // khop header "All utilities normal".
        mood: isOver ? MascotMood.alert : MascotMood.normal,
        message: isOver
            ? 'Cooling water at ${f.label} is ${value.toStringAsFixed(1)} °C, '
                  'over the ${UtilityLimits.text(limit)} °C limit!'
            : 'Heads-up: cooling water at ${f.label} is '
                  '${value.toStringAsFixed(1)} °C, '
                  '${(limit - value).toStringAsFixed(1)} °C below the '
                  '${UtilityLimits.text(limit)} °C limit.',
        tapHint: 'Show ${f.label}',
        onTap: f == selected ? null : () => widget.onFactorySelected(f),
      );
    }

    return (
      mood: MascotMood.normal,
      message: switch ((selected, ngTotal, widget.holiday)) {
        (_, null, _) => 'Checking signals…',
        (final FactoryId f, _, _) => '${f.label}: all signals OK.',
        (_, _, final VnHoliday h) => '${h.greeting} All systems normal.',
        _ => 'All systems normal. Tap a building for details.',
      },
      tapHint: 'Status',
      onTap: null,
    );
  }

  /// Khung nhan CHUNG cho ca 3 mai = khung cua mai nho nhat (da chua le 10%)
  /// -> chu cai + so lieu 3 nha may cung mot co.
  static Size _commonLabelBox(Rect imageRect) {
    var w = double.infinity;
    var h = double.infinity;
    for (final f in FactoryId.values) {
      final roof = zonePath(f, imageRect).getBounds();
      final area = roof.deflate(roof.shortestSide * .10);
      if (area.width < w) w = area.width;
      if (area.height < h) h = area.height;
    }
    return Size(w.isFinite ? w : 0, h.isFinite ? h : 0);
  }

  /// Nhan so lieu dat GIUA mai (+ do lech rieng, xem [kRoofLabelShift]),
  /// kich thuoc chung [box] cho ca 3 nha may.
  Widget _positionedRoofLabel(
    FactoryId f,
    ZoneReading reading,
    Offset center,
    Size box,
    int? ngCount,
  ) {
    return Positioned.fromRect(
      rect: Rect.fromCenter(
        center: center,
        width: box.width,
        height: box.height,
      ),
      child: _RoofLabel(
        factory: f,
        utility: widget.utility,
        reading: reading,
        selected: f == widget.selectedFactory,
        box: box,
        ngCount: ngCount,
      ),
    );
  }
}

// ============================================================
// ZONES
// ============================================================

class _ZonesPainter extends CustomPainter {
  final Rect imageRect;
  final Color color;
  final Map<FactoryId, double> intensities;

  /// null (KVH): ca 3 khung cung kieu, khong khung nao dam hon.
  final FactoryId? selected;
  final FactoryId? hovered;

  const _ZonesPainter({
    required this.imageRect,
    required this.color,
    required this.intensities,
    required this.selected,
    required this.hovered,
    required this.light,
  });

  /// Che do sang: lop "lam toi mai" qua bo loc thanh lop trang -> nhe hon.
  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    for (final id in FactoryId.values) {
      final path = zonePath(id, imageRect);
      final intensity = (intensities[id] ?? 0).clamp(0.0, 1.0);

      // Lam toi nhe mat mai de chu trang in tren mai doc duoc (thay nen den
      // cua chip cu), roi to mau utility theo intensity.
      // Mai = "tam nen" cua so (theo dung phoi canh), toi hon de doc tu xa.
      canvas.drawPath(
        path,
        Paint()..color = Ucs.bg.withValues(alpha: light ? .38 : .55),
      );
      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: 0.06 + intensity * 0.4),
      );

      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;

      if (selected == null) {
        // KVH: 3 khung giong het nhau (net lien 1.5px), chi hover sang hon.
        stroke
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: id == hovered ? 1 : .85);
        canvas.drawPath(path, stroke);
        continue;
      }

      final isSelected = id == selected;
      stroke
        ..strokeWidth = isSelected ? 2 : 1
        ..color = isSelected
            ? color
            : color.withValues(alpha: id == hovered ? .9 : .6);

      canvas.drawPath(isSelected ? path : _dashed(path, 6, 4), stroke);
    }
  }

  static Path _dashed(Path source, double dash, double gap) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        out.addPath(metric.extractPath(d, d + dash), Offset.zero);
        d += dash + gap;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(covariant _ZonesPainter old) =>
      old.imageRect != imageRect ||
      old.color != color ||
      old.selected != selected ||
      old.hovered != hovered ||
      old.light != light ||
      !_sameMap(old.intensities, intensities);

  static bool _sameMap(Map<FactoryId, double> a, Map<FactoryId, double> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}

// ============================================================
// ROOF LABEL - chu cai "son" tren mai + so lieu
// ============================================================

/// Bong toi (khong phai glow mau) de chu trang doc duoc tren mai pin.
const List<Shadow> _roofShadowLight = [
  Shadow(color: Color(0x80000000), blurRadius: 3),
];

/// Quang toi quanh chu (thay tam nen chu nhat - khong khop phoi canh mai).
const List<Shadow> _roofShadow = [
  Shadow(color: Color(0xE6000000), blurRadius: 14),
  Shadow(color: Color(0xB3000000), blurRadius: 4),
  Shadow(color: Color(0x99000000), blurRadius: 1, offset: Offset(0, 1)),
];

/// Kieu "ky hieu son tren mai" (nhu helipad), khong khung / nen:
///
///   ┌──────────────────── mai ────────────────────┐
///   │   ██████                                     │
///   │   ██  ██      8,338 kWh                      │
///   │   ██████      622 USD   +3.2%                │
///   │   ██  ██      [Near limit]  <- chi khi co van de
///   │   ██████                                     │
///   └──────────────────────────────────────────────┘
///
/// Chu cai A/B/C rat lon ke vien (~40% trai cua mai), so lieu chu dam (~60%
/// phai); ca hai tu co cho vua mai. IgnorePointer: bam mai van chon toa nha.
class _RoofLabel extends StatelessWidget {
  final FactoryId factory;
  final UtilityKind utility;
  final ZoneReading reading;
  final bool selected;

  /// Khung CHUNG cho ca 3 mai -> moi co chu tinh tu day, 3 nha may bang nhau.
  final Size box;

  const _RoofLabel({
    required this.factory,
    required this.utility,
    required this.reading,
    required this.selected,
    required this.box,
    this.ngCount,
  });

  /// So NG register cua nha may (null = API khong tach theo fac) -> badge ⚠.
  final int? ngCount;

  /// Ty le be ngang danh cho chu cai A/B/C (con lai cho so lieu).
  static const double _letterShare = .32;

  /// Co goc (truoc khi nhan he so) cua so kWh / tien.
  static const double _kwhSize = 40;
  static const double _usdSize = 30;

  /// Khoi so lieu chuan o co goc, CHI 2 dong chinh: "88,888 kWh" (40) +
  /// "8,888 USD" (30) -> ~185 × 82 px. Delta / trang thai duoc tran nhe.
  static const Size _refValues = Size(185, 82);

  /// He so co chu chung: chi phu thuoc [box] (giong nhau cho 3 mai), khong
  /// phu thuoc noi dung tung mai. Man hinh lon duoc phong toi 1.2.
  double get _scale {
    final valuesWidth = box.width * (1 - _letterShare) - 12;
    final s = [
      1.2,
      box.height / _refValues.height,
      valuesWidth / _refValues.width,
    ].reduce((a, b) => a < b ? a : b);
    return s.clamp(.55, 1.2);
  }

  TextStyle _s(TextStyle base) => base.copyWith(
    fontSize: (base.fontSize ?? 13) * _scale,
    // Che do sang: bong den qua bo loc thanh quang TRANG loe quanh chu toi
    // -> nhin duc; chi giu bong mong.
    shadows: isLightUi ? _roofShadowLight : _roofShadow,
  );

  @override
  Widget build(BuildContext context) {
    final status = reading.status;
    final delta = reading.delta;

    // So chinh: trang; gan nguong -> cam; khong co so -> xam.
    final valueColor = switch (status) {
      ZoneStatus.noData => Ucs.muted,
      ZoneStatus.nearLimit => Ucs.warn,
      ZoneStatus.normal => Ucs.text,
    };

    // Tang = cam voi dien / nuoc; khi: trung tinh.
    final deltaColor = delta == null || utility == UtilityKind.air
        ? Ucs.text
        : (delta > 0 ? Ucs.warn : Ucs.good);

    final cost = reading.cost;

    // Chu cai: cao = chieu cao khung chung, khong vuot 40% be ngang (chu
    // rong ~0.72 × co chu) -> A/B/C bang nhau va khong tran.
    final letterSize = [
      box.height,
      box.width * _letterShare / .72,
    ].reduce((a, b) => a < b ? a : b);
    final s = _scale;

    return IgnorePointer(
      child: Row(
        children: [
          // Chu cai son tren mai.
          SizedBox(
            width: box.width * _letterShare,
            child: Center(
              child: _PaintedLetter(
                letter: factory.name.toUpperCase(),
                color: selected ? utility.color : Ucs.text,
                size: letterSize,
              ),
            ),
          ),
          SizedBox(width: 12 * s),
          // So lieu: co chu co dinh theo he so chung [_scale].
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                // Khong tam nen chu nhat (khong khop phoi canh mai): mat mai
                // da lam toi trong _ZonesPainter + quang toi _roofShadow.
                child: Padding(
                  padding: EdgeInsets.only(left: 2 * s),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          UcsFadeText(
                            _num(reading.value, utility),
                            style: _s(
                              Ucs.t36(
                                color: valueColor,
                                w: FontWeight.w700,
                              ).copyWith(fontSize: _kwhSize),
                            ),
                          ),
                          SizedBox(width: 6 * s),
                          Text(
                            utility.unit,
                            style: _s(
                              Ucs.t13(
                                w: FontWeight.w600,
                              ).copyWith(fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                      if (cost != null)
                        UcsMoney(
                          builder: (c) => Text(
                            '${NumberFormat('#,##0').format(cost)} USD',
                            style: _s(
                              Ucs.t24(
                                color: c,
                                w: FontWeight.w700,
                              ).copyWith(fontSize: _usdSize, height: 1.1),
                            ),
                          ),
                        ),
                      // % thay doi: chip nen toi + mui ten, chu to hon (truoc
                      // day chu 13 tran tren anh -> kho doc).
                      if (reading.deltaLabel != null) ...[
                        SizedBox(height: 4 * s),
                        _DeltaChip(
                          label: reading.deltaLabel!,
                          delta: delta,
                          color: deltaColor,
                          scale: s,
                        ),
                      ],
                      // NG register cua xuong nay (chi khi > 0).
                      if ((ngCount ?? 0) > 0) ...[
                        SizedBox(height: 6 * s),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8 * s,
                            vertical: 2 * s,
                          ),
                          decoration: BoxDecoration(
                            color: Ucs.warn.withValues(alpha: .9),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                warningSpan(Ucs.bg, 11 * s),
                                TextSpan(text: '$ngCount NG'),
                              ],
                            ),
                            style: Ucs.t11(
                              color: Ucs.bg,
                              w: FontWeight.w700,
                            ).copyWith(fontSize: 11 * s),
                          ),
                        ),
                      ],
                      // Chi bao khi co van de (Near limit / No data).
                      if (status != ZoneStatus.normal) ...[
                        SizedBox(height: 6 * s),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8 * s,
                            vertical: 2 * s,
                          ),
                          decoration: BoxDecoration(
                            color: status.color.withValues(alpha: .9),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            status.label,
                            style: Ucs.t11(
                              color: Ucs.bg,
                              w: FontWeight.w700,
                            ).copyWith(fontSize: 11 * s),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip % thay doi tren mai: nen toi dac (doc duoc tren anh flycam), vien +
/// chu theo mau tang / giam, mui ten chi chieu. Co chu toi thieu 13 de khong
/// nho qua khi mai nho.
class _DeltaChip extends StatelessWidget {
  final String label;
  final double? delta;
  final Color color;
  final double scale;

  const _DeltaChip({
    required this.label,
    required this.delta,
    required this.color,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    final size = (17 * scale).clamp(13.0, 20.0);
    final d = delta;
    final icon = d == null || d == 0
        ? null
        : (d > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * .5,
        vertical: size * .18,
      ),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: .75)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: size * .95, color: color),
            SizedBox(width: size * .15),
          ],
          Text(
            label,
            style: Ucs.t15(
              color: color,
              w: FontWeight.w700,
            ).copyWith(fontSize: size, height: 1.15),
          ),
        ],
      ),
    );
  }
}

/// Chu cai rat lon KHAC CHIM vao mai: ruot gan trong suot (thay tam pin),
/// vien manh nhat, ranh sang/toi lech nhe tao do lom. Dang chon: vien mau
/// utility ro hon. [size] = co chu chung cho ca 3 nha may.
class _PaintedLetter extends StatelessWidget {
  final String letter;
  final Color color;
  final double size;

  const _PaintedLetter({
    required this.letter,
    required this.color,
    required this.size,
  });

  TextStyle _style({Color? fill, Paint? stroke}) => TextStyle(
    fontFamily: Ucs.fontFamily,
    fontFamilyFallback: const ['Roboto'],
    fontSize: size,
    fontWeight: FontWeight.w800,
    height: 1,
    color: fill,
    foreground: stroke,
  );

  // ---- Hieu ung "khac chim" vao mai (chinh do dam o day) ----
  static const double _fillAlpha = .10; // ruot gan trong suot, thay tam pin
  static const double _strokeAlpha = .38; // vien manh, nhat
  static const double _shadowAlpha = .45; // mep toi (thanh duoi-phai cua ranh)
  static const double _lightAlpha = .14; // mep sang (thanh tren-trai cua ranh)

  @override
  Widget build(BuildContext context) {
    final depth = (size / 60).clamp(1.0, 2.5); // do sau ranh khac

    Widget copy(Color c, Offset offset, {bool stroke = false}) =>
        Transform.translate(
          offset: offset,
          child: Text(
            letter,
            style: stroke
                ? _style(
                    stroke: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = (size / 45).clamp(1.0, 2.5)
                      ..strokeJoin = StrokeJoin.round
                      ..color = c,
                  )
                : _style(fill: c),
          ),
        );

    return Stack(
      children: [
        // Ranh khac: sang tren-trai, toi duoi-phai -> chu "lom" vao mai.
        copy(
          Colors.white.withValues(alpha: _lightAlpha),
          Offset(-depth, -depth),
        ),
        copy(
          Colors.black.withValues(alpha: _shadowAlpha),
          Offset(depth, depth),
        ),
        // Mat chu: ruot gan trong suot + vien manh (dang chon: mau utility).
        copy(color.withValues(alpha: _fillAlpha), Offset.zero),
        copy(
          color.withValues(alpha: _strokeAlpha + (color == Ucs.text ? 0 : .25)),
          Offset.zero,
          stroke: true,
        ),
      ],
    );
  }
}

// ============================================================
// RANKING (thay legend Low / High)
// ============================================================

/// Xep hang 3 nha may o goc phai tren ban do (cho trong):
///
///   SHARE OF KVH · MTD
///   B ████████████░░░░░  12,202 kWh  49%
///   A ███████░░░░░░░░░░   7,056 kWh  28%
///   C █████░░░░░░░░░░░░   5,537 kWh  23%
///
/// Nuoc: thanh = nhiet do tren thang 27–31 °C (cam khi gan nguong).
/// Khi: thanh = ap suat so voi xuong cao nhat.
///
/// Dien: thay bang [_EnergyMix] (co cau, khong lap lai so kWh tren mai).
class _RankPanel extends StatelessWidget {
  final UtilityKind utility;
  final Map<FactoryId, double?> values;
  final FactoryId? selected;

  /// Solar MTD theo fac (chi dien; rong = khong hien dong solar).
  final Map<FactoryId, double?> solar;

  /// Lan dau chua co so -> skeleton shimmer.
  final bool loading;

  /// Nuoc / khi: so doc + chuoi gan day tung fac (thuoc, sparkline, xu huong).
  final Map<FactoryId, ZoneReading> readings;
  final Map<FactoryId, String> windowLabel;

  const _RankPanel({
    required this.utility,
    required this.values,
    required this.selected,
    this.readings = const {},
    this.windowLabel = const {},
    this.solar = const {},
    this.loading = false,
  });

  /// Skeleton cung bo cuc bang that (tieu de + 3 dong / 2 thanh).
  Widget _skeleton() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const UcsSkeleton(width: 160, height: 12, radius: 4),
      const SizedBox(height: 14),
      if (utility == UtilityKind.elec) ...[
        const UcsSkeleton(height: 26),
        const SizedBox(height: 18),
        const UcsSkeleton(width: 140, height: 12, radius: 4),
        const SizedBox(height: 10),
        const UcsSkeleton(height: 12),
      ] else
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          const Row(
            children: [
              UcsSkeleton(width: 24, height: 24, radius: 5),
              SizedBox(width: 10),
              Expanded(child: UcsSkeleton(height: 8, radius: 4)),
              SizedBox(width: 12),
              UcsSkeleton(width: 80, height: 14, radius: 4),
            ],
          ),
        ],
    ],
  );

  String get _caption => switch (utility) {
    UtilityKind.elec => 'SHARE OF KVH · MTD',
    UtilityKind.water =>
      'WATER TEMP NOW · LIMIT ${UtilityLimits.text(UtilityLimits.waterTemp)} °C',
    UtilityKind.air =>
      'AIR PRESSURE NOW · LIMIT ${UtilityLimits.text(UtilityLimits.now(UtilityKind.air))} kg/cm²',
  };

  @override
  Widget build(BuildContext context) {
    final known = values.values.whereType<double>().toList();
    final total = known.fold<double>(0, (s, v) => s + v);
    final maxV = known.isEmpty ? 0.0 : known.reduce((a, b) => a > b ? a : b);

    final solarAb = _sharedAb(solar[FactoryId.a], solar[FactoryId.b]);
    final solarC = solar[FactoryId.c];
    final showSolar =
        utility == UtilityKind.elec &&
        ((solarAb ?? 0) > 0 || (solarC ?? 0) > 0);

    final rows = FactoryId.values.toList()
      ..sort(
        (a, b) => (values[b] ?? double.negativeInfinity).compareTo(
          values[a] ?? double.negativeInfinity,
        ),
      );

    double fraction(double v) {
      final double f = switch (utility) {
        UtilityKind.elec => total <= 0 ? 0.0 : v / total,
        UtilityKind.water =>
          (v - UtilityLimits.waterIntensityLow) /
              (UtilityLimits.waterIntensityHigh -
                  UtilityLimits.waterIntensityLow),
        UtilityKind.air => maxV <= 0 ? 0.0 : v / maxV,
      };
      return f.clamp(0.0, 1.0);
    }

    Color barColor(FactoryId f, double v) =>
        utility == UtilityKind.water &&
            v >=
                UtilityLimits.primary(UtilityKind.water, f.facId)! -
                    UtilityLimits.waterNearBandOf(f.facId)
        ? Ucs.warn
        : utility.color;

    return Container(
      // Rong hon + chu lon hon: doc duoc tu xa tren TV treo tuong.
      width: utility == UtilityKind.elec ? 330 : 380,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      // Dien: kWh / USD tung fac da in tren mai -> bang khong lap lai so,
      // chi noi "co cau": ty trong 3 fac + luoi vs solar.
      child: AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: UcsLoadSwitcher(
          loading: loading,
          skeleton: _skeleton(),
          child: _content(
            rows: rows,
            fraction: fraction,
            barColor: barColor,
            total: total,
            showSolar: showSolar,
            solarAb: solarAb,
            solarC: solarC,
          ),
        ),
      ),
    );
  }

  Widget _content({
    required List<FactoryId> rows,
    required double Function(double) fraction,
    required Color Function(FactoryId, double) barColor,
    required double total,
    required bool showSolar,
    required double? solarAb,
    required double? solarC,
  }) {
    return utility == UtilityKind.elec
        ? _EnergyMix(
            grid: values,
            selected: selected,
            solarAb: showSolar ? solarAb : null,
            solarC: showSolar ? solarC : null,
          )
        : readings.isNotEmpty
        ? SensorNowPanel(
            utility: utility,
            readings: readings,
            selected: selected,
            windowLabel: windowLabel,
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _caption,
                style: Ucs.t13(
                  color: Ucs.muted,
                  w: FontWeight.w600,
                ).copyWith(letterSpacing: .6),
              ),
              const SizedBox(height: 10),
              for (final f in rows) ...[
                _rankRow(f, values[f], fraction, barColor, total),
                if (f != rows.last) const SizedBox(height: 8),
              ],
            ],
          );
  }

  /// A + B dung chung 1 he solar. Neu daily A va B tra cung mot so (BE gan
  /// san luong chung cho ca 2 fac) thi chi lay 1 lan; khac nhau thi cong lai.
  static double? _sharedAb(double? a, double? b) {
    if (a == null) return b;
    if (b == null) return a;
    final hi = a > b ? a : b;
    final same = (a - b).abs() <= hi * .005;
    return same ? hi : a + b;
  }

  Widget _rankRow(
    FactoryId f,
    double? v,
    double Function(double) fraction,
    Color Function(FactoryId, double) barColor,
    double total,
  ) {
    final isSel = f == selected;

    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSel ? utility.color : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: isSel ? utility.color : Ucs.muted.withValues(alpha: .6),
            ),
          ),
          child: Text(
            f.name.toUpperCase(),
            style: Ucs.t13(
              color: isSel ? Ucs.bg : Ucs.text,
              w: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Ucs.border),
                  if (v != null)
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction(v),
                      child: ColoredBox(color: barColor(f, v)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 116,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: _num(v, utility), style: Ucs.t15()),
                if (v != null)
                  TextSpan(text: ' ${utility.unit}', style: Ucs.t11()),
              ],
            ),
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (utility == UtilityKind.elec) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            child: Text(
              v == null || total <= 0 ? '' : '${(v / total * 100).round()}%',
              textAlign: TextAlign.right,
              style: Ucs.t13(color: Ucs.muted, w: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}

/// Bang "ENERGY MIX" (dien, goc phai ban do). So kWh / USD tung fac DA in
/// tren mai nen bang khong lap lai, ma tra loi 2 cau hoi khac:
///
///   ENERGY MIX · MTD                    114.0K kWh used
///   By factory
///   [ B 44%          | A 30%       | C 26%      ]
///   Grid vs Solar
///   [ ⚡ Grid 89%                       | ☀ 11% ]
///   ● A + B shared  8,424          ● C  4,135  kWh
///
/// A + B dung chung 1 he solar nen gop 1 nhom.
class _EnergyMix extends StatelessWidget {
  /// kWh luoi MTD theo fac.
  final Map<FactoryId, double?> grid;
  final FactoryId? selected;

  /// Solar MTD: he chung A + B va C (null = khong co du lieu solar).
  final double? solarAb;
  final double? solarC;

  const _EnergyMix({
    required this.grid,
    required this.selected,
    required this.solarAb,
    required this.solarC,
  });

  static const double _barH = 26;

  /// Do dam mau amber theo thu hang (fac dung nhieu nhat dam nhat).
  static const List<double> _rankAlpha = [1, .7, .45];

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final f in FactoryId.values)
        if ((grid[f] ?? 0) > 0) (f, grid[f]!),
    ]..sort((a, b) => b.$2.compareTo(a.$2));

    final gridTotal = rows.fold<double>(0, (s, r) => s + r.$2);
    final ab = (solarAb ?? 0) > 0 ? solarAb! : 0.0;
    final c = (solarC ?? 0) > 0 ? solarC! : 0.0;
    final solarTotal = ab + c;
    final used = gridTotal + solarTotal;
    final hasSolar = solarTotal > 0;

    int flexOf(double v, double total) =>
        total <= 0 ? 1 : (v / total * 1000).round().clamp(60, 1000);

    String pct(double v, double total) {
      if (total <= 0) return '—';
      final p = v / total * 100;
      return '${p.toStringAsFixed(p < 10 ? 1 : 0)}%';
    }

    Widget caption(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: Ucs.t13(color: Ucs.muted)),
    );

    // ---- Thanh 1: ty trong luoi theo fac ----
    final shareBar = _SegmentBar(
      children: [
        for (var i = 0; i < rows.length; i++)
          () {
            final (f, v) = rows[i];
            // Dang chon 1 fac: fac do sang, con lai mo; chua chon: theo hang.
            final alpha = selected == null
                ? _rankAlpha[i.clamp(0, _rankAlpha.length - 1)]
                : (f == selected ? 1.0 : .3);
            final onBright = alpha >= .7;
            return _Segment(
              flex: flexOf(v, gridTotal),
              color: Ucs.elec.withValues(alpha: alpha),
              tooltip:
                  '${f.label}: ${formatNumber(v)} kWh grid (${pct(v, gridTotal)} of KVH)',
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: f.name.toUpperCase(),
                      style: Ucs.t15(
                        color: onBright ? Ucs.bg : Ucs.text,
                        w: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: '  ${pct(v, gridTotal)}',
                      style: Ucs.t13(
                        color: onBright
                            ? Ucs.bg.withValues(alpha: .8)
                            : Ucs.text,
                        w: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }(),
      ],
    );

    // ---- Solar coverage (progress) ----
    // 1 cau tra loi: "solar dang gánh bao nhieu % dien?". Phan con lai cua
    // track chinh la luoi -> khong can thanh Grid rieng.
    final coverage = used <= 0 ? 0.0 : (solarTotal / used).clamp(0.0, 1.0);
    Widget solarLegend(Color dot, String label, String? note, double v) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Ucs.t13(w: FontWeight.w600)),
        if (note != null) Text(' $note', style: Ucs.t11()),
        const SizedBox(width: 8),
        Text(formatNumber(v), style: Ucs.t15(color: Ucs.solar)),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                'ENERGY MIX · MTD',
                style: Ucs.t13(
                  color: Ucs.muted,
                  w: FontWeight.w600,
                ).copyWith(letterSpacing: .6),
              ),
            ),
            Text(used <= 0 ? '—' : compactAxis(used), style: Ucs.t18()),
            Text(' kWh used', style: Ucs.t11()),
          ],
        ),
        const SizedBox(height: 12),
        caption('By factory'),
        if (rows.isEmpty)
          Text('No data', style: Ucs.t13(color: Ucs.muted))
        else
          shareBar,
        if (hasSolar) ...[
          const SizedBox(height: 14),
          _SolarCoverage(
            coverage: coverage,
            solarKwh: solarTotal,
            gridKwh: gridTotal,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (ab > 0) solarLegend(Ucs.solar, 'A + B', 'shared', ab),
              const Spacer(),
              if (c > 0)
                solarLegend(Ucs.solar.withValues(alpha: .5), 'C', null, c),
              Text(' kWh', style: Ucs.t11()),
            ],
          ),
        ],
      ],
    );
  }
}

/// Progress "Solar coverage": % dien do solar cung cap tren tong tieu thu.
///
///   ☀ SOLAR COVERAGE                         11%
///   [██████▌·········|·········|·········|·········]
///   12,560 kWh solar          101,478 kWh grid ⚡
///
/// - Fill = gradient solar + cham sang o dau (diem "dang o day").
/// - Track = mau luoi rat nhat: phan chua phu chinh la dien luoi.
/// - Vach 25 / 50 / 75 % giup uoc luong nhanh tu xa.
/// - Fill chay tu 0 lan dau, sau do truot tu gia tri cu sang moi (500 ms)
///   khi so lieu thay doi - mat de bat su thay doi, polling khong lam giat.
class _SolarCoverage extends StatelessWidget {
  final double coverage;
  final double solarKwh;
  final double gridKwh;

  const _SolarCoverage({
    required this.coverage,
    required this.solarKwh,
    required this.gridKwh,
  });

  static const double _h = 12;

  @override
  Widget build(BuildContext context) {
    final p = coverage * 100;

    return Tooltip(
      message:
          'Solar covers ${p.toStringAsFixed(1)}% of KVH electricity this month'
          '\n${formatNumber(solarKwh)} kWh solar + ${formatNumber(gridKwh)} kWh grid'
          '\nFAC A and FAC B share one solar system',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Icon(Icons.wb_sunny_rounded, size: 16, color: Ucs.solar),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'SOLAR COVERAGE',
                  style: Ucs.t13(
                    color: Ucs.muted,
                    w: FontWeight.w600,
                  ).copyWith(letterSpacing: .6),
                ),
              ),
              Text(
                p.toStringAsFixed(p < 10 ? 1 : 0),
                style: Ucs.t24(color: Ucs.solar).copyWith(height: 1),
              ),
              Text(
                '%',
                style: Ucs.t13(color: Ucs.solar, w: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: _h,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: coverage),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => CustomPaint(painter: _CoveragePainter(v)),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                formatNumber(solarKwh),
                style: Ucs.t13(color: Ucs.solar, w: FontWeight.w600),
              ),
              Text(' kWh solar', style: Ucs.t11()),
              const Spacer(),
              Text(
                formatNumber(gridKwh),
                style: Ucs.t13(color: Ucs.elec, w: FontWeight.w600),
              ),
              Text(' kWh grid', style: Ucs.t11()),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoveragePainter extends CustomPainter {
  final double value;

  const _CoveragePainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final track = RRect.fromRectAndRadius(Offset.zero & size, r);

    // Track = dien luoi (amber rat nhat) + vien mảnh.
    canvas.drawRRect(track, Paint()..color = Ucs.elec.withValues(alpha: .12));
    canvas.drawRRect(
      track,
      Paint()
        ..color = Ucs.elec.withValues(alpha: .25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // Vach 25 / 50 / 75 %.
    final tick = Paint()
      ..color = Ucs.muted.withValues(alpha: .35)
      ..strokeWidth = 1;
    for (final t in const [.25, .5, .75]) {
      final x = size.width * t;
      canvas.drawLine(Offset(x, 3), Offset(x, size.height - 3), tick);
    }

    if (value <= 0) return;

    // Fill toi thieu = chieu cao (de luon thay vien tron du % rat nho).
    final raw = size.width * value;
    final w = raw < size.height ? size.height : raw;
    final fillRect = Rect.fromLTWH(0, 0, w, size.height);

    // Quang sang mo duoi fill.
    canvas.drawRRect(
      RRect.fromRectAndRadius(fillRect.inflate(1.5), r),
      Paint()
        ..color = Ucs.solar.withValues(alpha: .25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(fillRect, r),
      Paint()
        ..shader = const LinearGradient(
          colors: Ucs.solarGradient,
        ).createShader(fillRect),
    );

    // Cham sang o dau fill.
    canvas.drawCircle(
      Offset(w - size.height / 2, size.height / 2),
      size.height / 2 - 3,
      Paint()..color = Colors.white.withValues(alpha: .85),
    );
  }

  @override
  bool shouldRepaint(covariant _CoveragePainter old) => old.value != value;
}

/// Thanh ngang nhieu doan, bo goc ngoai, khe 2px giua cac doan.
class _SegmentBar extends StatelessWidget {
  final List<_Segment> children;

  const _SegmentBar({required this.children});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: _EnergyMix._barH,
        child: Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(flex: children[i].flex, child: children[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final int flex;
  final Color color;
  final String tooltip;
  final Widget child;

  const _Segment({
    required this.flex,
    required this.color,
    required this.tooltip,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          // Doan hep (vd solar 5%): chu tu thu nho, khong tran.
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    );
  }
}

// ============================================================
// DOCK
// ============================================================

class _Dock extends StatelessWidget {
  final String monthKey;

  /// null = KVH (toan khu): so tong, khong co nut "Open FAC".
  final FactoryId? factory;
  final UtilityKind utility;
  final EnergyMonthlySummary? elec;

  /// Gia tri "now vs limit" cho nuoc / khi.
  final double? now;
  final double? waterNow;
  final double? airNow;
  final int? ngRegisters;
  final VoidCallback? onOpenFactory;
  final VoidCallback onOpenAssistant;

  const _Dock({
    required this.monthKey,
    required this.factory,
    required this.utility,
    required this.elec,
    required this.now,
    required this.waterNow,
    required this.airNow,
    required this.ngRegisters,
    required this.onOpenFactory,
    required this.onOpenAssistant,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .94),
        border: Border(top: BorderSide(color: utility.color, width: 1)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(factory?.label ?? 'KVH', style: Ucs.t18()),
                const SizedBox(height: 2),
                Text(utility.label, style: Ucs.t11(color: utility.color)),
              ],
            ),
          ),
          const _VDivider(),
          utility == UtilityKind.elec
              ? _ElecTable(item: elec, monthKey: monthKey)
              : _NowVsLimit(
                  utility: utility,
                  now: now,
                  isSite: factory == null,
                  facId: factory?.facId,
                ),
          const _VDivider(),
          _MiniFacts(
            waterNow: waterNow,
            airNow: airNow,
            ngRegisters: ngRegisters,
            isSite: factory == null,
          ),
          const Spacer(),
          if (factory != null && onOpenFactory != null) ...[
            _OpenFactoryButton(
              // key theo xưởng: đổi xưởng -> nháy lại.
              key: ValueKey('open-${factory!.facId}'),
              label: factory!.label,
              color: utility.color,
              onPressed: onOpenFactory!,
            ),
            const SizedBox(width: 10),
          ] else ...[
            Text('Tap a building for details', style: Ucs.t11()),
            const SizedBox(width: 14),
          ],
          if (_kShowAssistantButton) _MascotButton(onTap: onOpenAssistant),
        ],
      ),
    );
  }
}

/// Nút "Open FAC X": nền màu utility, vừa chọn xưởng thì phát sáng nhịp
/// 3 lần để người dùng thấy chỗ bấm xem chi tiết; sau đó đứng yên.
class _OpenFactoryButton extends StatefulWidget {
  final String label;
  final Color color;
  final VoidCallback onPressed;

  const _OpenFactoryButton({
    super.key,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  @override
  State<_OpenFactoryButton> createState() => _OpenFactoryButtonState();
}

class _OpenFactoryButtonState extends State<_OpenFactoryButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();

  bool _hovered = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color;

    return Tooltip(
      message: 'Open ${widget.label} detail (or click the building again)',
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              final t = _pulse.value;
              // 3 nhịp 0 -> 1 -> 0, tắt dần; hết animation = 0.
              final wave = _pulse.isAnimating
                  ? (1 - (t * 3 % 1 * 2 - 1).abs()) * (1 - t * .6)
                  : 0.0;

              return Transform.scale(
                scale: 1 + .06 * wave,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: _hovered ? .32 : .2),
                    borderRadius: BorderRadius.circular(Ucs.radiusControl),
                    border: Border.all(color: color.withValues(alpha: .85)),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: .55 * wave),
                        blurRadius: 4 + 16 * wave,
                        spreadRadius: 3 * wave,
                      ),
                    ],
                  ),
                  child: child,
                ),
              );
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Open ${widget.label} detail',
                  style: Ucs.t13(color: Ucs.text, w: FontWeight.w700),
                ),
                const SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded, size: 16, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Footer khi xem KVH: 3 o FAC A / B / C, moi o cac chi so KHONG in tren mai
/// (mai dang hien [utility]) -> mot man thay du 3 utility × 3 xuong.
/// Bam o -> chon xuong do (footer chuyen thanh dock chi tiet).
class _SiteFooter extends StatelessWidget {
  final UtilityKind utility;
  final Map<FactoryId, double?> kwh;
  final Map<FactoryId, double?> water;
  final Map<FactoryId, double?> air;

  /// null = API khong tach NG theo xuong.
  final Map<FactoryId, int>? ng;
  final ValueChanged<FactoryId> onSelect;
  final VoidCallback onOpenAssistant;

  const _SiteFooter({
    required this.utility,
    required this.kwh,
    required this.water,
    required this.air,
    required this.ng,
    required this.onSelect,
    required this.onOpenAssistant,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .94),
        border: Border(top: BorderSide(color: utility.color, width: 1)),
      ),
      // Bo khoi "KVH / All factories" (khong mang so lieu) -> danh het be
      // ngang cho so cua 3 xuong.
      child: Row(
        children: [
          for (final (i, f) in FactoryId.values.indexed) ...[
            if (i > 0) const _VDivider(),
            Expanded(child: _cell(f)),
          ],
          if (_kShowAssistantButton) ...[
            const SizedBox(width: 12),
            _MascotButton(onTap: onOpenAssistant),
          ],
        ],
      ),
    );
  }

  Widget _cell(FactoryId f) {
    final w = water[f];
    final n = ng?[f];
    final nearLimit =
        w != null &&
        w >=
            UtilityLimits.primary(UtilityKind.water, f.facId)! -
                UtilityLimits.waterNearBandOf(f.facId);
    final hasNg = (n ?? 0) > 0;
    final waterBreached =
        w != null &&
        UtilityLimits.bounds(UtilityKind.water, f.facId).breached(w);

    final statusColor = waterBreached
        ? Ucs.limit
        : nearLimit || hasNg
        ? Ucs.warn
        : (w == null && kwh[f] == null ? Ucs.muted : Ucs.good);

    // Chi so khong trung voi so tren mai: (nhan, so, don vi, mau so, mau
    // nhan). So = trang thai (vuot do / gan cam), nhan nho = mau loai.
    final stats = <(String, String, String, Color, Color)>[
      if (utility != UtilityKind.elec)
        (
          'Elec MTD',
          kwh[f] == null ? '—' : formatNumber(kwh[f]),
          'kWh',
          Ucs.text,
          UtilityKind.elec.color,
        ),
      if (utility != UtilityKind.water)
        (
          'Water',
          w == null ? '—' : w.toStringAsFixed(1),
          '°C',
          UtilityLimits.valueColor(UtilityKind.water, w, f.facId),
          UtilityKind.water.color,
        ),
      if (utility != UtilityKind.air)
        (
          'Air',
          air[f] == null ? '—' : air[f]!.toStringAsFixed(2),
          'kg/cm²',
          UtilityLimits.valueColor(UtilityKind.air, air[f], f.facId),
          UtilityKind.air.color,
        ),
      (
        'NG',
        n == null ? '—' : '$n',
        '',
        hasNg ? Ucs.warn : Ucs.text,
        Ucs.muted,
      ),
    ];

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        onTap: () => onSelect(f),
        // Gon: ten xuong (+ cham trang thai) 1 cot trai, so lieu 1 hang
        // ben phai - bo dong tieu de rieng va mui ten ›; so to (24) doc tu xa.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              // Cham trang thai + ten xuong tren 1 dong.
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              // Chi chu cai (A / B / C) - giong chu son tren mai, gon hon.
              Tooltip(
                message: f.label,
                child: Text(
                  f.name.toUpperCase(),
                  maxLines: 1,
                  style: Ucs.t24(w: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 10),
              // Icon mau loai thay nhan chu (ten day du o tooltip). Ca cum so
              // la 1 khoi: chi co lai CUNG NHAU khi thieu cho (truoc moi so co
              // rieng -> so kWh dai bi thu nho hon so khac).
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, (label, value, unit, color, labelColor))
                          in stats.indexed) ...[
                        if (i > 0) const SizedBox(width: 14),
                        Tooltip(
                          message: label == 'NG' ? 'NG registers' : label,
                          waitDuration: const Duration(milliseconds: 400),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _footerIcon(label),
                                size: 18,
                                color: label == 'NG' ? color : labelColor,
                              ),
                              const SizedBox(width: 4),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: value,
                                      style: Ucs.t24(
                                        color: color,
                                        w: FontWeight.w700,
                                      ).copyWith(fontSize: 28),
                                    ),
                                    if (unit.isNotEmpty && value != '—')
                                      TextSpan(
                                        text: ' $unit',
                                        style: Ucs.t11(),
                                      ),
                                  ],
                                ),
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _footerIcon(String label) => switch (label) {
  'Elec MTD' => UtilityKind.elec.icon,
  'Water' => UtilityKind.water.icon,
  'Air' => UtilityKind.air.icon,
  _ => Icons.report_problem_outlined,
};

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 48,
    margin: const EdgeInsets.symmetric(horizontal: 10),
    color: Ucs.border,
  );
}

/// Dien: Current / Prev month / Diff cho USD va kWh (monthly-summary cua fac).
class _ElecTable extends StatelessWidget {
  final EnergyMonthlySummary? item;
  final String monthKey;

  const _ElecTable({required this.item, required this.monthKey});

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, {TextStyle? style, double width = 78}) => SizedBox(
      width: width,
      child: Text(
        text,
        textAlign: TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style ?? Ucs.t13(),
      ),
    );

    Widget diffCell(double? cur, double? prev) {
      if (cur == null || prev == null) {
        return cell('—', style: Ucs.t13(color: Ucs.muted));
      }
      final d = cur - prev;
      return cell(
        '${d >= 0 ? '+' : '−'}${formatNumber(d.abs())}',
        style: Ucs.t13(color: d > 0 ? Ucs.warn : Ucs.good, w: FontWeight.w600),
      );
    }

    Widget row(String label, double? cur, double? prev) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 36, child: Text(label, style: Ucs.t11())),
        cell(formatNumber(cur)),
        cell(formatNumber(prev), style: Ucs.t13(color: Ucs.muted)),
        diffCell(cur, prev),
      ],
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 36),
            // Ten thang that thay cho "Current / Prev month".
            cell(
              '${monthNameShort(monthKey)} (MTD)',
              style: Ucs.t11(color: Ucs.text),
            ),
            cell(
              '${monthNameShort(prevMonthKey(monthKey))} total',
              style: Ucs.t11(),
            ),
            cell('Diff', style: Ucs.t11()),
          ],
        ),
        const SizedBox(height: 4),
        row('USD', item?.usdCost, item?.prevUsdCost),
        const SizedBox(height: 2),
        row('kWh', item?.value, item?.prevValue),
      ],
    );
  }
}

/// Nuoc / khi: gia tri hien tai so voi nguong.
class _NowVsLimit extends StatelessWidget {
  final UtilityKind utility;
  final double? now;

  /// KVH: nuoc = nhiet do cao nhat 3 fac ("Max vs limit").
  final bool isSite;

  /// Fac dang chon (nguong rieng tu BE); null = KVH.
  final String? facId;

  const _NowVsLimit({
    required this.utility,
    required this.now,
    this.isSite = false,
    this.facId,
  });

  @override
  Widget build(BuildContext context) {
    final limit = UtilityLimits.primary(utility, facId);
    final headroom = now == null || limit == null ? null : limit - now!;

    final near =
        utility == UtilityKind.water &&
        headroom != null &&
        headroom <= UtilityLimits.waterNearBandOf(facId);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isSite && utility == UtilityKind.water
              ? 'Hottest factory vs limit'
              : 'Now vs limit',
          style: Ucs.t11(),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '${_num(now, utility)} ${utility.unit}',
              style: Ucs.t18(color: near ? Ucs.warn : Ucs.text),
            ),
            const SizedBox(width: 8),
            Text(
              limit == null
                  ? '/ no limit'
                  : '/ ${_num(limit, utility)} ${utility.unit}',
              style: Ucs.t13(color: Ucs.limit),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          headroom == null
              ? '—'
              : headroom >= 0
              ? '${_num(headroom, utility)} below limit'
              : '${_num(-headroom, utility)} over limit',
          style: Ucs.t11(
            color: near || (headroom ?? 1) < 0 ? Ucs.warn : Ucs.muted,
          ),
        ),
      ],
    );
  }
}

class _MiniFacts extends StatelessWidget {
  final double? waterNow;
  final double? airNow;
  final int? ngRegisters;

  /// KVH: nuoc = max 3 fac, khi = trung binh KVH.
  final bool isSite;

  const _MiniFacts({
    required this.waterNow,
    required this.airNow,
    required this.ngRegisters,
    this.isSite = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget line(String label, String value, {Color color = Ucs.text}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 74, child: Text(label, style: Ucs.t11())),
              Text(value, style: Ucs.t13(color: color)),
            ],
          ),
        );

    final ng = ngRegisters;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line(
          isSite ? 'Water max' : 'Water now',
          '${_num(waterNow, UtilityKind.water)} °C',
        ),
        line('Air now', '${_num(airNow, UtilityKind.air)} kg/cm²'),
        // TODO(api): NG theo fac lay tu truong `fac` cua signal-health matrix;
        // khong khop fac nao -> "—".
        line(
          'NG registers',
          ng == null ? '—' : '$ng',
          color: (ng ?? 0) > 0 ? Ucs.warn : Ucs.text,
        ),
      ],
    );
  }
}

class _MascotButton extends StatelessWidget {
  final VoidCallback onTap;

  const _MascotButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Assistant',
      child: Material(
        color: Ucs.surface,
        shape: const CircleBorder(side: BorderSide(color: Ucs.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          // Mascot ve tren canvas lon khong hien duoc trong vong 48px (anh
          // chup: vong tron trong) -> dung icon tro ly ro rang.
          child: const SizedBox.square(
            dimension: 48,
            child: Icon(Icons.smart_toy_outlined, size: 24, color: Ucs.text),
          ),
        ),
      ),
    );
  }
}

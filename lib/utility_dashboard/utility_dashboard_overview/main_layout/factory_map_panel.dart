import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../weather_widgets/weather/model/weather_data.dart';
import '../../shared/polling/polling_coordinator.dart';
import '../../signal_health/controllers/signal_health_matrix_controller.dart';
import '../../utility_catalog/providers/latest_provider.dart';
import '../../utility_dashboard_fac_details/api/utility_facade_service.dart';
import '../../utility_dashboard_fac_details/screens/utility_fac_detail_screen.dart';
import '../models/energy_monthly_summary.dart';
import '../providers/monthly_summary_store.dart';
import '../utility_dashboard_overview_widgets/factory_map_with_rain.dart';
import 'factory_zones.dart';
import 'overview_metrics.dart';
import 'overview_series_store.dart';
import 'ucs_tokens.dart';
import 'ucs_widgets.dart';

const double _kDockHeight = 84;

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
  });

  @override
  State<FactoryMapPanel> createState() => _FactoryMapPanelState();
}

class _FactoryMapPanelState extends State<FactoryMapPanel> {
  Size _imageSize = kMapImageFallbackSize;
  ImageStream? _imageStream;
  late final ImageStreamListener _imageListener = ImageStreamListener((info, _) {
    final size = Size(info.image.width.toDouble(), info.image.height.toDouble());
    if (mounted && size != _imageSize) setState(() => _imageSize = size);
  });

  FactoryId? _hovered;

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
    final stream = AssetImage(widget.mainImageUrl).resolve(createLocalImageConfiguration(context));
    if (stream.key == _imageStream?.key) return;
    _imageStream?.removeListener(_imageListener);
    _imageStream = stream..addListener(_imageListener);
  }

  @override
  void dispose() {
    _imageStream?.removeListener(_imageListener);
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
    final summaries = context.watch<MonthlySummaryStore>();
    final series = context.watch<OverviewSeriesStore>();
    final ngRows = context.select<SignalHealthMatrixController, List<Map<String, dynamic>>>(
      (c) => c.data,
    );

    final month = widget.monthKey;
    final prev = prevMonthKey(month);
    final kvhMinute = series.minute('KVH');
    final waterByFac = minuteSeriesByFactory(kvhMinute?.water ?? const []);
    // TODO(api): ap suat khi theo fac chi co khi minute-dashboard KVH tra ten
    // "Fac_X - ..."; khong co thi chip / dock hien "—".
    final airByFac = minuteSeriesByFactory(kvhMinute?.air ?? const []);

    EnergyMonthlySummary? elecOf(String facId) =>
        summaryOf(summaries.rowsOf(facId, month), UtilityKind.elec);

    final facKwh = {for (final f in FactoryId.values) f: elecOf(f.facId)?.value};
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
      UtilityKind.water => waterZone(waterByFac[f]),
      UtilityKind.air => airZone(airByFac[f]),
    };

    final readings = {for (final f in FactoryId.values) f: readingOf(f)};
    final selected = widget.selectedFactory;

    // ---- Dock: fac dang chon, hoac KVH (toan khu) khi chua chon ----
    double? lastOf(List<TrendPoint>? s) => s == null || s.isEmpty ? null : s.last.y;

    final waterNowByFac = [for (final f in FactoryId.values) lastOf(waterByFac[f])];
    final hottestWater = waterNowByFac.whereType<double>().fold<double?>(
      null,
      (a, b) => a == null || b > a ? b : a,
    );
    // KVH: ap suat khi chung cua toan khu (minute-dashboard KVH).
    final kvhAir = lastOf(minuteSeries(kvhMinute?.air ?? const []));

    final dockWater = selected == null ? hottestWater : lastOf(waterByFac[selected]);
    final dockAir = selected == null ? kvhAir : lastOf(airByFac[selected]);
    final ngTotal = context.select<SignalHealthMatrixController, int?>(
      (c) => c.hasData ? c.totalNgRegister : null,
    );
    final ngByFac = ngRegistersByFactory(ngRows);
    final dockNg = selected == null ? ngTotal : ngByFac?[selected];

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

            return Stack(
              fit: StackFit.expand,
              children: [
                FactoryMapWithRain(
                  isActive: widget.isActive,
                  mainImageUrl: widget.mainImageUrl,
                  nightImageUrl: widget.nightImageUrl,
                  showWeatherInfo: false,
                  decorated: false,
                  onWeatherChanged: widget.onWeatherChanged,
                ),

                // Lop toi giu chu / chip doc duoc tren anh.
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: .45),
                          Colors.black.withValues(alpha: .15),
                          Colors.black.withValues(alpha: .75),
                        ],
                        stops: const [0, .5, 1],
                      ),
                    ),
                  ),
                ),

                // Vung toa nha (to + vien) va hit-test.
                MouseRegion(
                  cursor: _hovered == null ? MouseCursor.defer : SystemMouseCursors.click,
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
                      if (hit != null) widget.onFactorySelected(hit);
                    },
                    child: CustomPaint(
                      painter: _ZonesPainter(
                        imageRect: imageRect,
                        color: widget.utility.color,
                        intensities: {for (final e in readings.entries) e.key: e.value.intensity},
                        selected: selected,
                        hovered: _hovered,
                      ),
                    ),
                  ),
                ),

                for (final f in FactoryId.values)
                  _positionedRoofLabel(
                    f,
                    readings[f]!,
                    zonePath(f, imageRect).getBounds(),
                    labelBox,
                    ngByFac?[f],
                  ),

                Positioned(
                  top: 12,
                  right: 12,
                  child: _RankPanel(
                    utility: widget.utility,
                    selected: selected,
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
                      now: widget.utility == UtilityKind.water ? dockWater : dockAir,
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
                    height: _kDockHeight,
                    child: _SiteFooter(
                      utility: widget.utility,
                      kwh: facKwh,
                      water: {for (final f in FactoryId.values) f: lastOf(waterByFac[f])},
                      air: {for (final f in FactoryId.values) f: lastOf(airByFac[f])},
                      ng: ngByFac,
                      onSelect: widget.onFactorySelected,
                      onOpenAssistant: widget.onOpenAssistant,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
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

  /// Nhan so lieu dat GIUA mai, kich thuoc chung [box] cho ca 3 nha may.
  Widget _positionedRoofLabel(
    FactoryId f,
    ZoneReading reading,
    Rect roof,
    Size box,
    int? ngCount,
  ) {
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: roof.center, width: box.width, height: box.height),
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
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final id in FactoryId.values) {
      final path = zonePath(id, imageRect);
      final intensity = (intensities[id] ?? 0).clamp(0.0, 1.0);

      // Lam toi nhe mat mai de chu trang in tren mai doc duoc (thay nen den
      // cua chip cu), roi to mau utility theo intensity.
      canvas.drawPath(path, Paint()..color = Ucs.bg.withValues(alpha: .35));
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
      !_sameMap(old.intensities, intensities);

  static bool _sameMap(Map<FactoryId, double> a, Map<FactoryId, double> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}

// ============================================================
// ROOF LABEL - chu cai "son" tren mai + so lieu
// ============================================================

/// Bong toi (khong phai glow mau) de chu trang doc duoc tren mai pin.
const List<Shadow> _roofShadow = [
  Shadow(color: Color(0xCC000000), blurRadius: 10),
  Shadow(color: Color(0x99000000), blurRadius: 2, offset: Offset(0, 1)),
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
    shadows: _roofShadow,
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
                            Ucs.t36(color: valueColor, w: FontWeight.w700)
                                .copyWith(fontSize: _kwhSize),
                          ),
                        ),
                        SizedBox(width: 6 * s),
                        Text(
                          utility.unit,
                          style: _s(Ucs.t13(w: FontWeight.w600).copyWith(fontSize: 16)),
                        ),
                      ],
                    ),
                    if (cost != null)
                      Text(
                        '${NumberFormat('#,##0').format(cost)} USD',
                        style: _s(
                          Ucs.t24(color: utility.color, w: FontWeight.w700)
                              .copyWith(fontSize: _usdSize, height: 1.1),
                        ),
                      ),
                    if (reading.deltaLabel != null)
                      Text(
                        reading.deltaLabel!,
                        style: _s(Ucs.t13(color: deltaColor, w: FontWeight.w700)),
                      ),
                    // NG register cua xuong nay (chi khi > 0).
                    if ((ngCount ?? 0) > 0) ...[
                      SizedBox(height: 6 * s),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 2 * s),
                        decoration: BoxDecoration(
                          color: Ucs.warn.withValues(alpha: .9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '⚠ $ngCount NG',
                          style: Ucs.t11(color: Ucs.bg, w: FontWeight.w700)
                              .copyWith(fontSize: 11 * s),
                        ),
                      ),
                    ],
                    // Chi bao khi co van de (Near limit / No data).
                    if (status != ZoneStatus.normal) ...[
                      SizedBox(height: 6 * s),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 2 * s),
                        decoration: BoxDecoration(
                          color: status.color.withValues(alpha: .9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          status.label,
                          style: Ucs.t11(color: Ucs.bg, w: FontWeight.w700)
                              .copyWith(fontSize: 11 * s),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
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

  const _PaintedLetter({required this.letter, required this.color, required this.size});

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

    Widget copy(Color c, Offset offset, {bool stroke = false}) => Transform.translate(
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
        copy(Colors.white.withValues(alpha: _lightAlpha), Offset(-depth, -depth)),
        copy(Colors.black.withValues(alpha: _shadowAlpha), Offset(depth, depth)),
        // Mat chu: ruot gan trong suot + vien manh (dang chon: mau utility).
        copy(color.withValues(alpha: _fillAlpha), Offset.zero),
        copy(color.withValues(alpha: _strokeAlpha + (color == Ucs.text ? 0 : .25)), Offset.zero,
            stroke: true),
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
class _RankPanel extends StatelessWidget {
  final UtilityKind utility;
  final Map<FactoryId, double?> values;
  final FactoryId? selected;

  const _RankPanel({required this.utility, required this.values, required this.selected});

  String get _caption => switch (utility) {
    UtilityKind.elec => 'SHARE OF KVH · MTD',
    UtilityKind.water => 'WATER TEMP NOW · LIMIT ${UtilityLimits.waterTemp.toStringAsFixed(0)} °C',
    UtilityKind.air => 'AIR PRESSURE NOW',
  };

  @override
  Widget build(BuildContext context) {
    final known = values.values.whereType<double>().toList();
    final total = known.fold<double>(0, (s, v) => s + v);
    final maxV = known.isEmpty ? 0.0 : known.reduce((a, b) => a > b ? a : b);

    final rows = FactoryId.values.toList()
      ..sort((a, b) => (values[b] ?? double.negativeInfinity)
          .compareTo(values[a] ?? double.negativeInfinity));

    double fraction(double v) {
      final double f = switch (utility) {
        UtilityKind.elec => total <= 0 ? 0.0 : v / total,
        UtilityKind.water =>
          (v - UtilityLimits.waterIntensityLow) /
              (UtilityLimits.waterIntensityHigh - UtilityLimits.waterIntensityLow),
        UtilityKind.air => maxV <= 0 ? 0.0 : v / maxV,
      };
      return f.clamp(0.0, 1.0);
    }

    Color barColor(double v) =>
        utility == UtilityKind.water &&
            v >= UtilityLimits.waterTemp - UtilityLimits.waterNearBand
        ? Ucs.warn
        : utility.color;

    return Container(
      width: 272,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Ucs.bg.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _caption,
            style: Ucs.t11(color: Ucs.muted, w: FontWeight.w600).copyWith(letterSpacing: .8),
          ),
          const SizedBox(height: 8),
          for (final f in rows) ...[
            _rankRow(f, values[f], fraction, barColor, total),
            if (f != rows.last) const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _rankRow(
    FactoryId f,
    double? v,
    double Function(double) fraction,
    Color Function(double) barColor,
    double total,
  ) {
    final isSel = f == selected;
    final valueText = v == null ? '—' : '${_num(v, utility)} ${utility.unit}';

    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSel ? utility.color : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: isSel ? utility.color : Ucs.muted.withValues(alpha: .6)),
          ),
          child: Text(
            f.name.toUpperCase(),
            style: Ucs.t11(color: isSel ? Ucs.bg : Ucs.text, w: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Ucs.border),
                  if (v != null)
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction(v),
                      child: ColoredBox(color: barColor(v)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 96,
          child: Text(
            valueText,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ucs.t13(w: FontWeight.w600),
          ),
        ),
        if (utility == UtilityKind.elec) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 34,
            child: Text(
              v == null || total <= 0 ? '' : '${(v / total * 100).round()}%',
              textAlign: TextAlign.right,
              style: Ucs.t11(),
            ),
          ),
        ],
      ],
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
              : _NowVsLimit(utility: utility, now: now, isSite: factory == null),
          const _VDivider(),
          _MiniFacts(
            waterNow: waterNow,
            airNow: airNow,
            ngRegisters: ngRegisters,
            isSite: factory == null,
          ),
          const Spacer(),
          if (factory != null && onOpenFactory != null) ...[
            TextButton(
              onPressed: onOpenFactory,
              style: TextButton.styleFrom(
                foregroundColor: utility.color,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Ucs.radiusControl),
                ),
              ),
              child: Text(
                'Open ${factory!.label} →',
                style: Ucs.t13(color: utility.color, w: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 10),
          ] else ...[
            Text('Tap a building for details', style: Ucs.t11()),
            const SizedBox(width: 14),
          ],
          _MascotButton(onTap: onOpenAssistant),
        ],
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
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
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
                Text('KVH', style: Ucs.t18()),
                const SizedBox(height: 2),
                Text('All factories', style: Ucs.t11()),
              ],
            ),
          ),
          for (final f in FactoryId.values) ...[
            const _VDivider(),
            Expanded(child: _cell(f)),
          ],
          const SizedBox(width: 12),
          _MascotButton(onTap: onOpenAssistant),
        ],
      ),
    );
  }

  Widget _cell(FactoryId f) {
    final w = water[f];
    final n = ng?[f];
    final nearLimit = w != null && w >= UtilityLimits.waterTemp - UtilityLimits.waterNearBand;
    final hasNg = (n ?? 0) > 0;

    final statusColor = nearLimit || hasNg
        ? Ucs.warn
        : (w == null && kwh[f] == null ? Ucs.muted : Ucs.good);

    // Chi so khong trung voi so tren mai.
    final stats = <(String, String, Color)>[
      if (utility != UtilityKind.elec)
        ('Elec MTD', kwh[f] == null ? '—' : '${formatNumber(kwh[f])} kWh', Ucs.text),
      if (utility != UtilityKind.water)
        ('Water', w == null ? '—' : '${w.toStringAsFixed(1)} °C', nearLimit ? Ucs.warn : Ucs.text),
      if (utility != UtilityKind.air)
        ('Air', air[f] == null ? '—' : '${air[f]!.toStringAsFixed(2)} kg/cm²', Ucs.text),
      ('NG', n == null ? '—' : '$n', hasNg ? Ucs.warn : Ucs.text),
    ];

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        onTap: () => onSelect(f),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(f.label, style: Ucs.t13(w: FontWeight.w600)),
                  const SizedBox(width: 6),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right_rounded, size: 14, color: Ucs.muted),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  for (final (label, value, color) in stats)
                    Expanded(
                      flex: label == 'NG' ? 2 : 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: Ucs.t11()),
                          Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Ucs.t13(color: color, w: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 52,
    margin: const EdgeInsets.symmetric(horizontal: 14),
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
      if (cur == null || prev == null) return cell('—', style: Ucs.t13(color: Ucs.muted));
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
            cell('${monthNameShort(monthKey)} (MTD)', style: Ucs.t11(color: Ucs.text)),
            cell('${monthNameShort(prevMonthKey(monthKey))} total', style: Ucs.t11()),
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

  const _NowVsLimit({required this.utility, required this.now, this.isSite = false});

  @override
  Widget build(BuildContext context) {
    final limit = UtilityLimits.now(utility);
    final headroom = now == null || limit == null ? null : limit - now!;

    final near = utility == UtilityKind.water &&
        headroom != null &&
        headroom <= UtilityLimits.waterNearBand;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isSite && utility == UtilityKind.water ? 'Hottest factory vs limit' : 'Now vs limit',
          style: Ucs.t11(),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('${_num(now, utility)} ${utility.unit}', style: Ucs.t18(color: near ? Ucs.warn : Ucs.text)),
            const SizedBox(width: 8),
            Text(
              limit == null ? '/ no limit' : '/ ${_num(limit, utility)} ${utility.unit}',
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
          style: Ucs.t11(color: near || (headroom ?? 1) < 0 ? Ucs.warn : Ucs.muted),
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
    Widget line(String label, String value, {Color color = Ucs.text}) => Padding(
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
        line(isSite ? 'Water max' : 'Water now', '${_num(waterNow, UtilityKind.water)} °C'),
        line('Air now', '${_num(airNow, UtilityKind.air)} kg/cm²'),
        // TODO(api): NG theo fac lay tu truong `fac` cua signal-health matrix;
        // khong khop fac nao -> "—".
        line('NG registers', ng == null ? '—' : '$ng', color: (ng ?? 0) > 0 ? Ucs.warn : Ucs.text),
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

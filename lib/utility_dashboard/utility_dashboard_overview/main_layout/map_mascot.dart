import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../shared/holiday/vn_holiday.dart';
import '../../shared/theme/theme_filter_exempt.dart';
import '../utility_dashboard_overview_widgets/monitoring_mascot.dart';
import 'holiday_decor.dart' show mascotOutfitFor;
import 'ucs_tokens.dart';

export '../utility_dashboard_overview_widgets/monitoring_mascot.dart'
    show MascotMood;

/// Mot diem dung khi mascot di tuan cac xuong dang canh bao.
@immutable
class MascotPatrolStop {
  /// Tam x (px) noi robot dung.
  final double x;

  /// Duong chan (px tinh tu dinh ban do); null = dung tren mep footer.
  final double? footY;

  /// Loi thoai khi toi diem nay.
  final String message;

  const MascotPatrolStop({
    required this.x,
    required this.footY,
    required this.message,
  });

  @override
  bool operator ==(Object other) =>
      other is MascotPatrolStop &&
      other.x == x &&
      other.footY == footY &&
      other.message == message;

  @override
  int get hashCode => Object.hash(x, footY, message);
}

/// Mascot tren ban do MAIN (nang cap tu mascot nhanh main):
/// - Dung tren mep footer / dock, di bo toi canh toa nha dang chon.
/// - Doi tam trang + mau theo trang thai he thong ([mood]).
/// - Bong thoai tom tat trang thai: tu an sau vai giay khi binh thuong,
///   giu nguyen khi co canh bao ([pinMessage]).
///
/// Dat trong `Stack` cua ban do bang [MapMascot.positioned].
class MapMascot extends StatefulWidget {
  const MapMascot({
    super.key,
    required this.isActive,
    required this.size,
    required this.targetX,
    required this.mood,
    required this.message,
    required this.pinMessage,
    required this.onTap,
    required this.tooltip,
    this.holiday,
    this.hidden,
    this.greeting,
    this.angry = false,
    this.patrol = const [],
  });

  /// Gian du (co canh bao): mat cau, nhay dam chan.
  final bool angry;

  /// Cac xuong dang canh bao: mascot chay lan luot toi tung xuong, dung
  /// dam chan [_MapMascotState._stayFor] roi chay tiep. Rong = dung yen.
  final List<MascotPatrolStop> patrol;

  /// true: mascot dang cuoi thu cuoi ngay le (xem `HolidayRideLayer`) -> an.
  /// Listenable (khong phai bool) de chi mascot rebuild, khong rebuild ca
  /// ban do dung luc dang chay hoat hinh.
  final ValueListenable<bool>? hidden;

  /// Loi chao tam thoi (vd. vua giao qua xong); chi hien khi [mood] binh
  /// thuong, null = dung [message].
  final ValueListenable<String?>? greeting;

  /// Ngay le dang dien ra: mac trang phuc + bong thoai mau le (khi binh thuong).
  final VnHoliday? holiday;

  final bool isActive;
  final double size;

  /// Tam x (px, trong khung ban do) muon dung; null = vi tri nha (goc phai).
  final double? targetX;

  final MascotMood mood;
  final String message;

  /// true: bong thoai hien lien tuc (canh bao / mat ket noi).
  final bool pinMessage;

  /// null = bam chi de hien lai bong thoai.
  final VoidCallback? onTap;
  final String tooltip;

  /// Mascot dung tren duong [groundBottom] (px tu day ban do), truot muot
  /// khi footer (KVH) doi sang dock (fac) va nguoc lai.
  static Widget positioned({
    Key? key,
    required double groundBottom,
    required MapMascot mascot,
  }) {
    return AnimatedPositioned(
      key: key,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      left: 0,
      right: 0,
      // Phu tu dinh ban do de con chay toi canh cac xuong (di tuan); khi
      // dung yen thi Alignment.y = 1 -> van dung tren mep footer / dock.
      top: 0,
      // chan robot o 90% chieu cao -> ha 10% xuong de dung dung tren mep.
      bottom: groundBottom - mascot.size * .10 + 1,
      child: mascot,
    );
  }

  @override
  State<MapMascot> createState() => _MapMascotState();
}

class _MapMascotState extends State<MapMascot> {
  static const Duration _showFor = Duration(seconds: 7);
  static const Duration _firstShowDelay = Duration(milliseconds: 1200);

  /// Vi tri "nha": sat mep phai, tren goc phai footer.
  static const double _homeX = .97;

  /// Thoi gian moi diem dung khi di tuan (gom ca doan chay toi).
  static const Duration _stayFor = Duration(milliseconds: 4800);

  bool _bubbleVisible = false;
  Timer? _timer;
  Timer? _patrolTimer;
  int _stop = 0;

  MascotPatrolStop? get _currentStop {
    final p = widget.patrol;
    return p.isEmpty ? null : p[_stop % p.length];
  }

  void _syncPatrol() {
    if (widget.patrol.length <= 1) {
      _patrolTimer?.cancel();
      _patrolTimer = null;
      _stop = 0;
      return;
    }
    _patrolTimer ??= Timer.periodic(_stayFor, (_) {
      if (!mounted || !widget.isActive || _isHidden) return;
      setState(() => _stop = (_stop + 1) % widget.patrol.length);
      _showBubble();
    });
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer(_firstShowDelay, _showBubble);
    _syncPatrol();
    widget.hidden?.addListener(_onHidden);
    widget.greeting?.addListener(_onGreeting);
  }

  @override
  void didUpdateWidget(covariant MapMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hidden != widget.hidden) {
      oldWidget.hidden?.removeListener(_onHidden);
      widget.hidden?.addListener(_onHidden);
    }
    if (oldWidget.greeting != widget.greeting) {
      oldWidget.greeting?.removeListener(_onGreeting);
      widget.greeting?.addListener(_onGreeting);
    }
    if (!listEquals(oldWidget.patrol, widget.patrol)) {
      if (_stop >= widget.patrol.length) _stop = 0;
      _syncPatrol();
    }
    if (oldWidget.message != widget.message ||
        oldWidget.pinMessage != widget.pinMessage) {
      _showBubble();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _patrolTimer?.cancel();
    widget.hidden?.removeListener(_onHidden);
    widget.greeting?.removeListener(_onGreeting);
    super.dispose();
  }

  void _onHidden() {
    if (mounted) setState(() {});
  }

  void _onGreeting() {
    if (!mounted) return;
    setState(() {});
    if (_greetingText != null) _showBubble();
  }

  String? get _greetingText =>
      widget.mood == MascotMood.normal ? widget.greeting?.value : null;

  bool get _isHidden => widget.hidden?.value ?? false;

  void _showBubble() {
    _timer?.cancel();
    if (!mounted) return;
    setState(() => _bubbleVisible = true);
    if (!widget.pinMessage) {
      _timer = Timer(_showFor, () {
        if (mounted && !widget.pinMessage) {
          setState(() => _bubbleVisible = false);
        }
      });
    }
  }

  void _handleTap() {
    final onTap = widget.onTap;
    if (onTap != null) {
      onTap();
    } else {
      _showBubble();
    }
  }

  Color get _moodColor => switch (widget.mood) {
    MascotMood.normal => widget.holiday?.primary ?? Ucs.good,
    MascotMood.alert => Ucs.warn,
    MascotMood.offline => Ucs.muted,
  };

  /// Doi tam x (px) + duong chan -> Alignment cua robot trong khung
  /// [width] x [height] (day khung = mep footer / dock).
  Alignment _alignmentFor(double width, double height) {
    final robotW = widget.size * .7;
    final free = width - robotW;
    final stop = _currentStop;
    final target = stop?.x ?? widget.targetX;
    if (target == null || free <= 0) return const Alignment(_homeX, 1);
    final x = ((target - robotW / 2) / free) * 2 - 1;

    var y = 1.0;
    final foot = stop?.footY;
    final freeY = height - widget.size;
    if (foot != null && freeY > 0) {
      // chan robot o 90% chieu cao widget
      y = ((foot - widget.size * .90) / freeY * 2 - 1).clamp(-1.0, 1.0);
    }
    return Alignment(x.clamp(-_homeX, _homeX), y);
  }

  @override
  Widget build(BuildContext context) {
    // An / hien TUC THI: dung khung hinh mascot "nhay" tren lop tuan loc
    // bat dau / ket thuc, khong bi 2 mascot chong nhau.
    final hidden = _isHidden;
    return Opacity(
      opacity: hidden ? 0 : 1,
      child: IgnorePointer(ignoring: hidden, child: _robot(hidden)),
    );
  }

  Widget _robot(bool hidden) {
    return TickerMode(
      // Tab MAIN an / dang cuoi tuan loc: dung vong hoat hinh 40s.
      enabled: widget.isActive && !hidden,
      child: LayoutBuilder(
        builder: (context, c) => MovingMascot(
          size: widget.size,
          idleAlignment: _alignmentFor(c.maxWidth, c.maxHeight),
          mood: widget.mood,
          angry: widget.angry,
          accentColor: Ucs.good,
          alertColor: Ucs.warn,
          offlineColor: Ucs.muted,
          outfit: mascotOutfitFor(widget.holiday),
          tooltip: widget.tooltip,
          onTap: _handleTap,
          // Robot giu mau goc nhu anh flycam o che do sang; bong thoai theo
          // theme cua app.
          wrapRobot: (robot) => ThemeFilterExempt(child: robot),
          bubbleBuilder: (context, anchorRight) => _SpeechBubble(
            visible: _bubbleVisible,
            text: _currentStop?.message ?? _greetingText ?? widget.message,
            color: _moodColor,
            anchorRight: anchorRight,
            // mui ten chi vao dau robot (giua chieu rong robot)
            tailInset: widget.size * .35 - _SpeechBubble.tailHalf,
            icon: switch (widget.mood) {
              MascotMood.normal =>
                widget.holiday?.icon ?? Icons.check_circle_outline_rounded,
              MascotMood.alert => Icons.warning_amber_rounded,
              MascotMood.offline => Icons.cloud_off_rounded,
            },
          ),
        ),
      ),
    );
  }
}

class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({
    required this.visible,
    required this.text,
    required this.color,
    required this.anchorRight,
    required this.tailInset,
    required this.icon,
  });

  static const double tailHalf = 7;
  static const double _tailHeight = 7;

  final bool visible;
  final String text;
  final Color color;
  final bool anchorRight;
  final double tailInset;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final alignment = anchorRight
        ? Alignment.bottomRight
        : Alignment.bottomLeft;

    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 220),
      child: AnimatedScale(
        scale: visible ? 1 : .85,
        alignment: alignment,
        duration: const Duration(milliseconds: 260),
        curve: visible ? Curves.easeOutBack : Curves.easeIn,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: anchorRight
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                decoration: BoxDecoration(
                  color: Ucs.surface.withValues(alpha: .96),
                  borderRadius: BorderRadius.circular(Ucs.radiusControl + 2),
                  border: Border.all(color: color.withValues(alpha: .7)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(icon, size: 16, color: color),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(text, style: Ucs.t13(color: Ucs.text)),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                left: anchorRight ? 0 : tailInset.clamp(8.0, 200.0),
                right: anchorRight ? tailInset.clamp(8.0, 200.0) : 0,
              ),
              child: CustomPaint(
                size: const Size(tailHalf * 2, _tailHeight),
                painter: _TailPainter(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  const _TailPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, -1)
      ..lineTo(size.width, -1)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Ucs.surface.withValues(alpha: .96));
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0),
      Paint()
        ..color = color.withValues(alpha: .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.color != color;
}

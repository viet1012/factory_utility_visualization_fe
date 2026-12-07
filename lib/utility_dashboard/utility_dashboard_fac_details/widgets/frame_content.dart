import 'package:flutter/material.dart';

import '../models/box_current_info.dart';
import '../models/group_frame_types.dart';

class FrameContent extends StatelessWidget {
  final String boxDeviceId;

  final String? scadaText;

  final LabelOrientation orientation;

  final bool hasAlarm;

  // ============================================================
  // RANK
  // ============================================================

  final int? rank;

  final double? value;

  final String? unit;

  // ============================================================
  // CURRENT (dòng điện hiện tại, /api/utility/box-current)
  // ============================================================

  final BoxCurrentInfo? current;

  final bool editMode;

  const FrameContent({
    super.key,

    required this.boxDeviceId,
    required this.scadaText,
    required this.orientation,
    required this.hasAlarm,

    this.rank,
    this.value,
    this.unit,

    this.current,

    this.editMode = false,
  });

  static const List<Shadow> _labelShadows = [
    Shadow(color: Colors.black, blurRadius: 4, offset: Offset(0, 1)),

    Shadow(color: Colors.black, blurRadius: 10, offset: Offset.zero),
  ];

  // ============================================================
  // DATA
  // ============================================================

  bool get _hasRank {
    return rank != null && value != null;
  }

  String get _boxText {
    final value = boxDeviceId.trim();

    return value.isEmpty ? '-' : value;
  }

  String get _unitText {
    final text = unit?.trim() ?? '';

    return text;
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    // ==========================================================
    // EDIT MODE
    //
    // Giữ tên box để dễ chỉnh vị trí.
    // ==========================================================

    if (editMode) {
      return _buildEditContent();
    }

    // ==========================================================
    // NORMAL MODE
    //
    // 1
    // 245 kWh
    // ==========================================================

    if (_hasRank) {
      return _buildRankContent();
    }

    // Chưa có period data:
    // fallback tên box (+ dòng điện nếu có).
    if (_showCurrent) {
      return Tooltip(
        message: '$_boxText${_currentTooltip()}',
        waitDuration: const Duration(milliseconds: 350),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildEditContent(),
            const SizedBox(height: 3),
            _buildCurrentLine(),
          ],
        ),
      );
    }

    return _buildEditContent();
  }

  // ============================================================
  // RANK CONTENT
  // ============================================================

  Widget _buildRankContent() {
    return Tooltip(
      message:
          '$_boxText\n'
          'Rank $rank\n'
          '${_formatValue(value!)} $_unitText'
          '${_currentTooltip()}',

      waitDuration: const Duration(milliseconds: 350),

      child: Column(
        mainAxisSize: MainAxisSize.min,

        crossAxisAlignment: CrossAxisAlignment.center,

        children: [
          // ====================================================
          // RANK
          // ====================================================
          Text(
            '$rank',

            maxLines: 1,

            style: const TextStyle(
              color: Colors.white,

              fontSize: 18,

              height: 1,

              fontWeight: FontWeight.w900,

              shadows: _labelShadows,
            ),
          ),

          const SizedBox(height: 3),

          // ====================================================
          // VALUE
          // ====================================================
          Text(
            '${_formatValue(value!)}'
            '${_unitText.isEmpty ? '' : ' $_unitText'}',

            maxLines: 1,

            overflow: TextOverflow.visible,

            softWrap: false,

            style: const TextStyle(
              color: Colors.white,

              fontSize: 11,

              height: 1,

              fontWeight: FontWeight.w800,

              shadows: _labelShadows,
            ),
          ),

          if (_showCurrent) ...[const SizedBox(height: 3), _buildCurrentLine()],

          if (hasAlarm) ...[
            const SizedBox(height: 3),

            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.yellowAccent,
              size: 14,
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // EDIT CONTENT
  // ============================================================

  Widget _buildEditContent() {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Flexible(
          child: Text(
            _boxText,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: const TextStyle(
              color: Colors.white,

              fontWeight: FontWeight.w900,

              fontSize: 12,

              shadows: _labelShadows,
            ),
          ),
        ),

        if (hasAlarm) ...[
          const SizedBox(width: 5),

          const Icon(
            Icons.warning_amber_rounded,
            color: Colors.yellowAccent,
            size: 15,
          ),
        ],
      ],
    );
  }

  // ============================================================
  // CURRENT LINE
  //
  // 245 A · 61%   (OK: chữ trắng, WARN: nền vàng, ALARM: nền đỏ,
  //               STALE: chữ xám = dữ liệu cũ)
  // ============================================================

  bool get _showCurrent {
    return current?.hasValue ?? false;
  }

  Widget _buildCurrentLine() {
    final info = current!;

    final load = info.loadPct;

    final text =
        '${_trim(info.currentA!, 0)} A'
        '${load == null ? '' : ' · ${_trim(load, 0)}%'}';

    Color? background;
    var color = Colors.white;

    switch (info.status) {
      case BoxCurrentStatus.alarm:
        background = const Color(0xFFD32F2F);
        break;
      case BoxCurrentStatus.warn:
        background = const Color(0xFFFFD54F);
        color = Colors.black;
        break;
      case BoxCurrentStatus.stale:
        color = Colors.white60;
        break;
      case BoxCurrentStatus.ok:
      case BoxCurrentStatus.noData:
        break;
    }

    return Container(
      padding: background == null
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: background == null
          ? null
          : BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(3),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_rounded, size: 11, color: color),
          const SizedBox(width: 1),
          Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              color: color,
              fontSize: 10,
              height: 1,
              fontWeight: FontWeight.w800,
              shadows: background == null ? _labelShadows : null,
            ),
          ),
        ],
      ),
    );
  }

  String _currentTooltip() {
    final info = current;

    if (info == null || !info.hasValue) {
      return '';
    }

    final buffer = StringBuffer('\n');

    buffer.write('Current ${_trim(info.currentA!, 1)} A');

    if (info.ratedCurrentA != null) {
      buffer.write(' / ${_trim(info.ratedCurrentA!, 0)} A rated');
    }

    if (info.loadPct != null) {
      buffer.write(' (${_trim(info.loadPct!, 1)}%)');
    }

    if (info.voltageV != null) {
      buffer.write('\nVoltage ${info.voltageV} V');
    }

    final phases = info.phases.where((p) => p.value != null).toList();

    if (phases.isNotEmpty) {
      buffer.write('\n');
      buffer.write(
        phases.map((p) => '${p.phase} ${_trim(p.value!, 1)}').join(' · '),
      );
    }

    if (info.imbalancePct != null) {
      buffer.write('\nUnbalance ${_trim(info.imbalancePct!, 1)}%');
    }

    if (info.status == BoxCurrentStatus.stale) {
      buffer.write('\nNo recent data');
    }

    return buffer.toString();
  }

  // ============================================================
  // FORMAT VALUE
  // ============================================================

  static String _formatValue(double value) {
    if (value >= 1000000) {
      final result = value / 1000000;

      return '${_trim(result, 2)}M';
    }

    if (value >= 1000) {
      final result = value / 1000;

      return '${_trim(result, 2)}K';
    }

    return _trim(value, 1);
  }

  static String _trim(double value, int decimals) {
    var text = value.toStringAsFixed(decimals);

    // Chỉ bỏ số 0 sau dấu chấm: "12.50" -> "12.5", "3.0" -> "3";
    // không đụng số nguyên ("100" giữ nguyên, "0" giữ nguyên).
    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'\.?0+$'), '');
    }

    return text;
  }
}

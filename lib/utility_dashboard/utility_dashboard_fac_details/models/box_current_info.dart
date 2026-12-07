/// Live current of one cabinet: GET /api/utility/box-current
/// (BE f2_utility_box_master: voltage / rated current from UTILITI.xlsx).
enum BoxCurrentStatus { ok, warn, alarm, stale, noData }

class BoxCurrentPhase {
  final String phase;
  final double? value;

  const BoxCurrentPhase({required this.phase, this.value});

  factory BoxCurrentPhase.fromJson(Map<String, dynamic> json) {
    return BoxCurrentPhase(
      phase: (json['phase'] ?? '').toString(),
      value: (json['value'] as num?)?.toDouble(),
    );
  }
}

class BoxCurrentInfo {
  final String boxId;
  final String boxName;
  final int? voltageV;
  final double? ratedCurrentA;

  /// Highest phase.
  final double? currentA;
  final double? loadPct;
  final double? imbalancePct;
  final BoxCurrentStatus status;
  final DateTime? recordedAt;
  final List<BoxCurrentPhase> phases;

  const BoxCurrentInfo({
    required this.boxId,
    required this.boxName,
    required this.status,
    this.voltageV,
    this.ratedCurrentA,
    this.currentA,
    this.loadPct,
    this.imbalancePct,
    this.recordedAt,
    this.phases = const [],
  });

  bool get hasValue => currentA != null;

  bool get isAlarm => status == BoxCurrentStatus.alarm;

  factory BoxCurrentInfo.fromJson(Map<String, dynamic> json) {
    final phases = json['phases'];

    return BoxCurrentInfo(
      boxId: (json['boxId'] ?? '').toString().trim(),
      boxName: (json['boxName'] ?? json['boxId'] ?? '').toString().trim(),
      voltageV: (json['voltageV'] as num?)?.toInt(),
      ratedCurrentA: (json['ratedCurrentA'] as num?)?.toDouble(),
      currentA: (json['currentA'] as num?)?.toDouble(),
      loadPct: (json['loadPct'] as num?)?.toDouble(),
      imbalancePct: (json['imbalancePct'] as num?)?.toDouble(),
      status: _status(json['status']),
      recordedAt: DateTime.tryParse((json['recordedAt'] ?? '').toString()),
      phases: phases is List
          ? phases
                .whereType<Map>()
                .map(
                  (e) => BoxCurrentPhase.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList()
          : const [],
    );
  }

  static BoxCurrentStatus _status(dynamic value) {
    switch ((value ?? '').toString().toUpperCase()) {
      case 'OK':
        return BoxCurrentStatus.ok;
      case 'WARN':
        return BoxCurrentStatus.warn;
      case 'ALARM':
        return BoxCurrentStatus.alarm;
      case 'STALE':
        return BoxCurrentStatus.stale;
      default:
        return BoxCurrentStatus.noData;
    }
  }
}

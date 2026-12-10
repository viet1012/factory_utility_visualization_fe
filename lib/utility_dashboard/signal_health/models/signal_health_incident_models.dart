import 'package:flutter/foundation.dart';

import '../../shared/json/json_read.dart';

/// Một khoảng lỗi liên tục của 1 thanh ghi, từ
/// `GET /api/utility/signal-health/history/incidents`.
@immutable
class SignalIncident {
  final String fac;
  final String cate;
  final String scadaId;
  final String boxDeviceId;
  final String plcAddress;
  final String signalName;
  final String unit;

  /// NO_DATA | STUCK | THRESHOLD | JUMP.
  final String ruleType;
  final String alertLevel;
  final String description;

  /// [startAt, endAt): mốc giờ lỗi đầu tiên -> mốc lỗi cuối + 1h.
  final DateTime startAt;
  final DateTime endAt;
  final int hours;

  /// Mốc giờ cuối của khoảng truy vấn vẫn đang lỗi.
  final bool ongoing;

  final double? lastValue;
  final DateTime? lastRecordedAt;

  const SignalIncident({
    required this.fac,
    required this.cate,
    required this.scadaId,
    required this.boxDeviceId,
    required this.plcAddress,
    required this.signalName,
    required this.unit,
    required this.ruleType,
    required this.alertLevel,
    required this.description,
    required this.startAt,
    required this.endAt,
    required this.hours,
    required this.ongoing,
    required this.lastValue,
    required this.lastRecordedAt,
  });

  Duration get duration => endAt.difference(startAt);

  /// "Dang loi" chi dung khi khoang keo toi gio cuoi truoc [to]; doan cat o
  /// ranh gioi 7 ngay (khong noi tiep) khong con la dang loi.
  SignalIncident settle(DateTime to) {
    final live =
        ongoing && !endAt.isBefore(to.subtract(const Duration(hours: 1)));
    if (live == ongoing) return this;
    return SignalIncident(
      fac: fac,
      cate: cate,
      scadaId: scadaId,
      boxDeviceId: boxDeviceId,
      plcAddress: plcAddress,
      signalName: signalName,
      unit: unit,
      ruleType: ruleType,
      alertLevel: alertLevel,
      description: description,
      startAt: startAt,
      endAt: endAt,
      hours: hours,
      ongoing: live,
      lastValue: lastValue,
      lastRecordedAt: lastRecordedAt,
    );
  }

  /// Noi voi khoang [next] (lien sau, cung thanh ghi + loai loi).
  SignalIncident extendTo(SignalIncident next) => SignalIncident(
    fac: fac,
    cate: cate,
    scadaId: scadaId,
    boxDeviceId: boxDeviceId,
    plcAddress: plcAddress,
    signalName: signalName,
    unit: unit,
    ruleType: ruleType,
    alertLevel: alertLevel,
    description: description,
    startAt: startAt,
    endAt: next.endAt.isAfter(endAt) ? next.endAt : endAt,
    hours: hours + next.hours,
    ongoing: next.ongoing,
    lastValue: next.lastValue,
    lastRecordedAt: next.lastRecordedAt,
  );

  static SignalIncident? tryFromJson(Map<String, dynamic> json) {
    final start = jsonDateTime(json['startAt']);
    final end = jsonDateTime(json['endAt']);
    if (start == null || end == null) return null;

    return SignalIncident(
      fac: jsonText(json['fac']),
      cate: jsonText(json['cate']),
      scadaId: jsonText(json['scadaId']),
      boxDeviceId: jsonText(json['boxDeviceId']),
      plcAddress: jsonText(json['plcAddress']),
      signalName: jsonText(json['signalName']),
      unit: jsonText(json['unit']),
      ruleType: jsonText(json['ruleType']).toUpperCase(),
      alertLevel: jsonText(json['alertLevel']),
      description: jsonText(json['description']),
      startAt: start,
      endAt: end,
      hours: jsonInt(json['hours']) ?? end.difference(start).inHours,
      ongoing: json['ongoing'] == true,
      lastValue: jsonDouble(json['lastValue']),
      lastRecordedAt: jsonDateTime(json['lastRecordedAt']),
    );
  }
}

/// Các khoảng lỗi của 1 box device (gom từ [SignalIncident]).
@immutable
class BoxIncidentGroup {
  final String fac;
  final String cate;
  final String scadaId;
  final String boxDeviceId;
  final List<SignalIncident> incidents;

  const BoxIncidentGroup({
    required this.fac,
    required this.cate,
    required this.scadaId,
    required this.boxDeviceId,
    required this.incidents,
  });

  int get registerCount => {for (final i in incidents) i.plcAddress}.length;

  bool get ongoing => incidents.any((i) => i.ongoing);

  DateTime get firstStart =>
      incidents.map((i) => i.startAt).reduce((a, b) => a.isBefore(b) ? a : b);

  /// Số thanh ghi theo loại lỗi.
  Map<String, int> get registersByRule {
    final sets = <String, Set<String>>{};
    for (final i in incidents) {
      (sets[i.ruleType] ??= <String>{}).add(i.plcAddress);
    }
    return {for (final e in sets.entries) e.key: e.value.length};
  }

  /// Hợp các khoảng lỗi theo loại (để vẽ timeline của cả box).
  Map<String, List<(DateTime, DateTime)>> get spansByRule {
    final byRule = <String, List<(DateTime, DateTime)>>{};
    for (final i in incidents) {
      (byRule[i.ruleType] ??= []).add((i.startAt, i.endAt));
    }
    return {for (final e in byRule.entries) e.key: mergeSpans(e.value)};
  }

  /// Tổng thời gian box có ít nhất 1 thanh ghi lỗi.
  Duration get downtime {
    final all = mergeSpans([for (final i in incidents) (i.startAt, i.endAt)]);
    return all.fold(Duration.zero, (a, s) => a + s.$2.difference(s.$1));
  }
}

/// Gộp các khoảng chồng / liền nhau.
List<(DateTime, DateTime)> mergeSpans(List<(DateTime, DateTime)> spans) {
  if (spans.isEmpty) return const [];
  final sorted = [...spans]..sort((a, b) => a.$1.compareTo(b.$1));
  final out = <(DateTime, DateTime)>[sorted.first];
  for (final s in sorted.skip(1)) {
    final last = out.last;
    if (!s.$1.isAfter(last.$2)) {
      out[out.length - 1] = (last.$1, s.$2.isAfter(last.$2) ? s.$2 : last.$2);
    } else {
      out.add(s);
    }
  }
  return out;
}

/// Gom theo box: box đang lỗi trước, rồi nhiều thanh ghi lỗi hơn trước.
List<BoxIncidentGroup> groupIncidentsByBox(List<SignalIncident> incidents) {
  final byBox = <String, List<SignalIncident>>{};
  for (final i in incidents) {
    (byBox['${i.fac}|${i.scadaId}|${i.boxDeviceId}'] ??= []).add(i);
  }
  final groups = [
    for (final list in byBox.values)
      BoxIncidentGroup(
        fac: list.first.fac,
        cate: list.first.cate,
        scadaId: list.first.scadaId,
        boxDeviceId: list.first.boxDeviceId,
        incidents: List.unmodifiable(list),
      ),
  ];
  groups.sort((a, b) {
    if (a.ongoing != b.ongoing) return a.ongoing ? -1 : 1;
    final byCount = b.registerCount.compareTo(a.registerCount);
    if (byCount != 0) return byCount;
    return a.boxDeviceId.compareTo(b.boxDeviceId);
  });
  return groups;
}

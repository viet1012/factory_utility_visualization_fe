/// GET /api/utility/overview-limits: nguong nuoc / khi theo fac + KVH, lay
/// tu F2_Utility_Alert_Master (BE gom rule THRESHOLD cua cac sensor ma
/// overview ve, bo rule tam thuong, lay gioi han chat nhat).
class OverviewLimit {
  /// 'WATER' / 'AIR'.
  final String utility;

  /// 'Fac_A' / 'Fac_B' / 'Fac_C' / 'KVH'.
  final String facId;

  /// Vuot khi value < low.
  final double? low;

  /// Vuot khi value > high.
  final double? high;

  /// NEAR khi khoang cach toi nguong gan nhat < nearBand (10% nhu water-check).
  final double? nearBand;

  const OverviewLimit({
    required this.utility,
    required this.facId,
    required this.low,
    required this.high,
    required this.nearBand,
  });

  static OverviewLimit? tryParse(Map<String, dynamic> json) {
    double? d(dynamic v) => v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');

    final utility = json['utility']?.toString().trim().toUpperCase() ?? '';
    final facId = json['facId']?.toString().trim() ?? '';
    final low = d(json['low']);
    final high = d(json['high']);
    if (utility.isEmpty || facId.isEmpty || (low == null && high == null)) return null;

    return OverviewLimit(
      utility: utility,
      facId: facId,
      low: low,
      high: high,
      nearBand: d(json['nearBand']),
    );
  }

  static List<OverviewLimit> listFromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    if (raw is! List) return const [];
    return List.unmodifiable([
      for (final item in raw.whereType<Map>()) ?tryParse(Map<String, dynamic>.from(item)),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is OverviewLimit &&
      other.utility == utility &&
      other.facId == facId &&
      other.low == low &&
      other.high == high &&
      other.nearBand == nearBand;

  @override
  int get hashCode => Object.hash(utility, facId, low, high, nearBand);
}

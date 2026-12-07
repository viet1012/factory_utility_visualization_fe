import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../shared/state/safe_change_notifier.dart';
import '../api/utility_dashboard_overview_api.dart';
import 'ucs_tokens.dart';

/// Nap nguong nuoc / khi tu BE (GET /api/utility/overview-limits) vao
/// [UtilityLimits]. Loi -> giu nguong cu / du phong, khong bao loi len UI.
///
/// Widget doc [UtilityLimits] goi [UtilityLimitsStore.watchOf] trong build de
/// ve lai khi nguong doi.
class UtilityLimitsStore extends ChangeNotifier with SafeChangeNotifier {
  UtilityLimitsStore(this.api);

  final UtilityDashboardOverviewApi api;

  Future<void>? _inFlight;

  /// Tang khi nguong doi (tu [UtilityLimits.version]).
  int get version => UtilityLimits.version;

  Future<void> refresh() =>
      _inFlight ??= _load().whenComplete(() => _inFlight = null);

  Future<void> _load() async {
    try {
      final limits = await api.getOverviewLimits();
      if (UtilityLimits.apply(limits)) notifyListeners();
    } catch (e) {
      debugPrint('[UtilityLimitsStore] overview-limits failed: $e');
    }
  }

  /// Dang ky rebuild khi nguong doi; khong co store (man khac) -> bo qua.
  static void watchOf(BuildContext context) =>
      context.watch<UtilityLimitsStore?>();
}

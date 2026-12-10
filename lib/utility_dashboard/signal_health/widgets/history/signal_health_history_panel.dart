import 'package:flutter/material.dart';

import '../../../shared/widgets/chart_state_widgets.dart';
import '../../controllers/signal_health_history_controller.dart';
import '../../signal_health_style.dart';
import 'signal_health_history_filter.dart';
import 'signal_health_status_matrix.dart';

/// Root widget for HISTORY mode.
///
/// Khung thoi gian + bo loc o tren, ben duoi la ma tran trang thai:
/// Fac > Box > thanh ghi theo thoi gian (xem [SignalHealthStatusMatrix]).
/// Moi viec tai du lieu nam o [SignalHealthHistoryController].
class SignalHealthHistoryPanel extends StatelessWidget {
  final SignalHealthHistoryController controller;

  /// Facet options sourced from the CURRENT-mode matrix, so History offers the
  /// same Facility/Category/SCADA/Device vocabulary the user already sees.
  final List<String> facOptions;
  final List<String> cateOptions;
  final List<String> scadaOptions;
  final List<String> boxDeviceOptions;

  /// Box / thanh ghi cua tab Current: de ma tran hien ca thanh ghi khong loi.
  final List<Map<String, dynamic>> devices;

  const SignalHealthHistoryPanel({
    super.key,
    required this.controller,
    required this.facOptions,
    required this.cateOptions,
    required this.scadaOptions,
    required this.boxDeviceOptions,
    required this.devices,
  });

  @override
  Widget build(BuildContext context) {
    final busy = controller.loading || controller.refreshing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SignalHealthHistoryFilterBar(
          filter: controller.filter,
          facOptions: facOptions,
          cateOptions: cateOptions,
          scadaOptions: scadaOptions,
          boxDeviceOptions: boxDeviceOptions,
          busy: busy,
          onChanged: controller.applyFilter,
          onRefresh: controller.refresh,
        ),
        const SizedBox(height: 8),
        if (controller.error != null && controller.hasData) _errorRibbon(),
        Expanded(child: _content()),
      ],
    );
  }

  /// Non-blocking failure notice shown when a refresh failed but the previous
  /// range is still on screen.
  Widget _errorRibbon() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: kOrange.withValues(alpha: .10),
        border: Border.all(color: kOrange.withValues(alpha: .38)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: kOrange, size: 16),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'History refresh failed. Showing the last loaded range.',
              style: TextStyle(color: kOrange, fontSize: 11.5),
            ),
          ),
          TextButton(
            onPressed: controller.retry,
            style: TextButton.styleFrom(
              foregroundColor: kOrange,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text(
              'Retry',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    if (controller.loading && !controller.hasData) {
      return const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    if (controller.error != null && !controller.hasData) {
      return ChartApiErrorState(
        color: Colors.redAccent,
        onRetry: controller.retry,
      );
    }

    // Khoang thoi gian cua du lieu dang hien (khong phai filter dang go).
    final shown = controller.loadedFilter ?? controller.filter;

    return Stack(
      children: [
        Positioned.fill(
          child: SignalHealthStatusMatrix(
            from: shown.from,
            to: shown.to,
            incidents: controller.incidents,
            devices: devices,
            fac: shown.fac,
            cate: shown.cate,
            scadaId: shown.scadaId,
            boxDeviceId: shown.boxDeviceId,
            onFacSelected: (fac) => controller.applyFilter(
              fac == null
                  ? controller.filter.copyWith(clearFac: true)
                  : controller.filter.copyWith(fac: fac),
            ),
          ),
        ),
        if (controller.loading || controller.refreshing)
          const Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

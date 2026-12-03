import 'package:flutter/material.dart';

import '../../../shared/formatters/period_basis_formatter.dart';
import '../../../shared/widgets/period_basis_note.dart';
import '../../main_layout/ucs_tokens.dart';

/// Header cua Solar Detail (kieu bao cao, cung style header trang Electric
/// consumption): back, icon + tieu de t24, dong ky tinh, chip thang / fac,
/// refresh.
class SolarDetailHeader extends StatelessWidget {
  final String facId;

  /// yyyyMM (de ghi khoang ngay thang duong lich duoi tieu de).
  final String month;

  /// Nhan thang tren chip ("Dec 2026").
  final String monthLabel;

  final bool refreshing;

  final VoidCallback onBack;

  final VoidCallback onRefresh;

  const SolarDetailHeader({
    super.key,
    required this.facId,
    required this.month,
    required this.monthLabel,
    required this.refreshing,
    required this.onBack,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final scope = facId.trim().isEmpty
        ? 'KVH'
        : facId.trim().replaceAll('_', ' ').toUpperCase();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Ucs.bg,
        border: Border(bottom: BorderSide(color: Ucs.border)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded, color: Ucs.text),
            onPressed: onBack,
          ),

          const SizedBox(width: 8),

          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Ucs.solar.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              border: Border.all(color: Ucs.solar.withValues(alpha: .30)),
            ),
            child: const Icon(Icons.solar_power_rounded, color: Ucs.solar, size: 20),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: 'Solar energy', style: Ucs.t24()),
                      TextSpan(
                        text: '  ·  Monthly report',
                        style: Ucs.t18(color: Ucs.muted, w: FontWeight.w500),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                // Ky tinh: thang duong lich (khac ky hoa don cua
                // Elec. consumption).
                PeriodBasisNote(
                  text: PeriodBasisFormatter.calendarMonthLabel(month),
                  tooltip: PeriodBasisFormatter.calendarMonthHint,
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          _chip(Icons.calendar_month_rounded, monthLabel),

          const SizedBox(width: 8),

          _chip(Icons.factory_outlined, scope),

          const SizedBox(width: 8),

          IconButton(
            tooltip: 'Refresh',
            onPressed: refreshing ? null : onRefresh,
            icon: const Icon(Icons.refresh_rounded, color: Ucs.muted),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Ucs.surface,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        border: Border.all(color: Ucs.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Ucs.muted),
          const SizedBox(width: 6),
          Text(label, style: Ucs.t13(w: FontWeight.w600)),
        ],
      ),
    );
  }
}

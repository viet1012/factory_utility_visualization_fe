import 'package:flutter/material.dart';

import '../signal_health_style.dart';
import '../utils/signal_health_utils.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final bool? isNg;

  const StatusBadge(this.status, {super.key, this.isNg});

  @override
  Widget build(BuildContext context) {
    final isOk = isNg == null ? status == 'OK' : !isNg!;

    // Máy dừng: trung tính (xám), không xanh / đỏ.
    if (isStoppedStatus(status)) {
      return Tooltip(
        message:
            'Machine stopped: I = 0, voltage present.\n'
            'Values not changing is normal (not an error).',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: kSubText.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: kSubText.withValues(alpha: .55)),
          ),
          child: const Text(
            'STOP',
            style: TextStyle(
              color: kSubText,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isOk
            ? kGreen.withValues(alpha: .14)
            : kRed.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isOk
              ? kGreen.withValues(alpha: .55)
              : kRed.withValues(alpha: .55),
        ),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: isOk ? kGreen : kRed,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }
}

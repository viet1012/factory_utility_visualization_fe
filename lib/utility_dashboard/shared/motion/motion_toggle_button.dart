import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import 'motion_controller.dart';

/// Nut Motion tren sidebar: Full (day du hieu ung) / Reduced (tat hieu ung
/// chay lien tuc - muot nhat, nen dung cho TV).
class MotionToggleButton extends StatelessWidget {
  const MotionToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final motion = MotionController.instance;

    return ListenableBuilder(
      listenable: motion,
      builder: (context, _) {
        final full = motion.ambient;

        return Tooltip(
          message: full
              ? 'Motion: Full\nClick for Reduced (no looping effects, '
                    'smoothest - best for TV)'
              : 'Motion: Reduced\nClick for Full (animated effects)',
          waitDuration: const Duration(milliseconds: 300),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              child: InkWell(
                borderRadius: BorderRadius.circular(Ucs.radiusControl),
                onTap: motion.toggle,
                child: SizedBox(
                  height: 44,
                  width: double.infinity,
                  child: Center(
                    child: Icon(
                      full
                          ? Icons.animation_rounded
                          : Icons.motion_photos_off_outlined,
                      size: 20,
                      color: Ucs.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

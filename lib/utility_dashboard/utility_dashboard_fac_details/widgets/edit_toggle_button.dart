import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';

class EditToggleButton extends StatelessWidget {
  final bool editMode;
  final VoidCallback onTap;

  const EditToggleButton({
    super.key,
    required this.editMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = editMode ? Ucs.warn : Ucs.muted;

    return Tooltip(
      message: editMode
          ? 'Finish editing the layout'
          : 'Edit panel positions on the map',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: editMode ? Ucs.warn.withValues(alpha: .12) : Ucs.surface,
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
            border: Border.all(
              color: editMode ? Ucs.warn.withValues(alpha: .6) : Ucs.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                editMode ? Icons.check_rounded : Icons.edit_outlined,
                size: 16,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                editMode ? 'Done' : 'Edit layout',
                style: Ucs.t13(
                  color: editMode ? Ucs.warn : Ucs.text,
                  w: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

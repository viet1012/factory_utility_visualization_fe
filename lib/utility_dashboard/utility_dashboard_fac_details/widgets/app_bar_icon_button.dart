import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';

class AppBarIconButton extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final String? tooltip;

  const AppBarIconButton({
    super.key,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Ucs.radiusControl),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: selected ? Ucs.warn.withValues(alpha: .14) : Ucs.surface,
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
            border: Border.all(
              color: selected ? Ucs.warn.withValues(alpha: .6) : Ucs.border,
            ),
          ),
          child: Icon(icon, size: 18, color: selected ? Ucs.warn : Ucs.muted),
        ),
      ),
    );

    final tip = tooltip;
    return tip == null ? button : Tooltip(message: tip, child: button);
  }
}

import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import 'app_theme_controller.dart';

/// Nut doi sang / toi tren sidebar (icon = che do se chuyen sang).
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeController.instance;

    return ListenableBuilder(
      listenable: theme,
      builder: (context, _) {
        final light = theme.isLight;

        return Tooltip(
          message: light ? 'Dark mode' : 'Light mode',
          waitDuration: const Duration(milliseconds: 300),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              child: InkWell(
                borderRadius: BorderRadius.circular(Ucs.radiusControl),
                onTap: theme.isTransitioning ? null : theme.toggle,
                child: SizedBox(
                  height: 44,
                  width: double.infinity,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (child, animation) => RotationTransition(
                        turns: Tween<double>(begin: -0.25, end: 0).animate(animation),
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: Icon(
                        light ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                        key: ValueKey(light),
                        size: 20,
                        color: Ucs.muted,
                      ),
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

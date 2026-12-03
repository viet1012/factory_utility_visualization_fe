import 'package:flutter/material.dart';

import 'app_theme_controller.dart';
import 'ui_style_controller.dart';

/// Nut doi UI moi <-> UI cu (nhanh `main`). Dung o sidebar cua ca 2 UI nen
/// chi la o icon vuong, mau truyen vao theo style tung sidebar.
class UiStyleToggleButton extends StatelessWidget {
  const UiStyleToggleButton({
    super.key,
    required this.color,
    this.size = 44,
    this.radius = 8,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
  });

  final Color color;
  final double size;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final ui = UiStyleController.instance;
    final theme = AppThemeController.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([ui, theme]),
      builder: (context, _) {
        final classic = ui.isClassic;

        return Tooltip(
          message: classic ? 'Switch to new UI' : 'Switch to classic UI',
          waitDuration: const Duration(milliseconds: 300),
          child: Padding(
            padding: padding,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(radius),
              child: InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: theme.isTransitioning ? null : ui.toggle,
                child: SizedBox(
                  height: size,
                  width: double.infinity,
                  child: Center(
                    child: Icon(
                      classic
                          ? Icons.auto_awesome_outlined
                          : Icons.history_rounded,
                      size: 20,
                      color: color,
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

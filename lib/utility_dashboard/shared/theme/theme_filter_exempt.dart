import 'package:flutter/widgets.dart';

import 'app_theme_controller.dart';
import 'smart_invert_filter.dart';

/// Giu mau goc cho anh / canh (anh flycam nha may, mua, xe...) o che do sang:
/// ap lai bo loc 1 lan nua de triet tieu bo loc o goc app.
class ThemeFilterExempt extends StatelessWidget {
  const ThemeFilterExempt({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeController.instance;

    return ListenableBuilder(
      listenable: theme,
      builder: (_, child) =>
          SmartInvertFilter(enabled: theme.isLight, child: child),
      child: child,
    );
  }
}

import 'package:flutter/widgets.dart';

import 'app_theme_controller.dart';
import 'smart_invert_filter.dart';
import 'ui_style_controller.dart';

/// Giu mau goc cho anh / canh (anh flycam nha may, mua, xe...) o che do sang:
/// ap nghich dao cua bo loc goc truoc (bo loc goc dao + nen tuong phan nen
/// khong con la nghich dao cua chinh no).
class ThemeFilterExempt extends StatelessWidget {
  const ThemeFilterExempt({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeController.instance;
    final ui = UiStyleController.instance;

    // UI cu (classic) khong co bo loc o goc app -> khong dao nguoc lai.
    return ListenableBuilder(
      listenable: Listenable.merge([theme, ui]),
      builder: (_, child) => SmartInvertFilter(
        enabled: theme.isLight && !ui.isClassic,
        inverse: true,
        child: child,
      ),
      child: child,
    );
  }
}

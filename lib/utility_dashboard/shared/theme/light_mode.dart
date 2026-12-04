import 'package:flutter/widgets.dart';

import 'app_theme_controller.dart';
import 'ui_style_controller.dart';

/// Che do sang dang bat that su: UI moi + bo loc smart invert o goc app
/// (UI cu luon toi).
///
/// Widget nao muon ve kieu rieng cho che do sang (vd. bo glow / gradient dam
/// ma qua bo loc dao mau se thanh mang mau duc) doc gia tri nay qua
/// [LightModeBuilder]. Mau ve van la mau cua theme TOI: bo loc se dao no.
bool get isLightUi =>
    AppThemeController.instance.isLight &&
    !UiStyleController.instance.isClassic;

/// Rebuild [builder] khi doi sang / toi hoac UI moi / cu.
class LightModeBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, bool light) builder;

  const LightModeBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppThemeController.instance,
        UiStyleController.instance,
      ]),
      builder: (context, _) => builder(context, isLightUi),
    );
  }
}

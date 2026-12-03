import 'package:factory_utility_visualization/legacy_ui/utility_dashboard/utility_dashboard_screen.dart'
    as classic;
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_screen.dart';
import 'package:flutter/material.dart';

import 'ui_style_controller.dart';

/// Man hinh goc: UI moi hoac UI cu theo [UiStyleController].
///
/// Doi UI = dispose dashboard cu (dung polling) va dung dashboard moi; chi
/// 1 dashboard song tai mot thoi diem.
class UiStyleSwitcher extends StatelessWidget {
  const UiStyleSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final ui = UiStyleController.instance;

    return ListenableBuilder(
      listenable: ui,
      builder: (context, _) => ui.isClassic
          ? const classic.UtilityDashboardScreen(key: ValueKey(UiStyle.classic))
          : const UtilityDashboardScreen(key: ValueKey(UiStyle.modern)),
    );
  }
}

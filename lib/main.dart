import 'package:factory_utility_visualization/utility_dashboard/shared/theme/curtain_theme_host.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/theme/ui_style_switcher.dart';
import 'package:factory_utility_visualization/utility_dashboard/shared/visibility/app_visibility.dart';
import 'package:flutter/material.dart';

void main() {
  // debugPrintRebuildDirtyWidgets = true;

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      showPerformanceOverlay: true,
      debugShowCheckedModeBanner: false,
      title: 'Utility Dashboard',
      theme: ThemeData(primarySwatch: Colors.blue),
      // Dashboard dung RouteAware de dung polling khi bi route khac che.
      navigatorObservers: [appRouteObserver],
      // Che do sang / toi + hieu ung keo rem cho moi route / dialog.
      builder: (context, child) =>
          CurtainThemeHost(child: child ?? const SizedBox.shrink()),
      // UI moi / UI cu (nhanh main) - doi bang nut tren sidebar.
      home: const UiStyleSwitcher(),
    );
  }
}

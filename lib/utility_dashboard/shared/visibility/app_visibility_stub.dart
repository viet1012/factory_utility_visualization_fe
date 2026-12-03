import 'package:flutter/widgets.dart';

/// Route observer cua MaterialApp (main.dart).
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();

/// Ngoai web: khong co tab trinh duyet -> trang luon hien.
class AppVisibility extends ChangeNotifier {
  AppVisibility._();

  static final AppVisibility instance = AppVisibility._();

  bool _dashboardCovered = false;

  bool get pageVisible => true;

  bool get dashboardCovered => _dashboardCovered;

  void setDashboardCovered(bool covered) {
    if (_dashboardCovered == covered) return;

    _dashboardCovered = covered;
    notifyListeners();
  }
}

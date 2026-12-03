import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:factory_utility_visualization/utility_dashboard/shared/polling/polling_coordinator.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_fac_details/api/utility_facade_service.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_fac_details/controllers/fac_detail_edit_controller.dart';
import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_fac_details/layout/overlay_layout_store.dart';
import 'package:factory_utility_visualization/legacy_ui/utility_dashboard/utility_dashboard_fac_details/widgets/fac_detail_body.dart';

class UtilityFacDetailScreen extends StatelessWidget {
  final String facId;
  final UtilityFacadeService service;
  final PollingCoordinator pollingCoordinator;

  const UtilityFacDetailScreen({
    super.key,
    required this.facId,
    required this.service,
    required this.pollingCoordinator,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) {
            return OverlayGroupLayoutStore(service)..loadGroups(facId);
          },
        ),
        ChangeNotifierProvider(create: (_) => FacDetailEditController()),
        Provider<PollingCoordinator>.value(value: pollingCoordinator),
      ],
      child: FacDetailBody(facId: facId),
    );
  }
}

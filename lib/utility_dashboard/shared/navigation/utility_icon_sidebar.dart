import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../motion/motion_toggle_button.dart';
import '../theme/theme_toggle_button.dart';
import '../theme/ui_style_toggle_button.dart';
import 'utility_sidebar_button.dart';

export 'utility_sidebar_button.dart';

/// Thanh ben chi co icon, rong 64px, tooltip ten tab, cham ket noi o day.
class UtilityIconSidebar extends StatelessWidget {
  final TabController controller;
  final List<UtilitySidebarItem> items;

  /// Trang thai ket noi (cham o day thanh).
  final bool connected;
  final String connectionTooltip;

  static const double width = 64;

  const UtilityIconSidebar({
    super.key,
    required this.controller,
    required this.items,
    required this.connected,
    required this.connectionTooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: Ucs.bg,
        border: Border(right: BorderSide(color: Ucs.border)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 14),
          const Tooltip(
            message: 'Utility Control System',
            child: Icon(Icons.factory_outlined, size: 22, color: Ucs.text),
          ),
          const SizedBox(height: 14),
          Container(height: 1, width: 32, color: Ucs.border),
          const SizedBox(height: 10),
          Expanded(
            child: AnimatedBuilder(
              animation: controller,
              builder: (_, __) => SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      UtilitySidebarButton(
                        item: items[i],
                        selected: controller.index == i,
                        onTap: () {
                          if (controller.index != i) controller.index = i;
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
          const UiStyleToggleButton(
            color: Ucs.muted,
            radius: Ucs.radiusControl,
          ),
          const MotionToggleButton(),
          const ThemeToggleButton(),
          Tooltip(
            message: connectionTooltip,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: connected ? Ucs.good : Ucs.warn,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../theme/theme_toggle_button.dart';
import '../theme/ui_style_toggle_button.dart';

class UtilitySidebarItem {
  final IconData icon;
  final String tooltip;

  /// So hien tren badge (cam); null / 0 = khong hien.
  final int? badgeCount;

  const UtilitySidebarItem({required this.icon, required this.tooltip, this.badgeCount});
}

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
                      _SidebarButton(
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

class _SidebarButton extends StatelessWidget {
  final UtilitySidebarItem item;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarButton({required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final badge = item.badgeCount ?? 0;

    return Tooltip(
      message: item.tooltip,
      waitDuration: const Duration(milliseconds: 300),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Material(
          color: selected ? Ucs.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(Ucs.radiusControl),
          child: InkWell(
            borderRadius: BorderRadius.circular(Ucs.radiusControl),
            onTap: onTap,
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Ucs.radiusControl),
                border: Border.all(color: selected ? Ucs.border : Colors.transparent),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Icon(item.icon, size: 20, color: selected ? Ucs.text : Ucs.muted),
                  if (badge > 0)
                    Positioned(
                      top: 4,
                      right: 2,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16),
                        height: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Ucs.warn,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          style: Ucs.t11(color: Ucs.bg, w: FontWeight.w700).copyWith(height: 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';

class UtilitySidebarItem {
  final IconData icon;
  final String tooltip;

  /// So hien tren badge (cam); null / 0 = khong hien.
  final int? badgeCount;

  const UtilitySidebarItem({required this.icon, required this.tooltip, this.badgeCount});
}

/// O icon 44×44 cua [UtilityIconSidebar] (+ badge so).
class UtilitySidebarButton extends StatelessWidget {
  final UtilitySidebarItem item;
  final bool selected;
  final VoidCallback onTap;

  const UtilitySidebarButton({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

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
            // Rong het o (~44px): khong co width, Container co lai bang icon
            // 20px -> badge dinh theo khung 20px va de len icon.
            child: Container(
              height: 44,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Ucs.radiusControl),
                border: Border.all(color: selected ? Ucs.border : Colors.transparent),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Icon(item.icon, size: 20, color: selected ? Ucs.text : Ucs.muted),
                  // Badge o goc tren-phai, ben phai icon (icon 20px giua o
                  // ~44px -> mep phai icon o x~32): khong de len icon.
                  // Vien mau nen tach badge khoi icon / nen o dang chon.
                  if (badge > 0)
                    Positioned(
                      // 2-3 chu so: badge dai sang trai -> nhac cao len
                      // tren dinh icon (icon bat dau o y=12).
                      top: badge > 9 ? -5 : 0,
                      right: -8,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 18),
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Ucs.warn,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: Ucs.bg, width: 1.5),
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

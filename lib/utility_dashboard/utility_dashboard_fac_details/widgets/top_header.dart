import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../models/group_frame_types.dart';
import 'edit_actions.dart';
import 'edit_toggle_button.dart';

/// Thanh tieu de Facility detail (style Overview): ten nha may + trang thai
/// cap nhat, bo chon utility dang segmented, cong cu chinh sua ban do.
class TopHeader extends StatelessWidget {
  final String facId;
  final String lastText;

  final bool editMode;
  final VoidCallback onToggleEdit;

  final ArrowDirection selectedDirection;
  final VoidCallback onPickColor;
  final ValueChanged<ArrowDirection> onChangeDirection;

  final String utilityType;
  final ValueChanged<String> onUtilityChanged;

  const TopHeader({
    super.key,
    required this.facId,
    required this.lastText,
    required this.editMode,
    required this.onToggleEdit,
    required this.selectedDirection,
    required this.onPickColor,
    required this.onChangeDirection,
    required this.utilityType,
    required this.onUtilityChanged,
  });

  static const String electricity = 'ELECTRICITY';
  static const String water = 'WATER';
  static const String air = 'AIR';

  static const _utilities = [
    (electricity, 'Electricity', Icons.bolt_rounded, Ucs.elec),
    (water, 'Water', Icons.water_drop_outlined, Ucs.water),
    (air, 'Air', Icons.air_rounded, Ucs.air),
  ];

  @override
  Widget build(BuildContext context) {
    final last = lastText.trim();
    final hasUpdate = last.isNotEmpty && last != '--' && last != '—';

    return Padding(
      padding: const EdgeInsets.only(right: Ucs.gap),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Ucs.surface,
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              border: Border.all(color: Ucs.border),
            ),
            child: const Icon(
              Icons.factory_outlined,
              size: 19,
              color: Ucs.muted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        facId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Ucs.t18(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('Facility detail', style: Ucs.t13(color: Ucs.muted)),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasUpdate ? Ucs.good : Ucs.muted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        hasUpdate
                            ? 'Live · updated $lastText'
                            : 'Waiting for data',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Ucs.t11(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // UTILITY SELECTOR
          Container(
            height: 36,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Ucs.surface,
              borderRadius: BorderRadius.circular(Ucs.radiusControl),
              border: Border.all(color: Ucs.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (type, label, icon, color) in _utilities)
                  _UtilityButton(
                    label: label,
                    icon: icon,
                    color: color,
                    selected: utilityType == type,
                    onTap: () => onUtilityChanged(type),
                  ),
              ],
            ),
          ),

          if (editMode) ...[
            const SizedBox(width: 12),
            Container(width: 1, height: 24, color: Ucs.border),
            const SizedBox(width: 10),
            EditActions(
              selectedDirection: selectedDirection,
              onPickColor: onPickColor,
              onChangeDirection: onChangeDirection,
            ),
          ],

          const SizedBox(width: 10),
          EditToggleButton(editMode: editMode, onTap: onToggleEdit),
        ],
      ),
    );
  }
}

class _UtilityButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _UtilityButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: selected ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: .14) : Colors.transparent,
            borderRadius: BorderRadius.circular(Ucs.radiusControl - 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: selected ? color : Ucs.muted),
              const SizedBox(width: 6),
              Text(
                label,
                style: Ucs.t13(
                  color: selected ? Ucs.text : Ucs.muted,
                  w: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

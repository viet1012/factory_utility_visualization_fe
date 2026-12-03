import 'package:flutter/material.dart';

import 'package:factory_utility_visualization/utility_dashboard/utility_dashboard_fac_details/models/group_frame_types.dart';
import 'package:factory_utility_visualization/legacy_ui/utility_dashboard/utility_dashboard_fac_details/widgets/app_bar_icon_button.dart';

class EditActions extends StatelessWidget {
  final ArrowDirection selectedDirection;
  final VoidCallback onPickColor;
  final ValueChanged<ArrowDirection> onChangeDirection;

  const EditActions({
    required this.selectedDirection,
    required this.onPickColor,
    required this.onChangeDirection,
  });

  static const _buttons = [
    (Icons.arrow_left, ArrowDirection.left),
    (Icons.keyboard_arrow_up, ArrowDirection.up),
    (Icons.keyboard_arrow_down, ArrowDirection.down),
    (Icons.arrow_right, ArrowDirection.right),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppBarIconButton(
          icon: Icons.palette,
          selected: false,
          onTap: onPickColor,
        ),
        const SizedBox(width: 6),
        for (final button in _buttons)
          AppBarIconButton(
            icon: button.$1,
            selected: selectedDirection == button.$2,
            onTap: () => onChangeDirection(button.$2),
          ),
        const SizedBox(width: 8),
      ],
    );
  }
}

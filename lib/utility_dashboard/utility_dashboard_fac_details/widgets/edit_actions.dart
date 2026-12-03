import 'package:flutter/material.dart';

import '../models/group_frame_types.dart';
import 'app_bar_icon_button.dart';

class EditActions extends StatelessWidget {
  final ArrowDirection selectedDirection;
  final VoidCallback onPickColor;
  final ValueChanged<ArrowDirection> onChangeDirection;

  const EditActions({
    super.key,
    required this.selectedDirection,
    required this.onPickColor,
    required this.onChangeDirection,
  });

  static const _buttons = [
    (Icons.arrow_left_rounded, ArrowDirection.left, 'Arrow left'),
    (Icons.keyboard_arrow_up_rounded, ArrowDirection.up, 'Arrow up'),
    (Icons.keyboard_arrow_down_rounded, ArrowDirection.down, 'Arrow down'),
    (Icons.arrow_right_rounded, ArrowDirection.right, 'Arrow right'),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppBarIconButton(
          icon: Icons.palette_outlined,
          selected: false,
          tooltip: 'Label color',
          onTap: onPickColor,
        ),
        const SizedBox(width: 6),
        for (final (icon, direction, tip) in _buttons)
          AppBarIconButton(
            icon: icon,
            selected: selectedDirection == direction,
            tooltip: tip,
            onTap: () => onChangeDirection(direction),
          ),
      ],
    );
  }
}

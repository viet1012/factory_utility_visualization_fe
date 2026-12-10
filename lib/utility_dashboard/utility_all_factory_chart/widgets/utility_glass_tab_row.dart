import 'package:flutter/material.dart';

import '../../utility_dashboard_common/chart_theme.dart';
import '../../shared/widgets/scada_tab_button.dart';

/// Nhãn phụ nhỏ gắn cạnh chip (vd "380V").
@immutable
class UtilityChipNote {
  final String text;
  final Color color;
  final String? tooltip;

  const UtilityChipNote({
    required this.text,
    required this.color,
    this.tooltip,
  });
}

class UtilityGlassTabRow extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final bool alignRight;
  final ChartTheme theme;

  final bool showAllChip;
  final bool allChipSelected;
  final VoidCallback? onAllTap;

  /// Nhãn phụ theo label; null / trả null = chip thường.
  final UtilityChipNote? Function(String label)? noteOf;

  /// Nhãn trạng thái theo label (vd "NO DATA"); null = bình thường.
  final UtilityChipNote? Function(String label)? alertOf;

  const UtilityGlassTabRow({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelect,
    required this.theme,
    this.alignRight = false,
    this.showAllChip = false,
    this.allChipSelected = false,
    this.onAllTap,
    this.noteOf,
    this.alertOf,
  });

  Widget _buildChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    UtilityChipNote? note,
    UtilityChipNote? alert,
  }) {
    final tips = [?alert?.tooltip, ?note?.tooltip];
    return ScadaTabButton(
      label: label,
      selected: selected,
      onTap: onTap,
      color: theme.line,
      minWidth: label.length <= 4 ? 66 : 92,
      badge: note?.text,
      badgeColor: note?.color,
      tooltip: tips.isEmpty ? null : tips.join('\n\n'),
      alert: alert?.text,
      alertColor: alert?.color,
    );
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      if (showAllChip)
        _buildChip(
          label: 'ALL',
          selected: allChipSelected,
          onTap: onAllTap ?? () {},
        ),
      for (var index = 0; index < labels.length; index++)
        _buildChip(
          label: labels[index],
          selected: index == selectedIndex,
          onTap: () => onSelect(index),
          note: noteOf?.call(labels[index]),
          alert: alertOf?.call(labels[index]),
        ),
    ];

    final tabs = Wrap(spacing: 8, runSpacing: 8, children: children);

    return alignRight
        ? Align(alignment: Alignment.topRight, child: tabs)
        : tabs;
  }
}

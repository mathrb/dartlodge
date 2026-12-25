import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import 'segmented_choice_widget.dart';
import 'text_measurer.dart';

/// Picks one player out of those of a game: a segmented choice while every
/// name fits at its full size, otherwise chips over several lines
/// (DESIGN_SYSTEM.md §7.2).
class PlayerSelectorWidget extends StatelessWidget {
  const PlayerSelectorWidget({
    required this.names,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<String> names;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Room a segment keeps around its label.
  static const double _segmentPadding = 12;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final measure = TextMeasurer.of(context);
      final style = AppTextStyles.labelMedium.copyWith(
        fontWeight: FontWeight.w700,
      );
      final segment = constraints.maxWidth / names.length;
      final fits = names.every(
        (name) => measure.width(name, style) + _segmentPadding <= segment,
      );
      if (fits) {
        return SegmentedChoiceWidget<int>(
          values: [for (var i = 0; i < names.length; i++) i],
          labels: names,
          selected: selectedIndex,
          onSelected: onSelected,
        );
      }
      return Wrap(
        spacing: AppSpacing.space2,
        runSpacing: AppSpacing.space2,
        children: [
          for (final (i, name) in names.indexed)
            ChoiceChip(
              label: Text(
                name,
                style: i == selectedIndex
                    ? const TextStyle(fontWeight: FontWeight.w700)
                    : null,
              ),
              showCheckmark: false,
              selected: i == selectedIndex,
              onSelected: (_) => onSelected(i),
            ),
        ],
      );
    },
  );
}

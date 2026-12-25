import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import 'text_measurer.dart';

/// Options of a filter, on as many lines as they need. The chips of a line
/// share its whole width (DESIGN_SYSTEM.md §7.2), so that none is hidden past
/// the edge of the screen (#261).
class FilterChipRowWidget<T> extends StatelessWidget {
  const FilterChipRowWidget({
    required this.items,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
    this.allLabel,
    super.key,
  });

  final List<T> items;
  final T? selected;
  final String Function(T) labelBuilder;
  final ValueChanged<T?> onSelected;
  final String? allLabel;

  static const double _height = 44;
  static const double _labelPadding = 7;

  static final TextStyle _selectedStyle = AppTextStyles.labelMedium.copyWith(
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    final chips = <({String label, bool isSelected, VoidCallback onTap})>[
      if (allLabel != null)
        (
          label: allLabel!,
          isSelected: selected == null,
          onTap: () => onSelected(null),
        ),
      for (final item in items)
        (
          label: labelBuilder(item),
          isSelected: selected == item,
          onTap: () => onSelected(selected == item ? null : item),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Measured in bold: selecting a chip moves none.
        final measure = TextMeasurer.of(context);
        final widths = [
          for (final chip in chips)
            (measure.width(chip.label, _selectedStyle) + 2 * _labelPadding)
                .ceilToDouble()
                .clamp(0.0, constraints.maxWidth),
        ];

        final lines = <List<int>>[];
        var used = double.infinity;
        for (var i = 0; i < chips.length; i++) {
          final wanted = used + AppSpacing.space2 + widths[i];
          if (wanted <= constraints.maxWidth) {
            lines.last.add(i);
            used = wanted;
          } else {
            lines.add([i]);
            used = widths[i];
          }
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.space2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.space1,
            children: [
              for (final line in lines)
                Row(
                  spacing: AppSpacing.space2,
                  children: [
                    for (final i in line)
                      SizedBox(
                        width: _shared(line, widths, i, constraints.maxWidth),
                        child: _chip(chips[i]),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  /// Width of chip [i]: its own, plus its share of what [line] leaves free.
  static double _shared(
    List<int> line,
    List<double> widths,
    int i,
    double maxWidth,
  ) {
    var free = maxWidth - AppSpacing.space2 * (line.length - 1);
    for (final j in line) {
      free -= widths[j];
    }
    return widths[i] + (free / line.length).floorToDouble();
  }

  /// Colours come from the chip theme. The fill and the weight say which one
  /// is selected. 44 dp high, in a touch target of 48.
  Widget _chip(({String label, bool isSelected, VoidCallback onTap}) chip) =>
      FilterChip(
        label: Container(
          constraints: const BoxConstraints(minHeight: _height),
          alignment: Alignment.center,
          child: Text(
            chip.label,
            textAlign: TextAlign.center,
            style: chip.isSelected
                ? const TextStyle(fontWeight: FontWeight.w700)
                : null,
          ),
        ),
        padding: EdgeInsets.zero,
        labelPadding: const EdgeInsets.symmetric(horizontal: _labelPadding),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        showCheckmark: false,
        selected: chip.isSelected,
        onSelected: (_) => chip.onTap(),
      );
}

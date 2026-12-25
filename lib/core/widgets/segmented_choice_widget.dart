import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

/// One choice out of a few, in a single outlined box with options of equal
/// width (DESIGN_SYSTEM.md §7.2). The selected option is filled with the text
/// colour, never with the accent.
class SegmentedChoiceWidget<T> extends StatelessWidget {
  const SegmentedChoiceWidget({
    required this.values,
    required this.labels,
    required this.selected,
    required this.onSelected,
    super.key,
  }) : assert(values.length == labels.length);

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onSelected;

  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        side: BorderSide(color: cs.outline, width: AppTheme.outlineWidth),
      ),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, value) in values.indexed)
              Expanded(child: _option(cs, tt, value, labels[i])),
          ],
        ),
      ),
    );
  }

  Widget _option(ColorScheme cs, TextTheme tt, T value, String label) {
    final isSelected = value == selected;
    return Material(
      color: isSelected ? cs.onSurface : Colors.transparent,
      child: Semantics(
        button: true,
        selected: isSelected,
        child: InkWell(
          onTap: () => onSelected(value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              // Scales down rather than clipping when many options share the
              // row at large text sizes (DESIGN_SYSTEM.md §13).
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: tt.labelMedium?.copyWith(
                    color: isSelected ? cs.surface : cs.onSurface,
                    fontWeight: isSelected ? FontWeight.w700 : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

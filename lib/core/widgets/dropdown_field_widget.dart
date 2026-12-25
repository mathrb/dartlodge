import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/app_theme.dart';

/// A dropdown for a short value such as a number, in an outlined box
/// (DESIGN_SYSTEM.md §7.2). Put its label above with `LabeledFieldWidget`.
class DropdownFieldWidget<T> extends StatelessWidget {
  const DropdownFieldWidget({
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    required this.expandSemanticLabel,
    this.semanticLabelOf,
    super.key,
  });

  final T value;
  final List<T> items;
  final String Function(T) labelOf;

  /// What a screen reader says for an item whose label is a symbol. Null, or a
  /// null result, reads the label.
  final String? Function(T)? semanticLabelOf;
  final ValueChanged<T?> onChanged;

  /// Names the arrow, so that each dropdown announces its own field.
  final String expandSemanticLabel;

  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Already large text in a fixed box: see `scoreNumeralTextScaler`.
    final scaler = AppTheme.scoreNumeralTextScaler(context);
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space3),
      decoration: AppTheme.outlinedCardDecoration(cs),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          icon: Icon(
            Icons.expand_more,
            color: cs.onSurface,
            semanticLabel: expandSemanticLabel,
          ),
          // The open list has no outline of its own: the tone sets it apart.
          dropdownColor: cs.surfaceContainer,
          elevation: 0,
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          style: AppTextStyles.scoreCompact.copyWith(color: cs.onSurface),
          items: [
            for (final item in items)
              DropdownMenuItem<T>(
                value: item,
                child: Text(
                  labelOf(item),
                  semanticsLabel: semanticLabelOf?.call(item),
                  textScaler: scaler,
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

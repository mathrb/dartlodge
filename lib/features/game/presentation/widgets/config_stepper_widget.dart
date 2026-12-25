import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';

/// A number between minus and plus, in one outlined box that takes the width
/// it is given (DESIGN_SYSTEM.md §7.2).
class ConfigStepperWidget extends StatelessWidget {
  const ConfigStepperWidget({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onDecrement,
    required this.onIncrement,
    this.incrementSemanticLabel,
    this.decrementSemanticLabel,
  });

  final int value;
  final int min;
  final int max;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  /// Accessible name for the increment (+) button. When null the button has no
  /// accessible name (legacy behaviour).
  final String? incrementSemanticLabel;

  /// Accessible name for the decrement (−) button. When null the button has no
  /// accessible name (legacy behaviour).
  final String? decrementSemanticLabel;

  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    Widget button(IconData icon, String? semanticLabel, VoidCallback? onTap) =>
        SizedBox(
          width: height,
          child: IconButton(
            onPressed: onTap,
            icon: Icon(icon, semanticLabel: semanticLabel),
            color: cs.onSurface,
            disabledColor: cs.onSurface.withValues(
              alpha: AppTheme.opacityDisabled,
            ),
            style: const ButtonStyle(
              shape: WidgetStatePropertyAll(RoundedRectangleBorder()),
            ),
          ),
        );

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
            button(
              Icons.remove,
              decrementSemanticLabel,
              value > min ? onDecrement : null,
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$value',
                    maxLines: 1,
                    // Already large text in a fixed box.
                    textScaler: AppTheme.scoreNumeralTextScaler(context),
                    style: AppTextStyles.scoreCompact.copyWith(
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            button(
              Icons.add,
              incrementSemanticLabel,
              value < max ? onIncrement : null,
            ),
          ],
        ),
      ),
    );
  }
}

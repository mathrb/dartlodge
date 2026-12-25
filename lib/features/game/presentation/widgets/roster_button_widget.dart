import 'package:flutter/material.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';

/// A player of the roster, by name: filled with a check mark once in the
/// line-up (DESIGN_SYSTEM.md §7.2).
class RosterButtonWidget extends StatelessWidget {
  const RosterButtonWidget({
    required this.name,
    required this.selected,
    required this.onTap,
    this.disabledReason,
    super.key,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  /// Not null when the player cannot be added; says why.
  final String? disabledReason;

  static const double _height = 52;

  /// Height of a row of names at the system text size.
  static double heightOf(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    final text = MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 0);
    return (text + 28).clamp(_height, double.infinity);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final disabled = disabledReason != null;
    final color = selected
        ? cs.surface
        : disabled
        ? cs.onSurface.withValues(alpha: AppTheme.opacityDisabled)
        : cs.onSurface;

    final button = Semantics(
      button: true,
      selected: selected,
      enabled: !disabled,
      child: Material(
        color: selected ? cs.onSurface : Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          side: selected
              ? BorderSide.none
              : BorderSide(color: cs.outline, width: AppTheme.outlineWidth),
        ),
        child: InkWell(
          onTap: disabled ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(Icons.check, size: 18, color: color),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    // 1.2: the descenders of an ellipsized line are clipped
                    // below that.
                    style: tt.labelMedium?.copyWith(color: color, height: 1.2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return disabled ? Tooltip(message: disabledReason, child: button) : button;
  }
}

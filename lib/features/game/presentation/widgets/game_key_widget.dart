import 'package:flutter/material.dart';

import '../../../../core/utils/app_theme.dart';

/// One flat key of a scoring keypad (DESIGN_SYSTEM.md §7.1, "Keys").
///
/// The key is drawn [inset] inside its own box and the whole box takes the
/// tap: keys are laid out edge to edge, so the visible gap between two of them
/// belongs to one or the other and a tap there is never lost.
class GameKeyWidget extends StatelessWidget {
  const GameKeyWidget({
    required this.onTap,
    required this.child,
    this.fill,
    this.outlineWidth,
    this.inset = 2,
    this.radius = AppTheme.radiusSmall,
    super.key,
  });

  /// Null disables the key.
  final VoidCallback? onTap;
  final Widget child;

  /// Null leaves the key empty.
  final Color? fill;

  /// Null draws no outline.
  final double? outlineWidth;

  /// Half of the visible gap between two keys.
  final double inset;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final borderRadius = BorderRadius.circular(radius);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        // The feedback stays inside the drawn key.
        customBorder: _InsetRoundedBorder(inset: inset, radius: radius),
        child: Padding(
          padding: EdgeInsets.all(inset),
          // Ink, not a Container: an opaque Container would hide the ripple.
          child: Ink(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: borderRadius,
              border: outlineWidth == null
                  ? null
                  : AppTheme.lines(
                      cs,
                      Border.all(
                        // Dozens of white frames side by side would drown the
                        // figures of a full keypad (§2.5).
                        color: outlineWidth! > AppTheme.dividerWidth
                            ? cs.outline
                            : cs.outlineVariant,
                        width: outlineWidth!,
                      ),
                    ),
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// A rounded rectangle [inset] inside its box; only used to clip the ripple.
class _InsetRoundedBorder extends ShapeBorder {
  const _InsetRoundedBorder({required this.inset, required this.radius});

  final double inset;
  final double radius;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(rect.deflate(inset), Radius.circular(radius)),
    );

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) =>
      _InsetRoundedBorder(inset: inset * t, radius: radius * t);
}

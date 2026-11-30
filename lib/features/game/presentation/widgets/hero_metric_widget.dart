import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';

/// Large, at-distance-readable primary game-state value for auto-scoring mode
/// (#442 / epic #440).
///
/// In auto-scoring the phone is mounted near the board and the player stands at
/// the oche (~2.4 m), where the small primary value (X01 remaining score, the
/// current practice target) is illegible. This renders that single value
/// prominently with an optional caption.
///
/// Presentational and game-agnostic: the X01 / Cricket / Practice camera-first
/// layouts compose it with no per-game branching. The [value] is a pre-formatted
/// String — the consumer formats (e.g. via `StatFormatter`), so this widget
/// never formats numbers itself. Manual-mode layouts do not use this widget.
class HeroMetricWidget extends StatelessWidget {
  const HeroMetricWidget({
    required this.value,
    this.label,
    this.secondary,
    this.valueColor,
    this.trailingLabel,
    this.trailingValue,
    this.trailingValueColor,
    super.key,
  });

  /// The primary value, already formatted by the caller (e.g. an X01 remaining
  /// score `'341'`, an ATC target `'14'`, a Bob's double `'D14'`).
  final String value;

  /// Optional caption shown above the value; rendered uppercased.
  final String? label;

  /// Optional secondary line shown below the value, already formatted by the
  /// caller (e.g. the active player's `'PPR 60.2'` in camera-first X01, #696).
  /// Kept small so the hero numeral stays the dominant element.
  final String? secondary;

  /// Optional tint for the value; defaults to `colorScheme.onSurface`.
  final Color? valueColor;

  /// Optional slot to the right of the value: an over-line ([trailingLabel])
  /// above a second, smaller value ([trailingValue], `scoreMedium`). Camera-
  /// first X01 shows the visit total here (`TURN 34`, or `BUST`). Both must
  /// be set; the slot is shorter than the hero numeral, so the block keeps
  /// its height (the #801 camera floor is untouched).
  final String? trailingLabel;
  final String? trailingValue;

  /// Tint for [trailingValue]; defaults to the board accent.
  final Color? trailingValueColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final valueText = Text(
      value,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      style: AppTextStyles.scoreActive.copyWith(
        color: valueColor ?? cs.onSurface,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          // Over-line above the hero numeral → label-sm in the board accent
          // (DESIGN_SYSTEM §3): the neon on dark, `primary` on light, where
          // the neon is ~1.2:1. The token carries the over-line tracking.
          Text(
            label!.toUpperCase(),
            style: AppTextStyles.labelSmall.copyWith(
              color: AppTheme.boardAccent(context),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
        ],
        // Score numerals never scale or wrap — the container is constrained by
        // the consumer, the numeral renders at its tier size (DESIGN_SYSTEM
        // §3.3). maxLines:1 with the default clip keeps it to one line. The
        // camera-first body may still scale the whole block it sits in, as a
        // last resort once its camera is at the floor (#801).
        if (trailingLabel != null && trailingValue != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(child: valueText),
              const SizedBox(width: 16),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    trailingLabel!.toUpperCase(),
                    maxLines: 1,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    trailingValue!,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.scoreMedium.copyWith(
                      color:
                          trailingValueColor ?? AppTheme.boardAccent(context),
                    ),
                  ),
                ],
              ),
            ],
          )
        else
          valueText,
        if (secondary != null) ...[
          const SizedBox(height: 4),
          // Secondary metric (e.g. PPR) — deliberately small and muted
          // (onSurfaceVariant) so the hero numeral stays the dominant element.
          Text(
            secondary!,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: AppTextStyles.labelMedium.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

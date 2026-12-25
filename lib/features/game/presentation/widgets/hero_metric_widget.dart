import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import 'active_player_name_widget.dart';
import 'camera_first_density.dart';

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
    this.playerName,
    this.label,
    this.secondary,
    this.secondaryStyle,
    this.valueColor,
    this.trailingLabel,
    this.trailingValue,
    this.trailingValueColor,
    super.key,
  });

  /// The primary value, already formatted by the caller (e.g. an X01 remaining
  /// score `'341'`, an ATC target `'14'`, a Bob's double `'D14'`).
  final String value;

  /// The active player, shown above the value.
  final String? playerName;

  /// Optional caption shown above the value, in secondary text.
  final String? label;

  /// Optional secondary line shown below the value, already formatted by the
  /// caller (e.g. the active player's `'PPR 60.2'` in camera-first X01, #696).
  /// Kept small so the hero numeral stays the dominant element.
  final String? secondary;

  /// Style of [secondary] when it is more than a caption (the practice boards:
  /// the round, or the score that decides the game). It then gets more air,
  /// and grows less with the text size: it is already a large text.
  final TextStyle? secondaryStyle;

  /// Optional tint for the value; defaults to `colorScheme.onSurface`.
  final Color? valueColor;

  /// Optional slot to the right of the value: an over-line ([trailingLabel])
  /// above a second, smaller value ([trailingValue], `scoreMedium`). Camera-
  /// first X01 shows the visit total here (`Turn 34`, or `BUST`). Both must
  /// be set; the slot is shorter than the hero numeral, so the block keeps
  /// its height (the #801 camera floor is untouched).
  final String? trailingLabel;
  final String? trailingValue;

  /// Tint for [trailingValue]; defaults to the board accent.
  final Color? trailingValueColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final compact = CameraFirstDensity.compactOf(context);
    final scaler = AppTheme.scoreNumeralTextScaler(context);
    final valueText = Text(
      value,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      textScaler: scaler,
      style: (compact ? AppTextStyles.scoreLarge : AppTextStyles.scoreActive)
          .copyWith(color: valueColor ?? cs.onSurface, height: _numeralHeight),
    );
    final caption = AppTextStyles.labelSmall.copyWith(
      color: cs.onSurfaceVariant,
    );
    final gap = SizedBox(height: compact ? 1 : 3);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, compact ? 4 : 6, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (playerName != null) ...[
            ActivePlayerNameWidget(name: playerName!),
            gap,
          ],
          if (label != null) ...[
            Text(label!, style: caption, textAlign: TextAlign.center),
            gap,
          ],
          // Score numerals never scale or wrap — the container is constrained
          // by the consumer, the numeral renders at its tier size
          // (DESIGN_SYSTEM §3.3). maxLines:1 with the default clip keeps it to
          // one line. The camera-first body may still scale the whole block it
          // sits in, as a last resort once its camera is at the floor (#801).
          if (trailingLabel != null && trailingValue != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(child: valueText),
                const SizedBox(width: 20),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      trailingLabel!,
                      maxLines: 1,
                      textScaler: scaler,
                      style: caption,
                    ),
                    Text(
                      trailingValue!,
                      maxLines: 1,
                      softWrap: false,
                      textScaler: scaler,
                      style:
                          (compact
                                  ? AppTextStyles.scoreSmall
                                  : AppTextStyles.scoreMedium)
                              .copyWith(
                                color:
                                    trailingValueColor ??
                                    AppTheme.boardAccent(context),
                              ),
                    ),
                  ],
                ),
              ],
            )
          else
            valueText,
          if (secondary != null) ...[
            secondaryStyle == null ? gap : SizedBox(height: compact ? 3 : 8),
            // Secondary metric (e.g. PPR): small and muted, so the hero
            // numeral stays the dominant element.
            if (secondaryStyle == null)
              Text(
                secondary!,
                maxLines: 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: caption,
              )
            else
              // Carries the score and the round: shrinks rather than losing
              // its end.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  secondary!,
                  maxLines: 1,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.2),
                  style: secondaryStyle,
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// Line height of the hero numeral: figures have no descender, so the full
  /// line would leave a blank strip under them.
  static const double _numeralHeight = 0.84;
}

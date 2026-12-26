import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import 'camera_first_density.dart';
import 'x01_opponent_chips_widget.dart';

/// The non-active players' remaining scores (one chip for one opponent, a row
/// of equal chips for more), shown in the camera-first X01 layout (#443 / epic #440) where the active player's score
/// is the hero metric. Keeps every opponent visible at a glance without the
/// full multi-card score section.
///
/// Game-state-free: the board passes a pre-filtered list of
/// `(name, score, ppr, legs)`
/// for the players whose turn it is NOT, so the widget is testable in isolation.
class X01OtherPlayersStripWidget extends StatelessWidget {
  const X01OtherPlayersStripWidget({
    required this.players,
    this.sampleValues = const [],
    super.key,
  });

  /// The non-active competitors: display name, remaining score, the
  /// pre-formatted live PPR string (#696, e.g. `'58.4'` or `'—'`), and the
  /// legs-won readout (`'LEGS 1'`; null in a single-leg game, hidden).
  final List<({String name, int score, String ppr, String? legs})> players;

  /// Values every chip numeral must fit (the starting scores), so that the
  /// numerals keep one size for the whole game.
  final Iterable<int> sampleValues;

  /// Up to this many opponents, their chips have room for the live PPR.
  static const int _maxWithPpr = 3;

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) return const SizedBox.shrink();
    final compact = CameraFirstDensity.compactOf(context);
    // Five chips reach further out, so that their names keep some room.
    final side = players.length < X01OpponentChipsWidget.crowded
        ? 16.0
        : compact
        ? 8.0
        : 10.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, compact ? 8 : 12, side, 0),
      // One row whatever their number (#801): a second row costs ~50dp of a
      // board that must never scroll.
      child: players.length == 1
          ? _SingleOpponent(player: players.single, compact: compact)
          : X01OpponentChipsWidget(
              compact: compact,
              sampleValues: sampleValues,
              opponents: [
                for (final p in players)
                  (
                    name: p.name,
                    score: p.score,
                    ppr: players.length <= _maxWithPpr && !compact
                        ? 'PPR ${p.ppr}'
                        : null,
                    legs: p.legs,
                  ),
              ],
            ),
    );
  }
}

/// A single opponent: name, score and PPR on one line, in one centred chip.
class _SingleOpponent extends StatelessWidget {
  const _SingleOpponent({required this.player, required this.compact});

  final ({String name, int score, String ppr, String? legs}) player;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final caption = AppTextStyles.labelSmall.copyWith(
      color: cs.onSurfaceVariant,
    );
    // PPR and legs cannot shrink, so past this they would push the score out.
    final captionScaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.3);
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 44 : 54),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: AppTheme.lines(cs, Border.fromBorderSide(AppTheme.outline(cs))),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The name gives way, never the score.
          Flexible(
            child: Text(
              player.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelMedium.copyWith(
                color: cs.onSurfaceVariant,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${player.score}',
            maxLines: 1,
            softWrap: false,
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            style:
                (compact ? AppTextStyles.scoreCompact : AppTextStyles.scoreSmall)
                    .copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(width: 12),
          Text(
            'PPR ${player.ppr}',
            maxLines: 1,
            style: caption,
            textScaler: captionScaler,
          ),
          if (player.legs != null) ...[
            const SizedBox(width: 12),
            Text(
              player.legs!,
              maxLines: 1,
              style: caption,
              textScaler: captionScaler,
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/app_header.dart';
import 'x01_opponent_chips_widget.dart';

/// The non-active players on the manual X01 board, under the spotlight card:
/// one full-width row for a single opponent, a row of equal chips for more
/// (DESIGN_SYSTEM.md §3.2). Read at arm's length, so roomier than the
/// camera-first strip and without the opponents' PPR.
///
/// Game-state-free: the board passes the pre-filtered opponents.
class X01ManualOpponentsWidget extends StatelessWidget {
  const X01ManualOpponentsWidget({
    required this.opponents,
    this.sampleValues = const [],
    super.key,
  });

  /// See [X01OpponentChipsWidget.opponents].
  final List<X01Opponent> opponents;

  /// Values every chip numeral must fit (the starting score).
  final Iterable<int> sampleValues;

  @override
  Widget build(BuildContext context) {
    if (opponents.isEmpty) return const SizedBox.shrink();
    final compact = AppHeader.compactOf(context);
    final single = opponents.length == 1;
    // Five chips reach further out, so that their names keep some room.
    final side = compact
        ? 8.0
        : opponents.length < X01OpponentChipsWidget.crowded
        ? 16.0
        : 10.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, single || compact ? 8 : 12, side, 0),
      child: single
          ? _SingleOpponent(opponent: opponents.single)
          : X01OpponentChipsWidget(
              opponents: opponents,
              sampleValues: sampleValues,
              compact: compact,
              roomy: !compact,
            ),
    );
  }
}

class _SingleOpponent extends StatelessWidget {
  const _SingleOpponent({required this.opponent});

  final X01Opponent opponent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: AppTheme.lines(cs, Border.fromBorderSide(AppTheme.outline(cs))),
      ),
      child: Row(
        children: [
          // The name gives way, never the score.
          Expanded(
            child: Text(
              opponent.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelMedium.copyWith(
                color: cs.onSurfaceVariant,
                height: 1.2,
              ),
            ),
          ),
          if (opponent.legs != null) ...[
            const SizedBox(width: 12),
            Text(
              opponent.legs!,
              maxLines: 1,
              style: AppTextStyles.labelSmall.copyWith(
                color: cs.onSurfaceVariant,
              ),
              // It cannot shrink, so past this it would push the score out.
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ],
          const SizedBox(width: 12),
          Text(
            '${opponent.score}',
            maxLines: 1,
            softWrap: false,
            // Score numerals never scale with the text size (§13).
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            style: AppTextStyles.scoreSmall.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

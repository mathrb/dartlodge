import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';
import 'package:dart_lodge/l10n/relative_date.dart';

class GameSummaryCardWidget extends StatelessWidget {
  final Game game;
  final List<Competitor> competitors;
  final VoidCallback onTap;
  final GameStats? gameStats;

  const GameSummaryCardWidget({
    required this.game,
    required this.competitors,
    required this.onTap,
    this.gameStats,
    super.key,
  });

  String _formatDate(BuildContext context, DateTime? date) {
    if (date == null) return '—';
    // maxDays: 8 keeps the original behaviour of showing "7 days ago" at
    // exactly a week (the player card uses the default 7).
    return relativeDayLabel(context, date, maxDays: 8) ??
        DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
            .format(date);
  }

  static String gameTypeName(GameType type) {
    switch (type) {
      case GameType.x01:
        return 'X01';
      case GameType.cricket:
        return 'Cricket';
      case GameType.aroundTheClock:
        return 'Around the Clock';
      case GameType.shanghai:
        return 'Shanghai';
      case GameType.catch40:
        return 'Catch 40';
      case GameType.bobs27:
        return "Bob's 27";
      case GameType.checkoutPractice:
        return 'Checkout Practice';
      case GameType.countUp:
        return 'Count-Up';
    }
  }

  String _variantLabel(GameConfig config) {
    return config.maybeMap(
      x01: (c) => '${c.startingScore}',
      // Mirror the variant-picker / in-game header convention so the
      // history list, game start, and in-game chrome all agree on each
      // configuration's name (#333):
      //   - fixed + scoring → scoring alone (`standard`, `cut-throat`, …)
      //   - random/crazy + standard scoring → just the mode (`random`, `crazy`)
      //   - random/crazy + non-standard scoring → "mode · scoring"
      cricket: (c) {
        if (c.targetMode != 'random' && c.targetMode != 'crazy') {
          return c.scoring;
        }
        if (c.scoring == 'standard') return c.targetMode;
        return '${c.targetMode} · ${c.scoring}';
      },
      // Same lowercase convention as Cricket; the stored value is a
      // camelCase slug (`doublesOnly`) that must never reach the UI.
      aroundTheClock: (c) => switch (c.variant) {
            'doublesOnly' => 'doubles only',
            final v => v,
          },
      orElse: () => '',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final winner = game.winnerCompetitorId;

    final sorted = [...competitors]..sort((a, b) {
        if (a.competitorId == winner) return -1;
        if (b.competitorId == winner) return 1;
        return 0;
      });

    final statsByComp = {
      if (gameStats != null)
        for (final cs in gameStats!.byCompetitor) cs.competitorId: cs,
    };

    final variant = _variantLabel(game.config);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Wrap, not Row: at large text scales the date moves to its own
              // line instead of running off the card edge.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            gameTypeName(game.gameType),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                      if (variant.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            variant,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    _formatDate(context, game.endTime),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...sorted.map((c) {
                final isWinner = c.competitorId == winner;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      if (isWinner)
                        Icon(Icons.emoji_events,
                            size: 16, color: AppTheme.award(context)),
                      if (isWinner) const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: isWinner
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              if (gameStats != null && sorted.length >= 2) ...[
                const SizedBox(height: 4),
                Text(
                  sorted.map((c) {
                    final stats = statsByComp[c.competitorId];
                    return stats?.legsWon.toString() ?? '0';
                  }).join(' – '),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

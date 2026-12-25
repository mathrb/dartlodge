import 'package:flutter/material.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// The players of a finished game, one per line, the winner larger and with a
/// trophy; their score on the right when [scores] is given. Without a winner
/// (a tie, a game ended early) all the lines look the same.
class CompetitorScoreRowsWidget extends StatelessWidget {
  const CompetitorScoreRowsWidget({
    required this.competitors,
    required this.winnerId,
    this.scores,
    super.key,
  });

  /// In display order.
  final List<Competitor> competitors;
  final String? winnerId;

  /// By competitor id.
  final Map<String, int>? scores;

  @override
  Widget build(BuildContext context) {
    final hasWinner = competitors.any((c) => c.competitorId == winnerId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final competitor in competitors)
          _row(
            context,
            competitor,
            isWinner: competitor.competitorId == winnerId,
            leads:
                competitor.competitorId == winnerId ||
                (!hasWinner && competitors.length == 1),
            dimmed: hasWinner,
          ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    Competitor competitor, {
    required bool isWinner,
    required bool leads,
    required bool dimmed,
  }) {
    final cs = Theme.of(context).colorScheme;
    final color = leads || !dimmed ? cs.onSurface : cs.onSurfaceVariant;
    final score = scores?[competitor.competitorId];
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  competitor.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (leads
                              ? AppTextStyles.titleLarge.copyWith(
                                  fontWeight: FontWeight.w700,
                                )
                              : AppTextStyles.titleSmall)
                          .copyWith(color: color),
                ),
              ),
              if (isWinner) ...[
                const SizedBox(width: AppSpacing.space2),
                Icon(
                  Icons.emoji_events_outlined,
                  size: 20,
                  color: cs.onSurface,
                  semanticLabel: AppLocalizations.of(context).historyWinner,
                ),
              ],
            ],
          ),
        ),
        if (score != null) ...[
          const SizedBox(width: AppSpacing.space3),
          Text(
            StatFormatter.fmtScore(score),
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            maxLines: 1,
            softWrap: false,
            style:
                (leads ? AppTextStyles.scoreCompact : AppTextStyles.titleMedium)
                    .copyWith(color: color),
          ),
        ],
      ],
    );
  }
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/constants.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../domain/entities/player_stats.dart';
import 'stats_figures_widget.dart';

/// The headline of the X01 and Cricket stats tabs: the numbers a player checks
/// first. X01 = 3-dart average (PPR) and checkout %; Cricket = MPR and hit
/// rate. A line below gives legs won / played and the number of games.
class SummaryCardsRowWidget extends StatelessWidget {
  final PlayerStats stats;

  const SummaryCardsRowWidget({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final secondary = AppTextStyles.labelMedium.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      height: 1.2,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsFiguresWidget(
          figures: stats.gameType == GameType.cricket
              ? [
                  (
                    label: l10n.statAvgMpr,
                    value: StatFormatter.fmtDouble(
                      stats.marksPerTurn,
                      decimals: 2,
                    ),
                  ),
                  (
                    label: l10n.statsHitRate,
                    value: StatFormatter.fmtPct(stats.hitRate),
                  ),
                ]
              : [
                  (
                    label: l10n.statAvgPpr,
                    value: StatFormatter.fmtDouble(stats.threeDartAverage),
                  ),
                  (
                    label: l10n.statsCheckoutPct,
                    value: StatFormatter.fmtPct(
                      stats.checkoutPercentage,
                      isRatio: false,
                    ),
                  ),
                ],
        ),
        const SizedBox(height: 10),
        // At both ends of the line, or one under the other when they do not
        // fit side by side.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.space4,
          runSpacing: AppSpacing.space1,
          children: [
            Text(
              l10n.statsLegsWonOfPlayed(stats.legsWon, stats.legsPlayed),
              style: secondary,
            ),
            Text(l10n.statsGamesCount(stats.totalGames), style: secondary),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/post_game_hero_card_widget.dart';
import '../../../../core/widgets/post_game_stats_breakdown_widget.dart';
import '../../../game/domain/models/game_result.dart';

/// Post-game summary for Shanghai — hero card for the leader (or winner)
/// plus a per-player breakdown so non-winners aren't hidden when multiple
/// competitors play (#279). Solo games (single competitor) still render
/// the hero plus the legacy result rows for visual continuity.
///
/// Shares the chrome (`PostGameHeroCard`, `PostGameStatsBreakdown`) with the
/// x01/cricket summary so a single visual language covers every game type.
class ShanghaiSummaryWidget extends StatelessWidget {
  const ShanghaiSummaryWidget({super.key, required this.result, this.caption});

  final ShanghaiResult result;

  /// Names the game in place of the card's own line.
  final Widget? caption;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final competitors = result.competitors;
    if (competitors.isEmpty) return const SizedBox.shrink();

    final winnerId = result.winnerCompetitorId;
    final winner = winnerId == null
        ? null
        : competitors.where((c) => c.competitorId == winnerId).firstOrNull;
    // Lead is the winner if present, else the highest-scoring competitor
    // (already sorted top to bottom by `_buildShanghaiCompetitors`).
    final lead = winner ?? competitors.first;

    // A game closed from the menu is not a result: badge it and mute the
    // card. With several players, nobody headlines it (the first-listed
    // leader is only ahead so far); the breakdown below still shows every
    // player's score. A solo game keeps the player's name, like the solo
    // drills.
    final endedEarly = result.endedEarly;
    final noHeadliner = endedEarly && competitors.length > 1;

    final hero = PostGameHeroCard(
      badge: endedEarly
          ? l10n.summaryEndedEarly
          : (winner != null && competitors.length > 1
                ? l10n.summaryWinner
                : null),
      headline: noHeadliner ? l10n.summaryNoWinner : lead.competitorName,
      caption: caption,
      subline: caption == null ? 'Shanghai' : null,
      muted: endedEarly,
      stats: noHeadliner
          ? const <PostGameHeroStat>[]
          : [
              PostGameHeroStat(
                label: l10n.summaryTotalScore,
                value: StatFormatter.fmtInt(lead.totalScore),
              ),
              PostGameHeroStat(
                label: l10n.statsShanghais,
                value: StatFormatter.fmtInt(lead.shanghaiBonuses),
              ),
            ],
    );

    // Solo path: keep the previous single-column breakdown unchanged.
    if (competitors.length == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          hero,
          const SizedBox(height: AppSpacing.space6),
          PostGameStatsBreakdown(
            columns: [PostGameBreakdownColumn(name: l10n.summaryResult)],
            rows: [
              PostGameBreakdownRow(
                category: l10n.summaryTotalScore,
                values: ['${lead.totalScore}'],
              ),
              PostGameBreakdownRow(
                category: l10n.summaryShanghaiBonuses,
                values: ['${lead.shanghaiBonuses}'],
              ),
              PostGameBreakdownRow(
                category: l10n.summaryBestRound,
                values: ['${lead.bestRound}'],
              ),
              PostGameBreakdownRow(
                category: l10n.summaryRoundsPlayed,
                values: ['${lead.roundsPlayed}'],
              ),
            ],
          ),
        ],
      );
    }

    final columns = [
      for (final c in competitors)
        PostGameBreakdownColumn(
          name: c.competitorName,
          emphasize: c.competitorId == winnerId,
        ),
    ];
    PostGameBreakdownRow row(
      String category,
      String Function(ShanghaiCompetitorResult) cell,
    ) {
      return PostGameBreakdownRow(
        category: category,
        values: [for (final c in competitors) cell(c)],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero,
        const SizedBox(height: AppSpacing.space6),
        PostGameStatsBreakdown(
          columns: columns,
          rows: [
            row(l10n.summaryTotalScore, (c) => '${c.totalScore}'),
            row(l10n.summaryShanghaiBonuses, (c) => '${c.shanghaiBonuses}'),
            row(l10n.summaryBestRound, (c) => '${c.bestRound}'),
            row(l10n.summaryRoundsPlayed, (c) => '${c.roundsPlayed}'),
          ],
        ),
      ],
    );
  }
}

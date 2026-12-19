import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../glossary/stat_term.dart';
import '../utils/app_text_styles.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../utils/name_formatter.dart';
import '../utils/stat_formatter.dart';
import '../../features/statistics/domain/entities/game_stats.dart';
import 'post_game_hero_card_widget.dart';
import 'post_game_stats_breakdown_widget.dart';

/// Renders the post-game summary body — winner card, opponent cards, and
/// stats breakdown table — without any page chrome (no header, no footer).
class GameSummarySectionWidget extends StatelessWidget {
  const GameSummarySectionWidget({required this.gameStats, super.key});

  final GameStats gameStats;

  /// Count-Up order: final score descending, then PPR. Without a final
  /// score every competitor ties on it and PPR decides alone.
  static int _byCountUpRank(CompetitorStats a, CompetitorStats b) {
    final byScore = (b.finalScore ?? 0).compareTo(a.finalScore ?? 0);
    if (byScore != 0) return byScore;
    return b.threeDartAverage.compareTo(a.threeDartAverage);
  }

  /// Count-Up ordinal for each competitor of [ordered] (already sorted by
  /// [_byCountUpRank]), keyed by competitor id. With a final score for
  /// everyone this is standard competition ranking (1, 1, 3): equal scores
  /// share a rank and PPR only orders them inside it. Without final scores
  /// (older games) the ordinal is the list position. A [winnerId] always
  /// ranks above everyone else, so nobody else can share its #1.
  static Map<String, int> _countUpOrdinals(
    List<CompetitorStats> ordered,
    String? winnerId,
  ) {
    final scored = ordered.every((c) => c.finalScore != null);
    return {
      for (final (i, c) in ordered.indexed)
        c.competitorId: scored
            ? 1 +
                ordered
                    .where((o) =>
                        o.competitorId != c.competitorId &&
                        (o.competitorId == winnerId ||
                            o.finalScore! > c.finalScore!))
                    .length
            : i + 1,
    };
  }

  /// PPR shown for [c]: "—" (null) for a competitor who threw no dart,
  /// rather than a 0 average they never earned.
  static double? _ppr(CompetitorStats c) =>
      c.totalDartsThrown == 0 ? null : c.threeDartAverage;

  /// The match winner. The GameCompleted winner is authoritative; a game
  /// ended early has none, even when one competitor leads on legs. The
  /// legs-won leader is only a fallback for a game with no recorded winner
  /// that was not ended early (e.g. an older game with no GameCompleted),
  /// or whose recorded winner is not among the listed competitors.
  CompetitorStats? _findWinner() {
    final winnerId = gameStats.winnerCompetitorId;
    if (winnerId != null) {
      final recorded = gameStats.byCompetitor
          .where((c) => c.competitorId == winnerId)
          .firstOrNull;
      if (recorded != null) return recorded;
    }
    if (gameStats.endedEarly) return null;
    if (gameStats.byCompetitor.isEmpty) return null;
    final maxLegs = gameStats.byCompetitor
        .map((c) => c.legsWon)
        .reduce((a, b) => a > b ? a : b);
    if (maxLegs == 0) return null;
    final leaders =
        gameStats.byCompetitor.where((c) => c.legsWon == maxLegs).toList();
    return leaders.length == 1 ? leaders.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final winner = _findWinner();
    final isCricket = gameStats.gameType == GameType.cricket.name;
    final isCountUp = gameStats.gameType == GameType.countUp.name;
    final endedEarly = gameStats.endedEarly && winner == null;
    // Ended early: no rank and no "OPPONENT" (nobody won, so nobody lost).
    // X01 and Cricket keep the legs already won visible; Count-Up has no
    // legs to show.
    String? endedEarlyLabel(CompetitorStats c) => !isCountUp && c.legsWon > 0
        ? l10n.summaryLegsWon(c.legsWon).toUpperCase()
        : null;
    // Always a copy: `byCompetitor` is unmodifiable and the Count-Up
    // branch below sorts in place (a tie has no winner, so every
    // competitor lands here).
    final opponents = winner == null
        ? gameStats.byCompetitor.toList()
        : gameStats.byCompetitor
            .where((c) => c.competitorId != winner.competitorId)
            .toList();
    // Count-Up runner-ups are 2nd, 3rd, … by final score, which includes
    // the handicap; PPR doesn't, so it only orders players who share a
    // score. Drives the per-card ordinal label below (#261).
    if (isCountUp) opponents.sort(_byCountUpRank);
    // Count-Up: the same order drives the cards, the breakdown columns and
    // their rows, and one ordinal map labels both so they cannot drift.
    final ordered = isCountUp
        ? ([...gameStats.byCompetitor]..sort(_byCountUpRank))
        : gameStats.byCompetitor;
    final ordinals = isCountUp
        ? _countUpOrdinals(ordered, winner?.competitorId)
        : const <String, int>{};
    // A natural Count-Up tie: no recorded winner, not ended early, and two
    // or more competitors share the top final score. The game records it
    // as a tie with no winner (count-up.md §7), so the summary says so.
    final topScore = isCountUp ? ordered.firstOrNull?.finalScore : null;
    final tiedLeaders = topScore == null ||
            winner != null ||
            gameStats.winnerCompetitorId != null ||
            endedEarly
        ? const <String>{}
        : ordered
            .where((c) => c.finalScore == topScore)
            .map((c) => c.competitorId)
            .toSet();
    final isTie = tiedLeaders.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (endedEarly) ...[
          PostGameHeroCard(
            badge: l10n.summaryEndedEarly.toUpperCase(),
            headline: l10n.summaryNoWinner,
            muted: true,
          ),
          const SizedBox(height: 16),
        ],
        if (isTie) ...[
          PostGameHeroCard(
            badge: l10n.summaryTie.toUpperCase(),
            headline: l10n.summaryNoWinner,
            muted: true,
            sideStats: [
              PostGameHeroStat(
                label: l10n.summaryScore.toUpperCase(),
                value: StatFormatter.fmtInt(topScore),
                emphasize: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (winner != null) ...[
          PostGameHeroCard(
            badge: l10n.summaryWinner.toUpperCase(),
            badgeIcon: Icons.stars,
            backgroundIcon: Icons.emoji_events,
            headline: winner.competitorName,
            subline: isCountUp
                ? null
                : l10n.summaryLegsWon(winner.legsWon).toUpperCase(),
            sideStats: [
              if (winner.finalScore != null)
                PostGameHeroStat(
                  label: l10n.summaryScore.toUpperCase(),
                  value: StatFormatter.fmtInt(winner.finalScore),
                  emphasize: true,
                ),
              PostGameHeroStat(
                label: (isCricket ? l10n.statAvgMpr : l10n.statAvgPpr)
                    .toUpperCase(),
                value: isCricket
                    ? StatFormatter.fmtDouble(winner.marksPerRound,
                        decimals: 2)
                    : StatFormatter.fmtDouble(_ppr(winner)),
                emphasize: winner.finalScore == null,
              ),
              PostGameHeroStat(
                label: l10n.summaryDarts.toUpperCase(),
                value: '${winner.totalDartsThrown}',
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (opponents.isNotEmpty) ...[
          ...opponents.map((c) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _OpponentCard(
                stats: c,
                isCricket: isCricket,
                // Count-Up: the ordinal from the shared map, matching the
                // breakdown columns. Other modes keep the generic
                // "OPPONENT" subtitle.
                label: endedEarly
                    ? endedEarlyLabel(c)
                    : isCountUp
                        ? '#${ordinals[c.competitorId]}'
                        : l10n.summaryOpponent.toUpperCase(),
              ),
            );
          }),
          const SizedBox(height: 16),
        ],
        Builder(builder: (_) {
          // Count-Up: columns appear left → right in the same order as the
          // ordinal-labelled cards above. CRITICAL: the same ordering must
          // drive BOTH columns and rows — `PostGameBreakdownRow.values` is
          // index-aligned to `columns`, so passing the unsorted list to
          // `_buildRows` would put each competitor's stats in the wrong
          // column header. Other modes keep the original order with a
          // binary WINNER / OPPONENT subtitle.
          return PostGameStatsBreakdown(
            columns: ordered.map((c) {
              final isWinner = c.competitorId == winner?.competitorId;
              final String? subtitle;
              if (endedEarly) {
                subtitle = endedEarlyLabel(c);
              } else if (isCountUp) {
                subtitle = isWinner
                    ? l10n.summaryWinner.toUpperCase()
                    : '#${ordinals[c.competitorId]}';
              } else {
                subtitle = (isWinner ? l10n.summaryWinner : l10n.summaryOpponent)
                    .toUpperCase();
              }
              return PostGameBreakdownColumn(
                name: NameFormatter.shortName(c.competitorName),
                subtitle: subtitle,
                emphasize: isWinner,
              );
            }).toList(),
            rows: _buildRows(
              l10n: l10n,
              allCompetitors: ordered,
              winnerId: winner?.competitorId,
              tiedLeaders: tiedLeaders,
              isCricket: isCricket,
              isCountUp: isCountUp,
            ),
          );
        }),
      ],
    );
  }

  List<PostGameBreakdownRow> _buildRows({
    required AppLocalizations l10n,
    required List<CompetitorStats> allCompetitors,
    required String? winnerId,
    required Set<String> tiedLeaders,
    required bool isCricket,
    required bool isCountUp,
  }) {
    final noHighlight = allCompetitors.map((_) => false).toList();
    final winnerHighlights =
        allCompetitors.map((c) => c.competitorId == winnerId).toList();

    if (isCountUp) {
      return [
        if (allCompetitors.any((c) => c.finalScore != null))
          PostGameBreakdownRow(
            category: l10n.summaryScore,
            values: allCompetitors
                .map((c) => StatFormatter.fmtInt(c.finalScore))
                .toList(),
            // A tie highlights the players who share the top score.
            highlights: tiedLeaders.length > 1
                ? allCompetitors
                    .map((c) => tiedLeaders.contains(c.competitorId))
                    .toList()
                : winnerHighlights,
          ),
        PostGameBreakdownRow(
          category: l10n.statAvgPpr,
          term: StatTerm.ppr,
          values: allCompetitors
              .map((c) => StatFormatter.fmtDouble(_ppr(c)))
              .toList(),
          highlights: winnerHighlights,
        ),
        PostGameBreakdownRow(
          category: l10n.stat180s,
          values:
              allCompetitors.map((c) => c.oneEightyTurns.toString()).toList(),
          highlights: noHighlight,
        ),
        // High-score buckets are mutually exclusive; labels match the
        // actual range so they don't read as cumulative "100+" / "140+"
        // (#290 finishes the rename started in #261 for the 60+ bucket).
        PostGameBreakdownRow(
          category: l10n.stat140179,
          values: allCompetitors
              .map((c) => c.oneFortyPlusTurns.toString())
              .toList(),
          highlights: noHighlight,
        ),
        PostGameBreakdownRow(
          category: l10n.stat100139,
          values: allCompetitors
              .map((c) => c.oneHundredPlusTurns.toString())
              .toList(),
          highlights: noHighlight,
        ),
        PostGameBreakdownRow(
          category: l10n.stat6099,
          values:
              allCompetitors.map((c) => c.sixtyPlusTurns.toString()).toList(),
          highlights: noHighlight,
        ),
      ];
    }

    if (isCricket) {
      return [
        PostGameBreakdownRow(
          category: l10n.statAvgMpr,
          term: StatTerm.mpr,
          values: allCompetitors
              .map((c) =>
                  StatFormatter.fmtDouble(c.marksPerRound, decimals: 2))
              .toList(),
          highlights: winnerHighlights,
        ),
        PostGameBreakdownRow(
          category: l10n.statFirst9Mpr,
          values: allCompetitors
              .map((c) => StatFormatter.fmtDouble(c.firstNineMarksPerRound,
                  decimals: 2))
              .toList(),
          highlights: noHighlight,
        ),
        PostGameBreakdownRow(
          category: l10n.stat5Marks,
          values: allCompetitors
              .map((c) => c.fiveMarkTurns.toString())
              .toList(),
          highlights: noHighlight,
        ),
        PostGameBreakdownRow(
          category: l10n.stat6Marks,
          values: allCompetitors
              .map((c) => c.sixMarkTurns.toString())
              .toList(),
          highlights: noHighlight,
        ),
        PostGameBreakdownRow(
          category: l10n.stat7Marks,
          values: allCompetitors
              .map((c) => c.sevenMarkTurns.toString())
              .toList(),
          highlights: noHighlight,
        ),
        PostGameBreakdownRow(
          category: l10n.stat8Marks,
          values: allCompetitors
              .map((c) => c.eightMarkTurns.toString())
              .toList(),
          highlights: noHighlight,
        ),
        PostGameBreakdownRow(
          category: l10n.stat9Marks,
          values: allCompetitors
              .map((c) => c.nineMarkTurns.toString())
              .toList(),
          highlights: noHighlight,
        ),
      ];
    }

    return [
      PostGameBreakdownRow(
        category: l10n.statAvgPpr,
        term: StatTerm.ppr,
        values: allCompetitors
            .map((c) => StatFormatter.fmtDouble(_ppr(c)))
            .toList(),
        highlights: winnerHighlights,
      ),
      PostGameBreakdownRow(
        category: l10n.statCheckout,
        term: StatTerm.checkoutPct,
        values: allCompetitors
            .map((c) =>
                StatFormatter.fmtPct(c.checkoutPercentage, isRatio: false))
            .toList(),
        highlights: noHighlight,
      ),
      PostGameBreakdownRow(
        category: l10n.statBestOut,
        values: allCompetitors
            .map((c) =>
                c.highestCheckout != null ? '${c.highestCheckout}' : '—')
            .toList(),
        highlights: noHighlight,
      ),
      PostGameBreakdownRow(
        category: l10n.stat180s,
        values:
            allCompetitors.map((c) => c.oneEightyTurns.toString()).toList(),
        highlights: noHighlight,
      ),
      // High-score buckets are mutually exclusive; labels match the
      // actual range so they don't read as cumulative "100+" / "140+"
      // (#290 finishes the rename started in #261 for the 60+ bucket).
      PostGameBreakdownRow(
        category: l10n.stat6099,
        values:
            allCompetitors.map((c) => c.sixtyPlusTurns.toString()).toList(),
        highlights: noHighlight,
      ),
      PostGameBreakdownRow(
        category: l10n.stat100139,
        values: allCompetitors
            .map((c) => c.oneHundredPlusTurns.toString())
            .toList(),
        highlights: noHighlight,
      ),
      PostGameBreakdownRow(
        category: l10n.stat140179,
        values: allCompetitors
            .map((c) => c.oneFortyPlusTurns.toString())
            .toList(),
        highlights: noHighlight,
      ),
    ];
  }
}

// ── Opponent Card ─────────────────────────────────────────────────────────────

class _OpponentCard extends StatelessWidget {
  const _OpponentCard({
    required this.stats,
    required this.isCricket,
    this.label,
  });

  final CompetitorStats stats;
  final bool isCricket;

  /// Subtitle under the name; omitted when null.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border(
          left: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.3),
            width: 4,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stats.competitorName.toUpperCase(),
                  style: AppTextStyles.titleMedium.copyWith(
                    color: cs.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (label != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    label!,
                    style: tt.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          Row(
            children: [
              _SmallStat(
                label: isCricket ? 'MPR' : 'PPR',
                value: isCricket
                    ? StatFormatter.fmtDouble(stats.marksPerRound, decimals: 2)
                    : StatFormatter.fmtDouble(
                        GameSummarySectionWidget._ppr(stats)),
              ),
              const SizedBox(width: 24),
              // Count-Up: every competitor throws the same darts, so the
              // card's second stat is the final score that ranks them.
              stats.finalScore != null
                  ? _SmallStat(
                      label: l10n.summaryScore.toUpperCase(),
                      value: StatFormatter.fmtInt(stats.finalScore),
                    )
                  : _SmallStat(
                      label: l10n.summaryDarts.toUpperCase(),
                      value: '${stats.totalDartsThrown}',
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  const _SmallStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          style: tt.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.scoreSmall.copyWith(
            color: cs.onSurface,
          ),
        ),
      ],
    );
  }
}

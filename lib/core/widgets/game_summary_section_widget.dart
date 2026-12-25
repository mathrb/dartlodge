import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../glossary/stat_term.dart';
import '../utils/app_spacing.dart';
import '../utils/constants.dart';
import '../utils/name_formatter.dart';
import '../utils/stat_formatter.dart';
import '../../features/statistics/domain/entities/game_stats.dart';
import 'post_game_hero_card_widget.dart';
import 'post_game_stats_breakdown_widget.dart';

/// Renders the post-game summary body — result card and stats breakdown —
/// without any page chrome (no header, no footer).
class GameSummarySectionWidget extends StatelessWidget {
  const GameSummarySectionWidget({
    required this.gameStats,
    this.showResult = true,
    super.key,
  });

  final GameStats gameStats;

  /// False when the page already shows the result: the table then comes alone,
  /// without its title, and in the order of [gameStats].
  final bool showResult;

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
                      .where(
                        (o) =>
                            o.competitorId != c.competitorId &&
                            (o.competitorId == winnerId ||
                                o.finalScore! > c.finalScore!),
                      )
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
    final leaders = gameStats.byCompetitor
        .where((c) => c.legsWon == maxLegs)
        .toList();
    return leaders.length == 1 ? leaders.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final winner = _findWinner();
    final isCricket = gameStats.gameType == GameType.cricket.name;
    final isCountUp = gameStats.gameType == GameType.countUp.name;
    final endedEarly = gameStats.endedEarly && winner == null;
    // Count-Up: ordered by final score, which includes the handicap; PPR
    // doesn't, so it only orders players who share a score (#261). `ordered`
    // drives both the columns and their values, which are index-aligned.
    // `byCompetitor` is unmodifiable: sort a copy. Under a result shown by the
    // page, the columns keep the order they came in: that of the result.
    final ordered = isCountUp && showResult
        ? ([...gameStats.byCompetitor]..sort(_byCountUpRank))
        : gameStats.byCompetitor;
    final ordinals = isCountUp
        ? _countUpOrdinals(
            [...ordered]..sort(_byCountUpRank), winner?.competitorId)
        : const <String, int>{};
    // A natural Count-Up tie: no recorded winner, not ended early, and two
    // or more competitors share the top final score. The game records it
    // as a tie with no winner (count-up.md §7), so the summary says so.
    final topScore = isCountUp
        ? ([...ordered]..sort(_byCountUpRank)).firstOrNull?.finalScore
        : null;
    final tiedLeaders =
        topScore == null ||
            winner != null ||
            gameStats.winnerCompetitorId != null ||
            endedEarly
        ? const <String>{}
        : ordered
              .where((c) => c.finalScore == topScore)
              .map((c) => c.competitorId)
              .toSet();
    final isTie = tiedLeaders.length > 1;

    // Ended early: no rank, as nobody won. X01 and Cricket keep the legs
    // already won visible; Count-Up has no legs to show.
    String? subtitleOf(CompetitorStats c) {
      if (isCountUp) return endedEarly ? null : '#${ordinals[c.competitorId]}';
      return endedEarly && c.legsWon > 0
          ? l10n.summaryLegsWon(c.legsWon)
          : null;
    }

    final PostGameHeroCard? hero;
    if (endedEarly) {
      hero = PostGameHeroCard(
        badge: l10n.summaryEndedEarly,
        headline: l10n.summaryNoWinner,
        subline: ordered.map((c) => c.competitorName).join(', '),
        muted: true,
      );
    } else if (isTie) {
      hero = PostGameHeroCard(
        badge: l10n.summaryTie,
        headline: l10n.summaryNoWinner,
        subline: ordered
            .where((c) => tiedLeaders.contains(c.competitorId))
            .map((c) => c.competitorName)
            .join(', '),
        muted: true,
        stats: [
          PostGameHeroStat(
            label: l10n.summaryScore,
            value: StatFormatter.fmtInt(topScore),
          ),
        ],
      );
    } else if (winner != null) {
      final average = PostGameHeroStat(
        label: isCricket ? l10n.statAvgMpr : l10n.statAvgPpr,
        value: isCricket
            ? StatFormatter.fmtDouble(winner.marksPerRound, decimals: 2)
            : StatFormatter.fmtDouble(_ppr(winner)),
      );
      hero = PostGameHeroCard(
        badge: l10n.summaryWinner,
        headline: winner.competitorName,
        subline: isCountUp ? null : l10n.summaryLegsWon(winner.legsWon),
        stats: [
          // Count-Up: the score decides, and everybody throws the same number
          // of darts.
          if (winner.finalScore != null)
            PostGameHeroStat(
              label: l10n.summaryScore,
              value: StatFormatter.fmtInt(winner.finalScore),
            ),
          average,
          if (winner.finalScore == null)
            PostGameHeroStat(
              label: l10n.summaryDarts,
              value: StatFormatter.fmtInt(winner.totalDartsThrown),
            ),
        ],
      );
    } else {
      hero = null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showResult && hero != null) ...[
          hero,
          const SizedBox(height: AppSpacing.space6),
        ],
        PostGameStatsBreakdown(
          showHeader: showResult,
          columns: [
            for (final c in ordered)
              PostGameBreakdownColumn(
                name: NameFormatter.shortName(c.competitorName),
                subtitle: subtitleOf(c),
                // A tie emphasizes the players who share the top score.
                emphasize: isTie
                    ? tiedLeaders.contains(c.competitorId)
                    : c.competitorId == winner?.competitorId,
              ),
          ],
          rows: _buildRows(
            l10n: l10n,
            allCompetitors: ordered,
            isCricket: isCricket,
            isCountUp: isCountUp,
          ),
        ),
      ],
    );
  }

  List<PostGameBreakdownRow> _buildRows({
    required AppLocalizations l10n,
    required List<CompetitorStats> allCompetitors,
    required bool isCricket,
    required bool isCountUp,
  }) {
    final darts = PostGameBreakdownRow(
      category: l10n.summaryDarts,
      values: allCompetitors
          .map((c) => StatFormatter.fmtInt(c.totalDartsThrown))
          .toList(),
    );

    if (isCountUp) {
      return [
        if (allCompetitors.any((c) => c.finalScore != null))
          PostGameBreakdownRow(
            category: l10n.summaryScore,
            values: allCompetitors
                .map((c) => StatFormatter.fmtInt(c.finalScore))
                .toList(),
          ),
        PostGameBreakdownRow(
          category: l10n.statAvgPpr,
          term: StatTerm.ppr,
          values: allCompetitors
              .map((c) => StatFormatter.fmtDouble(_ppr(c)))
              .toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat180s,
          values: allCompetitors
              .map((c) => c.oneEightyTurns.toString())
              .toList(),
        ),
        // High-score buckets are mutually exclusive; labels match the
        // actual range so they don't read as cumulative "100+" / "140+"
        // (#290 finishes the rename started in #261 for the 60+ bucket).
        PostGameBreakdownRow(
          category: l10n.stat140179,
          values: allCompetitors
              .map((c) => c.oneFortyPlusTurns.toString())
              .toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat100139,
          values: allCompetitors
              .map((c) => c.oneHundredPlusTurns.toString())
              .toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat6099,
          values: allCompetitors
              .map((c) => c.sixtyPlusTurns.toString())
              .toList(),
        ),
        darts,
      ];
    }

    if (isCricket) {
      return [
        PostGameBreakdownRow(
          category: l10n.statAvgMpr,
          term: StatTerm.mpr,
          values: allCompetitors
              .map((c) => StatFormatter.fmtDouble(c.marksPerRound, decimals: 2))
              .toList(),
        ),
        darts,
        PostGameBreakdownRow(
          category: l10n.statFirst9Mpr,
          values: allCompetitors
              .map(
                (c) => StatFormatter.fmtDouble(
                  c.firstNineMarksPerRound,
                  decimals: 2,
                ),
              )
              .toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat5Marks,
          values: allCompetitors
              .map((c) => c.fiveMarkTurns.toString())
              .toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat6Marks,
          values: allCompetitors.map((c) => c.sixMarkTurns.toString()).toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat7Marks,
          values: allCompetitors
              .map((c) => c.sevenMarkTurns.toString())
              .toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat8Marks,
          values: allCompetitors
              .map((c) => c.eightMarkTurns.toString())
              .toList(),
        ),
        PostGameBreakdownRow(
          category: l10n.stat9Marks,
          values: allCompetitors
              .map((c) => c.nineMarkTurns.toString())
              .toList(),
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
      ),
      darts,
      PostGameBreakdownRow(
        category: l10n.statCheckout,
        term: StatTerm.checkoutPct,
        values: allCompetitors
            .map(
              (c) => StatFormatter.fmtPct(c.checkoutPercentage, isRatio: false),
            )
            .toList(),
      ),
      PostGameBreakdownRow(
        category: l10n.statBestOut,
        values: allCompetitors
            .map(
              (c) => c.highestCheckout != null ? '${c.highestCheckout}' : '—',
            )
            .toList(),
      ),
      PostGameBreakdownRow(
        category: l10n.stat180s,
        values: allCompetitors.map((c) => c.oneEightyTurns.toString()).toList(),
      ),
      // High-score buckets are mutually exclusive; labels match the
      // actual range so they don't read as cumulative "100+" / "140+"
      // (#290 finishes the rename started in #261 for the 60+ bucket).
      PostGameBreakdownRow(
        category: l10n.stat6099,
        values: allCompetitors.map((c) => c.sixtyPlusTurns.toString()).toList(),
      ),
      PostGameBreakdownRow(
        category: l10n.stat100139,
        values: allCompetitors
            .map((c) => c.oneHundredPlusTurns.toString())
            .toList(),
      ),
      PostGameBreakdownRow(
        category: l10n.stat140179,
        values: allCompetitors
            .map((c) => c.oneFortyPlusTurns.toString())
            .toList(),
      ),
    ];
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/providers/statistics_providers.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/models/game_result.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_detail_provider.dart';
import 'package:dart_lodge/features/history/presentation/state/game_detail_state.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';
import 'package:dart_lodge/features/statistics/presentation/utils/post_game_routing.dart';
import 'package:dart_lodge/features/statistics/presentation/widgets/practice_summary_widget.dart';
import 'package:dart_lodge/features/statistics/presentation/widgets/shanghai_summary_widget.dart';
import 'package:intl/intl.dart';
import 'package:dart_lodge/features/history/presentation/widgets/game_summary_card_widget.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/history/domain/turn_breakdown.dart';
import 'package:dart_lodge/features/history/domain/game_scoreboard.dart';
import 'package:dart_lodge/features/history/presentation/widgets/competitor_score_rows_widget.dart';
import 'package:dart_lodge/features/history/presentation/widgets/match_result_header_widget.dart';
import 'package:dart_lodge/features/history/presentation/widgets/leg_breakdown_table_widget.dart';
import 'package:dart_lodge/features/history/presentation/widgets/turn_breakdown_table_widget.dart';
import 'package:dart_lodge/core/widgets/game_summary_section_widget.dart';
import 'package:dart_lodge/core/widgets/post_game_stats_breakdown_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

class GameDetailPage extends ConsumerWidget {
  final String gameId;

  const GameDetailPage({required this.gameId, super.key});

  /// The day as in the list, with the time to tell games of one evening apart.
  static String _dateTimeLabel(BuildContext context, DateTime? date) {
    final day = GameSummaryCardWidget.dayLabel(context, date);
    if (date == null) return day;
    final time = DateFormat(
      'HH:mm',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(date);
    return '$day, $time';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(gameDetailProvider(gameId));
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, GameRoutes.history),
        ),
        // Scaled down rather than cut, at large text.
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(l10n.historyGameDetailTitle),
          ),
        ),
      ),
      body: SafeArea(
        child: asyncState.when(
          loading: () => const LoadingSpinnerWidget(),
          error: (e, _) => ErrorRetryWidget(
            message: l10n.historyGameLoadError(e.toString()),
            onRetry: () => ref.invalidate(gameDetailProvider(gameId)),
          ),
          data: (detail) {
            if (detail == null) {
              return Center(child: Text(l10n.historyGameNotFound));
            }
            return _buildBody(context, ref, detail);
          },
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    GameDetailState detail,
  ) {
    final game = detail.game!;
    final l10n = AppLocalizations.of(context);
    final winner = game.winnerCompetitorId;

    final stats = detail.gameStats;
    final scoreboard = stats == null ? null : GameScoreboard.fromStats(stats);
    final ranked = GameScoreboard.rank(
      detail.competitors,
      winnerId: winner,
      scoreboard: scoreboard,
    );
    final variant = GameSummaryCardWidget.variantLabel(l10n, game.config);
    final typeName = GameSummaryCardWidget.gameTypeName(game.gameType);
    final gameLabel = variant.isEmpty ? typeName : '$typeName, $variant';
    final dateLabel = _dateTimeLabel(context, game.endTime);

    // Leg Breakdown is only meaningful for the game-stats-backed types
    // (X01, Cricket, Count-Up) that play in legs. Practice drills and
    // Shanghai are scored across one continuous session — rendering an
    // empty "Leg Breakdown / No legs completed" section under the per-type
    // chrome is dead weight (#294).
    final showLegBreakdown = isGameStatsBacked(game.gameType.name);

    // Checkout Practice has no legs but does have meaningful per-attempt
    // rows (Turn / Start / Darts / Total / End — see
    // `turn_breakdown_table_widget.dart`'s `checkoutPractice` column list).
    // Render the turn breakdown directly as "Round Breakdown" so users
    // can see what each attempt did (#343).
    final showCheckoutRounds = game.gameType == GameType.checkoutPractice;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        // Stretch so the cards/sections/breakdown fill the phone width instead
        // of hugging the left with a wide empty band on the right (#693).
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isGameStatsBacked(game.gameType.name)) ...[
            MatchResultHeaderWidget(
              game: game,
              competitors: ranked,
              gameLabel: gameLabel,
              dateLabel: dateLabel,
              scoreboard: scoreboard,
            ),
            if (stats != null) ...[
              const SizedBox(height: 8),
              GameSummarySectionWidget(
                gameStats: _inOrder(stats, ranked),
                showResult: false,
              ),
            ],
          ] else
            _DrillResult(
              gameId: gameId,
              competitors: ranked,
              caption: GameCaptionRow(game: Text(gameLabel), date: dateLabel),
            ),
          if (showLegBreakdown) ...[
            const SizedBox(height: 24),
            // Renders its own section label: "Leg breakdown" for a multi-leg
            // match, or just "Turn breakdown" when the only leg is the whole
            // game (its stats would repeat the breakdown above).
            LegBreakdownTableWidget(
              legs: detail.legStats,
              game: game,
              competitors: detail.competitors,
              events: detail.events,
            ),
          ],
          if (showCheckoutRounds) ...[
            const SizedBox(height: 24),
            PostGameSectionLabel(l10n.historyRoundBreakdown),
            const SizedBox(height: 4),
            _CheckoutRoundsBreakdown(
              game: game,
              competitors: detail.competitors,
              events: detail.events,
            ),
          ],
        ],
      ),
    );
  }

  /// The columns of the figures in the order of the result above them.
  static GameStats _inOrder(GameStats stats, List<Competitor> ranked) {
    final rank = {for (final (i, c) in ranked.indexed) c.competitorId: i};
    int of(CompetitorStats c) => rank[c.competitorId] ?? ranked.length;
    return stats.copyWith(
      byCompetitor: [...stats.byCompetitor]
        ..sort((a, b) => of(a).compareTo(of(b))),
    );
  }
}

/// Result of a drill or of a Shanghai game: the card of the post-game summary
/// (#255), which also names the player, under [caption].
class _DrillResult extends ConsumerWidget {
  const _DrillResult({
    required this.gameId,
    required this.competitors,
    required this.caption,
  });

  final String gameId;
  final List<Competitor> competitors;
  final Widget caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncResult = ref.watch(gameResultProvider(gameId));
    // Without a result, the page still says which game this is.
    final namesOnly = [
      caption,
      const SizedBox(height: 4),
      CompetitorScoreRowsWidget(competitors: competitors, winnerId: null),
    ];
    return asyncResult.when(
      loading: () => const LoadingSpinnerWidget(height: 160),
      error: (err, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...namesOnly,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              AppLocalizations.of(context)
                  .historyErrorLoadingSummary(err.toString()),
            ),
          ),
        ],
      ),
      data: (result) => switch (result) {
        null => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: namesOnly,
        ),
        ShanghaiResult() => ShanghaiSummaryWidget(
          result: result,
          caption: caption,
        ),
        _ => PracticeSummaryWidget(result: result, caption: caption),
      },
    );
  }
}

/// Per-attempt breakdown for Checkout Practice. Builds the same
/// `LegTurnBreakdown` the X01/Cricket leg breakdown uses and feeds it
/// straight to [TurnBreakdownTableWidget], since the engine never emits
/// `LegCompleted` for checkout practice and the per-leg widget would
/// otherwise render "No legs completed" (#343).
class _CheckoutRoundsBreakdown extends StatelessWidget {
  const _CheckoutRoundsBreakdown({
    required this.game,
    required this.competitors,
    required this.events,
  });

  final Game game;
  final List<Competitor> competitors;
  final List<GameEvent> events;

  @override
  Widget build(BuildContext context) {
    final breakdown = const TurnBreakdownBuilder().build(
      game: game,
      competitors: competitors,
      events: events,
    );
    final leg = breakdown[1];
    if (leg == null || leg.turns.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(AppLocalizations.of(context).historyNoAttempts),
      );
    }
    return TurnBreakdownTableWidget(
      gameType: game.gameType,
      breakdown: leg,
      singleCompetitor: competitors.length == 1,
    );
  }
}

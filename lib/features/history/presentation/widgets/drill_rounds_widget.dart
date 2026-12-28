import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/core/widgets/post_game_stats_breakdown_widget.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/history/domain/turn_breakdown.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_detail_provider.dart';
import 'package:dart_lodge/features/history/presentation/widgets/turn_breakdown_table_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// "Round breakdown" of a checkout drill: one line per attempt for Checkout
/// Practice, one per target for Catch 40.
///
/// Feeds the table of the X01 and Cricket legs straight from the events: these
/// drills never emit `LegCompleted`, so the per-leg widget would render "No
/// legs completed" (#343).
class DrillRoundsWidget extends StatelessWidget {
  const DrillRoundsWidget({
    required this.game,
    required this.competitors,
    required this.events,
    super.key,
  });

  final Game game;
  final List<Competitor> competitors;
  final List<GameEvent> events;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final leg = const TurnBreakdownBuilder().build(
      game: game,
      competitors: competitors,
      events: events,
    )[1];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostGameSectionLabel(l10n.historyRoundBreakdown),
        const SizedBox(height: AppSpacing.space1),
        if (leg == null || leg.turns.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.space2),
            child: Text(l10n.historyNoAttempts),
          )
        else
          TurnBreakdownTableWidget(
            gameType: game.gameType,
            breakdown: leg,
            singleCompetitor: competitors.length == 1,
          ),
      ],
    );
  }
}

/// [DrillRoundsWidget] for a screen that only has the id of the game: the
/// post-game summary, through the `drillRoundsBuilder` seam.
class DrillRoundsLoader extends ConsumerWidget {
  const DrillRoundsLoader({required this.gameId, super.key});

  final String gameId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(gameDetailProvider(gameId))
        .when(
          loading: () => const LoadingSpinnerWidget(height: 160),
          error: (e, _) => ErrorRetryWidget(
            message: AppLocalizations.of(context).historyGameLoadError('$e'),
            onRetry: () => ref.invalidate(gameDetailProvider(gameId)),
          ),
          data: (detail) {
            final game = detail?.game;
            if (detail == null || game == null) return const SizedBox.shrink();
            return DrillRoundsWidget(
              game: game,
              competitors: detail.competitors,
              events: detail.events,
            );
          },
        );
  }
}

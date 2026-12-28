import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/history/domain/game_scoreboard.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_scoreboard_provider.dart';
import 'package:dart_lodge/features/history/presentation/widgets/competitor_score_rows_widget.dart';
import 'package:dart_lodge/features/history/presentation/widgets/match_result_header_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/relative_date.dart';

/// One game of the history list: what was played and when, who won and the
/// score.
class GameSummaryCardWidget extends ConsumerWidget {
  final Game game;
  final List<Competitor> competitors;
  final VoidCallback onTap;

  const GameSummaryCardWidget({
    required this.game,
    required this.competitors,
    required this.onTap,
    super.key,
  });

  /// Relative for a week, then the date.
  static String dayLabel(BuildContext context, DateTime? date) {
    if (date == null) return '—';
    // maxDays: 8 keeps the original behaviour of showing "7 days ago" at
    // exactly a week (the player card uses the default 7).
    return relativeDayLabel(context, date, maxDays: 8) ??
        DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
            .format(date);
  }

  /// [dayLabel] with the time, to tell the games of one evening apart.
  static String dateTimeLabel(BuildContext context, DateTime? date) {
    final day = dayLabel(context, date);
    if (date == null) return day;
    final time = DateFormat(
      'HH:mm',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(date);
    return '$day, $time';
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

  /// The variant as in the game setup, or an empty string for a game without one.
  static String variantLabel(AppLocalizations l10n, GameConfig config) {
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
      // The stored value is a camelCase slug (`doublesOnly`) that must never
      // reach the UI.
      aroundTheClock: (c) => switch (c.variant) {
        'doublesOnly' => l10n.summaryDoublesOnly,
        final v => v,
      },
      orElse: () => '',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final winner = game.winnerCompetitorId;
    // The names are enough while the scores load, and if they cannot be read.
    final scoreboard = ref
        .watch(gameScoreboardProvider(game.gameId, game.gameType))
        .value;
    final ranked = GameScoreboard.rank(
      competitors,
      winnerId: winner,
      scoreboard: scoreboard,
    );
    final scores = scoreboard?.shownFor(ranked);
    // Legs between two players read as one score; points are too wide.
    final isDuel = scores != null && scoreboard!.isLegs && ranked.length == 2;
    final l10n = AppLocalizations.of(context);
    final variant = variantLabel(l10n, game.config);
    final checkouts = scoreboard?.checkouts;
    final state =
        scoreboard?.resultState(
          hasWinner: ranked.any((c) => c.competitorId == winner),
          gameType: game.gameType,
          competitorCount: ranked.length,
        ) ??
        GameResultState.none;

    return Card(
      margin: EdgeInsets.zero,
      color: Colors.transparent,
      clipBehavior: AppTheme.outlineClip(cs),
      shape: AppTheme.outlinedShapeOf(cs),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.space4,
            vertical: AppSpacing.space3,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GameCaptionRow(
                game: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: gameTypeName(game.gameType),
                        style: TextStyle(color: cs.onSurface),
                      ),
                      if (variant.isNotEmpty) TextSpan(text: ' $variant'),
                    ],
                  ),
                ),
                date: dateTimeLabel(context, game.endTime),
              ),
              const SizedBox(height: AppSpacing.space1),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: CompetitorScoreRowsWidget(
                      competitors: ranked,
                      winnerId: winner,
                      scores: isDuel ? null : scores,
                    ),
                  ),
                  if (isDuel) ...[
                    const SizedBox(width: AppSpacing.space3),
                    Text(
                      ranked.map((c) => scores[c.competitorId]).join(' – '),
                      textScaler: AppTheme.scoreNumeralTextScaler(context),
                      maxLines: 1,
                      softWrap: false,
                      style: AppTextStyles.scoreSmall.copyWith(
                        color: cs.onSurface,
                      ),
                    ),
                  ],
                ],
              ),
              if (checkouts != null)
                Text(
                  l10n.summaryCheckoutCount(checkouts),
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              if (state != GameResultState.none) ...[
                const SizedBox(height: AppSpacing.space1),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ResultStateBadge(state),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

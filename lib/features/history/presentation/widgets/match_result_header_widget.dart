import 'package:flutter/material.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/text_measurer.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/history/domain/game_scoreboard.dart';
import 'package:dart_lodge/features/history/presentation/widgets/competitor_score_rows_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// Result of a finished X01, Cricket or Count-Up game, at the top of its
/// detail: the game and its date, then the score between two players, or one
/// line per player when they are more or when their names do not fit.
class MatchResultHeaderWidget extends StatelessWidget {
  const MatchResultHeaderWidget({
    required this.game,
    required this.competitors,
    required this.gameLabel,
    required this.dateLabel,
    this.scoreboard,
    super.key,
  });

  final Game game;

  /// In display order.
  final List<Competitor> competitors;

  /// The game and its variant, e.g. "X01, 501".
  final String gameLabel;
  final String dateLabel;
  final GameScoreboard? scoreboard;

  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: AppSpacing.space4,
    vertical: AppSpacing.space3,
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final board = scoreboard;
    final scores = board?.shownFor(competitors);
    final hasWinner = competitors.any(
      (c) => c.competitorId == game.winnerCompetitorId,
    );
    final state =
        board?.resultState(
          hasWinner: hasWinner,
          gameType: game.gameType,
          competitorCount: competitors.length,
        ) ??
        GameResultState.none;

    return MergeSemantics(
      child: Container(
        decoration: AppTheme.outlinedCardDecoration(cs),
        padding: _padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GameCaptionRow(game: Text(gameLabel), date: dateLabel),
            const SizedBox(height: AppSpacing.space3),
            LayoutBuilder(
              builder: (context, constraints) {
                if (scores != null &&
                    competitors.length == 2 &&
                    _duelFits(context, constraints.maxWidth, scores)) {
                  return _duel(context, scores, hasWinner: hasWinner);
                }
                return CompetitorScoreRowsWidget(
                  competitors: competitors,
                  winnerId: game.winnerCompetitorId,
                  scores: scores,
                );
              },
            ),
            if (state != GameResultState.none) ...[
              const SizedBox(height: AppSpacing.space2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ResultStateBadge(state),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static const TextStyle _nameStyle = AppTextStyles.headlineMedium;
  static const TextStyle _scoreStyle = AppTextStyles.scoreMedium;

  String _scoreText(Map<String, int> scores) =>
      competitors.map((c) => scores[c.competitorId]).join(' – ');

  /// Both names keep one line on each side of the score.
  bool _duelFits(BuildContext context, double width, Map<String, int> scores) {
    final measure = TextMeasurer.of(context);
    final numerals = TextMeasurer(
      measure.defaultStyle,
      AppTheme.scoreNumeralTextScaler(context),
      measure.textDirection,
    );
    final l10n = AppLocalizations.of(context);
    final side =
        [
          for (final c in competitors) measure.width(c.name, _nameStyle),
          measure.width(l10n.summaryWinner, _Badge.style) + _Badge.padding * 2,
          measure.width(l10n.historyOpponent, AppTextStyles.labelSmall),
        ].reduce((a, b) => a > b ? a : b).ceilToDouble() +
        AppSpacing.space2;
    return side * 2 +
            numerals.width(_scoreText(scores), _scoreStyle).ceilToDouble() <=
        width;
  }

  Widget _duel(
    BuildContext context,
    Map<String, int> scores, {
    required bool hasWinner,
  }) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    Widget side(Competitor competitor, {required bool atEnd}) {
      final isWinner = competitor.competitorId == game.winnerCompetitorId;
      return Expanded(
        child: Column(
          crossAxisAlignment: atEnd
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              competitor.name,
              maxLines: 1,
              style: _nameStyle.copyWith(
                color: isWinner || !hasWinner
                    ? cs.onSurface
                    : cs.onSurfaceVariant,
              ),
            ),
            if (hasWinner) ...[
              const SizedBox(height: AppSpacing.space1),
              isWinner
                  ? _Badge(
                      l10n.summaryWinner,
                      winner: true,
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        l10n.historyOpponent,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
            ],
          ],
        ),
      );
    }

    return Row(
      children: [
        side(competitors.first, atEnd: false),
        Text(
          _scoreText(scores),
          textScaler: AppTheme.scoreNumeralTextScaler(context),
          maxLines: 1,
          softWrap: false,
          style: _scoreStyle.copyWith(color: cs.onSurface),
        ),
        side(competitors.last, atEnd: true),
      ],
    );
  }
}

/// First line of a finished game: what was played on the left, when on the
/// right. The date goes to its own line when they do not fit.
class GameCaptionRow extends StatelessWidget {
  const GameCaptionRow({required this.game, required this.date, super.key});

  /// Takes [AppTextStyles.labelMedium] in secondary text by default.
  final Widget game;
  final String date;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.labelMedium.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      height: 1.2,
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.space3,
      runSpacing: AppSpacing.space1,
      children: [
        DefaultTextStyle.merge(style: style, child: game),
        Text(date, style: style),
      ],
    );
  }
}

/// The badge of a game that ended without a winner. Empty for
/// [GameResultState.none].
class ResultStateBadge extends StatelessWidget {
  const ResultStateBadge(this.state, {super.key});

  final GameResultState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (state) {
      GameResultState.none => const SizedBox.shrink(),
      GameResultState.endedEarly => _Badge(l10n.summaryEndedEarly),
      GameResultState.tie => _Badge(l10n.summaryTie),
    };
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {this.winner = false});

  final String text;
  final bool winner;

  static const double padding = AppSpacing.space2;
  static final TextStyle style = AppTextStyles.labelSmall.copyWith(
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Not a Container, which would add the outline to its padding.
    return DecoratedBox(
      decoration: winner
          ? BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            )
          : AppTheme.blockDecoration(cs, radius: AppTheme.radiusSmall),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: padding, vertical: 2),
        child: Text(
          text,
          style: style.copyWith(color: winner ? cs.onPrimary : cs.onSurface),
        ),
      ),
    );
  }
}

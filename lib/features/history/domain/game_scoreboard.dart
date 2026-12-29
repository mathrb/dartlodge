import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/models/game_result.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';

/// How a finished game without a winner ended, as shown by its badge.
enum GameResultState { none, endedEarly, tie }

/// The figure that decided a finished game, for each competitor: legs won in
/// X01 and Cricket, points in Count-Up, Shanghai and the scored drills. Derived
/// from the event projections on every read, never stored.
class GameScoreboard {
  const GameScoreboard({
    required this.scores,
    required this.isLegs,
    this.endedEarly = false,
    this.soloScore,
    this.checkouts,
  });

  /// By competitor id.
  final Map<String, int> scores;

  /// Legs won, as opposed to points.
  final bool isLegs;

  /// Closed from the menu before the game was decided.
  final bool endedEarly;

  /// Points of a drill played alone. Its result names no competitor id, so
  /// they are not in [scores].
  final int? soloScore;

  /// Targets checked out in Checkout Practice.
  final int? checkouts;

  factory GameScoreboard.fromStats(GameStats stats) {
    final isCountUp = stats.gameType == GameType.countUp.name;
    return GameScoreboard(
      isLegs: !isCountUp,
      endedEarly: stats.endedEarly,
      scores: {
        for (final c in stats.byCompetitor)
          c.competitorId: ?(isCountUp ? c.finalScore : c.legsWon),
      },
    );
  }

  factory GameScoreboard.fromShanghai(ShanghaiResult result) => GameScoreboard(
    isLegs: false,
    endedEarly: result.endedEarly,
    scores: {for (final c in result.competitors) c.competitorId: c.totalScore},
  );

  /// The figure of a drill. Around the Clock is won in turns, not points, so
  /// it has none.
  static GameScoreboard fromResult(GameResult result) => switch (result) {
    ShanghaiResult() => GameScoreboard.fromShanghai(result),
    Catch40Result(:final score, :final endedEarly) ||
    Bobs27Result(
      finalScore: final score,
      :final endedEarly,
    ) => GameScoreboard(
      scores: const {},
      isLegs: false,
      soloScore: score,
      endedEarly: endedEarly,
    ),
    CheckoutPracticeResult(:final successes) => GameScoreboard(
      scores: const {},
      isLegs: false,
      checkouts: successes,
    ),
    // Played to its end, it always has a winner.
    AroundTheClockResult(:final winnerCompetitorId) => GameScoreboard(
      scores: const {},
      isLegs: false,
      endedEarly: winnerCompetitorId == null,
    ),
  };

  /// The scores to show for [competitors], by competitor id, or null when one
  /// is missing. The legs of a game played alone say nothing.
  Map<String, int>? shownFor(List<Competitor> competitors) {
    final solo = soloScore;
    if (solo != null && competitors.length == 1) {
      return {competitors.single.competitorId: solo};
    }
    final isShown =
        (!isLegs || competitors.length > 1) &&
        competitors.every((c) => scores.containsKey(c.competitorId));
    return isShown ? scores : null;
  }

  /// The badge of the game. Only Count-Up can end in a tie: the Shanghai engine
  /// always names a winner between several players.
  GameResultState resultState({
    required bool hasWinner,
    required GameType gameType,
    required int competitorCount,
  }) {
    if (hasWinner) return GameResultState.none;
    if (endedEarly) return GameResultState.endedEarly;
    return gameType == GameType.countUp && competitorCount > 1
        ? GameResultState.tie
        : GameResultState.none;
  }

  /// The winner first, then the best scores. Equal scores, or games without
  /// a scoreboard, keep the order of play.
  static List<Competitor> rank(
    List<Competitor> competitors, {
    required String? winnerId,
    GameScoreboard? scoreboard,
  }) {
    int compare((int, Competitor) a, (int, Competitor) b) {
      final aWins = a.$2.competitorId == winnerId;
      final bWins = b.$2.competitorId == winnerId;
      if (aWins != bWins) return aWins ? -1 : 1;
      final scores = scoreboard?.scores ?? const <String, int>{};
      final byScore = (scores[b.$2.competitorId] ?? 0).compareTo(
        scores[a.$2.competitorId] ?? 0,
      );
      return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
    }

    final indexed = competitors.indexed.toList()..sort(compare);
    return [for (final (_, competitor) in indexed) competitor];
  }
}

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/models/game_result.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';

/// The figure that decided a finished game, for each competitor: legs won in
/// X01 and Cricket, points in Count-Up and Shanghai. Derived from the event
/// projections on every read, never stored.
class GameScoreboard {
  const GameScoreboard({
    required this.scores,
    required this.isLegs,
    this.endedEarly = false,
  });

  /// By competitor id.
  final Map<String, int> scores;

  /// Legs won, as opposed to points.
  final bool isLegs;

  /// Closed from the menu before the game was decided.
  final bool endedEarly;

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

  /// Whether to show the scores of [competitors]. The legs of a game played
  /// alone say nothing.
  bool isShownFor(List<Competitor> competitors) =>
      (!isLegs || competitors.length > 1) &&
      competitors.every((c) => scores.containsKey(c.competitorId));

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

import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/models/game_result.dart';
import 'package:dart_lodge/features/history/domain/game_scoreboard.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';

Competitor _player(String id) => Competitor(
  competitorId: id,
  gameId: 'g1',
  type: CompetitorType.solo,
  name: id,
  players: [CompetitorPlayer(playerId: 'p-$id', rotationPosition: 0)],
);

CompetitorStats _stats(String id, {int legs = 0, int? points}) =>
    CompetitorStats(
      competitorId: id,
      competitorName: id,
      byPlayer: const [],
      threeDartAverage: 40,
      legsWon: legs,
      totalDartsThrown: 24,
      finalScore: points,
    );

List<String> _ids(List<Competitor> competitors) => [
  for (final c in competitors) c.competitorId,
];

void main() {
  final players = [_player('a'), _player('b'), _player('c')];

  group('fromStats', () {
    test('X01 counts the legs won', () {
      final board = GameScoreboard.fromStats(
        GameStats(
          gameId: 'g1',
          gameType: 'x01',
          endedEarly: true,
          byCompetitor: [_stats('a', legs: 2), _stats('b', legs: 1)],
        ),
      );
      expect(board.scores, {'a': 2, 'b': 1});
      expect(board.isLegs, isTrue);
      expect(board.endedEarly, isTrue);
    });

    test('Count-Up counts the points, and leaves out a missing score', () {
      final board = GameScoreboard.fromStats(
        GameStats(
          gameId: 'g1',
          gameType: 'countUp',
          byCompetitor: [_stats('a', legs: 1, points: 412), _stats('b')],
        ),
      );
      expect(board.scores, {'a': 412});
      expect(board.isLegs, isFalse);
      expect(board.isShownFor(players.take(2).toList()), isFalse);
    });
  });

  test('fromShanghai counts the total scores', () {
    final board = GameScoreboard.fromShanghai(
      const GameResult.shanghai(
            competitors: [
              ShanghaiCompetitorResult(
                competitorId: 'a',
                competitorName: 'a',
                totalScore: 120,
                shanghaiBonuses: 0,
                bestRound: 5,
                roundsPlayed: 7,
              ),
            ],
            winnerCompetitorId: null,
            totalRounds: 7,
          )
          as ShanghaiResult,
    );
    expect(board.scores, {'a': 120});
    expect(board.isShownFor([players.first]), isTrue);
  });

  test('the legs of a game played alone are not shown', () {
    const board = GameScoreboard(scores: {'a': 3}, isLegs: true);
    expect(board.isShownFor([players.first]), isFalse);
  });

  group('rank', () {
    test('the winner first, then the best scores', () {
      const board = GameScoreboard(
        scores: {'a': 1, 'b': 2, 'c': 3},
        isLegs: true,
      );
      expect(
        _ids(GameScoreboard.rank(players, winnerId: 'b', scoreboard: board)),
        ['b', 'c', 'a'],
      );
    });

    test('equal scores keep the order of play', () {
      const board = GameScoreboard(
        scores: {'a': 400, 'b': 412, 'c': 400},
        isLegs: false,
      );
      expect(
        _ids(GameScoreboard.rank(players, winnerId: null, scoreboard: board)),
        ['b', 'a', 'c'],
      );
    });

    test('without a scoreboard, only the winner moves', () {
      expect(_ids(GameScoreboard.rank(players, winnerId: 'c')), [
        'c',
        'a',
        'b',
      ]);
    });
  });
}

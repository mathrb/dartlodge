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
      expect(board.shownFor(players.take(2).toList()), isNull);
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
    expect(board.shownFor([players.first]), {'a': 120});
  });

  test('the legs of a game played alone are not shown', () {
    const board = GameScoreboard(scores: {'a': 3}, isLegs: true);
    expect(board.shownFor([players.first]), isNull);
  });

  group('fromResult', () {
    test('Catch 40 shows its score', () {
      final board = GameScoreboard.fromResult(
        const GameResult.catch40(
          competitorName: 'a',
          score: 6,
          targetsCleared: 2,
          endedEarly: true,
        ),
      );
      expect(board.shownFor([players.first]), {'a': 6});
      expect(board.endedEarly, isTrue);
      expect(board.checkouts, isNull);
    });

    test("Bob's 27 shows its score, negative after a bust", () {
      final board = GameScoreboard.fromResult(
        const GameResult.bobs27(
          competitorName: 'a',
          finalScore: -5,
          roundReached: 4,
          bustedToZero: true,
        ),
      );
      expect(board.shownFor([players.first]), {'a': -5});
      expect(board.endedEarly, isFalse);
    });

    test('Checkout Practice counts its checkouts instead of points', () {
      final board = GameScoreboard.fromResult(
        const GameResult.checkoutPractice(
          competitorName: 'a',
          attempts: 10,
          successes: 3,
          dartsThrown: 30,
          fromScore: 170,
        ),
      );
      expect(board.checkouts, 3);
      expect(board.shownFor([players.first]), isNull);
      expect(board.endedEarly, isFalse);
    });

    for (final winner in ['a', null]) {
      test('Around the Clock, winner $winner: no figure', () {
        final board = GameScoreboard.fromResult(
          GameResult.aroundTheClock(
            competitors: const [],
            winnerCompetitorId: winner,
            doublesOnly: false,
          ),
        );
        expect(board.shownFor([players.first]), isNull);
        expect(board.endedEarly, winner == null);
      });
    }
  });

  group('resultState', () {
    for (final (name, type, early, winner, count, expected) in const [
      ('a winner', GameType.x01, false, true, 2, GameResultState.none),
      (
        'a winner of a game ended early',
        GameType.x01,
        true,
        true,
        2,
        GameResultState.none,
      ),
      ('ended early', GameType.x01, true, false, 2, GameResultState.endedEarly),
      (
        'Count-Up ended early',
        GameType.countUp,
        true,
        false,
        2,
        GameResultState.endedEarly,
      ),
      ('Count-Up tie', GameType.countUp, false, false, 2, GameResultState.tie),
      (
        'Count-Up played alone',
        GameType.countUp,
        false,
        false,
        1,
        GameResultState.none,
      ),
      (
        'X01 without a winner',
        GameType.x01,
        false,
        false,
        2,
        GameResultState.none,
      ),
    ]) {
      test(name, () {
        final board = GameScoreboard(
          scores: const {},
          isLegs: true,
          endedEarly: early,
        );
        expect(
          board.resultState(
            hasWinner: winner,
            gameType: type,
            competitorCount: count,
          ),
          expected,
        );
      });
    }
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

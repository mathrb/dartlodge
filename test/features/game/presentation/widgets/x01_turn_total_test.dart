// x01TurnScoredZero drives the X01 turn total after a bust: the visit scored
// 0, so the status bar and the active card show 0, not the raw dart sum.
// The states come from the real engine, so the test also pins that the
// engine leaves the facts the helper reads (turnStartScore, restored score,
// turnActive false) on a bust.

import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/engines/base_game_engine.dart';
import 'package:dart_lodge/features/game/domain/engines/stateless_x01_engine.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/x01_turn_total.dart';

void main() {
  final engine = StatelessX01Engine();
  var seq = 0;

  GameEvent event(String type, Map<String, dynamic> payload) => GameEvent(
        eventId: 'e${++seq}',
        gameId: 'g1',
        eventType: type,
        localSequence: seq,
        occurredAt: DateTime(2026),
        payload: payload,
        synced: false,
        actorId: 'p1',
        source: EventSource.client,
      );

  GameState start({
    required int score,
    String inStrategy = 'straight',
    String outStrategy = 'straight',
  }) {
    final gs = GameState(
      gameId: 'g1',
      gameType: GameType.x01,
      competitors: [
        CompetitorState(
          competitorId: 'c1',
          name: 'Alice',
          playerIds: const ['p1'],
          score: score,
          startingScore: 501,
        ),
      ],
      currentTurnIndex: 0,
      dartsThrownInTurn: 0,
      isComplete: false,
      status: GameEngineStatus.inProgress,
      turnActive: false,
      legsToWin: 1,
      currentLegIndex: 0,
      inStrategy: inStrategy,
      outStrategy: outStrategy,
    );
    return engine
        .apply(gs, event('TurnStarted', {'competitor_id': 'c1'}))
        .state;
  }

  GameState throwDarts(GameState gs, List<(int, int)> darts) {
    var s = gs;
    for (final (segment, multiplier) in darts) {
      s = engine
          .apply(
            s,
            event('DartThrown', {
              'competitor_id': 'c1',
              'segment': segment,
              'multiplier': multiplier,
            }),
          )
          .state;
    }
    return s;
  }

  test('a 3-dart bust (T20 T20 T20 on 133) scored zero', () {
    final gs = throwDarts(start(score: 133), [(20, 3), (20, 3), (20, 3)]);
    expect(gs.competitors[0].score, 133);
    expect(gs.turnActive, isFalse);
    expect(x01TurnScoredZero(gs), isTrue);
  });

  test('a bust on the second dart (7 then T20 on 47) scored zero', () {
    final gs = throwDarts(start(score: 47), [(7, 1), (20, 3)]);
    expect(gs.competitors[0].dartThrows, ['7', 'T20', 'MISS']);
    expect(x01TurnScoredZero(gs), isTrue);
  });

  test('a normal finished visit did not score zero', () {
    final gs = throwDarts(start(score: 501), [(20, 3), (20, 3), (20, 3)]);
    expect(gs.competitors[0].score, 321);
    expect(gs.turnActive, isFalse);
    expect(x01TurnScoredZero(gs), isFalse);
  });

  test('a visit still in progress is never zeroed, even at a bust score', () {
    final gs = throwDarts(start(score: 133), [(20, 3)]);
    expect(gs.turnActive, isTrue);
    expect(x01TurnScoredZero(gs), isFalse);
  });

  test('a double-in visit that never got in scored zero', () {
    final gs = throwDarts(
      start(score: 501, inStrategy: 'double'),
      [(20, 3), (19, 3), (18, 1)],
    );
    expect(gs.competitors[0].score, 501);
    expect(gs.turnActive, isFalse);
    expect(x01TurnScoredZero(gs), isTrue);
  });

  test('other game types are never zeroed', () {
    final gs = throwDarts(start(score: 133), [(20, 3), (20, 3), (20, 3)]);
    expect(x01TurnScoredZero(gs.copyWith(gameType: GameType.countUp)),
        isFalse);
  });

  test('a turn with no dart yet is not zeroed', () {
    final gs = start(score: 133).copyWith(turnActive: false);
    expect(x01TurnScoredZero(gs), isFalse);
  });

  group('x01TurnTotal', () {
    test('a normal finished visit sums its darts', () {
      final gs = throwDarts(start(score: 501), [(20, 3), (20, 3), (20, 3)]);
      expect(x01TurnTotal(gs), 180);
    });

    test('mid-visit it is the running sum so far', () {
      final gs = throwDarts(start(score: 501), [(20, 3), (5, 1)]);
      expect(gs.turnActive, isTrue);
      expect(x01TurnTotal(gs), 65);
    });

    test('a bust reads 0', () {
      final gs = throwDarts(start(score: 133), [(20, 3), (20, 3), (20, 3)]);
      expect(x01TurnTotal(gs), 0);
    });

    test('double-in: darts before getting in do not count', () {
      final notIn = throwDarts(
        start(score: 501, inStrategy: 'double'),
        [(20, 1)],
      );
      expect(notIn.turnActive, isTrue);
      expect(x01TurnTotal(notIn), 0);
      final gotIn = throwDarts(notIn, [(20, 2), (20, 3)]);
      expect(x01TurnTotal(gotIn), 100);
    });

    test('before the first dart it is 0', () {
      expect(x01TurnTotal(start(score: 501)), 0);
    });
  });

  group('x01TurnBusted', () {
    test('a 3-dart bust is a bust', () {
      final gs = throwDarts(start(score: 133), [(20, 3), (20, 3), (20, 3)]);
      expect(x01TurnBusted(gs), isTrue);
    });

    test('a bust on the second dart (MISS-padded) is a bust', () {
      final gs = throwDarts(start(score: 47), [(7, 1), (20, 3)]);
      expect(x01TurnBusted(gs), isTrue);
    });

    test('a double-in visit that never got in is not a bust', () {
      final gs = throwDarts(
        start(score: 501, inStrategy: 'double'),
        [(20, 3), (19, 3), (18, 1)],
      );
      expect(x01TurnScoredZero(gs), isTrue);
      expect(x01TurnBusted(gs), isFalse);
    });

    test('a bust after getting in on a double-in visit is a bust', () {
      final gs = throwDarts(
        start(score: 41, inStrategy: 'double'),
        [(20, 2), (20, 1)],
      );
      expect(gs.competitors[0].score, 41);
      expect(x01TurnBusted(gs), isTrue);
    });

    test('three misses score 0 but are not a bust', () {
      final gs = throwDarts(start(score: 501), [(0, 1), (0, 1), (0, 1)]);
      expect(x01TurnScoredZero(gs), isTrue);
      expect(x01TurnBusted(gs), isFalse);
      expect(x01TurnTotal(gs), 0);
    });

    test('a normal or in-progress visit is not a bust', () {
      expect(
        x01TurnBusted(
          throwDarts(start(score: 501), [(20, 3), (20, 3), (20, 3)]),
        ),
        isFalse,
      );
      expect(x01TurnBusted(throwDarts(start(score: 133), [(20, 3)])), isFalse);
    });
  });
}

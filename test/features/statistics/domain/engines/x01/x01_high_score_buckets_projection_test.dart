import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/statistics/domain/engines/projection_engine.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_high_score_buckets_projection.dart';

int _seq = 0;

GameEvent _event(String type, Map<String, dynamic> payload) {
  _seq++;
  return GameEvent(
    eventId: 'evt-$_seq-$type',
    gameId: 'game-1',
    eventType: type,
    localSequence: _seq,
    occurredAt: DateTime(2024),
    payload: payload,
    synced: false,
    actorId: 'p1',
    source: EventSource.client,
  );
}

const _context = ProjectionContext(
  playerId: 'p1',
  gameType: GameType.x01,
  inStrategy: 'double',
  outStrategy: 'double',
);

void main() {
  late X01HighScoreBucketsProjection engine;

  setUp(() {
    _seq = 0;
    engine = X01HighScoreBucketsProjection()..init(_context);
  });

  /// Plays one visit for [playerId]: the darts as (segment, multiplier), then
  /// a TurnEnded carrying [turnScore] when given (omitted = legacy event).
  void visit(
    List<(int, int)> darts, {
    int? turnScore,
    String reason = 'normal',
    String playerId = 'p1',
  }) {
    for (final (seg, mult) in darts) {
      engine.apply(_event('DartThrown', {
        'player_id': playerId,
        'segment': seg,
        'multiplier': mult,
      }));
    }
    engine.apply(_event('TurnEnded', {
      'player_id': playerId,
      'reason': reason,
      if (turnScore != null) 'turn_score': turnScore,
    }));
  }

  const t20x3 = [(20, 3), (20, 3), (20, 3)];

  test('init produces zeros', () {
    expect(engine.snapshot(), {
      'sixtyPlusTurns': 0,
      'oneHundredPlusTurns': 0,
      'oneFortyPlusTurns': 0,
      'oneEightyTurns': 0,
    });
  });

  test('a scored T20 x3 visit counts one 180', () {
    visit(t20x3, turnScore: 180);
    expect(engine.snapshot()['oneEightyTurns'], 1);
  });

  test('Double-In not-in T20 x3 (turn_score 0) counts no 180', () {
    visit(t20x3, turnScore: 0);
    expect(engine.snapshot(), {
      'sixtyPlusTurns': 0,
      'oneHundredPlusTurns': 0,
      'oneFortyPlusTurns': 0,
      'oneEightyTurns': 0,
    });
  });

  test('T20 D20 D20 getting in on dart 2 (turn_score 80) lands in 60-99', () {
    visit([(20, 3), (20, 2), (20, 2)], turnScore: 80);
    final s = engine.snapshot();
    expect(s['sixtyPlusTurns'], 1);
    expect(s['oneFortyPlusTurns'], 0);
  });

  test('each band boundary', () {
    visit(const [], turnScore: 60);
    visit(const [], turnScore: 99);
    visit(const [], turnScore: 100);
    visit(const [], turnScore: 139);
    visit(const [], turnScore: 140);
    visit(const [], turnScore: 179);
    visit(const [], turnScore: 59);
    expect(engine.snapshot(), {
      'sixtyPlusTurns': 2,
      'oneHundredPlusTurns': 2,
      'oneFortyPlusTurns': 2,
      'oneEightyTurns': 0,
    });
  });

  test('legacy TurnEnded without turn_score falls back to the dart sum', () {
    visit(t20x3);
    visit([(20, 3), (20, 2), (20, 2)]);
    final s = engine.snapshot();
    expect(s['oneEightyTurns'], 1);
    expect(s['oneFortyPlusTurns'], 1);
  });

  test('a bust counts nothing, with or without turn_score', () {
    visit(t20x3, turnScore: 0, reason: 'bust');
    visit(t20x3, reason: 'bust');
    expect(engine.snapshot()['oneEightyTurns'], 0);
  });

  test("another player's visit is ignored", () {
    visit(t20x3, turnScore: 180, playerId: 'p2');
    expect(engine.snapshot()['oneEightyTurns'], 0);
  });
}

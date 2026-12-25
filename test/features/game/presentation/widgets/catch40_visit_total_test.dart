// Catch 40: a bust puts the remaining back to the full target and the visit
// goes on, so the status-bar visit total must count only the darts after the
// visit's latest bust (0 right after one), not the raw pin sum. The states
// here come from the real engine, so the helper's bust rule is checked
// against the engine's.

import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/engines/stateless_catch_40_engine.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/catch40_visit_total.dart';

final _engine = StatelessCatch40Engine();
var _seq = 0;

GameEvent _event(String type, Map<String, dynamic> payload) {
  _seq++;
  return GameEvent(
    eventId: 'e$_seq',
    gameId: 'g1',
    eventType: type,
    localSequence: _seq,
    occurredAt: DateTime.utc(2025),
    payload: payload,
    synced: false,
    actorId: 'test',
    source: EventSource.client,
  );
}

/// A fresh Catch 40 drill on target [target] with the first visit started.
GameState _start(int target) {
  final state = GameState(
    gameId: 'g1',
    gameType: GameType.catch40,
    competitors: [
      CompetitorState(
        competitorId: 'c1',
        name: 'Player 1',
        playerIds: const ['p1'],
        score: 0,
        practiceRound: target - 60,
      ),
    ],
    currentTurnIndex: 0,
    dartsThrownInTurn: 0,
    isComplete: false,
    catch40TargetRemaining: target,
  );
  return _engine.apply(state, _event('TurnStarted', {'competitor_id': 'c1'})).state;
}

/// Throws [dart] ('20', 'D1', 'T20', 'SB', 'DB', 'MISS'). After a third dart
/// that leaves the target open, ends the visit and opens the next one, as the
/// practice notifier does.
GameState _throw(GameState state, String dart) {
  final (segment, multiplier) = switch (dart) {
    'MISS' => (0, 1),
    'SB' => (25, 1),
    'DB' => (25, 2),
    _ when dart.startsWith('D') => (int.parse(dart.substring(1)), 2),
    _ when dart.startsWith('T') => (int.parse(dart.substring(1)), 3),
    _ => (int.parse(dart), 1),
  };
  return _engine
      .apply(
        state,
        _event('DartThrown', {
          'competitor_id': 'c1',
          'segment': segment,
          'multiplier': multiplier,
        }),
      )
      .state;
}

GameState _nextVisit(GameState state) {
  final ended = _engine.apply(state, _event('TurnEnded', {'competitor_id': 'c1'})).state;
  return _engine.apply(ended, _event('TurnStarted', {'competitor_id': 'c1'})).state;
}

void main() {
  test('no dart in the visit reads 0', () {
    expect(catch40VisitTotal(_start(61)), 0);
  });

  test('a visit without a bust reads its pin sum', () {
    var s = _start(61);
    s = _throw(s, 'T19');
    expect(catch40VisitTotal(s), 57);
    s = _throw(s, 'MISS');
    expect(catch40VisitTotal(s), 57);
  });

  test('a bust reads 0, then only the later darts count', () {
    // Target 62: visit 1 = 20 20 20 leaves 2.
    var s = _start(62);
    for (final d in ['20', '20', '20']) {
      s = _throw(s, d);
    }
    expect(catch40VisitTotal(s), 60);
    s = _nextVisit(s);
    expect(catch40VisitTotal(s), 0);

    // Single 2 takes it to 0 without a double: bust, remaining back to 62.
    s = _throw(s, '2');
    expect(s.catch40TargetRemaining, 62);
    expect(catch40VisitTotal(s), 0);

    s = _throw(s, '20');
    expect(s.catch40TargetRemaining, 42);
    expect(catch40VisitTotal(s), 20);

    // T20 goes below 0: bust again. The raw pin sum would be 82.
    s = _throw(s, 'T20');
    expect(s.catch40TargetRemaining, 62);
    expect(catch40VisitTotal(s), 0);
  });

  test('a first-visit bust to 1 reads 0 (target 61, T20)', () {
    var s = _start(61);
    s = _throw(s, 'T20');
    expect(s.catch40TargetRemaining, 61);
    expect(catch40VisitTotal(s), 0);
  });

  test('a checkout on a double reads the drop to 0', () {
    var s = _start(62);
    s = _throw(s, 'T20');
    s = _throw(s, 'D1');
    expect(s.catch40TargetRemaining, 0);
    expect(catch40VisitTotal(s), 62);
  });

  test('a bust in visit 1 does not leak into visit 2', () {
    // Target 61: T20 busts (1 left), 20 -> 41, 19 -> 22.
    var s = _start(61);
    for (final d in ['T20', '20', '19']) {
      s = _throw(s, d);
    }
    expect(catch40VisitTotal(s), 39);
    s = _nextVisit(s);
    s = _throw(s, '20');
    expect(s.catch40TargetRemaining, 2);
    expect(catch40VisitTotal(s), 20);
  });

  test('other game types read null (the bar keeps its pin sum)', () {
    final s = _start(61).copyWith(gameType: GameType.checkoutPractice);
    expect(catch40VisitTotal(s), isNull);
  });

  test('dart counters that do not match the throw list read null', () {
    var s = _start(61);
    s = _throw(s, 'T19');
    expect(catch40VisitTotal(s.copyWith(catch40DartsOnTarget: 0)), isNull);
    final c = s.competitors.single.copyWith(dartThrows: const []);
    expect(catch40VisitTotal(s.copyWith(competitors: [c])), isNull);
  });

  test('a dart it cannot parse reads null instead of throwing', () {
    var s = _start(61);
    s = _throw(s, 'T19');
    final c = s.competitors.single.copyWith(dartThrows: const ['S20']);
    expect(catch40VisitTotal(s.copyWith(competitors: [c])), isNull);
  });
}

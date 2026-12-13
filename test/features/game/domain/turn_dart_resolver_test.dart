import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/turn_dart_resolver.dart';
import 'package:dart_lodge/features/game/domain/usecases/game_use_case_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/features/game/domain/entities/game_event.dart';

GameEvent _dart(String id, int seq, String method, {String comp = 'c1'}) =>
    buildDartThrownEvent(
      gameId: 'g',
      dartId: id,
      competitorId: comp,
      actorId: comp,
      localSequence: seq,
      segment: 20,
      multiplier: 1,
      inputMethod: method,
    );

GameEvent _turnStarted(String id, int seq, String comp) => GameEvent(
      eventId: id,
      gameId: 'g',
      eventType: 'TurnStarted',
      localSequence: seq,
      occurredAt: DateTime(2025),
      payload: {'competitor_id': comp, 'turn_index': 0, 'leg_index': 0},
      synced: false,
      actorId: 'system',
      source: EventSource.client,
    );

GameEvent _turnEnded(String id, int seq, String comp) => GameEvent(
      eventId: id,
      gameId: 'g',
      eventType: 'TurnEnded',
      localSequence: seq,
      occurredAt: DateTime(2025),
      payload: {'competitor_id': comp},
      synced: false,
      actorId: 'system',
      source: EventSource.client,
    );

GameEvent _corrected(String id, int seq, String original,
        {List<String> superseded = const []}) =>
    buildGameEvent(
      gameId: 'g',
      eventType: 'DartCorrected',
      localSequence: seq,
      actorId: 'system',
      payload: {
        'original_event_id': original,
        'superseded_event_ids': superseded,
      },
    );

String? _resolve(List<GameEvent> events, int index,
        {String comp = 'c1', int n = 3}) =>
    resolveTurnDart(
      events: events,
      competitorId: comp,
      dartsThrownInTurn: n,
      turnDartIndex: index,
    )?.eventId;

void main() {
  group('resolveTurnDart', () {
    test('all-camera turn: cameraDartOrdinal follows throw order', () {
      final events = [
        _dart('d0', 1, 'camera'),
        _dart('d1', 2, 'camera'),
        _dart('d2', 3, 'camera'),
      ];
      for (var i = 0; i < 3; i++) {
        final r = resolveTurnDart(
            events: events,
            competitorId: 'c1',
            dartsThrownInTurn: 3,
            turnDartIndex: i);
        expect(r!.eventId, 'd$i');
        expect(r.cameraDartOrdinal, i + 1);
      }
    });

    test('#469: a manual dart between camera darts keeps camera ordinals aligned',
        () {
      // Throw order: camera(d0), manual(d1), camera(d2).
      final events = [
        _dart('d0', 1, 'camera'),
        _dart('d1', 2, 'manual'),
        _dart('d2', 3, 'camera'),
      ];

      // Dart 0 (camera) → camera ordinal 1.
      expect(
        resolveTurnDart(
                events: events,
                competitorId: 'c1',
                dartsThrownInTurn: 3,
                turnDartIndex: 0)!
            .cameraDartOrdinal,
        1,
      );

      // Dart 1 (manual) → no camera capture → null (correction must skip).
      final manual = resolveTurnDart(
          events: events,
          competitorId: 'c1',
          dartsThrownInTurn: 3,
          turnDartIndex: 1)!;
      expect(manual.eventId, 'd1');
      expect(manual.cameraDartOrdinal, isNull);

      // Dart 2 (camera) → camera ordinal 2 (NOT 3, the throw-order position).
      expect(
        resolveTurnDart(
                events: events,
                competitorId: 'c1',
                dartsThrownInTurn: 3,
                turnDartIndex: 2)!
            .cameraDartOrdinal,
        2,
      );
    });

    test('returns null when out of range', () {
      final events = [_dart('d0', 1, 'camera')];
      expect(
          resolveTurnDart(
              events: events,
              competitorId: 'c1',
              dartsThrownInTurn: 1,
              turnDartIndex: 1),
          isNull);
      expect(
          resolveTurnDart(
              events: events,
              competitorId: 'c1',
              dartsThrownInTurn: 1,
              turnDartIndex: -1),
          isNull);
    });

    test('uses only the last dartsThrownInTurn live darts (excludes corrected)',
        () {
      // A prior turn's dart (d_old) is corrected; the current turn is d0,d1.
      final events = <GameEvent>[
        _dart('d_old', 1, 'camera'),
        buildGameEvent(
          gameId: 'g',
          eventType: 'DartCorrected',
          localSequence: 2,
          actorId: 'system',
          payload: {'original_event_id': 'd_old', 'superseded_event_ids': []},
        ),
        _dart('d0', 3, 'camera'),
        _dart('d1', 4, 'camera'),
      ];
      final r = resolveTurnDart(
          events: events,
          competitorId: 'c1',
          dartsThrownInTurn: 2,
          turnDartIndex: 0);
      expect(r!.eventId, 'd0'); // d_old excluded, so turn dart 0 is d0
      expect(r.cameraDartOrdinal, 1);
    });
  });

  // A visit that busts (or checks out) in under 3 darts reports
  // dartsThrownInTurn == 3 with padded slots that are never persisted.
  group('resolveTurnDart: short visit', () {
    test('1-dart bust on the first visit: slot 0 is the bust dart', () {
      final events = [_turnStarted('t1', 1, 'c1'), _dart('b', 2, 'manual')];
      expect(_resolve(events, 0), 'b');
      expect(_resolve(events, 1), isNull);
      expect(_resolve(events, 2), isNull);
    });

    test('1-dart bust in a later visit never reaches the previous visit', () {
      final events = [
        _turnStarted('t1', 1, 'c1'),
        _dart('a1', 2, 'manual'),
        _dart('a2', 3, 'manual'),
        _dart('a3', 4, 'manual'),
        _turnEnded('e1', 5, 'c1'),
        _turnStarted('t2', 6, 'c2'),
        _dart('o1', 7, 'manual', comp: 'c2'),
        _dart('o2', 8, 'manual', comp: 'c2'),
        _dart('o3', 9, 'manual', comp: 'c2'),
        _turnEnded('e2', 10, 'c2'),
        _turnStarted('t3', 11, 'c1'),
        _dart('b', 12, 'manual'),
        _turnEnded('e3', 13, 'c1'),
      ];
      expect(_resolve(events, 0), 'b');
      expect(_resolve(events, 1), isNull);
      expect(_resolve(events, 2), isNull);
    });

    test('2-dart bust in a later visit resolves both of its darts', () {
      final events = [
        _turnStarted('t1', 1, 'c1'),
        _dart('a1', 2, 'manual'),
        _dart('a2', 3, 'manual'),
        _dart('a3', 4, 'manual'),
        _turnEnded('e1', 5, 'c1'),
        _turnStarted('t2', 6, 'c1'),
        _dart('b1', 7, 'camera'),
        _dart('b2', 8, 'camera'),
      ];
      expect(_resolve(events, 0), 'b1');
      expect(_resolve(events, 1), 'b2');
      expect(_resolve(events, 2), isNull);
      expect(
        resolveTurnDart(
                events: events,
                competitorId: 'c1',
                dartsThrownInTurn: 3,
                turnDartIndex: 1)!
            .cameraDartOrdinal,
        2,
      );
    });

    test('a cross-turn undo points back at the earlier TurnStarted', () {
      // c1 threw 3 darts, NEXT started c2, then undo removed c1's 3rd dart
      // and superseded the boundary pair.
      final events = [
        _turnStarted('t1', 1, 'c1'),
        _dart('a1', 2, 'manual'),
        _dart('a2', 3, 'manual'),
        _dart('a3', 4, 'manual'),
        _turnEnded('e1', 5, 'c1'),
        _turnStarted('t2', 6, 'c1'),
        _corrected('x1', 7, 'a3', superseded: ['e1', 't2']),
      ];
      expect(_resolve(events, 0, n: 2), 'a1');
      expect(_resolve(events, 1, n: 2), 'a2');
      expect(_resolve(events, 2, n: 2), isNull);
    });

    test('a corrected dart inside the visit resolves to its replacement', () {
      final events = [
        _turnStarted('t1', 1, 'c1'),
        _dart('a1', 2, 'manual'),
        _corrected('x1', 3, 'a1'),
        _dart('a1b', 4, 'manual'),
      ];
      expect(_resolve(events, 0, n: 1), 'a1b');
    });

    test('more darts after the TurnStarted than dartsThrownInTurn: the last n',
        () {
      final events = [
        _turnStarted('t1', 1, 'c1'),
        _dart('a1', 2, 'manual'),
        _dart('a2', 3, 'manual'),
        _dart('a3', 4, 'manual'),
      ];
      expect(_resolve(events, 0, n: 2), 'a2');
      expect(_resolve(events, 1, n: 2), 'a3');
    });

    test('liveTurnDarts falls back to the last n darts without a TurnStarted',
        () {
      final events = [
        _dart('a1', 1, 'manual'),
        _dart('a2', 2, 'manual'),
        _dart('a3', 3, 'manual'),
        _dart('b1', 4, 'manual'),
      ];
      expect(
        liveTurnDarts(events: events, competitorId: 'c1', dartsThrownInTurn: 1)
            .map((e) => e.eventId),
        ['b1'],
      );
      expect(
        liveTurnDarts(events: events, competitorId: 'c1', dartsThrownInTurn: 9)
            .length,
        4,
      );
    });
  });
}

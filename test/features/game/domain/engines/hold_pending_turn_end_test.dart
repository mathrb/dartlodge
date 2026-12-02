// `holdPendingTurnEnd` prepares the play-resume log so a reopened board
// matches the live one between a visit's last dart and NEXT.

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/engines/event_replay.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int seq;
  late List<GameEvent> events;

  setUp(() {
    seq = 0;
    events = [];
  });

  GameEvent add(String type, [Map<String, dynamic> payload = const {}]) {
    seq++;
    final e = GameEvent(
      eventId: 'e$seq',
      gameId: 'g1',
      eventType: type,
      localSequence: seq,
      occurredAt: DateTime(2024),
      payload: payload,
      synced: false,
      actorId: 'system',
      source: EventSource.client,
    );
    events.add(e);
    return e;
  }

  void visit(String competitorId) {
    add('TurnStarted', {'competitor_id': competitorId});
    for (var i = 0; i < 3; i++) {
      add('DartThrown', {
        'competitor_id': competitorId,
        'segment': 20,
        'multiplier': 1,
      });
    }
    add('TurnEnded', {'competitor_id': competitorId, 'reason': 'normal'});
  }

  List<String> ids(List<GameEvent> es) => [for (final e in es) e.eventId];

  for (final type in [GameType.x01, GameType.cricket, GameType.countUp]) {
    test('${type.name}: drops a trailing TurnEnded', () {
      visit('c1');
      final held = holdPendingTurnEnd(events, type);
      expect(held.length, events.length - 1);
      expect(held.last.eventType, 'DartThrown');
    });
  }

  test('keeps a TurnEnded followed by TurnStarted', () {
    visit('c1');
    add('TurnStarted', {'competitor_id': 'c2'});
    expect(ids(holdPendingTurnEnd(events, GameType.x01)), ids(events));
  });

  test('keeps a log that ends on a dart', () {
    visit('c1');
    add('TurnStarted', {'competitor_id': 'c2'});
    add('DartThrown', {'competitor_id': 'c2', 'segment': 20, 'multiplier': 1});
    expect(ids(holdPendingTurnEnd(events, GameType.cricket)), ids(events));
  });

  for (final type in [
    GameType.aroundTheClock,
    GameType.bobs27,
    GameType.shanghai,
    GameType.catch40,
    GameType.checkoutPractice,
  ]) {
    test('${type.name}: keeps a trailing TurnEnded', () {
      visit('c1');
      expect(ids(holdPendingTurnEnd(events, type)), ids(events));
    });
  }

  test('checks the last event after superseded events are stripped', () {
    // c1 throws a full visit; NEXT starts c2; an undo across the turn
    // boundary supersedes TurnEnded/TurnStarted and corrects c1's 3rd dart.
    // The re-thrown 3rd dart ends the visit with a new TurnEnded.
    visit('c1');
    final staleTurnEnded = events.last;
    final staleTurnStarted = add('TurnStarted', {'competitor_id': 'c2'});
    final corrected = events[3];
    add('DartCorrected', {
      'original_event_id': corrected.eventId,
      'superseded_event_ids': [staleTurnEnded.eventId, staleTurnStarted.eventId],
    });
    add('DartThrown', {'competitor_id': 'c1', 'segment': 19, 'multiplier': 1});
    final freshTurnEnded =
        add('TurnEnded', {'competitor_id': 'c1', 'reason': 'normal'});

    final held = holdPendingTurnEnd(events, GameType.x01);
    expect(held.map((e) => e.eventId), isNot(contains(freshTurnEnded.eventId)));
    expect(held.map((e) => e.eventId), isNot(contains(corrected.eventId)));
    expect(held.map((e) => e.eventId),
        isNot(contains(staleTurnStarted.eventId)));
    expect(held.last.eventType, 'DartThrown');
  });

  test('a superseded trailing TurnEnded is not mistaken for a pending one',
      () {
    // Undo of the 3rd dart: the TurnEnded it closed is superseded, so the
    // stripped stream ends on a DartCorrected and nothing is held.
    visit('c1');
    final turnEnded = events.last;
    add('DartCorrected', {
      'original_event_id': events[3].eventId,
      'superseded_event_ids': [turnEnded.eventId],
    });
    final held = holdPendingTurnEnd(events, GameType.x01);
    expect(held.last.eventType, 'DartCorrected');
    expect(held.map((e) => e.eventId), isNot(contains(turnEnded.eventId)));
  });

  test('an empty log stays empty', () {
    expect(holdPendingTurnEnd(const [], GameType.x01), isEmpty);
  });
}

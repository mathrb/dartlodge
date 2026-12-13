import 'package:dart_lodge/features/game/domain/engines/event_replay.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';

/// A resolved current-turn dart: its `DartThrown` [eventId], plus the
/// [cameraDartOrdinal] the auto-scorer keys its training captures on.
typedef TurnDartRef = ({String eventId, int? cameraDartOrdinal});

/// The live `DartThrown` events of [competitorId]'s current visit, in throw
/// order.
///
/// The visit is read from the log, not from the state's dart count: it is the
/// competitor's live darts after its latest live `TurnStarted`. Superseded and
/// corrected events are removed first through [stripSupersededEvents], so a
/// cross-turn undo (which supersedes the `TurnEnded` / `TurnStarted` pair)
/// points back at the right `TurnStarted`.
///
/// This matters for a visit that ends in fewer than 3 darts (an X01 bust or a
/// Checkout Practice bust or checkout): the engines then report
/// `dartsThrownInTurn == 3` and pad the visit's slots, but the padding is never
/// persisted as `DartThrown` events. Counting back 3 live darts would reach
/// into the previous visit.
///
/// The result is capped to the last [dartsThrownInTurn] darts. Fallback: when
/// the competitor has no live `TurnStarted` at all, the visit is the
/// competitor's last [dartsThrownInTurn] live darts (or all of them if there
/// are fewer).
List<GameEvent> liveTurnDarts({
  required List<GameEvent> events,
  required String competitorId,
  required int dartsThrownInTurn,
}) {
  final live = stripSupersededEvents(events);
  var start = -1;
  for (var i = live.length - 1; i >= 0; i--) {
    final e = live[i];
    if (e.eventType == 'TurnStarted' &&
        e.payload['competitor_id'] == competitorId) {
      start = i;
      break;
    }
  }
  final darts = [
    for (var i = start + 1; i < live.length; i++)
      if (live[i].eventType == 'DartThrown' &&
          live[i].payload['competitor_id'] == competitorId)
        live[i],
  ];
  // A visit holds at most [dartsThrownInTurn] darts; if the log ever shows
  // more after the TurnStarted, the visit is the most recent ones.
  final n = dartsThrownInTurn.clamp(0, darts.length);
  if (start >= 0 && darts.length <= dartsThrownInTurn) return darts;
  return darts.sublist(darts.length - n);
}

/// Resolve the live `DartThrown` event for dart [turnDartIndex] (0-based, throw
/// order) of [competitorId]'s current visit (see [liveTurnDarts]). Returns null
/// when the index is negative, at or beyond [dartsThrownInTurn], or at or
/// beyond the visit's real dart count — a padded slot after a short bust or
/// checkout holds no recorded dart, so there is nothing to correct.
///
/// [TurnDartRef.cameraDartOrdinal] is the **1-based position of this dart among
/// the turn's camera-sourced darts** (`input_method == 'camera'`), counting up
/// to and including it — which is the ordinal the auto-scorer numbers its
/// per-dart capture handles by (only camera-emitted darts advance that count).
/// It is **null when the dart is manual**: a manually-entered dart has no camera
/// capture, so a correction must not touch any capture (#469). Counting by
/// throw-order position instead — which includes manual darts — is exactly the
/// bug this resolves: after a manual insertion the two numbering schemes diverge.
TurnDartRef? resolveTurnDart({
  required List<GameEvent> events,
  required String competitorId,
  required int dartsThrownInTurn,
  required int turnDartIndex,
}) {
  if (turnDartIndex < 0 || turnDartIndex >= dartsThrownInTurn) return null;

  final turnDarts = liveTurnDarts(
    events: events,
    competitorId: competitorId,
    dartsThrownInTurn: dartsThrownInTurn,
  );
  if (turnDartIndex >= turnDarts.length) return null;

  final dart = turnDarts[turnDartIndex];
  int? cameraDartOrdinal;
  if (dart.payload['input_method'] == 'camera') {
    var count = 0;
    for (var i = 0; i <= turnDartIndex; i++) {
      if (turnDarts[i].payload['input_method'] == 'camera') count++;
    }
    cameraDartOrdinal = count;
  }
  return (eventId: dart.eventId, cameraDartOrdinal: cameraDartOrdinal);
}

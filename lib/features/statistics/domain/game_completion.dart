import 'package:dart_lodge/features/game/domain/engines/event_replay.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';

/// How a game ended, read from its event stream.
///
/// [winnerCompetitorId] is the `winner_competitor_id` of the game's
/// `GameCompleted` event, or null when there is none (the game is still
/// running, was ended early, or ended in a tie).
///
/// [endedEarly] is true when the game was stopped with End Game before the
/// match was decided. A natural end always appends `LegCompleted` and then
/// `GameCompleted` in the same batch (X01, Cricket and Count-Up, including a
/// Count-Up tie). End Game appends a lone `GameCompleted` after the last
/// dart or turn event, and a leg that does not end the match is followed by
/// a `TurnStarted`. So the game ended early exactly when the event right
/// before `GameCompleted` is not a `LegCompleted`. Superseded (undone)
/// events are removed first.
({String? winnerCompetitorId, bool endedEarly}) gameCompletionFromEvents(
    List<GameEvent> events) {
  final live = stripSupersededEvents(events);
  final completedAt = live.lastIndexWhere((e) => e.eventType == 'GameCompleted');
  if (completedAt < 0) return (winnerCompetitorId: null, endedEarly: false);
  final winner = live[completedAt].payload['winner_competitor_id'] as String?;
  final afterLeg =
      completedAt > 0 && live[completedAt - 1].eventType == 'LegCompleted';
  return (winnerCompetitorId: winner, endedEarly: !afterLeg);
}

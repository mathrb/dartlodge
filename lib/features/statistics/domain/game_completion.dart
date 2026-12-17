import 'package:dart_lodge/features/game/domain/entities/game_event.dart';

/// How a game ended, read from its event stream.
///
/// [events] must already have superseded (undone) events removed, as
/// `PlayerStatsAssembler.gameStatsFromEvents` does before calling this.
///
/// [winnerCompetitorId] is the winner of the game's `GameCompleted` event
/// (`winner_competitor_id`, or the legacy `winner_id` key), or null when
/// there is none (the game is still running, was ended early, or ended in a
/// tie).
///
/// [endedEarly] is true when the game was stopped with End Game before the
/// match was decided. A natural end always appends `LegCompleted` and then
/// `GameCompleted` in the same batch (X01, Cricket and Count-Up, including a
/// Count-Up tie). End Game appends a lone `GameCompleted` after the last
/// dart or turn event, and a leg that does not end the match is followed by
/// a `TurnStarted`. So the game ended early exactly when the event right
/// before `GameCompleted` is not a `LegCompleted`.
({String? winnerCompetitorId, bool endedEarly}) gameCompletionFromEvents(
    List<GameEvent> events) {
  final completedAt =
      events.lastIndexWhere((e) => e.eventType == 'GameCompleted');
  if (completedAt < 0) return (winnerCompetitorId: null, endedEarly: false);
  final payload = events[completedAt].payload;
  final winner = (payload['winner_competitor_id'] ?? payload['winner_id'])
      as String?;
  if (winner != null) return (winnerCompetitorId: winner, endedEarly: false);
  final afterLeg =
      completedAt > 0 && events[completedAt - 1].eventType == 'LegCompleted';
  return (winnerCompetitorId: null, endedEarly: !afterLeg);
}

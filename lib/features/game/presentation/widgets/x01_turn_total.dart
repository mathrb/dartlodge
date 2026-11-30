import '../../../../core/utils/constants.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/game_state.dart';

/// Whether the active X01 competitor's finished visit scored 0 although its
/// darts may add up to more — a bust, whose score the engine restores to the
/// turn start (x01.transitions.md Table F), or a visit that never got in.
///
/// The board shows a visit's turn total as the pin sum of its darts, which is
/// what comes off the remaining in a normal visit; for such a visit that sum
/// is not what it scored, so the turn total reads 0 instead (`turn_score` of
/// its `TurnEnded`). Derived from the game state alone, so it holds from the
/// busting dart until NEXT and survives undo, correction and resume — unlike
/// `ActiveGameState.showBust`, which only drives the 2 s bust banner.
bool x01TurnScoredZero(GameState gs) {
  if (gs.gameType != GameType.x01) return false;
  if (gs.turnActive || gs.isComplete || gs.dartsThrownInTurn == 0) {
    return false;
  }
  if (gs.currentTurnIndex >= gs.competitors.length) return false;
  final cs = gs.competitors[gs.currentTurnIndex];
  final start = cs.turnStartScore;
  return start != null && cs.score == start;
}

/// The darts of the active competitor's current (or just finished) visit,
/// MISS padding included.
List<String> x01CurrentTurnDarts(GameState gs) {
  final n = gs.dartsThrownInTurn;
  if (n == 0 || gs.currentTurnIndex >= gs.competitors.length) return const [];
  final darts = gs.competitors[gs.currentTurnIndex].dartThrows;
  return darts.length < n ? darts : darts.sublist(darts.length - n);
}

/// The pin sum of the active competitor's current visit (MISS padding
/// scores 0), whatever the visit actually scored.
int turnPinSum(GameState gs) =>
    x01CurrentTurnDarts(gs)
        .map((s) => Segment.parse(s).scoreValue)
        .fold(0, (a, b) => a + b);

/// What the active X01 visit has scored so far: the drop from the visit's
/// start score. So a bust reads 0 (the engine restores the start score), and
/// darts thrown before a double-in or master-in player got in do not count.
int x01TurnTotal(GameState gs) {
  if (gs.dartsThrownInTurn == 0 ||
      gs.currentTurnIndex >= gs.competitors.length) {
    return 0;
  }
  final competitor = gs.competitors[gs.currentTurnIndex];
  final start = competitor.turnStartScore;
  if (start == null) return turnPinSum(gs);
  final scored = start - competitor.score;
  return scored < 0 ? 0 : scored;
}

/// Whether the active X01 visit busted (x01.transitions.md Table F): it scored
/// 0 although its darts score, and the player was in. A double-in or
/// master-in visit that never got in also scores 0, but it is not a bust, and
/// neither is a visit of three misses.
bool x01TurnBusted(GameState gs) {
  if (!x01TurnScoredZero(gs)) return false;
  final competitor = gs.competitors[gs.currentTurnIndex];
  final wasIn = gs.inStrategy == 'straight' || competitor.isIn;
  return wasIn && turnPinSum(gs) > 0;
}

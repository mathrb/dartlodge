import '../../../../core/utils/constants.dart';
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

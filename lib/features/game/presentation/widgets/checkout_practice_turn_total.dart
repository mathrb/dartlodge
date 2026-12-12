import '../../../../core/utils/constants.dart';
import '../../domain/models/game_state.dart';

/// Whether the active Checkout Practice visit has scored nothing so far: the
/// score still equals the visit's start score.
///
/// After a bust the engine restores the score to `turnStartScore` and pads
/// the visit to 3 darts, so the darts' pin sum is not what the visit scored;
/// the status-bar turn total must read 0 instead (#604). A visit of misses
/// also reads 0, which is its pin sum anyway. A checkout drops the score to
/// 0, so it never matches.
///
/// Derived from the game state alone, so it holds from the busting dart until
/// NEXT ROUND and survives correction and resume — unlike
/// `ActivePracticeState.showBust`, which only drives the BUST snackbar.
bool checkoutPracticeTurnScoredZero(GameState gs) {
  if (gs.gameType != GameType.checkoutPractice) return false;
  if (gs.isComplete || gs.dartsThrownInTurn == 0) return false;
  if (gs.currentTurnIndex >= gs.competitors.length) return false;
  final competitor = gs.competitors[gs.currentTurnIndex];
  final start = competitor.turnStartScore;
  return start != null && competitor.score == start;
}

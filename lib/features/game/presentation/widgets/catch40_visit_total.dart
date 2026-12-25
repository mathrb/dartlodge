import '../../../../core/utils/constants.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/game_state.dart';

/// What the active Catch 40 visit has taken off the remaining so far.
///
/// A Catch 40 bust puts the remaining back to the full target and the visit
/// goes on, so the darts' pin sum is not what the visit scored. The visit
/// total counts only the darts thrown after the visit's latest bust, which is
/// exactly how far the remaining has dropped since it was last reset (or
/// since the visit started). A visit whose last dart busted reads 0.
///
/// Derived by replaying the darts on the current target from the game state
/// alone, so it holds from the busting dart until NEXT TARGET and survives
/// correction and resume, unlike `ActivePracticeState.showBust`, which only
/// drives the BUST snackbar.
int catch40VisitTotal(GameState gs) {
  if (gs.gameType != GameType.catch40) return 0;
  if (gs.dartsThrownInTurn == 0 ||
      gs.currentTurnIndex >= gs.competitors.length) {
    return 0;
  }
  final competitor = gs.competitors[gs.currentTurnIndex];
  final throws = competitor.dartThrows;
  final onTarget = gs.catch40DartsOnTarget;
  final inVisit = gs.dartsThrownInTurn;
  if (onTarget < inVisit || throws.length < onTarget) return 0;

  // Same rules as StatelessCatch40Engine: a dart busts when it would leave
  // the remaining below 0, at exactly 1, or at 0 without a double.
  final target = 60 + competitor.practiceRound;
  final darts = throws.sublist(throws.length - onTarget);
  final visitStart = onTarget - inVisit;
  var remaining = target;
  var visitTotal = 0;
  for (var i = 0; i < darts.length; i++) {
    final segment = Segment.parse(darts[i]);
    final value = segment.scoreValue;
    final next = remaining - value;
    final bust =
        next < 0 || next == 1 || (next == 0 && segment.multiplier != 2);
    remaining = bust ? target : next;
    if (i < visitStart) continue;
    visitTotal = bust ? 0 : visitTotal + value;
  }
  return visitTotal;
}

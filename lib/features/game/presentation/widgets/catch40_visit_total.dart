import '../../../../core/utils/constants.dart';
import '../../domain/engines/stateless_catch_40_engine.dart';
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
/// alone, with the engine's own bust rule ([catch40DartBusts]), so it holds
/// from the busting dart until NEXT TARGET and survives correction and
/// resume, unlike `ActivePracticeState.showBust`, which only drives the
/// BUST caption.
///
/// Returns null when it cannot tell (not Catch 40, dart counters that do not
/// match the throw list, or a dart it cannot parse), so the status bar falls
/// back to the plain pin sum.
int? catch40VisitTotal(GameState gs) {
  if (gs.gameType != GameType.catch40) return null;
  if (gs.dartsThrownInTurn == 0) return 0;
  if (gs.currentTurnIndex >= gs.competitors.length) return null;
  final competitor = gs.competitors[gs.currentTurnIndex];
  final throws = competitor.dartThrows;
  final onTarget = gs.catch40DartsOnTarget;
  final inVisit = gs.dartsThrownInTurn;
  if (onTarget < inVisit || throws.length < onTarget) return null;

  final target = catch40TargetFor(competitor.practiceRound);
  final darts = throws.sublist(throws.length - onTarget);
  final visitStart = onTarget - inVisit;
  var remaining = target;
  var visitTotal = 0;
  for (var i = 0; i < darts.length; i++) {
    final Segment segment;
    try {
      segment = Segment.parse(darts[i]);
    } on FormatException {
      return null;
    }
    final value = segment.scoreValue;
    final bust =
        catch40DartBusts(remaining, value, isDouble: segment.multiplier == 2);
    remaining = bust ? target : remaining - value;
    if (i < visitStart) continue;
    visitTotal = bust ? 0 : visitTotal + value;
  }
  return visitTotal;
}

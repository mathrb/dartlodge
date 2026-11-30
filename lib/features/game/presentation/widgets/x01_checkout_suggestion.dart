import '../../../../core/utils/checkout_table.dart';

/// The checkout route to show for [score] under [outStrategy], or null when
/// there is none to show: the score is out of checkout range, or the route
/// needs more darts than are left in this visit (a 3-dart route is misleading
/// on the 3rd dart of a visit, #367).
String? reachableCheckoutSuggestion(
  int score,
  String outStrategy,
  int dartsThrownInTurn,
) {
  final inRange =
      score >= minCheckoutScore(outStrategy) &&
      score <= maxCheckoutScore(outStrategy);
  if (!inRange) return null;
  final route = checkoutSuggestionForStrategy(score, outStrategy);
  if (route == null) return null;
  final remainingDarts = 3 - dartsThrownInTurn;
  return dartsRequiredForCheckout(route) <= remainingDarts ? route : null;
}

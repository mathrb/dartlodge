import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/features/game/presentation/widgets/x01_checkout_suggestion.dart';

void main() {
  group('reachableCheckoutSuggestion', () {
    test('3-dart route is shown only at the start of a visit', () {
      expect(reachableCheckoutSuggestion(139, 'double', 0), 'T20 · T13 · D20');
      expect(reachableCheckoutSuggestion(139, 'double', 1), isNull);
      expect(reachableCheckoutSuggestion(139, 'double', 2), isNull);
    });

    test('2-dart route is shown with 2 or 3 darts left', () {
      expect(reachableCheckoutSuggestion(100, 'double', 0), 'T20 · D20');
      expect(reachableCheckoutSuggestion(100, 'double', 1), 'T20 · D20');
      expect(reachableCheckoutSuggestion(100, 'double', 2), isNull);
    });

    test('1-dart route is shown on any dart of the visit', () {
      for (final thrown in [0, 1, 2]) {
        expect(reachableCheckoutSuggestion(40, 'double', thrown), 'D20');
      }
    });

    test('out of range scores have no route', () {
      expect(reachableCheckoutSuggestion(171, 'double', 0), isNull);
      expect(reachableCheckoutSuggestion(1, 'double', 0), isNull);
      expect(
        reachableCheckoutSuggestion(180, 'straight', 0),
        'T20 · T20 · T20',
      );
      expect(reachableCheckoutSuggestion(181, 'straight', 0), isNull);
    });
  });
}

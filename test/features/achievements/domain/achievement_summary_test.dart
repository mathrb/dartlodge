import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_summary.dart';
import 'package:dart_lodge/features/achievements/domain/achievements_registry.dart';

void main() {
  group('AchievementSummary.fromUnlocked', () {
    test('nothing unlocked: 0 of the whole catalogue, no latest', () {
      final s = AchievementSummary.fromUnlocked(const {});
      expect(s.unlocked, 0);
      expect(s.total, kAchievements.length);
      expect(s.latest, isNull);
    });

    test('counts the unlocked ids and picks the most recent as latest', () {
      final s = AchievementSummary.fromUnlocked({
        'first_180': DateTime(2026, 1, 1),
        'first_win': DateTime(2026, 3, 1),
        'nine_darter': DateTime(2026, 2, 1),
      });
      expect(s.unlocked, 3);
      expect(s.total, kAchievements.length);
      expect(s.latest?.id, 'first_win');
    });

    test('an id no longer in the catalogue is not counted', () {
      final s = AchievementSummary.fromUnlocked({
        'first_180': DateTime(2026, 1, 1),
        'retired_achievement': DateTime(2026, 5, 1),
      });
      expect(s.unlocked, 1);
      expect(s.latest?.id, 'first_180');
    });

    test('unlocks at the same instant resolve to the earlier catalogue entry',
        () {
      final at = DateTime(2026, 4, 1, 20, 30);
      final s = AchievementSummary.fromUnlocked({
        'nine_darter': at,
        'first_180': at,
        'first_win': at,
      });
      expect(s.unlocked, 3);
      expect(s.latest?.id, 'first_180'); // first in kAchievements
    });
  });
}

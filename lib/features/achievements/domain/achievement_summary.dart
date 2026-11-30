import 'package:dart_lodge/features/achievements/domain/achievement.dart';
import 'package:dart_lodge/features/achievements/domain/achievements_registry.dart';

/// How far a player is through the catalogue: `unlocked / total`, plus the most
/// recently unlocked achievement. Backs the Statistics entry row and the
/// Achievements page header. Pure domain.
class AchievementSummary {
  const AchievementSummary({
    required this.unlocked,
    required this.total,
    this.latest,
  });

  /// Builds the summary from the id → `unlockedAt` map the repository streams.
  ///
  /// Only ids still in [catalogue] count, so a stored unlock whose achievement
  /// was later removed never makes the count exceed the total. Ties on the
  /// unlock time (one game can unlock several at once) resolve to the earlier
  /// catalogue entry, so the result is stable.
  factory AchievementSummary.fromUnlocked(
    Map<String, DateTime> unlockedAt, {
    List<Achievement> catalogue = kAchievements,
  }) {
    var count = 0;
    Achievement? latest;
    DateTime? latestAt;
    for (final a in catalogue) {
      final at = unlockedAt[a.id];
      if (at == null) continue;
      count++;
      if (latestAt == null || at.isAfter(latestAt)) {
        latest = a;
        latestAt = at;
      }
    }
    return AchievementSummary(
      unlocked: count,
      total: catalogue.length,
      latest: latest,
    );
  }

  final int unlocked;
  final int total;

  /// The most recently unlocked achievement, or null when none is unlocked.
  final Achievement? latest;
}

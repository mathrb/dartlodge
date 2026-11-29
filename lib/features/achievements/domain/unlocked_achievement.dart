import 'package:dart_lodge/features/achievements/domain/achievement.dart';

/// One newly-unlocked achievement emitted by the `AchievementWatcher` (#525),
/// consumed by the notification host (SI-6). Pure value object.
class UnlockedAchievement {
  const UnlockedAchievement({
    required this.achievement,
    required this.playerId,
    required this.playerName,
    this.gameId,
  });

  final Achievement achievement;
  final String playerId;

  /// Display name of the player, taken from the game's competitor, so the
  /// toast can say whose achievement it is without another lookup.
  final String playerName;

  /// The game whose completion triggered the unlock (nullable).
  final String? gameId;
}

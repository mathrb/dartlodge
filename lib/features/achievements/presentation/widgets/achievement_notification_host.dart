import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dart_lodge/core/sound/sound_cue.dart';
import 'package:dart_lodge/core/sound/sound_port_provider.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/features/achievements/domain/unlocked_achievement.dart';
import 'package:dart_lodge/features/achievements/presentation/achievement_l10n.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/achievement_watcher_provider.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// Opens a player's achievements page. Supplied by the composition root
/// (`app.dart`), which owns the router: the host sits above the router's
/// navigator, so it cannot navigate through its own context.
typedef ViewAchievementsCallback = void Function(String playerId);

/// Global, always-mounted notification host (#521/#527): listens to the
/// [achievementWatcherProvider] and, per game completion, plays the unlock sound
/// once and shows one self-dismissing snackbar per player who unlocked
/// something, naming the player and every achievement they unlocked, with a
/// "View" action that opens that player's achievements page.
/// `ScaffoldMessenger` queues the snackbars natively (one at a time, no
/// stacking).
///
/// Mounted via `MaterialApp.router`'s `builder` so it sits below the app's
/// `Localizations` + `ScaffoldMessenger`. Listening here also activates the
/// keepAlive watcher for the app lifetime (no separate activation needed). The
/// snackbars are shown through the app-level [messengerKey] so they survive
/// route changes.
class AchievementNotificationHost extends ConsumerWidget {
  const AchievementNotificationHost({
    super.key,
    required this.messengerKey,
    required this.child,
    this.onViewAchievements,
  });

  final GlobalKey<ScaffoldMessengerState> messengerKey;
  final Widget child;

  /// When null, the toasts carry no action.
  final ViewAchievementsCallback? onViewAchievements;

  /// How long a toast stays up. A SnackBar with an action persists by default
  /// (Material 3), so the toasts set `persist: false` to keep auto-dismissing.
  static const toastDuration = Duration(seconds: 4);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Read l10n synchronously in build (context is valid here) and capture it —
    // the ref.listen callback fires async, where `context` may be deactivated.
    // A locale change rebuilds this host, refreshing the captured l10n.
    final l10n = AppLocalizations.of(context);
    ref.listen(achievementWatcherProvider, (prev, next) {
      final unlocks = next.value;
      if (next is! AsyncData || unlocks == null || unlocks.isEmpty) return;

      final messenger = messengerKey.currentState;
      if (messenger == null) return;

      // Once per batch — a catch-up completion can unlock several at once.
      ref.read(soundPortProvider).play(SoundCue.achievementUnlock);

      // One toast per player, in the order the watcher emitted them.
      final byPlayer = <String, List<UnlockedAchievement>>{};
      for (final u in unlocks) {
        byPlayer.putIfAbsent(u.playerId, () => []).add(u);
      }
      final onView = onViewAchievements;
      for (final MapEntry(key: playerId, value: list) in byPlayer.entries) {
        messenger.showSnackBar(SnackBar(
          duration: toastDuration,
          persist: false,
          content: Row(
            children: [
              Icon(
                Icons.emoji_events_outlined,
                color: Theme.of(messenger.context).colorScheme.surface,
              ),
              const SizedBox(width: AppSpacing.space3),
              Expanded(child: Text(toastText(l10n, list))),
            ],
          ),
          action: onView == null
              ? null
              : SnackBarAction(
                  label: l10n.achievementToastView,
                  onPressed: () => onView(playerId),
                ),
        ));
      }
    });
    return child;
  }

  /// The toast line for one player's unlocks from the same batch.
  @visibleForTesting
  static String toastText(
      AppLocalizations l10n, List<UnlockedAchievement> unlocks) {
    final player = unlocks.first.playerName;
    if (unlocks.length == 1) {
      return l10n.achievementUnlockedToast(
          player, achievementTitle(l10n, unlocks.first.achievement));
    }
    return l10n.achievementUnlockedToastMany(
      player,
      StatFormatter.fmtInt(unlocks.length),
      unlocks.map((u) => achievementTitle(l10n, u.achievement)).join(', '),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_summary.dart';
import 'package:dart_lodge/features/achievements/presentation/achievement_l10n.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/unlocked_achievements_provider.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// The achievements row on a player's Statistics page: "Achievements",
/// "3 / 15 unlocked · Latest: First Win" and a chevron. Tapping it pushes the
/// player's achievements page. Wired into the statistics feature through the
/// `playerAchievementsEntryBuilder` core seam (`main.dart`).
///
/// The row is always shown: before the unlocked map loads, and if it fails, it
/// reads as 0 unlocked, so the way in never disappears.
class AchievementsEntryWidget extends ConsumerWidget {
  const AchievementsEntryWidget({super.key, required this.playerId});

  final String playerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    final unlocked =
        ref.watch(unlockedAchievementsProvider(playerId)).value ?? const {};
    final summary = AchievementSummary.fromUnlocked(unlocked);
    final latest = summary.latest;

    final count = l10n.achievementsEntrySummary(
      StatFormatter.fmtInt(summary.unlocked),
      StatFormatter.fmtInt(summary.total),
    );
    final subtitle = latest == null
        ? count
        : '$count · ${l10n.achievementsEntryLatest(achievementTitle(l10n, latest))}';

    // One announced button ("Achievements, 3 / 15 unlocked …").
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: _row(context, cs, tt, l10n, summary.unlocked > 0, subtitle),
      ),
    );
  }

  Widget _row(BuildContext context, ColorScheme cs, TextTheme tt,
      AppLocalizations l10n, bool anyUnlocked, String subtitle) {
    return Material(
      color: cs.surfaceContainer,
      borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(GameRoutes.achievements(playerId)),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.space3,
            vertical: AppSpacing.space2,
          ),
          child: Row(
            children: [
              Icon(
                anyUnlocked ? Icons.emoji_events : Icons.emoji_events_outlined,
                color: anyUnlocked
                    ? AppTheme.award(context)
                    : cs.onSurfaceVariant,
                size: 24,
              ),
              const SizedBox(width: AppSpacing.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.achievementsPageTitle,
                      style: tt.labelLarge?.copyWith(color: cs.onSurface),
                    ),
                    Text(
                      subtitle,
                      style:
                          tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

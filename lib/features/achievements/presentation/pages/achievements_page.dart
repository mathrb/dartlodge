import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/core/widgets/app_header.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_evaluator.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_status.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_summary.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/achievement_metrics_provider.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/unlocked_achievements_provider.dart';
import 'package:dart_lodge/features/achievements/presentation/widgets/achievement_card.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// List of the player's achievements (#526): unlocked (trophy + date) first,
/// then locked by proximity to threshold. Watches the metric bundle (drives the
/// list) + the reactive unlocked-dates map (lights up unlock state).
class AchievementsPage extends ConsumerWidget {
  const AchievementsPage({super.key, required this.playerId});

  final String playerId;

  static const _evaluator = AchievementEvaluator();

  /// Width cap of the card list on tablets and desktop.
  static const double _maxContentWidth = 640;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    final metricsAsync = ref.watch(achievementMetricsProvider(playerId));
    final unlockedAsync = ref.watch(unlockedAchievementsProvider(playerId));
    // The count reads 0 until the unlocked map loads, like the list below.
    final playerName = ref.watch(playerProvider(playerId)).value?.name;
    final summary =
        AchievementSummary.fromUnlocked(unlockedAsync.value ?? const {});

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
              child: AppHeader(
                showBack: true,
                title: l10n.achievementsPageTitle,
                onBack: () =>
                    popOrGo(context, GameRoutes.playerStats(playerId)),
              ),
            ),
            _content(
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.space4,
                  0,
                  AppSpacing.space4,
                  AppSpacing.space2,
                ),
                child: _PlayerSummary(
                  name: playerName,
                  count: l10n.achievementsEntrySummary(
                    StatFormatter.fmtInt(summary.unlocked),
                    StatFormatter.fmtInt(summary.total),
                  ),
                ),
              ),
            ),
            Expanded(
              child: metricsAsync.when(
                loading: () => const LoadingSpinnerWidget(height: 80),
                error: (e, _) => ErrorRetryWidget(
                  message: l10n.achievementsLoadFailed(e.toString()),
                  onRetry: () =>
                      ref.invalidate(achievementMetricsProvider(playerId)),
                ),
                data: (metrics) {
                  // The unlocked-dates stream is secondary: while it loads, show
                  // the grid with everything locked; it lights up on first emit.
                  final unlocked = unlockedAsync.value ?? const {};
                  final ordered = _sorted(
                    _evaluator.evaluateAll(metrics),
                    unlocked,
                  );
                  // One full-width card per row: each card is as tall as
                  // its content, so descriptions and dates wrap at any text
                  // scale (a fixed-ratio grid cut them, #526 follow-up).
                  // Capped width keeps lines readable on wide screens.
                  return _content(
                    ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.space4,
                        AppSpacing.space1,
                        AppSpacing.space4,
                        AppSpacing.space4,
                      ),
                      itemCount: ordered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final s = ordered[i];
                        return AchievementCard(
                          status: s,
                          unlockedAt: unlocked[s.achievement.id],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _content(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxContentWidth),
      child: child,
    ),
  );

  /// Unlocked first (most recent first), then locked by progress descending
  /// (closest to threshold first); ties keep registry order (stable sort).
  List<AchievementStatus> _sorted(
    List<AchievementStatus> statuses,
    Map<String, DateTime> unlocked,
  ) {
    final unlockedList = <AchievementStatus>[];
    final lockedList = <AchievementStatus>[];
    for (final s in statuses) {
      (unlocked.containsKey(s.achievement.id) ? unlockedList : lockedList)
          .add(s);
    }
    unlockedList.sort((a, b) => unlocked[b.achievement.id]!
        .compareTo(unlocked[a.achievement.id]!));
    lockedList.sort((a, b) => b.progress.compareTo(a.progress));
    return [...unlockedList, ...lockedList];
  }
}

/// Whose achievements these are, and how many are unlocked. The count goes
/// below a name that leaves it no room.
class _PlayerSummary extends StatelessWidget {
  const _PlayerSummary({required this.name, required this.count});

  /// Null until the player loads, or when it does not exist.
  final String? name;
  final String count;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: AppSpacing.space3,
        runSpacing: AppSpacing.space1,
        children: [
          if (name != null)
            Text(
              name!,
              style: AppTextStyles.headlineMedium.copyWith(color: cs.onSurface),
            ),
          Text(
            count,
            style: AppTextStyles.labelMedium.copyWith(
              color: cs.onSurfaceVariant,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

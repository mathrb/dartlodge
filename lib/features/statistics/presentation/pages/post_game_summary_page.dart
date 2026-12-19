import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_router.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/constants.dart';
import '../../../../core/widgets/app_header.dart';
import 'package:dart_lodge/core/providers/statistics_providers.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/widgets/game_summary_section_widget.dart';
import '../../../game/domain/models/game_result.dart';
import '../../../game/presentation/providers/game_setup_provider.dart';
import '../utils/post_game_routing.dart';
import '../widgets/game_heatmap_section_widget.dart';
import '../widgets/practice_summary_widget.dart';
import '../widgets/shanghai_summary_widget.dart';

/// Maps a game type name (e.g. `GameType.x01.name`) to the variant-selection
/// category route segment used by `/game/variant-selection/:category`.
///
/// Categories: `x01`, `cricket`, `casual` (shanghai, count-up), `practice`
/// (around-the-clock, catch40, bobs27, checkoutPractice). Drives the
/// PLAY AGAIN button's replay-category target.
@visibleForTesting
String categoryForGameType(String gameTypeName) {
  if (gameTypeName == GameType.x01.name) return 'x01';
  if (gameTypeName == GameType.cricket.name) return 'cricket';
  if (gameTypeName == GameType.shanghai.name ||
      gameTypeName == GameType.countUp.name) {
    return 'casual';
  }
  return 'practice';
}

class PostGameSummaryPage extends ConsumerWidget {
  const PostGameSummaryPage({required this.gameId, super.key});

  final String gameId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(gameStatsProvider(gameId));
    final l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(GameRoutes.home);
      },
      child: Scaffold(
        body: SafeArea(
          child: asyncStats.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) =>
                Center(child: Text(l10n.statsError(err.toString()))),
            data: (gameStats) {
              final usesGameStats = isGameStatsBacked(gameStats.gameType);
              // StackFit.expand: the Scaffold body hands the Stack loose
              // constraints, so without it the Stack shrinks to the scroll
              // view's content height and the "sticky" footer floats right
              // under a short practice / Shanghai body instead of sitting at
              // the bottom of the screen.
              return Stack(
                fit: StackFit.expand,
                children: [
                  // Game-stats-backed types (X01 / Cricket / Count-Up) have
                  // rich content that already fills the viewport. Practice
                  // / Shanghai results are typically a single hero card —
                  // before #338 they were top-anchored with a large gap
                  // down to the sticky footer. Add vertical breathing room
                  // above the hero so the empty area below reads as
                  // intentional layout rather than a missing section.
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppHeader(
                          showBack: true,
                          onBack: () => context.go('/'),
                          trailing: IconButton(
                            icon: Icon(Icons.settings_outlined,
                                semanticLabel: l10n.settingsTitle),
                            onPressed: () =>
                                context.push(GameRoutes.settings),
                          ),
                        ),
                        if (usesGameStats) ...[
                          GameSummarySectionWidget(gameStats: gameStats),
                          GameHeatmapSectionWidget(gameStats: gameStats),
                        ] else
                          Padding(
                            padding: const EdgeInsets.only(top: 64),
                            child: _GameResultBody(gameId: gameId),
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _StickyFooter(
                      gameId: gameId,
                      playAgainCategory:
                          categoryForGameType(gameStats.gameType),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GameResultBody extends ConsumerWidget {
  const _GameResultBody({required this.gameId});

  final String gameId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncResult = ref.watch(gameResultProvider(gameId));
    final l10n = AppLocalizations.of(context);
    return asyncResult.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(l10n.statsError(err.toString())),
      ),
      data: (result) {
        if (result == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(l10n.statsNoResult),
          );
        }
        return switch (result) {
          ShanghaiResult() => ShanghaiSummaryWidget(result: result),
          _ => PracticeSummaryWidget(result: result),
        };
      },
    );
  }
}

// ── Sticky Footer ─────────────────────────────────────────────────────────────

class _StickyFooter extends ConsumerWidget {
  const _StickyFooter({
    required this.gameId,
    required this.playAgainCategory,
  });

  final String gameId;
  final String playAgainCategory;

  /// Re-launches the same drill/game type without making the player walk
  /// back through variant selection. Delegates to
  /// `GameSetupNotifier.replayGame` (which owns the repository read and
  /// the state seed); navigates directly to player-selection on success,
  /// falls back to variant-selection by category if the load failed.
  Future<void> _playAgain(BuildContext context, WidgetRef ref) async {
    final ok = await ref
        .read(gameSetupProvider.notifier)
        .replayGame(gameId);
    if (!context.mounted) return;
    if (ok) {
      context.go(GameRoutes.playerSelection);
    } else {
      context.go('${GameRoutes.variantSelection}/$playAgainCategory');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.8),
            border: Border(
              top: BorderSide(
                color: cs.surfaceContainer
                    .withValues(alpha: AppTheme.opacityBottomBarTopEdge),
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
          child: Row(
            children: [
              Expanded(
                child: _FooterButton(
                  label: l10n.commonDone.toUpperCase(),
                  icon: Icons.check_circle_outline,
                  isPrimary: false,
                  onTap: () => context.go(GameRoutes.home),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FooterButton(
                  label: l10n.statsPlayAgain.toUpperCase(),
                  icon: Icons.refresh,
                  isPrimary: true,
                  onTap: () => _playAgain(context, ref),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterButton extends StatelessWidget {
  const _FooterButton({
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final bgColor = isPrimary ? cs.primaryFixed : cs.surfaceContainerHighest;
    final fgColor = isPrimary ? cs.onPrimaryFixed : cs.onSurface;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
        splashColor: AppTheme.kineticSplashColor,
        highlightColor: AppTheme.kineticSplashColor,
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
            border: isPrimary
                ? null
                : Border.all(
                    color: cs.outlineVariant.withValues(
                        alpha: AppTheme.opacityGhostBorderStrong),
                  ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Decorative: the Text below already labels the button.
              ExcludeSemantics(
                child: Icon(icon, color: fgColor, size: 20),
              ),
              const SizedBox(width: 8),
              // Long labels at large text (de "NOCHMAL SPIELEN" at 2.0x)
              // scale down on one line instead of being cut at the edge.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppTextStyles.labelLarge.copyWith(
                      color: fgColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

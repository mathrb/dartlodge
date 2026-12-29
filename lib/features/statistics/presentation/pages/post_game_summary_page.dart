import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_router.dart';
import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/constants.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/providers/drill_rounds_provider.dart';
import 'package:dart_lodge/core/providers/statistics_providers.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/widgets/game_summary_section_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../../../core/widgets/page_footer_widget.dart';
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
/// "Play again" button's replay-category target.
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
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The icons, inside their 48 dp buttons, line up with the cards.
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.space1,
                ),
                child: AppHeader(
                  showBack: true,
                  onBack: () => context.go(GameRoutes.home),
                  trailing: IconButton(
                    icon: Icon(Icons.tune, semanticLabel: l10n.settingsTitle),
                    onPressed: () => context.push(GameRoutes.settings),
                  ),
                ),
              ),
              Expanded(
                child: asyncStats.when(
                  loading: () => const LoadingSpinnerWidget(),
                  error: (err, _) => ErrorRetryWidget(
                    title: l10n.commonError,
                    message: '$err',
                    onRetry: () => ref.invalidate(gameStatsProvider(gameId)),
                  ),
                  data: (gameStats) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.space4,
                      0,
                      AppSpacing.space4,
                      AppSpacing.space6,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isGameStatsBacked(gameStats.gameType)) ...[
                          GameSummarySectionWidget(gameStats: gameStats),
                          GameHeatmapSectionWidget(gameStats: gameStats),
                        ] else
                          _GameResultBody(gameId: gameId),
                        if (gameStats.gameType == GameType.catch40.name)
                          _DrillRounds(gameId: gameId),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // In the Scaffold's own slot, so that an achievement toast shows above
        // the buttons and not over them.
        bottomNavigationBar: switch (asyncStats.value) {
          final gameStats? => _SummaryFooter(
            gameId: gameId,
            playAgainCategory: categoryForGameType(gameStats.gameType),
          ),
          null => null,
        },
      ),
    );
  }
}

class _GameResultBody extends ConsumerWidget {
  const _GameResultBody({required this.gameId});

  final String gameId;

  static const double _placeholderHeight = 200;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncResult = ref.watch(gameResultProvider(gameId));
    final l10n = AppLocalizations.of(context);
    return asyncResult.when(
      loading: () => const LoadingSpinnerWidget(height: _placeholderHeight),
      error: (err, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.space8),
        child: ErrorRetryWidget(
          message: l10n.statsError(err.toString()),
          onRetry: () => ref.invalidate(gameResultProvider(gameId)),
        ),
      ),
      data: (result) => switch (result) {
        null => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.space8),
          child: Text(l10n.statsNoResult, textAlign: TextAlign.center),
        ),
        ShanghaiResult() => ShanghaiSummaryWidget(result: result),
        _ => PracticeSummaryWidget(result: result),
      },
    );
  }
}

/// The per-target table of the drill, the one of the History game detail.
class _DrillRounds extends ConsumerWidget {
  const _DrillRounds({required this.gameId});

  final String gameId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final builder = ref.watch(drillRoundsBuilderProvider);
    if (builder == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.space6),
      child: builder(context, gameId),
    );
  }
}

/// The two ways out of the summary, always at the bottom of the screen.
class _SummaryFooter extends ConsumerWidget {
  const _SummaryFooter({
    required this.gameId,
    required this.playAgainCategory,
  });

  final String gameId;
  final String playAgainCategory;

  static const double _buttonHeight = 56;
  static const double _doneWidth = 130;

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
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      top: false,
      child: PageFooterWidget(
        child: Row(
          children: [
            SizedBox(
              width: _doneWidth,
              height: _buttonHeight,
              child: OutlinedButton(
                onPressed: () => context.go(GameRoutes.home),
                child: _oneLine(l10n.commonDone),
              ),
            ),
            const SizedBox(width: AppSpacing.space3),
            Expanded(
              child: SizedBox(
                height: _buttonHeight,
                child: FilledButton.icon(
                  onPressed: () => _playAgain(context, ref),
                  icon: const Icon(Icons.refresh, size: 20),
                  label: _oneLine(l10n.statsPlayAgain),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A long label at large text (de "Nochmal spielen" at 2.0x) scales down
  /// instead of being cut at the edge of its button.
  static Widget _oneLine(String label) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1));
}

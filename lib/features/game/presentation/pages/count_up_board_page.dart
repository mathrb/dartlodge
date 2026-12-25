import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../app/app_router.dart';
import '../../../../core/feedback/report_bug.dart';
import '../../../../core/game/dart_input_sink.dart';
import '../../../../core/providers/auto_scorer_providers.dart';
import '../../../../core/providers/board_camera_preview_provider.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/screen_wakelock.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/bottom_sheet_frame_widget.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../domain/models/game_config.dart';
import '../providers/active_count_up_provider.dart';
import '../sound/wire_game_sounds.dart';
import '../widgets/camera_first_body_widget.dart';
import '../widgets/end_game_dialog_widget.dart';
import '../widgets/game_bottom_bar_widget.dart';
import '../widgets/game_status_bar_widget.dart';
import '../widgets/hero_metric_widget.dart';
import '../widgets/live_average.dart';
import '../widgets/manual_scoring_input.dart';
import '../widgets/prominent_dart_band_widget.dart';
import '../widgets/x01_manual_opponents_widget.dart';
import '../widgets/x01_other_players_strip_widget.dart';
import '../widgets/x01_spotlight_card_widget.dart';

/// Auto-scorer → Count-Up emit sink (#601). Mirrors the X01/practice boards so
/// the camera (and the Playwright sim bridge) can drive a Count-Up game.
/// Camera darts are tagged `inputMethod: 'camera'` so a later correction can
/// re-label the captured training frame (#658). Count-Up's `processDart` still
/// drops x/y — impact positions aren't tracked (no Count-Up heatmap yet, #571).
class _CountUpDartInputSink implements DartInputSink {
  _CountUpDartInputSink(this._ref, this._gameId);
  final WidgetRef _ref;
  final String _gameId;

  @override
  void submitDart(String segment, {double? x, double? y}) {
    // A fire-and-forget camera dart can arrive after the turn's 3rd dart (turn
    // no longer active, NEXT not yet tapped) or after the game completes.
    // Count-Up's processDart THROWS on an invalid dart (→ AsyncValue error →
    // the board swaps to the error screen), so drop it here — mirrors the
    // X01 camera guard (#538). The manual grid is already turnActive-gated.
    final s = _ref.read(activeCountUpProvider(_gameId)).value;
    if (s == null || s.gameState.isComplete || !s.gameState.turnActive) return;
    _ref
        .read(activeCountUpProvider(_gameId).notifier)
        .processDart(segment, inputMethod: 'camera');
  }

  @override
  void advanceTurn() {
    final s = _ref.read(activeCountUpProvider(_gameId)).value;
    // No-op when complete or before any dart this turn (a board-clear at turn
    // start must not skip the player). Mirrors the other boards' guard.
    if (s == null ||
        s.gameState.isComplete ||
        s.gameState.dartsThrownInTurn == 0) {
      return;
    }
    _ref.read(activeCountUpProvider(_gameId).notifier).advanceTurn();
    _ref.read(activeTurnSignalProvider.notifier).bump();
  }
}

/// Trailing-menu actions on the active count-up board (#331). Mirrors the
/// X01/Cricket boards so users can reach Settings without abandoning
/// their game.
enum _BoardMenuAction { endGame, settings, reportBug }

/// Active board page for count-up.
///
/// Mirrors [X01BoardPage] minus the X01-only chrome:
/// - no bust flash / banner
/// - no checkout suggestion
/// - no leg-complete modal (single leg)
/// - no round-cap selection (winner is auto-determined or null on tie)
class CountUpBoardPage extends ConsumerStatefulWidget {
  const CountUpBoardPage({required this.gameId, super.key});

  final String gameId;

  @override
  ConsumerState<CountUpBoardPage> createState() => _CountUpBoardPageState();
}

class _CountUpBoardPageState extends ConsumerState<CountUpBoardPage> {
  @override
  void initState() {
    super.initState();
    ScreenWakelock.enable();
    // Register the auto-scorer→game emit sink (#601), post-frame to avoid
    // mutating a provider during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(activeDartInputSinkProvider.notifier)
            .bind(_CountUpDartInputSink(ref, widget.gameId));
      }
    });
  }

  @override
  void dispose() {
    ScreenWakelock.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final autoScoringOn = ref.watch(autoScoringEnabledProvider).value ?? false;
    final cameraPreview = ref.watch(boardCameraPreviewBuilderProvider);

    // Sound effects: hit/miss per dart (count-up has no bust).
    wireGameSounds(
      ref,
      activeCountUpProvider(widget.gameId),
      gameStateOf: (s) => s?.gameState,
    );

    // Game-end transition → navigate to post-game summary.
    ref.listen(activeCountUpProvider(widget.gameId), (prev, next) {
      final prevComplete = prev?.value?.gameState.isComplete ?? false;
      final nextComplete = next.value?.gameState.isComplete ?? false;
      if (!prevComplete && nextComplete) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          context.go(GameRoutes.postGame(widget.gameId));
        });
      }
    });

    final asyncState = ref.watch(activeCountUpProvider(widget.gameId));

    return asyncState.when(
      loading: () => const Scaffold(body: LoadingSpinnerWidget()),
      error: (err, _) => Scaffold(
        body: ErrorRetryWidget(
          title: l10n.commonError,
          message: '$err',
          onRetry: () => ref.invalidate(activeCountUpProvider(widget.gameId)),
        ),
      ),
      data: (activeState) {
        if (activeState == null) {
          return Scaffold(body: Center(child: Text(l10n.gameNotFound)));
        }

        final gameState = activeState.gameState;
        final activeCompetitor =
            gameState.competitors[gameState.currentTurnIndex];
        final dartsThrownInTurn = gameState.dartsThrownInTurn;
        final canUndo =
            dartsThrownInTurn > 0 ||
            gameState.competitors.any((c) => c.dartThrows.isNotEmpty);
        // #627: NEXT gated on ≥1 dart (mis-tap guard, consistent across boards);
        // 1–2 darts advance silently with MISS-fill, no confirmation.
        final canNext =
            !gameState.isComplete && gameState.dartsThrownInTurn > 0;

        // Current turn darts: trailing dartsThrownInTurn entries from the
        // active competitor's full throw list.
        final allDarts = activeCompetitor.dartThrows;
        final currentTurnDarts =
            dartsThrownInTurn == 0 || allDarts.length < dartsThrownInTurn
            ? <String>[]
            : allDarts.sublist(allDarts.length - dartsThrownInTurn);

        // Engine clears `turnActive` after the 3rd dart but before TurnEnded
        // is persisted. Treat that as "turn done — tap NEXT to continue".
        final turnDone = !gameState.turnActive && !gameState.isComplete;

        // Camera-first layout (#601): when auto-scoring is on and a board
        // camera preview is available, replace the manual grid with the hero
        // score + prominent dart band + live preview, mirroring X01.
        final cameraFirst = autoScoringOn && cameraPreview != null;

        // No bust in Count-Up: the visit is worth the sum of its darts.
        final turnTotal = currentTurnDarts.fold(
          0,
          (sum, d) => sum + Segment.parse(d).scoreValue,
        );
        // The largest score the game can reach, so that the numerals keep one
        // size from the first dart to the last.
        final sampleValues = [
          for (final c in gameState.competitors)
            c.startingScore + (gameState.countUpTotalRounds ?? 8) * 180,
        ];

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, __) => _confirmBack(context),
          child: Scaffold(
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  AppHeader(
                    showBack: true,
                    onBack: () => _confirmBack(context),
                    // Three-dot menu — see #331 (gear icon misleadingly
                    // implied Settings while the action was End Game).
                    trailing: PopupMenuButton<_BoardMenuAction>(
                      icon: Icon(
                        Icons.more_vert,
                        color: cs.onSurface,
                        semanticLabel: l10n.gameOptionsSemantic,
                      ),
                      onSelected: (action) {
                        switch (action) {
                          case _BoardMenuAction.endGame:
                            _showEndGameDialog(context);
                          case _BoardMenuAction.settings:
                            context.push(GameRoutes.settings);
                          case _BoardMenuAction.reportBug:
                            showReportBugDialog(context);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: _BoardMenuAction.endGame,
                          child: Text(l10n.gameMenuEndGame),
                        ),
                        PopupMenuItem(
                          value: _BoardMenuAction.settings,
                          child: Text(l10n.settingsTitle),
                        ),
                        // Report a Bug without leaving the game (#688). Gated on
                        // crash reporting being active this run, like Settings.
                        if (isBugReportingAvailable())
                          PopupMenuItem(
                            value: _BoardMenuAction.reportBug,
                            child: Text(l10n.settingsReportBug),
                          ),
                      ],
                    ),
                  ),
                  GameStatusBarWidget(
                    configLabel: 'Count-Up',
                    roundInLeg: gameState.currentRoundInLeg,
                    totalRounds: gameState.countUpTotalRounds,
                    currentTurnDarts: currentTurnDarts,
                    // Manual mode: tap a thrown dart to correct it (#657).
                    // Camera-first hides the darts here — they move to the
                    // prominent dart band below.
                    onDartTapped: gameState.isComplete || cameraFirst
                        ? null
                        : (index) => _showCorrectionSheet(
                            context,
                            index,
                            currentTurnDarts,
                          ),
                    showDarts: !cameraFirst,
                    // The card already shows the visit total.
                    showTurnTotal: false,
                  ),
                  if (cameraFirst)
                    // The content keeps its natural height and never scrolls; the
                    // camera region gives way, down to a floor, and past that the
                    // content scales down to fit (#801).
                    Expanded(
                      child: CameraFirstBody(
                        camera: cameraPreview(context, widget.gameId),
                        content: [
                          HeroMetricWidget(
                            value: '${activeCompetitor.score}',
                            playerName: activeCompetitor.name,
                            // Active player's live per-round average (#696), in parity
                            // with the opponents' strip and the manual layout.
                            secondary:
                                'PPR ${countUpLivePprDisplay(activeCompetitor)}',
                            trailingLabel: l10n.gameTurnTotalLabel,
                            trailingValue: '$turnTotal',
                            trailingValueColor: turnTotal > 0
                                ? null
                                : cs.onSurfaceVariant,
                          ),
                          if (gameState.competitors.length > 1)
                            X01OtherPlayersStripWidget(
                              sampleValues: sampleValues,
                              players: [
                                for (
                                  int i = 0;
                                  i < gameState.competitors.length;
                                  i++
                                )
                                  if (i != gameState.currentTurnIndex)
                                    (
                                      name: gameState.competitors[i].name,
                                      score: gameState.competitors[i].score,
                                      // Live per-round average (#696): the
                                      // points/round, same figure as the header.
                                      ppr: countUpLivePprDisplay(
                                        gameState.competitors[i],
                                      ),
                                      // Count-Up is single-leg.
                                      legs: null,
                                    ),
                              ],
                            ),
                          ProminentDartBandWidget(
                            currentTurnDarts: currentTurnDarts,
                            // Empty slot → manual entry for a dart the camera missed.
                            onDartTapped: gameState.isComplete
                                ? null
                                : (index) => _onSlotTapped(
                                    context,
                                    index,
                                    dartsThrownInTurn,
                                    currentTurnDarts,
                                  ),
                            tapEmptySlots:
                                !gameState.isComplete && gameState.turnActive,
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Padding(
                      padding: AppHeader.compactOf(context)
                          ? const EdgeInsets.fromLTRB(8, 6, 8, 0)
                          : const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: X01SpotlightCardWidget(
                        // One card per player: a turn change shows the next
                        // player's score at once.
                        key: ValueKey(activeCompetitor.competitorId),
                        name: activeCompetitor.name,
                        pprDisplay: countUpLivePprDisplay(activeCompetitor),
                        score: activeCompetitor.score,
                        turnTotal: turnTotal,
                        busted: false,
                        turnLabel: l10n.gameTurnTotalLabel,
                        bustLabel: l10n.gameTurnBust,
                        // No bust, so no flash.
                        bustFlashAnim: const AlwaysStoppedAnimation(0),
                        solo: gameState.competitors.length == 1,
                        sampleValues: sampleValues,
                      ),
                    ),
                    if (gameState.competitors.length > 1)
                      X01ManualOpponentsWidget(
                        opponents: [
                          for (int i = 0; i < gameState.competitors.length; i++)
                            if (i != gameState.currentTurnIndex)
                              (
                                name: gameState.competitors[i].name,
                                score: gameState.competitors[i].score,
                                ppr: null,
                                legs: null,
                              ),
                        ],
                        sampleValues: sampleValues,
                      ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ManualScoringInput(
                        onSegmentTapped: (segment) => ref
                            .read(activeCountUpProvider(widget.gameId).notifier)
                            .processDart(segment),
                        enabled: !gameState.isComplete && gameState.turnActive,
                      ),
                    ),
                  ],
                  GameBottomBarWidget(
                    nextLabel: gameState.competitors.length > 1
                        ? l10n.gameNextPlayer
                        : l10n.gameNextRound,
                    pulseNext: canNext && turnDone,
                    onUndo: canUndo
                        ? () => ref
                              .read(
                                activeCountUpProvider(widget.gameId).notifier,
                              )
                              .undoDart()
                        : null,
                    onNext: !canNext
                        ? null
                        : () {
                            ref
                                .read(
                                  activeCountUpProvider(widget.gameId).notifier,
                                )
                                .advanceTurn();
                            // Reset the auto-scorer's per-turn cap for the next
                            // player.
                            ref.read(activeTurnSignalProvider.notifier).bump();
                          },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _confirmBack(BuildContext context) => _showEndGameDialog(context);

  void _showEndGameDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => EndGameDialogWidget(
        onConfirm: () async {
          Navigator.of(dialogContext).pop();
          // Mark the game abandoned (winner=null) BEFORE navigating so the
          // route's `onExit` guard (_activeCountUpExit) sees the game complete
          // in the DB and short-circuits instead of raising a second End Game
          // dialog (#706). Mirrors X01/Cricket. endGame() does not mutate the
          // notifier's isComplete, so the post-game-navigation listener does
          // not hijack this exit to the post-game summary.
          await ref
              .read(activeCountUpProvider(widget.gameId).notifier)
              .endGame();
          if (!context.mounted) return;
          context.go(GameRoutes.home);
        },
        onCancel: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  /// Camera-first dart-indicator tap (#657): a thrown slot opens correction; an
  /// empty slot opens manual entry for a dart the camera missed.
  void _onSlotTapped(
    BuildContext context,
    int index,
    int dartsThrownInTurn,
    List<String> darts,
  ) {
    if (index < dartsThrownInTurn) {
      _showCorrectionSheet(context, index, darts);
    } else {
      _showEntrySheet(context);
    }
  }

  /// Per-dart correction (#657): tapping dart [dartIndex] of the current turn
  /// opens the input grid; picking a segment replaces that dart and closes the
  /// sheet. The notifier resolves the dart's event id and recomputes state.
  void _showCorrectionSheet(
    BuildContext context,
    int dartIndex,
    List<String> darts,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => BottomSheetFrameWidget(
        title: AppLocalizations.of(context).gameCorrectDart(dartIndex + 1),
        titleTrailing: darts.elementAtOrNull(dartIndex),
        titleStyle: AppTextStyles.titleLarge,
        childPadding: EdgeInsets.zero,
        child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.55,
              child: ManualScoringInput(
                onSegmentTapped: (segment) {
                  ref
                      .read(activeCountUpProvider(widget.gameId).notifier)
                      .correctTurnDart(dartIndex, segment);
                  Navigator.of(sheetContext).pop();
                },
              ),
            ),
      ),
    );
  }

  /// Manual entry for a dart the camera missed: opens the standard input grid in
  /// a modal and submits the picked segment as the next dart of the turn.
  void _showEntrySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => BottomSheetFrameWidget(
        title: AppLocalizations.of(context).gameEnterDart,
        titleStyle: AppTextStyles.titleLarge,
        childPadding: EdgeInsets.zero,
        child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.55,
              // Watch the live turn so the grid disables if the turn ends while
              // the sheet is open (e.g. the camera fills the 3rd dart).
              child: Consumer(
                builder: (ctx, ref, _) {
                  final s = ref
                      .watch(activeCountUpProvider(widget.gameId))
                      .value;
                  final enabled =
                      s != null &&
                      !s.gameState.isComplete &&
                      s.gameState.turnActive;
                  return ManualScoringInput(
                    enabled: enabled,
                    onSegmentTapped: (segment) {
                      // A manual entry means the camera missed this dart —
                      // capture the frame as labelled training data (#658).
                      ref
                          .read(activeCaptureCorrectionSinkProvider)
                          ?.captureManualEntry(segment: segment);
                      ref
                          .read(activeCountUpProvider(widget.gameId).notifier)
                          .processDart(segment);
                      Navigator.of(sheetContext).pop();
                    },
                  );
                },
              ),
            ),
      ),
    );
  }
}

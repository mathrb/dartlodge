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
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/screen_wakelock.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../domain/models/match_format.dart';
import '../../domain/models/undo_availability.dart';
import '../providers/active_game_provider.dart';
import '../sound/wire_game_sounds.dart';
import '../widgets/camera_first_body_widget.dart';
import '../widgets/cap_winner_selection_dialog_widget.dart';
import '../widgets/end_game_dialog_widget.dart';
import '../widgets/game_status_bar_widget.dart';
import '../widgets/hero_metric_widget.dart';
import '../widgets/leg_complete_modal_widget.dart';
import '../widgets/legs_won_label.dart';
import '../widgets/live_average.dart';
import '../widgets/manual_scoring_input.dart';
import '../widgets/prominent_dart_band_widget.dart';
import '../widgets/pulsing_next_button_widget.dart';
import '../widgets/x01_checkout_suggestion.dart';
import '../widgets/x01_opponent_chips_widget.dart';
import '../widgets/x01_other_players_strip_widget.dart';
import '../widgets/x01_spotlight_card_widget.dart';
import '../widgets/x01_turn_total.dart';

/// Trailing-menu actions on the active-game board (#331). End Game keeps
/// the original gear-icon behaviour; Settings is a new sibling so users
/// can reach Settings without abandoning their game.
enum _BoardMenuAction { endGame, settings, reportBug }

/// Routes camera-detected darts into the active X01 game (#382). Bound in
/// the core [activeDartInputSinkProvider] by this board when it opens, so the
/// auto_scorer feature emits without importing the game feature.
class _X01DartInputSink implements DartInputSink {
  _X01DartInputSink(this._ref, this._gameId);
  final WidgetRef _ref;
  final String _gameId;

  @override
  void submitDart(String segment, {double? x, double? y}) => _ref
      .read(activeGameProvider(_gameId).notifier)
      .processDart(segment, inputMethod: 'camera', x: x, y: y);

  @override
  void advanceTurn() {
    // No-op when a modal/celebration is pending or the game is over: advanceTurn
    // dismisses the bust/leg modals, so an auto-advance on board-clear must not
    // fire past a checkout/leg/game win the player hasn't acknowledged yet.
    // Also a no-op before any dart this turn: the camera can have emitted a
    // dart the player then undid, and advancing would pad 3 MISS and skip the
    // player. Same rule as the manual NEXT button and the other boards.
    final s = _ref.read(activeGameProvider(_gameId)).value;
    if (s == null ||
        s.gameState.isComplete ||
        s.gameState.dartsThrownInTurn == 0 ||
        s.showBust ||
        s.pendingLegWinnerId != null ||
        s.pendingGameWinnerId != null ||
        s.pendingCapSelection) {
      return;
    }
    _ref.read(activeGameProvider(_gameId).notifier).advanceTurn();
    _ref.read(activeTurnSignalProvider.notifier).bump();
  }
}

class X01BoardPage extends ConsumerStatefulWidget {
  const X01BoardPage({required this.gameId, super.key});

  final String gameId;

  @override
  ConsumerState<X01BoardPage> createState() => _X01BoardPageState();
}

class _X01BoardPageState extends ConsumerState<X01BoardPage>
    with TickerProviderStateMixin {
  late final AnimationController _bustFlashController;
  late final Animation<double> _bustFlashAnim;

  /// True from a dart-slot tap until its correction sheet closes. The tap
  /// awaits [ActiveGameNotifier.canCorrectTurnDart] before the sheet (and its
  /// modal barrier) appears, so without this a fast double tap would stack
  /// two correction sheets.
  bool _correctionSheetBusy = false;

  @override
  void initState() {
    super.initState();
    ScreenWakelock.enable();
    // Bind this game as the dart sink so the auto-scorer overlay (when active)
    // emits detected darts into it (#382). No unbind on dispose: the sink's
    // only consumer is the overlay, which lives on this board, so a stale sink
    // is never invoked — and mutating a provider during dispose is illegal. The
    // next board rebinds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(activeDartInputSinkProvider.notifier)
            .bind(_X01DartInputSink(ref, widget.gameId));
      }
    });
    _bustFlashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _bustFlashAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 300),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 500),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 300),
    ]).animate(_bustFlashController);
  }

  @override
  void dispose() {
    ScreenWakelock.disable();
    _bustFlashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    // Sound effects: hit/miss per dart, bust on a bust.
    wireGameSounds(
      ref,
      activeGameProvider(widget.gameId),
      gameStateOf: (s) => s?.gameState,
      bustOf: (s) => s?.showBust ?? false,
    );

    // Bust listener — fires on showBust false→true transition
    ref.listen(activeGameProvider(widget.gameId), (prev, next) {
      final prevShowBust = prev?.value?.showBust ?? false;
      final nextShowBust = next.value?.showBust ?? false;
      if (!prevShowBust && nextShowBust) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: cs.errorContainer,
            duration: const Duration(seconds: 2),
            content: Text(
              AppLocalizations.of(context).gameTurnBust,
              style: AppTextStyles.headlineSmall.copyWith(
                color: cs.onErrorContainer,
              ),
            ),
          ),
        );
        _bustFlashController.forward(from: 0);
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            ref.read(activeGameProvider(widget.gameId).notifier).dismissBust();
          }
        });
      }
    });

    ref.listen(activeGameProvider(widget.gameId), (prev, next) {
      final prevComplete = prev?.value?.gameState.isComplete ?? false;
      final nextComplete = next.value?.gameState.isComplete ?? false;
      if (!prevComplete && nextComplete) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          context.go(GameRoutes.postGame(widget.gameId));
        });
      }
    });

    ref.listen(activeGameProvider(widget.gameId), (prev, next) {
      final prevLeg = prev?.value?.pendingLegWinnerId;
      final nextLeg = next.value?.pendingLegWinnerId;
      if (prevLeg == null && nextLeg != null) {
        final gs = next.value!.gameState;
        final winner = gs.competitors.firstWhere(
          (c) => c.competitorId == nextLeg,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          // A checkout opens the next leg inside the engine without a NEXT
          // press, so tell the auto-scorer the turn changed: it resets the
          // per-turn dart cap and disarms auto-advance for the new starter.
          // Done here rather than on "Next Leg" because a dart thrown while
          // the modal is up already scores into the new leg.
          ref.read(activeTurnSignalProvider.notifier).bump();
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => LegCompleteModalWidget(
              winnerName: winner.name,
              legNumber: gs.currentLegIndex,
              onNextLeg: () => ref
                  .read(activeGameProvider(widget.gameId).notifier)
                  .dismissLegModal(),
              onUndo: () => ref
                  .read(activeGameProvider(widget.gameId).notifier)
                  .undoLegWinningDart(),
            ),
          );
        });
      }
    });

    ref.listen(activeGameProvider(widget.gameId), (prev, next) {
      final prevCap = prev?.value?.pendingCapSelection ?? false;
      final nextCap = next.value?.pendingCapSelection ?? false;
      if (!prevCap && nextCap) {
        final gs = next.value!.gameState;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => CapWinnerSelectionDialogWidget(
              competitors: gs.competitors,
              onSelect: (id) => ref
                  .read(activeGameProvider(widget.gameId).notifier)
                  .selectCapWinner(id),
            ),
          );
        });
      }
    });

    final asyncState = ref.watch(activeGameProvider(widget.gameId));
    final autoScoringOn = ref.watch(autoScoringEnabledProvider).value ?? false;
    final cameraPreview = ref.watch(boardCameraPreviewBuilderProvider);

    return asyncState.when(
      loading: () => Scaffold(body: LoadingSpinnerWidget(color: cs.primary)),
      error: (err, _) => Scaffold(
        body: ErrorRetryWidget(
          title: l10n.commonError,
          message: '$err',
          onRetry: () => ref.invalidate(activeGameProvider(widget.gameId)),
        ),
      ),
      data: (activeGameState) {
        if (activeGameState == null) {
          return Scaffold(body: Center(child: Text(l10n.gameNotFound)));
        }

        final gameState = activeGameState.gameState;
        final activeCompetitor =
            gameState.competitors[gameState.currentTurnIndex];
        final dartsThrownInTurn = gameState.dartsThrownInTurn;
        // Also true at the start of a new leg: the leg-winning dart can be
        // undone, which reopens the won leg.
        final canUndo = canUndoLastDart(gameState);
        // #627: NEXT gated on ≥1 dart (mis-tap guard, consistent across boards);
        // 1–2 darts advance silently with MISS-fill, no confirmation.
        final canNext =
            !gameState.isComplete && gameState.dartsThrownInTurn > 0;
        final currentScore = activeCompetitor.score;

        // Current turn darts: last dartsThrownInTurn items from active
        // competitor's dartThrows list
        final allDarts = activeCompetitor.dartThrows;
        final currentTurnDarts =
            dartsThrownInTurn == 0 || allDarts.length < dartsThrownInTurn
            ? <String>[]
            : allDarts.sublist(allDarts.length - dartsThrownInTurn);

        final roundInLeg = gameState.currentRoundInLeg;
        final cameraFirst = autoScoringOn && cameraPreview != null;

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
                    // Three-dot menu (was a settings cog) because the icon
                    // convention strongly implied Settings while the action
                    // opened the End Game dialog (#331). Menu exposes End Game,
                    // Settings, and (when crash reporting is active) Report a
                    // Bug — all reachable without abandoning the current game.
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
                    configLabel: '${gameState.startingScore}',
                    currentLegIndex: gameState.currentLegIndex,
                    maxLegs: maxLegsInMatch(
                      gameState.legsToWin,
                      gameState.competitors.length,
                    ),
                    roundInLeg: roundInLeg,
                    totalRounds: gameState.x01TotalRounds,
                    currentTurnDarts: currentTurnDarts,
                    // The visit's score drop, the figure the spotlight's TURN
                    // shows: 0 for a bust or a visit that never got in.
                    turnTotal: x01TurnTotal(gameState),
                    // Manual mode: tap a thrown dart to correct it (#376).
                    // Camera-first (#443) hides the darts here — they move to
                    // the prominent dart band below.
                    onDartTapped: gameState.isComplete || cameraFirst
                        ? null
                        : (index) => _showCorrectionSheet(context, index),
                    showDarts: !cameraFirst,
                  ),
                  if (cameraFirst)
                    // The content keeps its natural height and never scrolls; the
                    // camera region gives way, down to a floor, and past that the
                    // content scales down to fit (#801).
                    Expanded(
                      child: CameraFirstBody(
                        camera: cameraPreview(context, widget.gameId),
                        content: [
                          // Camera-first (#443): active player's remaining score as
                          // the at-distance hero, then checkout, the other players'
                          // scores, the prominent dart band, and the camera region,
                          // which fills whatever height is left (#760). Manual entry /
                          // correction lives in the band's modal.
                          HeroMetricWidget(
                            value: '${activeCompetitor.score}',
                            label: activeCompetitor.name,
                            // Live PPR for the active player (#696), kept visible in
                            // camera-first as it is in the manual layout.
                            // In a multi-leg match the legs-won readout follows
                            // it, so the match score stays visible.
                            secondary: [
                              'PPR ${x01LivePprDisplay(activeCompetitor)}',
                              ?legsWonLabel(
                                context,
                                gameState,
                                activeCompetitor,
                              ),
                            ].join(' · '),
                            // The visit total beside the remaining, as on the
                            // manual spotlight card; no extra height.
                            trailingLabel: l10n.gameTurnTotalLabel,
                            trailingValue: x01TurnBusted(gameState)
                                ? l10n.gameTurnBust
                                : '${x01TurnTotal(gameState)}',
                            trailingValueColor: x01TurnBusted(gameState)
                                ? cs.error
                                : x01TurnTotal(gameState) > 0
                                ? null
                                : cs.onSurfaceVariant,
                          ),
                          _CheckoutBanner(
                            score: currentScore,
                            outStrategy: gameState.outStrategy,
                            dartsThrownInTurn: dartsThrownInTurn,
                          ),
                          if (gameState.competitors.length > 1)
                            X01OtherPlayersStripWidget(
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
                                      ppr: x01LivePprDisplay(
                                        gameState.competitors[i],
                                      ),
                                      legs: legsWonLabel(
                                        context,
                                        gameState,
                                        gameState.competitors[i],
                                      ),
                                    ),
                              ],
                            ),
                          ProminentDartBandWidget(
                            currentTurnDarts: currentTurnDarts,
                            // A thrown slot opens correction; an empty slot opens
                            // manual entry for a dart the camera missed (#427).
                            onDartTapped: gameState.isComplete
                                ? null
                                : (index) => _onSlotTapped(
                                    context,
                                    index,
                                    dartsThrownInTurn,
                                  ),
                            // Empty-slot manual entry only while the turn is live —
                            // adding a dart to an inactive turn would throw.
                            tapEmptySlots:
                                !gameState.isComplete && gameState.turnActive,
                          ),
                        ],
                      ),
                    )
                  else ...[
                    // Manual board: the active player's spotlight card (the
                    // remaining and the visit total side by side, checkout
                    // inside), then the opponents' chips in seat order.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: X01SpotlightCardWidget(
                        // One card per player: a turn change shows the next
                        // player's remaining at once instead of counting
                        // from the previous player's.
                        key: ValueKey(activeCompetitor.competitorId),
                        name: activeCompetitor.name,
                        pprDisplay: x01LivePprDisplay(activeCompetitor),
                        legsWon: legsWonLabel(
                          context,
                          gameState,
                          activeCompetitor,
                        ),
                        score: currentScore,
                        turnTotal: x01TurnTotal(gameState),
                        busted: x01TurnBusted(gameState),
                        checkoutRoute: reachableCheckoutSuggestion(
                          currentScore,
                          gameState.outStrategy,
                          dartsThrownInTurn,
                        ),
                        turnLabel: l10n.gameTurnTotalLabel.toUpperCase(),
                        bustLabel: l10n.gameTurnBust,
                        checkoutLabel: l10n.gameCheckoutBandLabel,
                        bustFlashAnim: _bustFlashAnim,
                        solo: gameState.competitors.length == 1,
                        sampleValues: [
                          for (final c in gameState.competitors)
                            c.startingScore,
                        ],
                      ),
                    ),
                    if (gameState.competitors.length > 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                        child: X01OpponentChipsWidget(
                          opponents: [
                            for (
                              int i = 0;
                              i < gameState.competitors.length;
                              i++
                            )
                              if (i != gameState.currentTurnIndex)
                                (
                                  name: gameState.competitors[i].name,
                                  score: gameState.competitors[i].score,
                                  legs: legsWonLabel(
                                    context,
                                    gameState,
                                    gameState.competitors[i],
                                  ),
                                ),
                          ],
                          sampleValues: [
                            for (final c in gameState.competitors)
                              c.startingScore,
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ManualScoringInput(
                        onSegmentTapped: (segment) => ref
                            .read(activeGameProvider(widget.gameId).notifier)
                            .processDart(segment),
                        enabled: !gameState.isComplete && gameState.turnActive,
                      ),
                    ),
                  ],
                  _BottomActionBar(
                    canUndo: canUndo,
                    canNext: canNext,
                    isMultiplayer: gameState.competitors.length > 1,
                    pulseNext: canNext && !gameState.turnActive,
                    onUndo: () => ref
                        .read(activeGameProvider(widget.gameId).notifier)
                        .undoDart(),
                    onNextRound: () {
                      ref
                          .read(activeGameProvider(widget.gameId).notifier)
                          .advanceTurn();
                      // Tell the auto-scorer overlay (if active) to reset its
                      // per-turn cap, so emission isn't wedged for the next
                      // player (#380).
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

  void _confirmBack(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => EndGameDialogWidget(
        onConfirm: () async {
          Navigator.of(dialogContext).pop();
          // Mark the game abandoned (winner=null) so it appears in history
          // AND the stats projection runner gets a clean reset at the game
          // boundary. Without this, the next won game's bestLegPpr would
          // accumulate darts from this abandoned game (#280). Mirrors the
          // cricket equivalent introduced for #252 / PR #262.
          await ref.read(activeGameProvider(widget.gameId).notifier).endGame();
          if (!context.mounted) return;
          context.go(GameRoutes.home);
        },
        onCancel: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  /// Per-dart correction (#376): tapping dart [dartIndex] of the current turn
  /// opens the input grid; picking a segment replaces that dart and closes the
  /// sheet. The notifier resolves the dart's event id and recomputes state.
  ///
  /// A padded slot (a visit that busted in under 3 darts) holds no recorded
  /// dart, so the tap does nothing.
  Future<void> _showCorrectionSheet(BuildContext context, int dartIndex) async {
    if (_correctionSheetBusy) return;
    _correctionSheetBusy = true;
    try {
      final canCorrect = await ref
          .read(activeGameProvider(widget.gameId).notifier)
          .canCorrectTurnDart(dartIndex);
      if (!canCorrect || !context.mounted) return;
      await _openCorrectionSheet(context, dartIndex);
    } finally {
      _correctionSheetBusy = false;
    }
  }

  Future<void> _openCorrectionSheet(BuildContext context, int dartIndex) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                AppLocalizations.of(context).gameCorrectDart(dartIndex + 1),
                style: AppTextStyles.titleMedium,
              ),
            ),
            SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.55,
              child: ManualScoringInput(
                onSegmentTapped: (segment) {
                  ref
                      .read(activeGameProvider(widget.gameId).notifier)
                      .correctTurnDart(dartIndex, segment);
                  Navigator.of(sheetContext).pop();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Camera-first dart-indicator tap (#427): a thrown slot opens correction; an
  /// empty slot opens manual entry for a dart the camera missed.
  void _onSlotTapped(BuildContext context, int index, int dartsThrownInTurn) {
    if (index < dartsThrownInTurn) {
      _showCorrectionSheet(context, index);
    } else {
      _showEntrySheet(context);
    }
  }

  /// Manual-entry modal hosting the [ManualScoringInput] keypad — the
  /// camera-first replacement for the always-visible grid. Submits the picked
  /// segment as the next dart of the turn.
  void _showEntrySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                AppLocalizations.of(context).gameEnterDart,
                style: AppTextStyles.titleMedium,
              ),
            ),
            SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.55,
              // Watch the live turn so the grid disables if the turn ends while
              // the sheet is open (e.g. the camera fills the 3rd dart) — guards
              // against submitting to a closed turn.
              child: Consumer(
                builder: (ctx, ref, _) {
                  final s = ref.watch(activeGameProvider(widget.gameId)).value;
                  final active =
                      s != null &&
                      !s.gameState.isComplete &&
                      s.gameState.turnActive;
                  return ManualScoringInput(
                    enabled: active,
                    onSegmentTapped: (segment) {
                      // A manual entry means the camera missed this dart —
                      // capture the frame as labelled training data (#537).
                      ref
                          .read(activeCaptureCorrectionSinkProvider)
                          ?.captureManualEntry(segment: segment);
                      ref
                          .read(activeGameProvider(widget.gameId).notifier)
                          .processDart(segment);
                      Navigator.of(sheetContext).pop();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEndGameDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => EndGameDialogWidget(
        onConfirm: () async {
          Navigator.of(dialogContext).pop();
          await ref.read(activeGameProvider(widget.gameId).notifier).endGame();
          if (!context.mounted) return;
          context.go(GameRoutes.home);
        },
        onCancel: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }
}

// ── Private widgets ────────────────────────────────────────────────────────────

/// Camera-first checkout banner (#478): the suggestion is at-distance
/// readable (the player stands at the oche, ~2.4 m from the mounted phone).
/// The manual board shows the route inside its spotlight card instead.
class _CheckoutBanner extends StatelessWidget {
  const _CheckoutBanner({
    required this.score,
    required this.outStrategy,
    required this.dartsThrownInTurn,
  });

  final int score;
  final String outStrategy;
  final int dartsThrownInTurn;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Only surface suggestions reachable with the darts left in this turn —
    // a 3-dart route is misleading on the 3rd dart of a turn (#367).
    final suggestion = reachableCheckoutSuggestion(
      score,
      outStrategy,
      dartsThrownInTurn,
    );
    final highlight = suggestion != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: highlight ? 2 : 0,
                color: cs.primaryFixed,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  // At 412px (Pixel 6A) the long suggestion-hint text used
                  // to butt up against the CHECKOUT label with no visible
                  // gap ("CHECKOUTSuggestions appear..."). Add a 12px gap
                  // and let the suggestion text ellipsise so the two labels
                  // never collide (#330).
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLocalizations.of(context).gameCheckoutBandLabel,
                        style: AppTextStyles.labelMedium.copyWith(
                          // Dimmed while there is no reachable
                          // route, but at 0.8 it still reads on the
                          // light grey (3.1:1; 0.35 was 1.56:1).
                          color: highlight
                              ? cs.onSurfaceVariant
                              : cs.onSurfaceVariant.withValues(alpha: 0.8),
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          suggestion ??
                              AppLocalizations.of(context).gameCheckoutHint,
                          // The at-distance bump applies only to a REAL
                          // suggestion: the placeholder at headlineMedium
                          // ellipsised ("Suggestions app…") on a 412dp screen
                          // (device-verified on rc112), and it's not an
                          // at-distance info anyway.
                          style:
                              (highlight
                                      ? AppTextStyles.headlineMedium
                                      : AppTextStyles.labelLarge)
                                  .copyWith(
                                    // The route is accent TEXT: the neon
                                    // on dark, `primary` on light (the neon
                                    // is 1.16:1 on the light grey). The
                                    // placeholder is a full-opacity hint
                                    // (~4.5:1 on light; 0.25 was 1.36:1).
                                    color: highlight
                                        ? AppTheme.boardAccent(context)
                                        : cs.onSurfaceVariant,
                                  ),
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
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

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.canUndo,
    required this.canNext,
    required this.isMultiplayer,
    required this.pulseNext,
    required this.onUndo,
    required this.onNextRound,
  });

  final bool canUndo;
  final bool canNext;
  final bool isMultiplayer;
  final bool pulseNext;
  final VoidCallback onUndo;
  final VoidCallback onNextRound;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(
            alpha: AppTheme.opacityBottomBarBackground,
          ),
          border: Border(
            top: BorderSide(
              color: cs.surfaceContainer.withValues(
                alpha: AppTheme.opacityBottomBarTopEdge,
              ),
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
        child: Row(
          children: [
            // Undo — square button
            Opacity(
              opacity: canUndo ? 1.0 : 0.38,
              child: InkWell(
                onTap: canUndo ? onUndo : null,
                borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                splashColor: AppTheme.kineticSplashColor,
                highlightColor: AppTheme.kineticSplashColor,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(
                        alpha: AppTheme.opacityGhostBorderStrong,
                      ),
                    ),
                  ),
                  child: Icon(
                    Icons.undo,
                    color: cs.onSurface,
                    semanticLabel: l10n.gameUndoLastDart,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Next player / round — primary neon button
            Expanded(
              child: PulsingNextButtonWidget(
                label: isMultiplayer ? l10n.gameNextPlayer : l10n.gameNextRound,
                onPressed: canNext ? onNextRound : null,
                pulse: pulseNext,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

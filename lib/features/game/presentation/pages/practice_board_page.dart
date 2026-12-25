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
import '../../../../core/utils/constants.dart';
import '../../../../core/utils/screen_wakelock.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../domain/models/game_state.dart';
import '../providers/active_practice_provider.dart';
import '../sound/wire_game_sounds.dart';
import '../state/active_practice_state.dart';
import '../widgets/camera_first_body_widget.dart';
import '../widgets/catch40_visit_total.dart';
import '../widgets/checkout_practice_turn_total.dart';
import '../widgets/dartboard_highlight_widget.dart';
import '../widgets/end_game_dialog_widget.dart';
import '../widgets/game_status_bar_widget.dart';
import '../widgets/practice_input_buttons_widget.dart';
import '../widgets/practice_players_strip_widget.dart';
import '../widgets/practice_target_display_widget.dart';
import '../widgets/prominent_dart_band_widget.dart';
import '../widgets/pulsing_next_button_widget.dart';

enum _DrillAction { endDrill, settings, reportBug }

/// Routes auto-scorer-detected darts into the active practice game (#427).
/// `advanceTurn` backs the opt-in board-clear auto-advance; it no-ops when the
/// game is complete and bumps `activeTurnSignal` like the manual NEXT button so
/// the tracker's per-turn cap resets in lock-step. Practice is single-competitor
/// with no bust/leg/game-win modal to protect, so `isComplete` is the only guard.
class _PracticeDartInputSink implements DartInputSink {
  _PracticeDartInputSink(this._ref, this._gameId);
  final WidgetRef _ref;
  final String _gameId;

  @override
  void submitDart(String segment, {double? x, double? y}) => _ref
      .read(activePracticeProvider(_gameId).notifier)
      .processDart(segment, inputMethod: 'camera', x: x, y: y);

  @override
  void advanceTurn() {
    final s = _ref.read(activePracticeProvider(_gameId)).value;
    // No-op when complete, or when the current turn has no darts yet: Catch 40's
    // internal same-target auto-advance (inside processDart) already starts a
    // fresh turn, so a board-clear here would otherwise advance again and emit
    // a spurious 0-dart TurnEnded. That advance now bumps activeTurnSignal via
    // the board's listener (#807), which already disarms auto-advance; this
    // guard stays as defence in depth. Skipping here is safe: the auto-scorer
    // disarms on every board-clear, so a declined advance can't fire later in
    // the next turn (#805).
    if (s == null ||
        s.gameState.isComplete ||
        s.gameState.dartsThrownInTurn == 0) {
      return;
    }
    _ref.read(activePracticeProvider(_gameId).notifier).startNextTurn();
    _ref.read(activeTurnSignalProvider.notifier).bump();
  }
}

/// True when Catch 40 opened the second visit to the same target by itself
/// (#807): a dart was added to the target (darts-on-target went up) and the
/// turn came back fresh (0 darts, still active). `processDart` does this
/// without a NEXT tap, so the board must tell the auto-scorer the turn changed
/// or its 3-dart cap stays full for the whole second visit. Undo moves
/// darts-on-target down and NEXT TARGET resets it to 0, so neither matches;
/// a checkout ends the turn (`turnActive: false`) and waits for NEXT TARGET.
@visibleForTesting
bool catch40StartedNextVisit(GameState prev, GameState next) =>
    next.gameType == GameType.catch40 &&
    !next.isComplete &&
    next.turnActive &&
    next.dartsThrownInTurn == 0 &&
    next.catch40DartsOnTarget > prev.catch40DartsOnTarget;

/// Defer used by the Shanghai-on-final-dart path so the inline `_ShanghaiBonus`
/// banner (1300ms animation) finishes before we navigate away. All other
/// completion paths navigate immediately.
const Duration _shanghaiBonusNavDelay = Duration(milliseconds: 1300);

class PracticeBoardPage extends ConsumerStatefulWidget {
  const PracticeBoardPage({required this.gameId, super.key});

  final String gameId;

  @override
  ConsumerState<PracticeBoardPage> createState() => _PracticeBoardPageState();
}

class _PracticeBoardPageState extends ConsumerState<PracticeBoardPage> {
  /// Read lazily so widget callbacks never capture a notifier during build.
  ActivePracticeNotifier get _notifier =>
      ref.read(activePracticeProvider(widget.gameId).notifier);

  /// True from a dart-slot tap until its correction sheet closes. The tap
  /// awaits [ActivePracticeNotifier.canCorrectTurnDart] before the sheet (and
  /// its modal barrier) appears, so without this a fast double tap would stack
  /// two correction sheets.
  bool _correctionSheetBusy = false;

  @override
  void initState() {
    super.initState();
    ScreenWakelock.enable();
    // Register the auto-scorer→game emit sink (#427), post-frame to avoid
    // mutating a provider during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(activeDartInputSinkProvider.notifier)
            .bind(_PracticeDartInputSink(ref, widget.gameId));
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
    final l10n = AppLocalizations.of(context);

    // Sound effects: hit/miss per dart, bust on a Catch-40 bust.
    wireGameSounds(
      ref,
      activePracticeProvider(widget.gameId),
      gameStateOf: (s) => s?.gameState,
      bustOf: (s) => s?.showBust ?? false,
    );

    // Listen for natural completion transitions and navigate to the post-game
    // summary — mirroring x01/cricket boards. Manual "End Drill" also routes
    // to the post-game summary (#289/#291), but it does so explicitly from
    // the menu handler below: `endDrill()` sets `wasEndedManually: true` and
    // this listener no-ops for that case so the two navigations don't race.
    //
    // Shanghai-on-final-dart: when the inline `_ShanghaiBonus` banner is
    // still animating, delay the nav by 1.3s so the user sees the banner
    // before being whisked away.
    ref.listen<AsyncValue<ActivePracticeState?>>(
      activePracticeProvider(widget.gameId),
      (prev, next) {
        final prevValue = prev?.value;
        final nextValue = next.value;
        if (nextValue == null) return;
        if (nextValue.wasEndedManually) return;

        final gs = nextValue.gameState;
        final prevComplete = prevValue?.gameState.isComplete ?? false;
        if (prevComplete || !gs.isComplete) return;

        final delay =
            (gs.gameType == GameType.shanghai && nextValue.showShanghaiBonus)
            ? _shanghaiBonusNavDelay
            : Duration.zero;

        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (delay != Duration.zero) await Future.delayed(delay);
          if (!context.mounted) return;
          context.go(GameRoutes.postGame(widget.gameId));
        });
      },
    );

    // Catch 40 bust feedback (#325): flash a BUST snackbar when the
    // showBust flag transitions false→true, then clear the flag so it
    // doesn't fire again on unrelated rebuilds. Mirrors the x01 board's
    // bust handling.
    ref.listen<AsyncValue<ActivePracticeState?>>(
      activePracticeProvider(widget.gameId),
      (prev, next) {
        final prevShowBust = prev?.value?.showBust ?? false;
        final nextShowBust = next.value?.showBust ?? false;
        if (prevShowBust || !nextShowBust) return;

        final cs = Theme.of(context).colorScheme;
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
        Future.delayed(const Duration(seconds: 2), () {
          if (!context.mounted) return;
          ref
              .read(activePracticeProvider(widget.gameId).notifier)
              .dismissBust();
        });
      },
    );

    // Catch 40 opens the second visit to a target inside processDart, with no
    // NEXT tap: tell the auto-scorer the turn changed so its per-turn dart cap
    // and auto-advance arming reset, like X01's leg-change bump (#807).
    ref.listen<AsyncValue<ActivePracticeState?>>(
      activePracticeProvider(widget.gameId),
      (prev, next) {
        final prevGs = prev?.value?.gameState;
        final nextGs = next.value?.gameState;
        if (prevGs == null || nextGs == null) return;
        if (!catch40StartedNextVisit(prevGs, nextGs)) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          ref.read(activeTurnSignalProvider.notifier).bump();
        });
      },
    );

    final asyncState = ref.watch(activePracticeProvider(widget.gameId));
    final autoScoringOn = ref.watch(autoScoringEnabledProvider).value ?? false;
    final cameraPreview = ref.watch(boardCameraPreviewBuilderProvider);

    return asyncState.when(
      loading: () => const Scaffold(body: LoadingSpinnerWidget()),
      error: (err, _) => Scaffold(
        body: ErrorRetryWidget(
          title: l10n.gameDrillLoadFailed,
          message: '$err',
          onRetry: () => ref.invalidate(activePracticeProvider(widget.gameId)),
        ),
      ),
      data: (practiceState) {
        if (practiceState == null) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.gameNotFound),
                  TextButton(
                    onPressed: () => context.go(GameRoutes.home),
                    child: Text(l10n.commonBack),
                  ),
                ],
              ),
            ),
          );
        }

        final gs = practiceState.gameState;
        final cameraFirst = autoScoringOn && cameraPreview != null;
        final competitor = gs.competitors[gs.currentTurnIndex];
        final allDarts = competitor.dartThrows;
        final currentTurnDarts =
            gs.dartsThrownInTurn == 0 || allDarts.length < gs.dartsThrownInTurn
            ? <String>[]
            : allDarts.sublist(allDarts.length - gs.dartsThrownInTurn);
        final isAtc = gs.gameType == GameType.aroundTheClock;
        final isBobs27 = gs.gameType == GameType.bobs27;
        final isCatch40 = gs.gameType == GameType.catch40;
        final isShanghai = gs.gameType == GameType.shanghai;
        final isCheckout = gs.gameType == GameType.checkoutPractice;
        final doublesOnly = isAtc && gs.aroundTheClockVariant == 'doublesOnly';
        // Bob's 27 bumps `practiceRound` on the 3rd-dart scoring path inside
        // the engine, but the next TurnStarted (which resets the input grid)
        // only fires when the user taps NEXT ROUND. Between those two
        // moments the input grid is disabled (`dartsThrownInTurn == 3`) yet
        // the engine state already shows round N+1 — so we'd display the
        // *next* round's target / counter against a locked grid, making the
        // user think their input was silently swallowed (#258). Decrement
        // the displayed round during that gap so the UI stays on the
        // just-played round until the user explicitly advances.
        //
        // Checkout Practice doesn't track attempts in `practiceRound` (the
        // engine never bumps it — and Checkout Practice is NOT in the undo
        // use case's `_roundAdvancesOnTurnEnded` set, so its undo replay still
        // skips TurnEnded and would de-sync a `practiceRound`-derived counter),
        // so we derive the attempt number purely from `dartThrows.length` +
        // `dartsThrownInTurn`: every completed attempt fills 3 slots (the
        // engine pads bust/checkout dart sets to 3), and we step to the next
        // attempt only after the user taps NEXT ROUND
        // (`dartsThrownInTurn == 0` with `len > 0`) (#261).
        // The round-based engines (Shanghai, Catch 40, Count Up, Around the
        // Clock) advance round state inside `_applyTurnEnded` and don't need
        // this display adjustment: undo now replays their non-superseded
        // TurnEnded events, so `practiceRound`/`currentRoundInLeg` stays
        // authoritative across an undo (#656). Do not re-introduce a
        // skip-all-TurnEnded undo replay for those engines (see
        // `_roundAdvancesOnTurnEnded` in undo_last_dart_use_case.dart).
        final int displayedRound;
        if (isBobs27 && gs.dartsThrownInTurn >= 3) {
          displayedRound = competitor.practiceRound - 1;
        } else if (isCheckout) {
          final dartsCount = competitor.dartThrows.length;
          if (dartsCount == 0) {
            displayedRound = 1;
          } else {
            final completedAttempts = (dartsCount / 3).ceil();
            // Bump only when the previous attempt has been formally ended
            // via NEXT ROUND (dartsThrownInTurn back to 0 with darts on
            // record); otherwise we're still mid-attempt.
            displayedRound =
                completedAttempts + (gs.dartsThrownInTurn == 0 ? 1 : 0);
          }
        } else {
          displayedRound = competitor.practiceRound;
        }
        // Bob's 27: rounds 1–20 target the double of the round number; round 21
        // is the Double-Bull finale, whose board segment is 25 (#588). The
        // displayed round counter stays 1–21; only the *target segment* maps to
        // 25 so the input bar offers "Double Bull" and the label reads DB.
        final effectiveTarget = isBobs27
            ? (displayedRound > 20 ? 25 : displayedRound)
            : isShanghai
            ? displayedRound
            : isCheckout
            ? competitor.score
            : competitor.currentTarget;
        final roundScore = isCatch40
            ? _computeRoundScore(competitor.dartThrows, gs.dartsThrownInTurn)
            : 0;

        // Hoisted so camera-first can put it inside the content half of the
        // body (#769, #801): with the camera keeping a floor, everything the
        // game shows above it has to be able to cede.
        final targetDisplay = PracticeTargetDisplayWidget(
          gameType: gs.gameType,
          // Camera-first (#445): enlarge the key target to the hero size.
          heroSize: cameraFirst,
          currentTarget: effectiveTarget,
          practiceRound: displayedRound,
          totalRounds: _totalRounds(gs),
          score: competitor.score,
          // Multi-player ATC / Shanghai: surface whose turn it is
          // (#276). Solo drills pass null and keep the previous
          // target-only chrome.
          currentPlayerName: gs.competitors.length > 1 ? competitor.name : null,
          practiceAttempts: isCheckout
              // Per-round count, not session-cumulative (#328).
              // `dartsThrownInTurn` jumps to 3 on bust/checkout
              // because the engine pads the slots, so count the
              // non-empty entries in the trailing `dartsThrownInTurn`
              // slots of `dartThrows` to exclude sentinel pads
              // (consistent with the X01 board's per-turn dart-chip
              // logic).
              ? _checkoutDartsThisRound(competitor, gs)
              : competitor.practiceAttempts,
          practiceSuccesses: competitor.practiceSuccesses,
          roundScore: roundScore,
          catch40DartsOnTarget: gs.catch40DartsOnTarget,
          catch40TargetRemaining: gs.catch40TargetRemaining,
        );

        // Multi-player ATC / Shanghai: the non-active players' progress (ATC
        // current target, Shanghai score). Null for solo drills.
        final playersStrip = (isAtc || isShanghai) && gs.competitors.length > 1
            ? PracticePlayersStripWidget(
                players: [
                  for (int i = 0; i < gs.competitors.length; i++)
                    if (i != gs.currentTurnIndex)
                      (
                        name: gs.competitors[i].name,
                        value: isAtc
                            // ATC initialises currentTarget to 1; 0 is not
                            // a valid target, so fall back to the first.
                            ? (gs.competitors[i].currentTarget ?? 1)
                            : gs.competitors[i].score,
                      ),
                ],
              )
            : null;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, __) => _confirmBack(context),
          child: Scaffold(
            // The bar is the Scaffold's bottomNavigationBar, not the last
            // child of the body, so the BUST snackbar is laid out above it
            // and never covers or swallows a tap on Undo / NEXT.
            bottomNavigationBar: _BottomBar(
              gameType: gs.gameType,
              canUndo:
                  !gs.isComplete &&
                  (gs.dartsThrownInTurn > 0 ||
                      gs.competitors.any((c) => c.dartThrows.isNotEmpty)),
              // #627: NEXT ROUND is gated on ≥1 dart on every board (the
              // mis-tap guard first added for Shanghai/ATC in #289/#336 is
              // now consistent everywhere). Tapping with 0 darts would
              // silently hand the turn over (filling 3 MISS), which reads as
              // an accidental forfeit; a deliberate pass remains available by
              // throwing a MISS, then NEXT. 1–2 darts advance silently with
              // MISS-fill, no confirmation. Catch 40 uses NEXT TARGET
              // (`showNextTarget`) below, so this gate doesn't apply to it.
              showNextRound: !gs.isComplete && gs.dartsThrownInTurn > 0,
              showNextTarget:
                  isCatch40 &&
                  (gs.catch40TargetRemaining == 0 ||
                      gs.catch40DartsOnTarget >= 6) &&
                  !gs.isComplete,
              pulseNext: !gs.isComplete && !gs.turnActive,
              onUndo: () => _notifier.undoDart(),
              onNextRound: () async {
                await _notifier.startNextTurn();
                // Reset the auto-scorer's per-turn cap in lock-step (#380).
                ref.read(activeTurnSignalProvider.notifier).bump();
              },
            ),
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  AppHeader(
                    showBack: true,
                    onBack: () => _confirmBack(context),
                    trailing: PopupMenuButton<_DrillAction>(
                      icon: Icon(
                        Icons.more_vert,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      onSelected: (action) async {
                        switch (action) {
                          case _DrillAction.endDrill:
                            await _notifier.endDrill();
                            // After endDrill() the game is is_complete=true,
                            // so route to the post-game summary the same way
                            // a natural completion does — gives the user the
                            // hero card + per-player breakdown (and, for
                            // multi-player ATC/Shanghai, the podium added in
                            // #279/#296). Previously navigated to home, which
                            // dropped the drill on the floor with no feedback
                            // (#289, #291).
                            if (context.mounted) {
                              context.go(GameRoutes.postGame(widget.gameId));
                            }
                          case _DrillAction.settings:
                            if (context.mounted) {
                              context.push(GameRoutes.settings);
                            }
                          case _DrillAction.reportBug:
                            if (context.mounted) {
                              showReportBugDialog(context);
                            }
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: _DrillAction.endDrill,
                          // Multi-player ATC / Shanghai is a competitive game,
                          // not a solo drill — match the label to the context.
                          child: Text(
                            gs.competitors.length > 1
                                ? l10n.gameMenuEndGame
                                : l10n.gameMenuEndDrill,
                          ),
                        ),
                        // Settings entry so users don't have to abandon the
                        // drill to reach theme/preferences (#342). `push`
                        // (not `go`) preserves the active-game route so
                        // the back arrow returns to the board.
                        PopupMenuItem(
                          value: _DrillAction.settings,
                          child: Text(l10n.settingsTitle),
                        ),
                        // Report a Bug without leaving the drill (#688). Gated on
                        // crash reporting being active this run, like Settings.
                        if (isBugReportingAvailable())
                          PopupMenuItem(
                            value: _DrillAction.reportBug,
                            child: Text(l10n.settingsReportBug),
                          ),
                      ],
                    ),
                  ),
                  GameStatusBarWidget(
                    configLabel: _modeName(gs.gameType),
                    roundInLeg: displayedRound,
                    // Checkout Practice's `_totalRounds` is the success target,
                    // not an attempt cap — pairing it with the attempt-count
                    // numerator produced misleading "ROUND 4 / 3" output (#327).
                    // Drop the denominator here; success progress moves into
                    // the target display's secondary metric instead.
                    totalRounds: isCheckout ? null : _totalRounds(gs),
                    currentTurnDarts: currentTurnDarts,
                    // Camera-first (#445) hides the darts here — they move to the
                    // prominent dart band below. Manual practice corrects a dart
                    // by tapping it here, with the game's own picker (#799).
                    onDartTapped: gs.isComplete || cameraFirst
                        ? null
                        : (index) => _onManualDartTapped(
                            context,
                            gs,
                            index,
                            effectiveTarget,
                            doublesOnly,
                          ),
                    showDarts: !cameraFirst,
                    // Checkout Practice: a busted turn scored 0 — don't show the
                    // raw busted-dart sum in the readout (#604). Derived from
                    // the game state so it survives correction and resume.
                    turnBusted: checkoutPracticeTurnScoredZero(gs),
                    // Catch 40: a bust resets the remaining and the visit goes
                    // on, so the visit total counts only the darts after its
                    // latest bust (0 right after one), not the raw pin sum.
                    turnTotal: isCatch40 ? catch40VisitTotal(gs) : null,
                    // The pin sum is the turn's score only in the checkout
                    // drills (it comes off the remaining). Around the Clock,
                    // Bob's 27 and Shanghai score differently — hide it.
                    showTurnTotal: isCatch40 || isCheckout,
                  ),
                  // Camera-first hides the aim dartboard (the camera IS the board).
                  if (!cameraFirst)
                    Expanded(
                      child: DartboardHighlightWidget(
                        // The highlight widget treats null as the bull; map Bob's
                        // 27's bull-round segment (25) to null so the finale lights
                        // up the bullseye, not a (non-existent) number 25 (#588).
                        currentTarget: (isBobs27 && effectiveTarget == 25)
                            ? null
                            : effectiveTarget,
                        doublesOnly: doublesOnly,
                        bobs27: isBobs27,
                        noHighlight: isCatch40 || isCheckout,
                      ),
                    ),
                  if (!cameraFirst) targetDisplay,
                  if (isShanghai && !cameraFirst)
                    _ShanghaiBonus(show: practiceState.showShanghaiBonus),
                  // The other players' standing is on screen in both layouts:
                  // the board is read from the oche, so manual entry must not
                  // hide who is ahead (the X01 board shows every player too).
                  if (!cameraFirst) ?playersStrip,
                  // Camera-first (#445): the multi-player progress strip (ATC /
                  // Shanghai) → the prominent dart band → the camera region, which
                  // fills whatever height is left (#760). Manual entry / correction
                  // lives in the band's modal.
                  if (cameraFirst)
                    // The content keeps its natural height and never scrolls; the
                    // camera region gives way, down to a floor, and past that the
                    // content scales down to fit (#801).
                    Expanded(
                      child: CameraFirstBody(
                        camera: cameraPreview(context, widget.gameId),
                        content: [
                          targetDisplay,
                          if (isShanghai)
                            _ShanghaiBonus(
                              show: practiceState.showShanghaiBonus,
                            ),
                          ?playersStrip,
                          ProminentDartBandWidget(
                            currentTurnDarts: currentTurnDarts,
                            // A thrown slot opens correction; an empty slot opens manual
                            // entry for a dart the camera missed (#427).
                            onDartTapped: gs.isComplete
                                ? null
                                : (index) => _onSlotTapped(
                                    context,
                                    gs,
                                    index,
                                    effectiveTarget,
                                    doublesOnly,
                                  ),
                            tapEmptySlots: !gs.isComplete && gs.turnActive,
                          ),
                        ],
                      ),
                    )
                  else if (isCatch40 || isCheckout)
                    Expanded(
                      flex: 2,
                      child: PracticeInputButtonsWidget(
                        gameType: gs.gameType,
                        currentTarget: effectiveTarget,
                        doublesOnly: doublesOnly,
                        enabled:
                            !gs.isComplete &&
                            gs.dartsThrownInTurn < 3 &&
                            gs.turnActive,
                        onDartThrown: (seg) => _notifier.processDart(seg),
                      ),
                    )
                  else
                    PracticeInputButtonsWidget(
                      gameType: gs.gameType,
                      currentTarget: effectiveTarget,
                      doublesOnly: doublesOnly,
                      enabled: !gs.isComplete && gs.dartsThrownInTurn < 3,
                      onDartThrown: (seg) => _notifier.processDart(seg),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Camera-first dart-indicator tap (#427): a thrown slot opens correction,
  /// an empty slot opens manual entry for a dart the camera missed. Both open
  /// the same full-board picker (#799).
  ///
  /// A padded slot (a Checkout Practice visit that busted or checked out in
  /// under 3 darts) is drawn empty but holds no recorded dart: the visit is
  /// over, so the tap does nothing.
  Future<void> _onSlotTapped(
    BuildContext context,
    GameState gs,
    int index,
    int? effectiveTarget,
    bool doublesOnly,
  ) async {
    final notifier = ref.read(activePracticeProvider(widget.gameId).notifier);
    final l10n = AppLocalizations.of(context);
    if (index < gs.dartsThrownInTurn) {
      if (_correctionSheetBusy) return;
      _correctionSheetBusy = true;
      try {
        final canCorrect = await notifier.canCorrectTurnDart(index);
        if (!canCorrect || !context.mounted) return;
        // Correcting a recorded dart stays available after the turn ends
        // (turnActive == false once 3 darts are thrown) — #438.
        await _showSegmentSheet(
          context,
          title: l10n.gameCorrectDart(index + 1),
          gameType: gs.gameType,
          currentTarget: effectiveTarget,
          doublesOnly: doublesOnly,
          requireActiveTurn: false,
          fullBoard: true,
          onSegment: (seg) => notifier.correctTurnDart(index, seg),
        );
      } finally {
        _correctionSheetBusy = false;
      }
    } else {
      // Manual entry must not add a 4th dart, so it stays gated on the turn.
      _showSegmentSheet(
        context,
        title: l10n.gameEnterDart,
        gameType: gs.gameType,
        currentTarget: effectiveTarget,
        doublesOnly: doublesOnly,
        requireActiveTurn: true,
        fullBoard: true,
        onSegment: (seg) {
          // Manual entry = camera missed this dart; capture the frame as
          // labelled training data (#537).
          ref
              .read(activeCaptureCorrectionSinkProvider)
              ?.captureManualEntry(segment: seg);
          notifier.processDart(seg);
        },
      );
    }
  }

  /// Manual-mode status-bar dart tap (#799): correct a recorded dart of the
  /// current turn with the picker live entry uses — the target bar (ATC /
  /// Shanghai), the doubles bar (Bob's 27) or the board (Catch 40 / Checkout).
  /// Stays available after the 3rd dart, until NEXT ROUND (#438 parity).
  ///
  /// The bar must offer the target that dart was thrown at, not the live one:
  /// an Around the Clock hit has already advanced it. Shanghai and Bob's 27
  /// keep one target per turn, so [effectiveTarget] is already right.
  Future<void> _onManualDartTapped(
    BuildContext context,
    GameState gs,
    int index,
    int? effectiveTarget,
    bool doublesOnly,
  ) async {
    if (index >= gs.dartsThrownInTurn || _correctionSheetBusy) return;
    _correctionSheetBusy = true;
    try {
      final notifier =
          ref.read(activePracticeProvider(widget.gameId).notifier);
      // A padded slot after a short bust or checkout: no recorded dart.
      if (!await notifier.canCorrectTurnDart(index)) return;
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      final target = gs.gameType == GameType.aroundTheClock
          ? await notifier.targetBeforeTurnDart(index)
          : effectiveTarget;
      if (!context.mounted) return;
      await _showSegmentSheet(
        context,
        title: l10n.gameCorrectDart(index + 1),
        gameType: gs.gameType,
        currentTarget: target,
        doublesOnly: doublesOnly,
        requireActiveTurn: false,
        fullBoard: false,
        onSegment: (seg) => notifier.correctTurnDart(index, seg),
      );
    } finally {
      _correctionSheetBusy = false;
    }
  }

  /// Modal hosting the standard [PracticeInputButtonsWidget] — the camera-first
  /// replacement for the always-visible input. Watches the live turn so the
  /// buttons disable if the turn ends while the sheet is open.
  ///
  /// [requireActiveTurn] gates the buttons on `turnActive`: true for manual
  /// entry (must not add a 4th dart), false for correcting a recorded dart
  /// (allowed after the turn ends, before it is advanced — #438).
  ///
  /// [fullBoard] makes the sheet offer the full board picker instead of the
  /// game's own bar — camera-first entry and correction (#500, #799).
  Future<void> _showSegmentSheet(
    BuildContext context, {
    required String title,
    required GameType gameType,
    required int? currentTarget,
    required bool doublesOnly,
    required bool requireActiveTurn,
    required bool fullBoard,
    required void Function(String segment) onSegment,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(title, style: AppTextStyles.titleMedium),
            ),
            SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.55,
              child: Consumer(
                builder: (ctx, ref, _) {
                  final s = ref
                      .watch(activePracticeProvider(widget.gameId))
                      .value;
                  final active =
                      s != null &&
                      !s.gameState.isComplete &&
                      (!requireActiveTurn || s.gameState.turnActive);
                  return PracticeInputButtonsWidget(
                    gameType: gameType,
                    currentTarget: currentTarget,
                    doublesOnly: doublesOnly,
                    enabled: active,
                    fullBoard: fullBoard,
                    onDartThrown: (seg) {
                      onSegment(seg);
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

  void _confirmBack(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => EndGameDialogWidget(
        onConfirm: () async {
          Navigator.of(dialogContext).pop();
          // Mark the drill abandoned (winner=null) BEFORE navigating so the
          // route's `onExit` guard (_activePracticeExit) sees the game complete
          // in the DB and short-circuits instead of raising a second End Game
          // dialog (#706). Mirrors X01/Cricket. endDrill() sets
          // `wasEndedManually: true` in state, which the post-game-navigation
          // listener above checks (line 128) and no-ops on — so this exit goes
          // home, not to the post-game summary.
          await ref
              .read(activePracticeProvider(widget.gameId).notifier)
              .endDrill();
          if (!context.mounted) return;
          context.go(GameRoutes.home);
        },
        onCancel: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  static int _computeRoundScore(
    List<String> dartThrows,
    int dartsThrownInTurn,
  ) {
    if (dartsThrownInTurn == 0) return 0;
    final current = dartThrows.sublist(dartThrows.length - dartsThrownInTurn);
    return current.map(_dartScoreValue).fold(0, (a, b) => a + b);
  }

  static int _dartScoreValue(String s) {
    if (s == 'MISS') return 0;
    if (s == 'DB') return 50;
    if (s == 'SB') return 25;
    if (s.startsWith('D')) return int.parse(s.substring(1)) * 2;
    if (s.startsWith('T')) return int.parse(s.substring(1)) * 3;
    return int.parse(s);
  }

  static String _modeName(GameType type) => switch (type) {
    GameType.aroundTheClock => 'Around the Clock',
    GameType.bobs27 => "Bob's 27",
    GameType.shanghai => 'Shanghai',
    GameType.catch40 => 'Catch 40',
    GameType.checkoutPractice => 'Checkout Practice',
    _ => 'Practice',
  };

  static int? _totalRounds(GameState gs) => switch (gs.gameType) {
    GameType.aroundTheClock => null, // completion-based, no round limit
    GameType.bobs27 => 21,
    GameType.shanghai => gs.shanghaiTotalRounds,
    GameType.catch40 => 40,
    GameType.checkoutPractice => gs.checkoutTargetSuccesses,
    _ => null,
  };

  /// Darts thrown in the CURRENT checkout-practice round, excluding the
  /// engine's empty-slot sentinel pads that fire on bust or checkout. The
  /// engine sets `dartsThrownInTurn = 3` whenever it pads, so we use that
  /// as a slice into the trailing `dartThrows` entries and count only the
  /// non-empty ones (#328).
  static int _checkoutDartsThisRound(CompetitorState competitor, GameState gs) {
    final n = gs.dartsThrownInTurn;
    if (n == 0) return 0;
    final darts = competitor.dartThrows;
    if (darts.length < n) {
      // Defensive: alignment between dartsThrownInTurn and dartThrows.length
      // is an engine invariant. If it ever drifts, fall back to the
      // whole-list non-empty count rather than throwing.
      return darts.where((d) => d.isNotEmpty).length;
    }
    return darts.skip(darts.length - n).where((d) => d.isNotEmpty).length;
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.gameType,
    required this.canUndo,
    required this.showNextRound,
    required this.pulseNext,
    required this.onUndo,
    required this.onNextRound,
    this.showNextTarget = false,
  });

  final GameType gameType;
  final bool canUndo;
  final bool showNextRound;
  final bool showNextTarget;
  final bool pulseNext;
  final VoidCallback onUndo;
  final Future<void> Function() onNextRound;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final isCatch40 = gameType == GameType.catch40;

    final nextEnabled = isCatch40 ? showNextTarget : showNextRound;
    final nextLabel = isCatch40 ? l10n.gameNextTarget : l10n.gameNextRound;
    final VoidCallback? onNext = nextEnabled ? () => onNextRound() : null;

    return Container(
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
      child: SafeArea(
        top: false,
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
            // Next — wide primary neon button
            Expanded(
              child: PulsingNextButtonWidget(
                label: nextLabel,
                onPressed: onNext,
                pulse: pulseNext,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShanghaiBonus extends StatefulWidget {
  const _ShanghaiBonus({required this.show});

  final bool show;

  @override
  State<_ShanghaiBonus> createState() => _ShanghaiBonusState();
}

class _ShanghaiBonusState extends State<_ShanghaiBonus>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(
        milliseconds: 1600,
      ), // 300ms scale-in + 1000ms hold + 300ms fade
    );
    _scale = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(
          0.0,
          0.1875,
          curve: Curves.easeOut,
        ), // 0–300ms / 1600ms ≈ 0.1875
      ),
    );
    _opacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(
          0.8125,
          1.0,
          curve: Curves.easeIn,
        ), // 1300–1600ms / 1600ms ≈ 0.8125
      ),
    );
  }

  @override
  void didUpdateWidget(_ShanghaiBonus old) {
    super.didUpdateWidget(old);
    if (widget.show && !old.show) {
      if (MediaQuery.of(context).disableAnimations) {
        _ctrl.value = 0.0;
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) _ctrl.forward();
        });
      } else {
        _ctrl.forward(from: 0.0).then((_) {
          // controller is at 1.0, banner has faded out
        });
      }
    } else if (!widget.show && old.show) {
      _ctrl.reset();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.show && _ctrl.isDismissed) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final opacity = widget.show && _ctrl.isDismissed ? 1.0 : _opacity.value;
        final scale = widget.show && _ctrl.isDismissed ? 1.0 : _scale.value;
        return Opacity(
          opacity: opacity,
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'SHANGHAI!',
              style: AppTextStyles.displayLarge.copyWith(
                color: colorScheme.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

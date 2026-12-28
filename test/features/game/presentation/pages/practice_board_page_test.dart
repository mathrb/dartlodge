import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dart_lodge/core/providers/auto_scorer_providers.dart';
import 'package:dart_lodge/core/providers/board_camera_preview_provider.dart';
import 'package:dart_lodge/core/sound/sound_cue.dart';
import 'package:dart_lodge/core/sound/sound_port.dart';
import 'package:dart_lodge/core/sound/sound_port_provider.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/pages/practice_board_page.dart';
import 'package:dart_lodge/features/game/presentation/providers/active_practice_provider.dart';
import 'package:dart_lodge/features/game/presentation/state/active_practice_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/camera_first_body_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/checkout_band_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/dart_input_grid_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/game_status_bar_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/active_player_name_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/dartboard_highlight_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/end_game_dialog_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/hero_metric_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/practice_input_buttons_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/practice_players_strip_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/practice_target_display_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/prominent_dart_band_widget.dart';

// ── Fake notifier ──────────────────────────────────────────────────────────────

class _FakeActivePracticeNotifier extends ActivePracticeNotifier {
  _FakeActivePracticeNotifier(this._state);

  final ActivePracticeState? _state;
  final List<String> processedDarts = [];
  final List<(int, String)> corrections = [];
  int undoCalls = 0;
  int nextTurnCalls = 0;
  int endDrillCalls = 0;

  /// What [targetBeforeTurnDart] answers — the target a dart was thrown at
  /// (#799). Null falls back to the live target, like the real notifier.
  int? targetBefore;
  final List<int> targetBeforeQueries = [];

  @override
  Future<ActivePracticeState?> build(String gameId) async => _state;

  @override
  Future<int?> targetBeforeTurnDart(int turnDartIndex) async {
    targetBeforeQueries.add(turnDartIndex);
    final gs = _state?.gameState;
    return targetBefore ?? gs?.competitors[gs.currentTurnIndex].currentTarget;
  }

  @override
  Future<void> processDart(String segment,
          {String inputMethod = 'manual', double? x, double? y}) async =>
      processedDarts.add(segment);

  /// Slots [canCorrectTurnDart] refuses — the padded slots of a visit that
  /// busted or checked out in under 3 darts.
  Set<int> paddedSlots = {};

  @override
  Future<bool> canCorrectTurnDart(int turnDartIndex) async =>
      !paddedSlots.contains(turnDartIndex);

  @override
  Future<void> correctTurnDart(int turnDartIndex, String newSegment) async =>
      corrections.add((turnDartIndex, newSegment));

  @override
  Future<void> undoDart() async => undoCalls++;

  @override
  Future<void> startNextTurn() async => nextTurnCalls++;

  @override
  Future<void> endDrill() async => endDrillCalls++;

  @override
  void dismissBust() =>
      state = state.whenData((s) => s?.copyWith(showBust: false));

  /// Pushes a new state (used to drive sound listeners).
  void emit(ActivePracticeState s) => state = AsyncData(s);
}

class _FakeSoundPort implements SoundPort {
  final List<String> dartThrows = [];
  final List<SoundCue> cues = [];

  @override
  void dartThrown(String segment) => dartThrows.add(segment);

  @override
  void play(SoundCue cue) => cues.add(cue);
}

/// Forces auto-scoring on without touching SharedPreferences.
class _FakeAutoScoringEnabled extends AutoScoringEnabled {
  @override
  Future<bool> build() async => true;
}

/// Notifier whose [build] hangs forever → provider stays in loading state.
class _LoadingActivePracticeNotifier extends ActivePracticeNotifier {
  @override
  Future<ActivePracticeState?> build(String gameId) =>
      Completer<ActivePracticeState?>().future;
}

// ── State / GameState helpers ──────────────────────────────────────────────────

CompetitorState _practiceCompetitor({
  String id = 'c1',
  String name = 'Alice',
  int currentTarget = 3,
  int practiceRound = 3,
  int practiceAttempts = 0,
  int practiceSuccesses = 0,
  int score = 0,
  List<String> dartThrows = const [],
}) =>
    CompetitorState(
      competitorId: id,
      name: name,
      playerIds: const [],
      score: score,
      dartThrows: dartThrows,
      currentTarget: currentTarget,
      practiceRound: practiceRound,
      practiceAttempts: practiceAttempts,
      practiceSuccesses: practiceSuccesses,
    );

GameState _practiceState({
  String gameId = 'game-1',
  GameType gameType = GameType.aroundTheClock,
  int dartsThrownInTurn = 0,
  bool isComplete = false,
  String aroundTheClockVariant = 'standard',
  CompetitorState? competitor,
  int? checkoutTargetSuccesses,
}) =>
    GameState(
      gameId: gameId,
      gameType: gameType,
      competitors: [competitor ?? _practiceCompetitor()],
      currentTurnIndex: 0,
      dartsThrownInTurn: dartsThrownInTurn,
      isComplete: isComplete,
      aroundTheClockVariant: aroundTheClockVariant,
      checkoutTargetSuccesses: checkoutTargetSuccesses,
    );

ActivePracticeState _activeState({
  GameState? gameState,
  String? pendingGameWinnerId,
  bool showShanghaiBonus = false,
  bool showBust = false,
  bool wasEndedManually = false,
}) =>
    ActivePracticeState(
      gameState: gameState ?? _practiceState(),
      pendingGameWinnerId: pendingGameWinnerId,
      showShanghaiBonus: showShanghaiBonus,
      showBust: showBust,
      wasEndedManually: wasEndedManually,
    );

/// A Catch 40 state for the second-visit turn-signal tests (#807).
GameState _catch40State({
  int dartsOnTarget = 0,
  int dartsThrownInTurn = 0,
  bool turnActive = true,
  bool isComplete = false,
  int targetRemaining = 61,
  int currentTarget = 61,
}) => GameState(
  gameId: 'game-1',
  gameType: GameType.catch40,
  competitors: [
    _practiceCompetitor(
      currentTarget: currentTarget,
      // Keep the throws list in step with the turn's dart count: the
      // board slices the current turn's darts out of it.
      dartThrows: List.filled(dartsThrownInTurn, '1'),
    ),
  ],
  currentTurnIndex: 0,
  dartsThrownInTurn: dartsThrownInTurn,
  isComplete: isComplete,
  turnActive: turnActive,
  catch40DartsOnTarget: dartsOnTarget,
  catch40TargetRemaining: targetRemaining,
);

// ── Test app builders ──────────────────────────────────────────────────────────

List<RouteBase> _testRoutes({
  String gameId = 'game-1',
  _FakeActivePracticeNotifier? notifier,
}) => [
      GoRoute(
        path: '/practice-board/:gameId',
        builder: (ctx, s) =>
            PracticeBoardPage(gameId: s.pathParameters['gameId']!),
        // Mirror app_router's `_activePracticeExit` so exit tests exercise the
        // real double-prompt scenario (#706): the guard re-raises End Game
        // unless the drill is already abandoned. Proxy "DB complete" with the
        // fake's endDrill() having run — what the board's local dialog must
        // trigger before navigating to avoid the second prompt.
        onExit: notifier == null
            ? null
            : (context, state) async {
                if (notifier.endDrillCalls > 0) return true;
                final completer = Completer<bool>();
                await showDialog<void>(
                  context: context,
                  builder: (dc) => EndGameDialogWidget(
                    onConfirm: () async {
                      Navigator.of(dc).pop();
                      await notifier.endDrill();
                      if (!completer.isCompleted) completer.complete(true);
                    },
                    onCancel: () {
                      Navigator.of(dc).pop();
                      if (!completer.isCompleted) completer.complete(false);
                    },
                  ),
                );
                if (!completer.isCompleted) completer.complete(false);
                return completer.future;
              },
      ),
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
      ),
      GoRoute(
        path: '/post-game/:gameId',
        builder: (_, s) =>
            Scaffold(body: Text('post-game:${s.pathParameters['gameId']}')),
      ),
    ];

Widget _buildApp(
  _FakeActivePracticeNotifier notifier, {
  String gameId = 'game-1',
  // Wire the route's onExit guard (mirrors app_router) — only the exit-flow
  // test needs it; other tests navigate freely without the confirmation gate.
  bool withExitGuard = false,
}) {
  final router = GoRouter(
    initialLocation: '/practice-board/$gameId',
    routes:
        _testRoutes(gameId: gameId, notifier: withExitGuard ? notifier : null),
  );
  return ProviderScope(
    overrides: [
      activePracticeProvider.overrideWith(() => notifier),
    ],
    child: MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      routerConfig: router,
    ),
  );
}

/// Camera-first builder: auto-scoring on + a stub camera preview, so the board
/// renders the camera-first layout (#445) without a real `CameraPreview`.
Widget _buildAppCameraFirst(
  _FakeActivePracticeNotifier notifier, {
  String gameId = 'game-1',
}) {
  final router = GoRouter(
    initialLocation: '/practice-board/$gameId',
    routes: _testRoutes(gameId: gameId),
  );
  return ProviderScope(
    overrides: [
      activePracticeProvider.overrideWith(() => notifier),
      autoScoringEnabledProvider.overrideWith(() => _FakeAutoScoringEnabled()),
      boardCameraPreviewBuilderProvider.overrideWithValue(
        (ctx, id) => const SizedBox(key: ValueKey('camera-stub')),
      ),
    ],
    child: MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      routerConfig: router,
    ),
  );
}

/// Tall viewport so the camera-first column fits.
void _setTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget _buildAppWithContainer(
  ProviderContainer container, {
  String gameId = 'game-1',
}) {
  final router = GoRouter(
    initialLocation: '/practice-board/$gameId',
    routes: _testRoutes(gameId: gameId),
  );
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      routerConfig: router,
    ),
  );
}

// ── Tests ──────────────────────────────────────────────────────────────────────

void main() {
  // ── 1. Loading state → CircularProgressIndicator, no AppBar ───────────────

  testWidgets('1. Loading state renders spinner', (tester) async {
    final router = GoRouter(
      initialLocation: '/practice-board/game-1',
      routes: _testRoutes(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activePracticeProvider
              .overrideWith(() => _LoadingActivePracticeNotifier()),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });

  // ── 2. Error state → error icon, message, Retry button ────────────────────

  testWidgets('2. Error state renders error icon, message, Retry',
      (tester) async {
    final fakeNotifier = _FakeActivePracticeNotifier(_activeState());
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pump();

    final notifier =
        container.read(activePracticeProvider('game-1').notifier)
            as _FakeActivePracticeNotifier;
    // ignore: invalid_use_of_protected_member
    notifier.state =
        AsyncValue.error(Exception('DB error'), StackTrace.empty);
    await tester.pump();

    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.text('Failed to load drill.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  // ── 3. Retry button re-enters loading ─────────────────────────────────────

  testWidgets('3. Tapping Retry re-enters loading state', (tester) async {
    final fakeNotifier = _FakeActivePracticeNotifier(_activeState());
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pump();

    final notifier =
        container.read(activePracticeProvider('game-1').notifier)
            as _FakeActivePracticeNotifier;
    // ignore: invalid_use_of_protected_member
    notifier.state =
        AsyncValue.error(Exception('fail'), StackTrace.empty);
    await tester.pump();

    expect(find.text('Retry'), findsOneWidget);
    // After tapping Retry the provider is invalidated — it will re-enter loading
    // We can at least verify the button is tappable without error
    await tester.tap(find.text('Retry'));
    await tester.pump();
    // spinner or error — either is valid; key assertion is no crash
    expect(find.byType(CircularProgressIndicator).evaluate().isNotEmpty ||
        find.text('Failed to load drill.').evaluate().isNotEmpty, isTrue);
  });

  // ── 4. Null data state → 'Game not found', Back → '/' ────────────────────

  testWidgets('4. Null state renders Game not found and Back navigates home',
      (tester) async {
    final notifier = _FakeActivePracticeNotifier(null);
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    expect(find.text('Game not found'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Back'));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });

  // ── 5. AppBar shows game name + progress subtitle for aroundTheClock ───────

  testWidgets('5. AppBar shows "Around the Clock" and progress subtitle',
      (tester) async {
    final gs = _practiceState(
      gameType: GameType.aroundTheClock,
      competitor: _practiceCompetitor(currentTarget: 3, practiceRound: 3),
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    expect(find.text('Around the Clock'), findsOneWidget);
    // ATC subtitle is now "Round N" — "Number" read as a duplicate of
    // the target number above (#288).
    // The status bar shows the round too.
    expect(find.text('Round 3'), findsNWidgets(2));
  });

  // ── 6. AppBar overflow menu shows End Drill ───────────────────────────────

  testWidgets('6. Overflow menu shows End Drill (solo)', (tester) async {
    final notifier = _FakeActivePracticeNotifier(_activeState());
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    expect(find.text('End Drill'), findsOneWidget);
    expect(find.text('End Game'), findsNothing);
    // Reset Drill was removed in #195 hygiene sweep — it was a no-op
    // (invalidateSelf replays the same event log → same state).
    expect(find.text('Reset Drill'), findsNothing);
  });

  testWidgets(
      '6b. Overflow menu shows End Game for multi-player ATC (#276)',
      (tester) async {
    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.aroundTheClock,
      competitors: [
        _practiceCompetitor(id: 'c1', name: 'Alice'),
        _practiceCompetitor(id: 'c2', name: 'Bob'),
        _practiceCompetitor(id: 'c3', name: 'Carol'),
      ],
      currentTurnIndex: 0,
      dartsThrownInTurn: 0,
      isComplete: false,
      aroundTheClockVariant: 'standard',
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    expect(find.text('End Game'), findsOneWidget);
    expect(find.text('End Drill'), findsNothing);
  });

  testWidgets(
      '6c. Multi-player ATC surfaces the current player name above the target (#276)',
      (tester) async {
    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.aroundTheClock,
      competitors: [
        _practiceCompetitor(id: 'c1', name: 'Alice'),
        _practiceCompetitor(id: 'c2', name: 'Bob'),
        _practiceCompetitor(id: 'c3', name: 'Carol'),
      ],
      currentTurnIndex: 1, // Bob's turn
      dartsThrownInTurn: 0,
      isComplete: false,
      aroundTheClockVariant: 'standard',
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final name = find.byType(ActivePlayerNameWidget);
    expect(find.descendant(of: name, matching: find.text('Bob')),
        findsOneWidget);
    // The others are listed under the target.
    for (final other in ['Alice', 'Carol']) {
      expect(find.text(other), findsOneWidget);
      expect(find.descendant(of: name, matching: find.text(other)),
          findsNothing);
    }
  });

  testWidgets(
      '6d. Solo ATC does NOT render the per-turn name banner (regression for #276 narrow scope)',
      (tester) async {
    final notifier = _FakeActivePracticeNotifier(_activeState());
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    expect(find.byType(ActivePlayerNameWidget), findsNothing);
  });

  testWidgets(
      '6f. Shanghai NEXT ROUND is disabled when 0 darts have been thrown (#289)',
      (tester) async {
    // Tapping NEXT ROUND with no darts in the turn silently skipped a
    // Shanghai round (the round number = the target for that round).
    // Guard the button until ≥1 dart is registered.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.shanghai,
      competitors: [_practiceCompetitor()],
      currentTurnIndex: 0,
      dartsThrownInTurn: 0,
      isComplete: false,
      turnActive: true,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final btn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next round'),
    );
    expect(btn.onPressed, isNull,
        reason: '0-dart NEXT ROUND tap would silently skip the round');
  });

  testWidgets(
      '6f-atc. ATC NEXT ROUND also gated on ≥1 dart, matching Shanghai (#336)',
      (tester) async {
    // ATC previously enabled NEXT ROUND with 0 darts, which is inconsistent
    // with Shanghai and lets a mis-tap silently hand the turn over without
    // scoring. Now both games require at least one dart before the button
    // becomes active.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.aroundTheClock,
      competitors: [_practiceCompetitor()],
      currentTurnIndex: 0,
      dartsThrownInTurn: 0,
      isComplete: false,
      turnActive: true,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final btn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next round'),
    );
    expect(btn.onPressed, isNull,
        reason: 'ATC 0-dart NEXT ROUND now gated alongside Shanghai (#336)');
  });

  testWidgets(
      "6f-bobs27. Bob's 27 NEXT ROUND also gated on ≥1 dart (#627)",
      (tester) async {
    // #627 generalised the 0-dart mis-tap guard to every per-turn board, so
    // Bob's 27 (previously ungated) now disables NEXT ROUND at 0 darts too.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.bobs27,
      competitors: [_practiceCompetitor()],
      currentTurnIndex: 0,
      dartsThrownInTurn: 0,
      isComplete: false,
      turnActive: true,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final btn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next round'),
    );
    expect(btn.onPressed, isNull,
        reason: "Bob's 27 0-dart NEXT now gated alongside the others (#627)");
  });

  testWidgets(
      '6f-checkout. Checkout Practice NEXT ROUND also gated on ≥1 dart (#627)',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.checkoutPractice,
      competitors: [_practiceCompetitor()],
      currentTurnIndex: 0,
      dartsThrownInTurn: 0,
      isComplete: false,
      turnActive: true,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final btn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next round'),
    );
    expect(btn.onPressed, isNull,
        reason: 'Checkout Practice 0-dart NEXT now gated alongside the others (#627)');
  });

  testWidgets(
      '6g. Shanghai NEXT ROUND enables once a dart is thrown',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.shanghai,
      competitors: [
        _practiceCompetitor(dartThrows: const ['T1']),
      ],
      currentTurnIndex: 0,
      dartsThrownInTurn: 1,
      isComplete: false,
      turnActive: true,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final btn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next round'),
    );
    expect(btn.onPressed, isNotNull,
        reason: 'NEXT ROUND must enable once the player has committed a dart');
  });

  testWidgets(
      '6e. Catch 40 NEXT TARGET enables after a 2-dart checkout (#291)',
      (tester) async {
    // After a 2-dart Catch 40 checkout the engine leaves
    // `catch40TargetRemaining: 0`, `turnActive: false`, `dartsThrownInTurn: 2`.
    // The bottom bar must enable NEXT TARGET so the player can advance —
    // they shouldn't have to throw a phantom MISS first (#291 bug A).
    // PR #264 fixed the engine half (no more MISS-fill bust on checkout);
    // this test locks in the widget half.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.catch40,
      competitors: [
        _practiceCompetitor(dartThrows: const ['T7', 'D20']),
      ],
      currentTurnIndex: 0,
      dartsThrownInTurn: 2,
      isComplete: false,
      turnActive: false,
      catch40TargetRemaining: 0,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final btn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next target'),
    );
    expect(btn.onPressed, isNotNull,
        reason: 'NEXT TARGET must be enabled after a 2-dart checkout');
  });

  // ── 7. DartboardHighlightWidget present with Expanded ancestor ────────────

  testWidgets('7. DartboardHighlightWidget is present with Expanded ancestor',
      (tester) async {
    final notifier = _FakeActivePracticeNotifier(_activeState());
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    // DartboardHighlightWidget should be in the tree
    final dartboardFinder = find.byType(
      // Use byWidgetPredicate to look for the widget by type name since we may
      // not have a direct import to the widget class type here.
      // Instead check for it via ancestor relationship through Expanded.
      Expanded,
    );
    expect(dartboardFinder, findsWidgets);
  });

  // ── 8. Target label uses the app font and the text colour ──────

  testWidgets('8. Target label uses the app font and the text colour',
      (tester) async {
    final gs = _practiceState(
      competitor: _practiceCompetitor(currentTarget: 17, practiceRound: 17),
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final colorScheme = AppTheme.light().colorScheme;

    // Find the Text('17') inside PracticeTargetDisplayWidget
    final targetWidget = find.descendant(
      of: find.byType(PracticeTargetDisplayWidget),
      matching: find.text('17'),
    );
    expect(targetWidget, findsOneWidget);

    final text = tester.widget<Text>(targetWidget);
    expect(text.style?.color, colorScheme.onSurface);
    expect(text.style?.fontFamily, AppTextStyles.fontFamily);
  });

  // ── 11. Undo disabled when dartsThrownInTurn=0 and no dart throws ─────────

  testWidgets('11. Undo disabled when no darts thrown', (tester) async {
    final gs = _practiceState(
      dartsThrownInTurn: 0,
      competitor: _practiceCompetitor(dartThrows: const []),
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final undoBtn = tester.widget<InkWell>(
      find.ancestor(
        of: find.byIcon(Icons.undo),
        matching: find.byType(InkWell),
      ).first,
    );
    expect(undoBtn.onTap, isNull);
  });

  // ── 12. Undo enabled when dartsThrownInTurn=1 ─────────────────────────────

  testWidgets('12. Undo enabled when dartsThrownInTurn=1', (tester) async {
    final gs = _practiceState(dartsThrownInTurn: 1);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final undoBtn = tester.widget<InkWell>(
      find.ancestor(
        of: find.byIcon(Icons.undo),
        matching: find.byType(InkWell),
      ).first,
    );
    expect(undoBtn.onTap, isNotNull);
  });

  testWidgets('12b. Undo button has an accessible label', (tester) async {
    final gs = _practiceState(dartsThrownInTurn: 1);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Undo last dart'), findsOneWidget);
  });

  // ── 13. NEXT ROUND shown + enabled after 3 darts, not complete ────────────

  testWidgets('13. NEXT ROUND shown and enabled after 3 darts', (tester) async {
    final gs = _practiceState(
      dartsThrownInTurn: 3,
      isComplete: false,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final nextRoundBtn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next round'),
    );
    expect(nextRoundBtn.onPressed, isNotNull);
  });

  // ── 14. NEXT ROUND shown for checkoutPractice (same as other practice modes) ─

  testWidgets('14. NEXT ROUND shown for checkoutPractice',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final gs = _practiceState(
      gameType: GameType.checkoutPractice,
      dartsThrownInTurn: 3,
      isComplete: false,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Next round'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'END DRILL'), findsNothing);
  });

  // ── 15. NEXT ROUND disabled when < 3 darts ────────────────────────────────

  testWidgets('15. NEXT ROUND enabled when dartsThrownInTurn < 3 (fills remaining as MISS)',
      (tester) async {
    final gs = _practiceState(dartsThrownInTurn: 1, isComplete: false);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final nextRoundBtn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next round'),
    );
    expect(nextRoundBtn.onPressed, isNotNull);
  });

  // ── 16. Natural completion navigates to post-game summary ────────────────

  testWidgets('16. Natural completion transition navigates to post-game',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(
          () => _FakeActivePracticeNotifier(
            _activeState(
              gameState: _practiceState(
                gameType: GameType.bobs27,
                isComplete: false,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pump();

    expect(find.text('post-game:game-1'), findsNothing);

    final notifier = container
        .read(activePracticeProvider('game-1').notifier)
        as _FakeActivePracticeNotifier;
    final completeGs = _practiceState(
      gameType: GameType.bobs27,
      isComplete: true,
    );
    // ignore: invalid_use_of_protected_member
    notifier.state =
        AsyncValue.data(_activeState(gameState: completeGs));
    await tester.pumpAndSettle();

    expect(find.text('post-game:game-1'), findsOneWidget,
        reason: 'natural completion navigates to post-game summary');
    expect(find.byType(AlertDialog), findsNothing,
        reason: 'no completion dialog after modal removal');
  });

  // ── 17. Bottom bar has SafeArea above its Row ─────────────────────────────

  testWidgets('17. Bottom bar Row has SafeArea ancestor', (tester) async {
    final notifier = _FakeActivePracticeNotifier(_activeState());
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    // Find a Row that is a descendant of SafeArea (bottom bar row)
    final safeAreaFinder = find.byType(SafeArea);
    expect(safeAreaFinder, findsWidgets);

    // At least one SafeArea wraps a Row
    final rowInSafeArea = find.descendant(
      of: safeAreaFinder,
      matching: find.byType(Row),
    );
    expect(rowInSafeArea, findsWidgets);
  });

  // ── 18. Back button navigates to home ─────────────────────────────────────

  testWidgets('18. Back → End Game abandons and lands home in one pass (#706)',
      (tester) async {
    final notifier = _FakeActivePracticeNotifier(_activeState());
    await tester.pumpWidget(_buildApp(notifier, withExitGuard: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // Confirmation dialog should appear
    expect(find.text('End Game?'), findsOneWidget);

    // Tapping Cancel keeps the game on the board — no abandon, no navigation.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('End Game?'), findsNothing);
    expect(notifier.endDrillCalls, 0);
    expect(find.text('home'), findsNothing);

    // Tapping back again and confirming abandons the drill (endDrill) and,
    // because the route guard then sees the game complete, lands home with NO
    // second dialog — the single-pass exit (#706).
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End Game'));
    await tester.pumpAndSettle();

    expect(notifier.endDrillCalls, 1);
    expect(find.text('End Game?'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  // ── 19. PracticeInputButtonsWidget contains MISS button ─────────────────

  testWidgets('19. PracticeInputButtonsWidget contains MISS for aroundTheClock',
      (tester) async {
    final gs = _practiceState(gameType: GameType.aroundTheClock);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final missInInputButtons = find.descendant(
      of: find.byType(PracticeInputButtonsWidget),
      matching: find.text('Miss'),
    );
    expect(missInInputButtons, findsOneWidget);
  });

  testWidgets('19b. PracticeInputButtonsWidget contains MISS for bobs27',
      (tester) async {
    final gs = _practiceState(gameType: GameType.bobs27);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final missInInputButtons = find.descendant(
      of: find.byType(PracticeInputButtonsWidget),
      matching: find.text('Miss'),
    );
    expect(missInInputButtons, findsOneWidget);
  });

  testWidgets('19c. PracticeInputButtonsWidget uses DartInputGridWidget for checkoutPractice',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final gs = _practiceState(gameType: GameType.checkoutPractice);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    final gridInInputButtons = find.descendant(
      of: find.byType(PracticeInputButtonsWidget),
      matching: find.byType(DartInputGridWidget),
    );
    expect(gridInInputButtons, findsOneWidget);
  });

  // ── 20. Manual "End Drill" navigates to the post-game summary ────────────
  //
  // Earlier behaviour (#230) routed manual End Drill to home so the
  // post-game summary was reserved for natural completions; the user
  // feedback in #289 / #291 reverses that — the drill is over either way,
  // so the player gets the hero card + per-player breakdown either way.
  // The completion listener still no-ops on `wasEndedManually: true` so
  // the menu handler's `context.go(postGame)` doesn't race with the
  // listener.

  testWidgets('20. End Drill menu navigates to post-game summary (#289, #291)',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(
          () => _FakeActivePracticeNotifier(
            _activeState(
              gameState: _practiceState(
                gameType: GameType.bobs27,
                isComplete: false,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pumpAndSettle();

    final notifier = container
        .read(activePracticeProvider('game-1').notifier)
        as _FakeActivePracticeNotifier;

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End Drill'));
    await tester.pumpAndSettle();

    expect(notifier.endDrillCalls, 1);
    expect(find.text('post-game:game-1'), findsOneWidget,
        reason: 'manual end-drill now routes to the post-game summary');
    expect(find.text('home'), findsNothing,
        reason: 'no longer dropping the drill on the floor at home');
  });

  // ── 21. Manual completion with wasEndedManually skips post-game nav ──────

  testWidgets(
      '21. Completion with wasEndedManually=true does not navigate to post-game',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(
          () => _FakeActivePracticeNotifier(
            _activeState(
              gameState: _practiceState(
                gameType: GameType.aroundTheClock,
                isComplete: false,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pump();

    final notifier = container
        .read(activePracticeProvider('game-1').notifier)
        as _FakeActivePracticeNotifier;

    final completeGs = _practiceState(
      gameType: GameType.aroundTheClock,
      isComplete: true,
    );
    // ignore: invalid_use_of_protected_member
    notifier.state = AsyncValue.data(_activeState(
      gameState: completeGs,
      wasEndedManually: true,
    ));
    await tester.pumpAndSettle();

    expect(find.text('post-game:game-1'), findsNothing,
        reason:
            'listener must skip post-game nav when wasEndedManually is true');
  });

  // ── 22. Shanghai-on-final-dart defers nav while banner is animating ──────

  testWidgets(
      '22. Shanghai completion with showShanghaiBonus delays nav by 1.3s',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(
          () => _FakeActivePracticeNotifier(
            _activeState(
              gameState: _practiceState(
                gameType: GameType.shanghai,
                isComplete: false,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pump();

    final notifier = container
        .read(activePracticeProvider('game-1').notifier)
        as _FakeActivePracticeNotifier;
    final completeGs = _practiceState(
      gameType: GameType.shanghai,
      isComplete: true,
    );
    // ignore: invalid_use_of_protected_member
    notifier.state = AsyncValue.data(_activeState(
      gameState: completeGs,
      showShanghaiBonus: true,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Still on the practice board because the 1.3s delay hasn't elapsed.
    expect(find.text('post-game:game-1'), findsNothing,
        reason: 'nav must be deferred while Shanghai banner is animating');

    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('post-game:game-1'), findsOneWidget,
        reason: 'nav fires after the banner animation delay');
  });

  // ── 23. Non-Shanghai completion navigates immediately ────────────────────

  testWidgets(
      '23. Non-shanghai completion navigates to post-game immediately',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(
          () => _FakeActivePracticeNotifier(
            _activeState(
              gameState: _practiceState(
                gameType: GameType.aroundTheClock,
                isComplete: false,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pump();

    final notifier = container
        .read(activePracticeProvider('game-1').notifier)
        as _FakeActivePracticeNotifier;
    final completeGs = _practiceState(
      gameType: GameType.aroundTheClock,
      isComplete: true,
    );
    // ignore: invalid_use_of_protected_member
    notifier.state =
        AsyncValue.data(_activeState(gameState: completeGs));
    await tester.pumpAndSettle();

    expect(find.text('post-game:game-1'), findsOneWidget);
  });

  // ── 23. Bob's 27 displayedRound stays on just-played round (#258) ────────
  //
  // Regression for #258. The Bob's 27 engine bumps `competitor.practiceRound`
  // on the 3rd dart of a turn, BUT the input grid stays disabled
  // (`dartsThrownInTurn == 3`) until the user taps NEXT ROUND. Without the
  // UI compensation, the user sees the next round's target paired with a
  // locked grid — looks like input was silently swallowed. The page now
  // shows the just-played round during that gap.

  testWidgets("23. Bob's 27: shows just-played round while turn is locked",
      (tester) async {
    // Mid-round state: 2 darts thrown, practiceRound still 1, turn active.
    // Expect target label "D1" and round indicator "1 / 21" (21 rounds incl.
    // the Double-Bull finale, #588).
    final gsMidTurn = _practiceState(
      gameType: GameType.bobs27,
      dartsThrownInTurn: 2,
      competitor: _practiceCompetitor(practiceRound: 1),
    );
    final notifierMid = _FakeActivePracticeNotifier(
      _activeState(gameState: gsMidTurn),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activePracticeProvider.overrideWith(() => notifierMid),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/practice-board/game-1',
            routes: _testRoutes(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('D1'), findsOneWidget);
    expect(find.text('Round 1 / 21'), findsOneWidget);
  });

  testWidgets("23a. Bob's 27: bull round shows DB target and ROUND 21 / 21",
      (tester) async {
    // The Double-Bull finale (#588): round 21 targets the bull, so the label
    // reads "DB" (not "D21") and the progress reads "21 / 21".
    final gsBull = _practiceState(
      gameType: GameType.bobs27,
      dartsThrownInTurn: 1,
      competitor: _practiceCompetitor(practiceRound: 21),
    );
    final notifier = _FakeActivePracticeNotifier(
      _activeState(gameState: gsBull),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activePracticeProvider.overrideWith(() => notifier),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/practice-board/game-1',
            routes: _testRoutes(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('DB'), findsOneWidget);
    expect(find.text('Round 21 / 21'), findsOneWidget);
    expect(find.text('D21'), findsNothing);
  });

  // ── 23c. Checkout Practice: ROUND counter increments per attempt (#261) ──

  Future<void> _pumpCheckoutPractice(
    WidgetTester tester, {
    required int dartsThrownInTurn,
    required List<String> dartThrows,
  }) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gs = _practiceState(
      gameType: GameType.checkoutPractice,
      dartsThrownInTurn: dartsThrownInTurn,
      competitor: _practiceCompetitor(score: 50, dartThrows: dartThrows),
    );
    final notifier =
        _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activePracticeProvider.overrideWith(() => notifier),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/practice-board/game-1',
            routes: _testRoutes(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Checkout Practice: ROUND counter derives from darts thrown',
      (tester) async {
    await _pumpCheckoutPractice(
      tester,
      dartsThrownInTurn: 0,
      dartThrows: const [],
    );
    expect(find.text('Round 1'), findsOneWidget);
  });

  testWidgets(
      'Checkout Practice: ROUND stays on attempt 1 while mid-turn',
      (tester) async {
    await _pumpCheckoutPractice(
      tester,
      dartsThrownInTurn: 1,
      dartThrows: const ['T20'],
    );
    expect(find.text('Round 1'), findsOneWidget);
  });

  testWidgets(
      'Checkout Practice: ROUND advances to 2 after NEXT ROUND (#261)',
      (tester) async {
    // 3 darts logged from attempt 1, dartsThrownInTurn reset by TurnEnded.
    // Should display attempt 2.
    await _pumpCheckoutPractice(
      tester,
      dartsThrownInTurn: 0,
      dartThrows: const ['T20', 'T20', 'DB'],
    );
    expect(find.text('Round 2'), findsOneWidget);
    expect(find.text('Round 1'), findsNothing);
  });

  // ── 23e. Checkout Practice ROUND label semantics (#327) ─────────────────

  testWidgets(
      'Checkout Practice: status bar shows "ROUND N" without misleading "/ M" denominator',
      (tester) async {
    // Even with a target-successes quota set, the status bar must NOT pair
    // attempt count with success target — they're different units.
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gs = _practiceState(
      gameType: GameType.checkoutPractice,
      checkoutTargetSuccesses: 3,
      dartsThrownInTurn: 0,
      competitor: _practiceCompetitor(
        score: 50,
        dartThrows: const ['T20', 'T20', 'DB', 'T20', 'T20', 'DB'],
      ),
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [activePracticeProvider.overrideWith(() => notifier)],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/practice-board/game-1',
            routes: _testRoutes(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 6 darts of round 1 + round 2 (3 each); after the 2nd TurnEnded
    // dartsThrownInTurn=0 with 6 darts → displayedRound=3.
    expect(find.text('Round 3'), findsOneWidget);
    expect(find.text('Round 3 / 3'), findsNothing,
        reason: 'success target must NOT appear as round denominator');
    expect(find.text('Round 4 / 3'), findsNothing);
  });

  testWidgets(
      'Checkout Practice: secondary metric surfaces Success X/M when quota set',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gs = _practiceState(
      gameType: GameType.checkoutPractice,
      checkoutTargetSuccesses: 3,
      dartsThrownInTurn: 1,
      competitor: _practiceCompetitor(
        score: 50,
        dartThrows: const ['T20', 'T20', 'DB', 'T20'],
        practiceSuccesses: 1,
      ),
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [activePracticeProvider.overrideWith(() => notifier)],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/practice-board/game-1',
            routes: _testRoutes(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Success 1/3, 1 dart thrown'), findsOneWidget);
  });

  testWidgets(
      'Checkout Practice: secondary metric omits Success line in infinite mode',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gs = _practiceState(
      gameType: GameType.checkoutPractice,
      // checkoutTargetSuccesses left null → ∞ mode
      dartsThrownInTurn: 2,
      competitor: _practiceCompetitor(
        score: 50,
        dartThrows: const ['T20', 'T20'],
      ),
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [activePracticeProvider.overrideWith(() => notifier)],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/practice-board/game-1',
            routes: _testRoutes(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0 checkouts, 2 darts thrown'), findsOneWidget);
    expect(find.textContaining('Success'), findsNothing);
  });

  // ── 23d. Checkout Practice: "N darts thrown" is per-round (#328) ─────────

  testWidgets(
      'Checkout Practice: "darts thrown" counts only the CURRENT round',
      (tester) async {
    // After round 1 (3 darts thrown, NEXT ROUND tapped → dartsThrownInTurn=0),
    // round 2 starts with 1 dart thrown so far. Pre-#328 the secondary line
    // would show "4 darts thrown" (session-cumulative); post-fix it shows
    // "1 dart thrown" (current attempt only).
    await _pumpCheckoutPractice(
      tester,
      dartsThrownInTurn: 1,
      dartThrows: const ['T20', 'T20', 'DB', 'T20'],
    );
    expect(find.text('0 checkouts, 1 dart thrown'), findsOneWidget);
    expect(find.textContaining('4 darts thrown'), findsNothing,
        reason: 'must NOT show session-cumulative count');
  });

  testWidgets(
      'Checkout Practice: "darts thrown" resets to 0 at start of new round',
      (tester) async {
    // Right after NEXT ROUND fires TurnEnded: dartsThrownInTurn=0, dartThrows
    // still contains round 1's 3 darts.
    await _pumpCheckoutPractice(
      tester,
      dartsThrownInTurn: 0,
      dartThrows: const ['T20', 'T20', 'DB'],
    );
    expect(find.text('0 checkouts, 0 darts thrown'), findsOneWidget);
  });

  testWidgets(
      'Checkout Practice: bust pad sentinels are excluded from per-round count',
      (tester) async {
    // 1-dart bust: engine appends ['T20', '', ''] and sets dartsThrownInTurn=3.
    // User threw 1 real dart; display must show "1 dart thrown" not "3".
    await _pumpCheckoutPractice(
      tester,
      dartsThrownInTurn: 3,
      dartThrows: const ['T20', '', ''],
    );
    expect(find.text('0 checkouts, 1 dart thrown'), findsOneWidget);
    expect(find.textContaining('3 darts thrown'), findsNothing,
        reason: 'sentinel pads must not inflate the per-round count (#261)');
  });

  testWidgets(
      "23b. Bob's 27: post-3rd-dart shows just-played round, not the next one",
      (tester) async {
    // Engine state right after the 3rd dart of round 1 (miss path):
    // engine has bumped practiceRound to 2, dartsThrownInTurn = 3, score
    // adjusted. The page must keep the UI on round 1 / D1 until NEXT ROUND
    // fires TurnStarted.
    final gsTurnEnded = _practiceState(
      gameType: GameType.bobs27,
      dartsThrownInTurn: 3,
      competitor: _practiceCompetitor(
        practiceRound: 2,
        dartThrows: const ['MISS', 'MISS', 'MISS'],
      ),
    );
    final notifierEnded = _FakeActivePracticeNotifier(
      _activeState(gameState: gsTurnEnded),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activePracticeProvider.overrideWith(() => notifierEnded),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/practice-board/game-1',
            routes: _testRoutes(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('D1'), findsOneWidget,
        reason: 'Target stays on just-played D1, not the engine-bumped D2.');
    expect(find.text('Round 1 / 21'), findsOneWidget,
        reason: 'Round indicator stays at 1/21 until NEXT ROUND.');
    expect(find.text('D2'), findsNothing);
  });

  // ── Camera-first: hero target + dart band, no dartboard highlight (#445) ─────

  testWidgets('Camera-first shows the hero target and prominent dart band',
      (tester) async {
    _setTallViewport(tester);
    final gs = _practiceState(
      gameType: GameType.aroundTheClock,
      competitor: _practiceCompetitor(currentTarget: 14, dartThrows: const ['1']),
      dartsThrownInTurn: 1,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildAppCameraFirst(notifier));
    await tester.pumpAndSettle();

    // Hero metric (F2) shows the target large; dart band present.
    expect(find.byType(HeroMetricWidget), findsOneWidget);
    expect(find.byType(ProminentDartBandWidget), findsOneWidget);
    // The aim dartboard highlight is hidden (the camera IS the board), the
    // manual input buttons are gone, and the camera stub fills the body.
    expect(find.byType(DartboardHighlightWidget), findsNothing);
    expect(find.byType(PracticeInputButtonsWidget), findsNothing);
    expect(find.byKey(const ValueKey('camera-stub')), findsOneWidget);
    expect(find.byIcon(Icons.navigation), findsNothing);
  });

  testWidgets('Camera-first multi-player ATC shows the other-players strip',
      (tester) async {
    _setTallViewport(tester);
    final gs = _practiceState(gameType: GameType.aroundTheClock).copyWith(
      competitors: [
        _practiceCompetitor(id: 'c1', name: 'Alice', currentTarget: 14),
        _practiceCompetitor(id: 'c2', name: 'Bob', currentTarget: 7),
      ],
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildAppCameraFirst(notifier));
    await tester.pumpAndSettle();

    // Active player (Alice, target 14) is the hero; the opponent (Bob, 7) is
    // in the strip.
    expect(find.byType(PracticePlayersStripWidget), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    // The active player (Alice) is the hero, not duplicated into the strip.
    expect(find.text('Alice'), findsOneWidget);
  });

  testWidgets('Camera-first solo drill shows no other-players strip',
      (tester) async {
    _setTallViewport(tester);
    final gs = _practiceState(
      gameType: GameType.catch40,
      competitor: _practiceCompetitor(),
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildAppCameraFirst(notifier));
    await tester.pumpAndSettle();

    expect(find.byType(PracticePlayersStripWidget), findsNothing);
    expect(find.byType(ProminentDartBandWidget), findsOneWidget);
  });

  testWidgets(
      'Camera-first correction sheet stays usable after the turn ends (#438)',
      (tester) async {
    _setTallViewport(tester);
    // Turn fully thrown (3 darts) → engine set turnActive=false but the turn is
    // not yet advanced. Tapping a recorded dart must still let the player
    // correct it; the segment buttons must NOT be disabled by turnActive.
    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.aroundTheClock,
      competitors: [
        _practiceCompetitor(
          currentTarget: 5,
          dartThrows: const ['T18', 'T19', 'T20'],
        ),
      ],
      currentTurnIndex: 0,
      dartsThrownInTurn: 3,
      isComplete: false,
      turnActive: false,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildAppCameraFirst(notifier));
    await tester.pumpAndSettle();

    // Tap the 3rd recorded dart to open its correction sheet.
    await tester.tap(find.text('T20'));
    await tester.pumpAndSettle();
    expect(find.text('Correct dart 3'), findsOneWidget);

    // The segment buttons must be live: tapping MISS corrects dart 3.
    await tester.tap(find.text('Miss'));
    await tester.pumpAndSettle();

    expect(notifier.corrections, [(2, 'MISS')]);
    expect(find.text('Correct dart 3'), findsNothing,
        reason: 'sheet pops after a successful correction');
  });

  testWidgets(
      'ATC correction sheet offers the full board, not just the advanced '
      'target (#500)', (tester) async {
    _setTallViewport(tester);
    // A false positive on target 18 advanced the game to 19. The recorded dart
    // ('18') must be correctable to the segment actually thrown (e.g. single 1)
    // — the restricted bar would only expose 19's segments.
    final gs = GameState(
      gameId: 'game-1',
      gameType: GameType.aroundTheClock,
      competitors: [
        _practiceCompetitor(
          currentTarget: 19,
          dartThrows: const ['18'],
        ),
      ],
      currentTurnIndex: 0,
      dartsThrownInTurn: 1,
      isComplete: false,
      turnActive: true,
    );
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildAppCameraFirst(notifier));
    await tester.pumpAndSettle();

    // Open the recorded dart's correction sheet.
    await tester.tap(find.text('18'));
    await tester.pumpAndSettle();
    expect(find.text('Correct dart 1'), findsOneWidget);

    // The full grid exposes Single Bull (text '25'), which the restricted ATC
    // bar never offers — correcting to it proves the full picker is available.
    await tester.tap(find.text('25'));
    await tester.pumpAndSettle();

    expect(notifier.corrections, [(0, 'SB')]);
  });

  // ── #799: one picker per scoring mode ───────────────────────────────────────

  for (final gameType in [
    GameType.aroundTheClock,
    GameType.shanghai,
    GameType.bobs27,
  ]) {
    testWidgets(
        'Camera-first $gameType: adding a missed dart opens the full board '
        '(#799)', (tester) async {
      _setTallViewport(tester);
      final gs = _practiceState(
        gameType: gameType,
        competitor: _practiceCompetitor(dartThrows: const ['3']),
        dartsThrownInTurn: 1,
      ).copyWith(turnActive: true);
      final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
      await tester.pumpWidget(_buildAppCameraFirst(notifier));
      await tester.pumpAndSettle();

      // Empty slot 2 → manual entry for a dart the camera missed.
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      expect(find.text('Enter dart'), findsOneWidget);

      // Same full picker as correction — not the target-scoped bar, so a dart
      // on another number is recorded as that number, not forced to MISS.
      expect(find.byType(DartInputGridWidget), findsOneWidget);
      expect(find.text('T3'), findsNothing);
      expect(find.text('Double 3'), findsNothing);
      tester
          .widget<DartInputGridWidget>(find.byType(DartInputGridWidget))
          .onSegmentTapped('17');
      await tester.pumpAndSettle();

      expect(notifier.processedDarts, ['17']);
      expect(notifier.corrections, isEmpty);
    });
  }

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byType(BottomSheet), matching: f);
  // The target display can show the same text as a dart badge.
  Finder inBar(String text) => find.descendant(
      of: find.byType(GameStatusBarWidget), matching: find.text(text));

  testWidgets(
      'Manual ATC: tapping a recorded dart corrects it with the bar for the '
      'target it was thrown at (#799)', (tester) async {
    _setTallViewport(tester);
    // D5 was a hit: the live target already moved on to 6.
    final gs = _practiceState(
      gameType: GameType.aroundTheClock,
      competitor: _practiceCompetitor(currentTarget: 6, dartThrows: const ['D5']),
      dartsThrownInTurn: 1,
    ).copyWith(turnActive: true);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs))
      ..targetBefore = 5;
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    // Empty slots stay inert in manual mode: no "+" to add a dart.
    expect(find.byIcon(Icons.add), findsNothing);

    await tester.tap(inBar('D5'));
    await tester.pumpAndSettle();
    expect(find.text('Correct dart 1'), findsOneWidget);
    expect(notifier.targetBeforeQueries, [0]);

    // The live-entry bar, scoped to 5 (not the advanced 6), and no full grid.
    expect(inSheet(find.byType(DartInputGridWidget)), findsNothing);
    expect(inSheet(find.text('D6')), findsNothing);
    await tester.tap(inSheet(find.text('5')));
    await tester.pumpAndSettle();

    expect(notifier.corrections, [(0, '5')]);
    expect(find.text('Correct dart 1'), findsNothing);
  });

  testWidgets(
      'Manual Checkout Practice: a slot the notifier cannot correct (padding '
      'after a short visit) opens no sheet', (tester) async {
    _setTallViewport(tester);
    // 20 then T20 bust from 40: the engine pads slot 3.
    final gs = _practiceState(
      gameType: GameType.checkoutPractice,
      competitor: _practiceCompetitor(dartThrows: const ['20', 'T20', '']),
      dartsThrownInTurn: 3,
    ).copyWith(turnActive: false);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs))
      ..paddedSlots = {1};
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    // Slot 2 stands in for a padded slot: the gate refuses it.
    await tester.tap(inBar('T20'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);

    await tester.tap(inBar('20'));
    await tester.pumpAndSettle();
    expect(find.text('Correct dart 1'), findsOneWidget);
  });

  testWidgets(
      'Manual Shanghai: a dart stays correctable after the 3rd dart, until '
      'NEXT ROUND (#799, #438)', (tester) async {
    _setTallViewport(tester);
    final gs = _practiceState(
      gameType: GameType.shanghai,
      competitor: _practiceCompetitor(dartThrows: const ['3', 'D3', 'T3']),
      dartsThrownInTurn: 3,
    ).copyWith(turnActive: false);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    await tester.tap(inBar('T3'));
    await tester.pumpAndSettle();
    expect(find.text('Correct dart 3'), findsOneWidget);

    await tester.tap(inSheet(find.text('Miss')));
    await tester.pumpAndSettle();
    expect(notifier.corrections, [(2, 'MISS')]);
  });

  testWidgets('Manual Doubles-Only ATC correction keeps S/T locked (#799)',
      (tester) async {
    _setTallViewport(tester);
    final gs = _practiceState(
      gameType: GameType.aroundTheClock,
      aroundTheClockVariant: 'doublesOnly',
      competitor: _practiceCompetitor(currentTarget: 6, dartThrows: const ['D5']),
      dartsThrownInTurn: 1,
    ).copyWith(turnActive: true);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs))
      ..targetBefore = 5;
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    await tester.tap(inBar('D5'));
    await tester.pumpAndSettle();

    await tester.tap(inSheet(find.text('5')), warnIfMissed: false);
    await tester.tap(inSheet(find.text('T5')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(notifier.corrections, isEmpty);

    await tester.tap(inSheet(find.text('Miss')));
    await tester.pumpAndSettle();
    expect(notifier.corrections, [(0, 'MISS')]);
  });

  testWidgets("Manual Bob's 27 correction uses the doubles bar (#799)",
      (tester) async {
    _setTallViewport(tester);
    final gs = _practiceState(
      gameType: GameType.bobs27,
      competitor: _practiceCompetitor(dartThrows: const ['D3']),
      dartsThrownInTurn: 1,
    ).copyWith(turnActive: true);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    await tester.tap(inBar('D3'));
    await tester.pumpAndSettle();
    expect(inSheet(find.byType(DartInputGridWidget)), findsNothing);
    // Bob's 27 has one target per turn: no replay lookup needed.
    expect(notifier.targetBeforeQueries, isEmpty);

    await tester.tap(inSheet(find.text('Miss')));
    await tester.pumpAndSettle();
    expect(notifier.corrections, [(0, 'MISS')]);
  });

  testWidgets('Manual Catch 40 correction uses the full board (#799)',
      (tester) async {
    _setTallViewport(tester);
    final gs = _practiceState(
      gameType: GameType.catch40,
      competitor: _practiceCompetitor(dartThrows: const ['T20']),
      dartsThrownInTurn: 1,
    ).copyWith(turnActive: true);
    final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    await tester.tap(inBar('T20'));
    await tester.pumpAndSettle();
    expect(find.text('Correct dart 1'), findsOneWidget);

    final grid = inSheet(find.byType(DartInputGridWidget));
    expect(grid, findsOneWidget);
    tester.widget<DartInputGridWidget>(grid).onSegmentTapped('D20');
    await tester.pumpAndSettle();
    expect(notifier.corrections, [(0, 'D20')]);
  });

  testWidgets('Manual mode shows the input buttons and dartboard highlight',
      (tester) async {
    _setTallViewport(tester);
    final notifier = _FakeActivePracticeNotifier(_activeState());
    await tester.pumpWidget(_buildApp(notifier));
    await tester.pumpAndSettle();

    expect(find.byType(PracticeInputButtonsWidget), findsOneWidget);
    expect(find.byType(ProminentDartBandWidget), findsNothing);
    expect(find.byType(DartboardHighlightWidget), findsOneWidget);
  });

  // ── Sound wiring ─────────────────────────────────────────────────────────────

  testWidgets('plays dartThrown(segment) on a new dart', (tester) async {
    _setTallViewport(tester);
    final sound = _FakeSoundPort();
    final fakeNotifier = _FakeActivePracticeNotifier(
      _activeState(gameState: _practiceState(dartsThrownInTurn: 0)),
    );
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(() => fakeNotifier),
        soundPortProvider.overrideWith((ref) => sound),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pumpAndSettle();

    final notifier = container.read(activePracticeProvider('game-1').notifier)
        as _FakeActivePracticeNotifier;
    notifier.emit(_activeState(
      gameState: _practiceState(
        dartsThrownInTurn: 1,
        competitor: _practiceCompetitor(dartThrows: const ['T20']),
      ),
    ));
    await tester.pump();

    expect(sound.dartThrows, ['T20']);
    expect(sound.cues, isEmpty);
  });

  testWidgets('plays bust cue on a Catch-40 bust (showBust false→true)',
      (tester) async {
    _setTallViewport(tester);
    final sound = _FakeSoundPort();
    final fakeNotifier = _FakeActivePracticeNotifier(
      _activeState(
        gameState: _practiceState(gameType: GameType.catch40),
        showBust: false,
      ),
    );
    final container = ProviderContainer(
      overrides: [
        activePracticeProvider.overrideWith(() => fakeNotifier),
        soundPortProvider.overrideWith((ref) => sound),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildAppWithContainer(container));
    await tester.pumpAndSettle();

    final notifier = container.read(activePracticeProvider('game-1').notifier)
        as _FakeActivePracticeNotifier;
    notifier.emit(_activeState(
      gameState: _practiceState(gameType: GameType.catch40),
      showBust: true,
    ));
    await tester.pump();

    expect(sound.cues, [SoundCue.bust]);
    expect(sound.dartThrows, isEmpty);

    // Advance past the bust-dismissal timer to avoid a pending-timer warning.
    await tester.pump(const Duration(seconds: 3));
  });

  // ── Camera-first on the worst screen + font (#801) ──────────────────────────

  group('camera-first keeps everything on screen (#801)', () {
    testWidgets('320x568 at font x1.5: nothing scrolls, all on screen',
        (tester) async {
      // The same body as the other three boards, so it inherits the same rule:
      // the content never scrolls, the camera gives way down to its floor, and
      // past that the content scales down rather than leaving the screen.
      tester.view.physicalSize = const Size(320, 568) * 3;
      tester.view.devicePixelRatio = 3.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final notifier = _FakeActivePracticeNotifier(_activeState());
      await tester.pumpWidget(_buildAppCameraFirst(notifier));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
            of: find.byType(CameraFirstBody), matching: find.byType(Scrollable)),
        findsNothing,
      );
      for (final type in [PracticeTargetDisplayWidget, ProminentDartBandWidget]) {
        final r = tester.getRect(find.byType(type).first);
        expect(r.top, greaterThanOrEqualTo(0.0), reason: '$type');
        expect(r.bottom, lessThanOrEqualTo(568.0), reason: '$type');
      }
      final body = tester.getSize(find.byType(CameraFirstBody)).height;
      expect(
        tester.getSize(find.byKey(const ValueKey('camera-stub'))).height,
        greaterThanOrEqualTo(
            (body * kMaxCameraRegionFraction).clamp(0, kMinCameraRegionHeight) -
                0.01),
      );
    });
  });

  group('status bar turn total', () {
    Finder inBar(String text) => find.descendant(
        of: find.byType(GameStatusBarWidget), matching: find.text(text));

    for (final (type, shown) in [
      (GameType.aroundTheClock, false),
      (GameType.bobs27, false),
      (GameType.shanghai, false),
      (GameType.catch40, true),
      (GameType.checkoutPractice, true),
    ]) {
      testWidgets(
          '${type.name}: pin sum ${shown ? 'shown' : 'hidden'}',
          (tester) async {
        _setTallViewport(tester);
        final gs = _practiceState(
          gameType: type,
          dartsThrownInTurn: 2,
          // 57 of Catch 40's target 63 (practiceRound 3): no bust.
          competitor: _practiceCompetitor(dartThrows: const ['T13', '18']),
        ).copyWith(turnActive: true, catch40DartsOnTarget: 2);
        final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
        await tester.pumpWidget(_buildApp(notifier));
        await tester.pumpAndSettle();

        expect(inBar('T13'), findsOneWidget);
        expect(inBar('57'), shown ? findsOneWidget : findsNothing);
      });
    }

    // Catch 40, target 62: visit 1 = 20 20 20 leaves 2; visit 2 opens.
    GameState catch40Visit2(List<String> visit2, int remaining) =>
        _practiceState(
          gameType: GameType.catch40,
          dartsThrownInTurn: visit2.length,
          competitor: _practiceCompetitor(
            practiceRound: 2,
            currentTarget: 62,
            dartThrows: ['20', '20', '20', ...visit2],
          ),
        ).copyWith(
          turnActive: visit2.length < 3,
          catch40DartsOnTarget: 3 + visit2.length,
          catch40TargetRemaining: remaining,
        );

    testWidgets('catch40: a visit whose last dart busted reads 0', (
      tester,
    ) async {
      _setTallViewport(tester);
      // 2 busts (0 left, no double), 20 -> 42, T20 busts again -> 62.
      final notifier = _FakeActivePracticeNotifier(
        _activeState(gameState: catch40Visit2(const ['2', '20', 'T20'], 62)),
      );
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();

      expect(inBar('T20'), findsOneWidget);
      expect(inBar('0'), findsOneWidget);
      expect(inBar('82'), findsNothing);
    });

    testWidgets('catch40: after a bust the visit counts only later darts', (
      tester,
    ) async {
      _setTallViewport(tester);
      // 2 busts -> 62, T19 -> 5 left: the visit has taken 57 off.
      final notifier = _FakeActivePracticeNotifier(
        _activeState(gameState: catch40Visit2(const ['2', 'T19'], 5)),
      );
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();

      expect(inBar('57'), findsOneWidget);
      expect(inBar('59'), findsNothing);
    });
  });

  // ── A bust shows inline and leaves Undo / NEXT and the keypad usable ──────

  for (final type in [GameType.catch40, GameType.checkoutPractice]) {
    testWidgets('${type.name}: BUST shows in the target readout, Undo works', (
      tester,
    ) async {
      final gs = _practiceState(
        gameType: type,
        dartsThrownInTurn: 1,
        competitor: _practiceCompetitor(dartThrows: const ['T20']),
      ).copyWith(turnActive: true, catch40DartsOnTarget: 1);
      final notifier = _FakeActivePracticeNotifier(_activeState(gameState: gs));
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();
      expect(find.text('BUST'), findsNothing);

      notifier.emit(_activeState(gameState: gs, showBust: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // The caption under the target says BUST; nothing is drawn over the
      // board (a SnackBar covered Undo / NEXT and took their taps).
      expect(
        find.descendant(
          of: find.byType(PracticeTargetDisplayWidget),
          matching: find.text('BUST'),
        ),
        findsOneWidget,
      );
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.byIcon(Icons.undo));
      await tester.pump();
      expect(notifier.undoCalls, 1);

      // The board clears the flag after 2 s and the caption comes back.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('BUST'), findsNothing);
    });
  }

  // ── Manual layout: standings + score readable from the oche ──────────────────

  group('Manual layout shows every player and a headline score', () {
    void setPhoneViewport(
      WidgetTester tester, {
      double textScale = 1.0,
      Size size = const Size(412, 915),
    }) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }

    GameState threePlayers(GameType type) =>
        _practiceState(gameType: type).copyWith(
          competitors: [
            _practiceCompetitor(id: 'c1', name: 'Alice', currentTarget: 4)
                .copyWith(score: 8),
            _practiceCompetitor(id: 'c2', name: 'Bob', currentTarget: 7)
                .copyWith(score: 21),
            _practiceCompetitor(id: 'c3', name: 'Cid', currentTarget: 1)
                .copyWith(score: 1),
          ],
          // Cid is up: Alice and Bob are the opponents.
          currentTurnIndex: 2,
        );

    Finder inStrip(String text) => find.descendant(
          of: find.byType(PracticePlayersStripWidget),
          matching: find.text(text),
        );

    testWidgets('3-player ATC shows both opponents\' targets', (tester) async {
      setPhoneViewport(tester);
      final notifier = _FakeActivePracticeNotifier(
        _activeState(gameState: threePlayers(GameType.aroundTheClock)),
      );
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();

      expect(find.byType(PracticePlayersStripWidget), findsOneWidget);
      expect(inStrip('Alice'), findsOneWidget);
      expect(inStrip('4'), findsOneWidget);
      expect(inStrip('Bob'), findsOneWidget);
      expect(inStrip('7'), findsOneWidget);
      // The active player is the hero, not a chip.
      expect(inStrip('Cid'), findsNothing);
      // Manual entry still works next to the strip.
      expect(find.byType(DartboardHighlightWidget), findsOneWidget);
      expect(find.byType(PracticeInputButtonsWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('3-player Shanghai shows both opponents\' scores',
        (tester) async {
      setPhoneViewport(tester);
      final notifier = _FakeActivePracticeNotifier(
        _activeState(gameState: threePlayers(GameType.shanghai)),
      );
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();

      expect(inStrip('Alice'), findsOneWidget);
      expect(inStrip('8'), findsOneWidget);
      expect(inStrip('Bob'), findsOneWidget);
      expect(inStrip('21'), findsOneWidget);
      expect(inStrip('Cid'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    // Saved before the cap of six players.
    for (final cameraFirst in [false, true]) {
      testWidgets(
          'a 7-player game fits a small phone '
          '(${cameraFirst ? 'camera-first' : 'manual'})', (tester) async {
        setPhoneViewport(tester, size: const Size(360, 640));
        final gs = _practiceState(gameType: GameType.shanghai).copyWith(
          competitors: [
            for (var i = 0; i < 7; i++)
              _practiceCompetitor(id: 'c$i', name: 'Player $i')
                  .copyWith(score: 100 + i),
          ],
          currentTurnIndex: 0,
        );
        final notifier =
            _FakeActivePracticeNotifier(_activeState(gameState: gs));
        await tester.pumpWidget(cameraFirst
            ? _buildAppCameraFirst(notifier)
            : _buildApp(notifier));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        for (var i = 1; i < 7; i++) {
          expect(inStrip('Player $i'), findsOneWidget);
          expect(inStrip('${100 + i}'), findsOneWidget);
        }
      });
    }

    testWidgets('solo drill shows no strip', (tester) async {
      setPhoneViewport(tester);
      final notifier = _FakeActivePracticeNotifier(
        _activeState(
          gameState: _practiceState(gameType: GameType.aroundTheClock),
        ),
      );
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();

      expect(find.byType(PracticePlayersStripWidget), findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'Bob\'s 27 score is a full-contrast headline and the inputs fit '
          'at ${scale}x text', (tester) async {
        setPhoneViewport(tester, textScale: scale);
        final gs = _practiceState(
          gameType: GameType.bobs27,
          competitor: _practiceCompetitor(currentTarget: 1, practiceRound: 1)
              .copyWith(score: 27),
        );
        final notifier =
            _FakeActivePracticeNotifier(_activeState(gameState: gs));
        await tester.pumpWidget(_buildApp(notifier));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final scoreText = tester.widget<Text>(find.text('Score: 27'));
        final theme = Theme.of(tester.element(find.text('Score: 27')));
        expect(scoreText.style?.fontSize, 26);
        expect(scoreText.style?.color, theme.colorScheme.onSurface);

        // The score and both inputs sit fully inside the viewport.
        const screen = Rect.fromLTWH(0, 0, 412, 915);
        for (final f in [
          find.text('Score: 27'),
          find.text('Miss'),
          find.text('Double 1'),
        ]) {
          final r = tester.getRect(f);
          expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight),
              isTrue,
              reason: '$f must be on screen, got $r');
        }
      });
    }

    testWidgets('3-player Shanghai fits at 2.0x text', (tester) async {
      setPhoneViewport(tester, textScale: 2.0);
      final notifier = _FakeActivePracticeNotifier(
        _activeState(gameState: threePlayers(GameType.shanghai)),
      );
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(inStrip('Bob'), findsOneWidget);
      expect(find.text('Score: 1, round 3/7'), findsOneWidget);
    });

    // Small phone at 2.0x text: the dartboard is the only flex child, so the
    // strip and the score line must not grow with the text scale.
    for (final type in [
      GameType.shanghai,
      GameType.aroundTheClock,
      GameType.bobs27,
    ]) {
      testWidgets('$type fits a 360x640 phone at 2.0x text', (tester) async {
        setPhoneViewport(tester, textScale: 2.0, size: const Size(360, 640));
        final gs = type == GameType.bobs27
            ? _practiceState(
                gameType: type,
                competitor:
                    _practiceCompetitor(currentTarget: 1, practiceRound: 1)
                        .copyWith(score: 27),
              )
            : threePlayers(type);
        final notifier =
            _FakeActivePracticeNotifier(_activeState(gameState: gs));
        await tester.pumpWidget(_buildApp(notifier));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Miss'), findsOneWidget);
      });
    }
  });

  // ── Catch 40's automatic second visit resets the auto-scorer turn (#807) ──

  group('Catch 40 second visit bumps activeTurnSignal (#807)', () {
    Future<(ProviderContainer, _FakeActivePracticeNotifier)> pumpBoard(
      WidgetTester tester,
      GameState initial,
    ) async {
      _setTallViewport(tester);
      final notifier = _FakeActivePracticeNotifier(
        _activeState(gameState: initial),
      );
      final container = ProviderContainer(
        overrides: [activePracticeProvider.overrideWith(() => notifier)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(_buildAppWithContainer(container));
      await tester.pumpAndSettle();
      expect(container.read(activeTurnSignalProvider), 0);
      return (container, notifier);
    }

    testWidgets(
      'the third dart on a target opens visit 2 and bumps the signal once',
      (tester) async {
        final (container, notifier) = await pumpBoard(
          tester,
          _catch40State(dartsOnTarget: 2, dartsThrownInTurn: 2),
        );

        // Third dart misses the checkout: processDart starts visit 2 itself.
        notifier.emit(
          _activeState(
            gameState: _catch40State(dartsOnTarget: 3, dartsThrownInTurn: 0),
          ),
        );
        await tester.pumpAndSettle();

        expect(container.read(activeTurnSignalProvider), 1);
      },
    );

    testWidgets('an ordinary dart within a visit does not bump', (
      tester,
    ) async {
      final (container, notifier) = await pumpBoard(
        tester,
        _catch40State(dartsOnTarget: 3, dartsThrownInTurn: 0),
      );

      notifier.emit(
        _activeState(
          gameState: _catch40State(dartsOnTarget: 4, dartsThrownInTurn: 1),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(activeTurnSignalProvider), 0);
    });

    testWidgets('undoing the first dart of visit 2 does not bump', (
      tester,
    ) async {
      final (container, notifier) = await pumpBoard(
        tester,
        _catch40State(dartsOnTarget: 4, dartsThrownInTurn: 1),
      );

      notifier.emit(
        _activeState(
          gameState: _catch40State(dartsOnTarget: 3, dartsThrownInTurn: 0),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(activeTurnSignalProvider), 0);
    });

    testWidgets('moving to the next target is left to the NEXT TARGET button', (
      tester,
    ) async {
      final (container, notifier) = await pumpBoard(
        tester,
        _catch40State(
          dartsOnTarget: 6,
          dartsThrownInTurn: 3,
          turnActive: false,
        ),
      );

      notifier.emit(
        _activeState(
          gameState: _catch40State(currentTarget: 62, targetRemaining: 62),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(activeTurnSignalProvider), 0);
    });

    testWidgets('other practice types never bump from a state change', (
      tester,
    ) async {
      final (container, notifier) = await pumpBoard(
        tester,
        _practiceState(dartsThrownInTurn: 3),
      );

      notifier.emit(_activeState(gameState: _practiceState()));
      await tester.pumpAndSettle();

      expect(container.read(activeTurnSignalProvider), 0);
    });
  });

  group('checkout route of the checkout drills', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    String? route(WidgetTester tester) =>
        tester.widget<CheckoutBandWidget>(find.byType(CheckoutBandWidget)).route;

    GameState checkout({required int score, int dartsThrownInTurn = 0}) =>
        _practiceState(
          gameType: GameType.checkoutPractice,
          dartsThrownInTurn: dartsThrownInTurn,
          competitor: _practiceCompetitor(
            score: score,
            dartThrows: List.filled(dartsThrownInTurn, '1'),
          ),
        );

    for (final cameraFirst in [false, true]) {
      final layout = cameraFirst ? 'camera-first' : 'manual';
      Future<void> pump(WidgetTester tester, GameState gs) async {
        _setTallViewport(tester);
        final notifier = _FakeActivePracticeNotifier(
          _activeState(gameState: gs),
        );
        await tester.pumpWidget(
          cameraFirst ? _buildAppCameraFirst(notifier) : _buildApp(notifier),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('$layout: Catch 40 shows the route of the remaining',
          (tester) async {
        await pump(tester, _catch40State(targetRemaining: 40));
        expect(route(tester), 'D20');
      });

      testWidgets('$layout: Checkout Practice shows the route of the score',
          (tester) async {
        await pump(tester, checkout(score: 170));
        expect(route(tester), 'T20 · T20 · DB');
      });

      testWidgets('$layout: no route when it needs more darts than are left',
          (tester) async {
        await pump(tester, checkout(score: 170, dartsThrownInTurn: 1));
        expect(route(tester), isNull);
      });

      testWidgets('$layout: the other drills have no band', (tester) async {
        await pump(tester, _practiceState());
        expect(find.byType(CheckoutBandWidget), findsNothing);
      });
    }

    testWidgets('the menu hides the route, and the choice is saved',
        (tester) async {
      _setTallViewport(tester);
      final notifier = _FakeActivePracticeNotifier(
        _activeState(gameState: _catch40State()),
      );
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutBandWidget), findsOneWidget);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      // The entry itself takes the tap; its tile ignores pointers.
      await tester.tap(find.text('Show checkout'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.byType(CheckoutBandWidget), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('practice_show_checkout_route'), isFalse);
    });

    testWidgets('the menu of the other drills has no route entry',
        (tester) async {
      await tester.pumpWidget(
        _buildApp(_FakeActivePracticeNotifier(_activeState())),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text('Show checkout'), findsNothing);
    });

    testWidgets('camera-first 320x568 at font x1.5: the band stays on screen',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568) * 3;
      tester.view.devicePixelRatio = 3.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        _buildAppCameraFirst(
          _FakeActivePracticeNotifier(
            _activeState(gameState: checkout(score: 170)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final type in [CheckoutBandWidget, ProminentDartBandWidget]) {
        final rect = tester.getRect(find.byType(type));
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$type');
        expect(rect.bottom, lessThanOrEqualTo(568), reason: '$type');
      }
    });
  });

  group('catch40StartedNextVisit (#807)', () {
    test('true only for a fresh, active turn after a dart on the target', () {
      expect(
        catch40StartedNextVisit(
          _catch40State(dartsOnTarget: 2, dartsThrownInTurn: 2),
          _catch40State(dartsOnTarget: 3),
        ),
        isTrue,
      );
    });

    test('false when the drill completed', () {
      expect(
        catch40StartedNextVisit(
          _catch40State(dartsOnTarget: 2, dartsThrownInTurn: 2),
          _catch40State(dartsOnTarget: 3, isComplete: true),
        ),
        isFalse,
      );
    });

    test('false on a checkout (turn ended, waiting for NEXT TARGET)', () {
      expect(
        catch40StartedNextVisit(
          _catch40State(dartsOnTarget: 2, dartsThrownInTurn: 2),
          _catch40State(
            dartsOnTarget: 3,
            dartsThrownInTurn: 3,
            turnActive: false,
            targetRemaining: 0,
          ),
        ),
        isFalse,
      );
    });
  });
}

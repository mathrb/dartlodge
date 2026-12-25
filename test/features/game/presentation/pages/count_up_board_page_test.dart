import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/core/game/capture_correction_sink.dart';
import 'package:dart_lodge/core/providers/auto_scorer_providers.dart';
import 'package:dart_lodge/core/providers/board_camera_preview_provider.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/features/game/domain/engines/base_game_engine.dart';
import 'package:dart_lodge/features/game/domain/engines/stateless_count_up_engine.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/pages/count_up_board_page.dart';
import 'package:dart_lodge/features/game/presentation/providers/active_count_up_provider.dart';
import 'package:dart_lodge/features/game/presentation/state/active_count_up_state.dart';
import 'package:dart_lodge/core/settings/simplified_input_provider.dart';
import 'package:dart_lodge/features/game/presentation/widgets/prominent_dart_band_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/camera_first_body_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/dart_input_grid_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/simplified_dart_input_grid_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/end_game_dialog_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/game_status_bar_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/hero_metric_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

/// Fake notifier that returns a fixed state so the board renders without a DB.
/// Records `correctTurnDart` calls so correction-sheet wiring can be asserted
/// without hitting the use-case path.
class _FakeActiveCountUpNotifier extends ActiveCountUpNotifier {
  _FakeActiveCountUpNotifier(this._state);
  final ActiveCountUpState? _state;
  final correctedDarts = <({int index, String segment})>[];
  final processedDarts = <String>[];
  int endGameCalls = 0;

  @override
  Future<ActiveCountUpState?> build(String gameId) async => _state;

  @override
  Future<void> processDart(String segment,
          {String inputMethod = 'manual'}) async =>
      processedDarts.add(segment);

  @override
  Future<void> correctTurnDart(int turnDartIndex, String newSegment) async =>
      correctedDarts.add((index: turnDartIndex, segment: newSegment));

  @override
  Future<void> endGame() async => endGameCalls++;
}

/// Records sink calls so a test can assert the board routed a manual entry
/// (vs a correction) into the capture seam (#658).
class _FakeCorrectionSink implements CaptureCorrectionSink {
  final List<String> manualEntries = [];
  final List<({int cameraDartOrdinal, String segment})> corrections = [];
  @override
  void captureManualEntry({required String segment}) =>
      manualEntries.add(segment);
  @override
  void correctDart({required int cameraDartOrdinal, required String segment}) =>
      corrections.add((cameraDartOrdinal: cameraDartOrdinal, segment: segment));
}

/// Binds a fixed [CaptureCorrectionSink] so the board's
/// `activeCaptureCorrectionSinkProvider` reads return it.
class _BoundCorrectionSink extends ActiveCaptureCorrectionSink {
  _BoundCorrectionSink(this._sink);
  final CaptureCorrectionSink _sink;
  @override
  CaptureCorrectionSink? build() => _sink;
}

/// Forces auto-scoring on without touching SharedPreferences.
class _FakeAutoScoringEnabled extends AutoScoringEnabled {
  @override
  Future<bool> build() async => true;
}

/// Forces the simplified keypad on without touching SharedPreferences.
class _FakeSimplifiedInputEnabled extends SimplifiedInputEnabled {
  @override
  Future<bool> build() async => true;
}

GameState _countUpState(
        {List<CompetitorState>? competitors, int dartsThrownInTurn = 1}) =>
    GameState(
      gameId: 'game-1',
      gameType: GameType.countUp,
      competitors: competitors ??
          const [
            CompetitorState(
              competitorId: 'c1',
              name: 'Alice',
              playerIds: [],
              score: 0,
            ),
          ],
      currentTurnIndex: 0,
      dartsThrownInTurn: dartsThrownInTurn,
      isComplete: false,
      turnActive: true,
      countUpTotalRounds: 8,
    );

Widget _buildApp(_FakeActiveCountUpNotifier notifier,
    {Locale? locale,
    bool cameraFirst = false,
    bool simplified = false,
    CaptureCorrectionSink? correctionSink}) {
  final router = GoRouter(
    initialLocation: '/game/active/count-up/game-1',
    routes: [
      GoRoute(
        path: '/game/active/count-up/:gameId',
        builder: (_, s) => CountUpBoardPage(gameId: s.pathParameters['gameId']!),
        // Mirror app_router's `_activeCountUpExit` so the test exercises the
        // real double-prompt scenario (#706): the guard re-raises End Game
        // unless the game is already abandoned. Proxy "DB complete" with the
        // fake's endGame() having run — exactly what the board's local dialog
        // must trigger before navigating to avoid the second prompt.
        onExit: (context, state) async {
          if (notifier.endGameCalls > 0) return true;
          final completer = Completer<bool>();
          await showDialog<void>(
            context: context,
            builder: (dc) => EndGameDialogWidget(
              onConfirm: () async {
                Navigator.of(dc).pop();
                await notifier.endGame();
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
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('home'))),
    ],
  );
  return ProviderScope(
    overrides: [
      activeCountUpProvider.overrideWith(() => notifier),
      if (cameraFirst) ...[
        autoScoringEnabledProvider.overrideWith(() => _FakeAutoScoringEnabled()),
        boardCameraPreviewBuilderProvider.overrideWithValue(
          (ctx, id) => const SizedBox(key: ValueKey('camera-stub')),
        ),
      ],
      if (simplified)
        simplifiedInputEnabledProvider
            .overrideWith(() => _FakeSimplifiedInputEnabled()),
      if (correctionSink != null)
        activeCaptureCorrectionSinkProvider
            .overrideWith(() => _BoundCorrectionSink(correctionSink)),
    ],
    child: MaterialApp.router(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      routerConfig: router,
    ),
  );
}

/// Drives the real Count-Up engine through [turns] (competitor id + darts,
/// one entry per visit; a visit with fewer than 3 darts is left open) so the
/// board renders the state a live game actually produces.
GameState _playCountUp(List<(String, List<String>)> turns) {
  final engine = StatelessCountUpEngine();
  var seq = 0;
  GameEvent ev(String type, Map<String, dynamic> payload) => GameEvent(
        eventId: 'e${++seq}',
        gameId: 'game-1',
        eventType: type,
        localSequence: seq,
        occurredAt: DateTime.utc(2024, 1, 1),
        payload: payload,
        synced: false,
        actorId: 'test',
        source: EventSource.client,
      );
  var gs = GameState(
    gameId: 'game-1',
    gameType: GameType.countUp,
    competitors: const [
      CompetitorState(
          competitorId: 'ann', name: 'Ann', playerIds: ['ann'], score: 0),
      CompetitorState(
          competitorId: 'bob',
          name: 'Bob',
          playerIds: ['bob'],
          score: 100,
          startingScore: 100),
    ],
    currentTurnIndex: 0,
    dartsThrownInTurn: 0,
    isComplete: false,
    turnActive: false,
    status: GameEngineStatus.inProgress,
    countUpTotalRounds: 8,
  );
  for (final (id, darts) in turns) {
    gs = engine.apply(gs, ev('TurnStarted', {'competitor_id': id})).state;
    for (final d in darts) {
      final seg = Segment.parse(d);
      gs = engine
          .apply(
              gs,
              ev('DartThrown', {
                'competitor_id': id,
                'segment': seg.baseNumber,
                'multiplier': seg.multiplier,
              }))
          .state;
    }
    if (darts.length == 3) {
      gs = engine.apply(gs, ev('TurnEnded', {'competitor_id': id})).state;
    }
  }
  return gs;
}

/// A dart in the camera-first band; the visit total above can read the same.
Finder _inBand(String segment) => find.descendant(
      of: find.byType(ProminentDartBandWidget),
      matching: find.text(segment),
    );

void main() {
  group('CountUpBoardPage localization (#596 / F-006)', () {
    testWidgets('solo board uses localized NEXT ROUND (fr)', (tester) async {
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: _countUpState())),
        locale: const Locale('fr'),
      ));
      await tester.pumpAndSettle();

      // The hardcoded 'Next round' must be gone; the French label is shown.
      expect(find.text('Tour suivant'), findsOneWidget);
      expect(find.text('Next round'), findsNothing);
    });

    testWidgets('multiplayer board uses localized NEXT PLAYER (fr)',
        (tester) async {
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(
          gameState: _countUpState(competitors: const [
            CompetitorState(
                competitorId: 'c1', name: 'Alice', playerIds: [], score: 0),
            CompetitorState(
                competitorId: 'c2', name: 'Bob', playerIds: [], score: 0),
          ]),
        )),
        locale: const Locale('fr'),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Joueur suivant'), findsOneWidget);
      expect(find.text('Next player'), findsNothing);
    });

    testWidgets('camera-first layout shows the hero score + camera, not the grid (#601)',
        (tester) async {
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(
          gameState: _countUpState(competitors: const [
            CompetitorState(
                competitorId: 'c1', name: 'Alice', playerIds: [], score: 140),
          ]),
        )),
        cameraFirst: true,
      ));
      await tester.pumpAndSettle();

      // Camera-first chrome: hero score + the stub camera preview, no grid.
      expect(find.byType(HeroMetricWidget), findsOneWidget);
      expect(find.text('140'), findsOneWidget);
      expect(find.byKey(const ValueKey('camera-stub')), findsOneWidget);
      expect(find.byType(DartInputGridWidget), findsNothing);
    });

    testWidgets('renders the full grid by default (#720)', (tester) async {
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: _countUpState())),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(DartInputGridWidget), findsOneWidget);
      expect(find.byType(SimplifiedDartInputGridWidget), findsNothing);
    });

    testWidgets('renders the simplified keypad when the setting is on (#720)',
        (tester) async {
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: _countUpState())),
        simplified: true,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(SimplifiedDartInputGridWidget), findsOneWidget);
      expect(find.byType(DartInputGridWidget), findsNothing);
    });

    testWidgets('overflow menu shows localized End Game / Settings (fr)',
        (tester) async {
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: _countUpState())),
        locale: const Locale('fr'),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();

      expect(find.text('Terminer la partie'), findsOneWidget);
      expect(find.text('Paramètres'), findsOneWidget);
      expect(find.text('End Game'), findsNothing);
      expect(find.text('Settings'), findsNothing);
    });

    testWidgets('NEXT ROUND disabled with 0 darts (mis-tap guard, #627)',
        (tester) async {
      await tester.pumpWidget(_buildApp(_FakeActiveCountUpNotifier(
        ActiveCountUpState(gameState: _countUpState(dartsThrownInTurn: 0)),
      )));
      await tester.pumpAndSettle();

      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Next round'),
          matching: find.byType(FilledButton),
        ).first,
      );
      expect(button.onPressed, isNull,
          reason: '0-dart NEXT is gated to prevent accidental forfeit (#627)');
    });

    testWidgets('NEXT ROUND enabled with 1 dart (silent MISS-fill, #627)',
        (tester) async {
      await tester.pumpWidget(_buildApp(_FakeActiveCountUpNotifier(
        ActiveCountUpState(gameState: _countUpState(dartsThrownInTurn: 1)),
      )));
      await tester.pumpAndSettle();

      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Next round'),
          matching: find.byType(FilledButton),
        ).first,
      );
      expect(button.onPressed, isNotNull);
    });
  });

  group('CountUpBoardPage per-dart correction (#657)', () {
    testWidgets('camera-first: tapping a thrown dart opens the correction sheet',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final notifier = _FakeActiveCountUpNotifier(ActiveCountUpState(
        gameState: _countUpState(
          competitors: const [
            CompetitorState(
              competitorId: 'c1',
              name: 'Alice',
              playerIds: [],
              score: 140,
              dartThrows: ['20'],
            ),
          ],
          dartsThrownInTurn: 1,
        ),
      ));
      await tester.pumpWidget(_buildApp(notifier, cameraFirst: true));
      await tester.pumpAndSettle();

      // The single thrown dart shows '20' in the prominent band; tapping it
      // opens the correction sheet (title "Correct dart 1").
      await tester.tap(_inBand('20'));
      await tester.pumpAndSettle();
      expect(find.text('Correct dart 1'), findsOneWidget);

      // Picking a segment routes to correctTurnDart(index 0, …).
      final grid =
          tester.widget<DartInputGridWidget>(find.byType(DartInputGridWidget));
      grid.onSegmentTapped('T20');
      await tester.pumpAndSettle();
      expect(notifier.correctedDarts, [(index: 0, segment: 'T20')]);
    });

    // #799: the correction sheet follows the simplified setting, like live
    // entry does.
    testWidgets('camera-first: correction sheet follows the simplified setting',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final notifier = _FakeActiveCountUpNotifier(ActiveCountUpState(
        gameState: _countUpState(
          competitors: const [
            CompetitorState(
              competitorId: 'c1',
              name: 'Alice',
              playerIds: [],
              score: 140,
              dartThrows: ['20'],
            ),
          ],
          dartsThrownInTurn: 1,
        ),
      ));
      await tester.pumpWidget(
          _buildApp(notifier, cameraFirst: true, simplified: true));
      await tester.pumpAndSettle();

      await tester.tap(_inBand('20'));
      await tester.pumpAndSettle();
      expect(find.byType(SimplifiedDartInputGridWidget), findsOneWidget);
      expect(find.byType(DartInputGridWidget), findsNothing);
    });

    testWidgets('manual mode: tapping a status-bar dart opens correction',
        (tester) async {
      // Wide viewport so the manual status bar's full cluster (label · round ·
      // sum · 3 badges) lays out without overflow.
      tester.view.physicalSize = const Size(1400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final notifier = _FakeActiveCountUpNotifier(ActiveCountUpState(
        gameState: _countUpState(
          competitors: const [
            CompetitorState(
              competitorId: 'c1',
              name: 'Alice',
              playerIds: [],
              score: 60,
              dartThrows: ['T20'],
            ),
          ],
          dartsThrownInTurn: 1,
        ),
      ));
      await tester.pumpWidget(_buildApp(notifier));
      await tester.pumpAndSettle();

      // The status-bar dart badge shows 'T20' (the turn-sum readout shows '60',
      // so 'T20' uniquely targets the badge). Tap it to open the correction
      // sheet.
      await tester.tap(find.descendant(
        of: find.byType(GameStatusBarWidget),
        matching: find.text('T20'),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Correct dart 1'), findsOneWidget);
    });
  });

  group('CountUpBoardPage manual-entry capture (#658)', () {
    testWidgets(
        'camera-first manual entry fires captureManualEntry AND processDart',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sink = _FakeCorrectionSink();
      // Empty turn → all three band slots are tappable manual-entry slots.
      final notifier = _FakeActiveCountUpNotifier(ActiveCountUpState(
        gameState: _countUpState(
          competitors: const [
            CompetitorState(
                competitorId: 'c1', name: 'Alice', playerIds: [], score: 0),
          ],
          dartsThrownInTurn: 0,
        ),
      ));
      await tester.pumpWidget(
          _buildApp(notifier, cameraFirst: true, correctionSink: sink));
      await tester.pumpAndSettle();

      // An empty tappable slot renders an add-circle icon; tap the first to
      // open the manual-entry sheet.
      final emptySlots = find.byIcon(Icons.add);
      expect(emptySlots, findsNWidgets(3));
      await tester.tap(emptySlots.first);
      await tester.pumpAndSettle();

      // Drive the sheet's input grid callback directly (robust against the
      // grid's exact button labels).
      final grid =
          tester.widget<DartInputGridWidget>(find.byType(DartInputGridWidget));
      grid.onSegmentTapped('20');
      await tester.pumpAndSettle();

      // The board both scored the dart AND captured the frame as a labelled
      // mistake — the entered segment is the ground truth.
      expect(notifier.processedDarts, contains('20'));
      expect(sink.manualEntries, ['20']);
    });

    testWidgets('camera-first correction does not call captureManualEntry',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sink = _FakeCorrectionSink();
      // One dart thrown → slot 0 is a filled (correction) slot.
      final notifier = _FakeActiveCountUpNotifier(ActiveCountUpState(
        gameState: _countUpState(
          competitors: const [
            CompetitorState(
              competitorId: 'c1',
              name: 'Alice',
              playerIds: [],
              score: 140,
              dartThrows: ['20'],
            ),
          ],
          dartsThrownInTurn: 1,
        ),
      ));
      await tester.pumpWidget(
          _buildApp(notifier, cameraFirst: true, correctionSink: sink));
      await tester.pumpAndSettle();

      // Tap the filled slot (its segment text '20') to open the correction
      // sheet.
      await tester.tap(_inBand('20'));
      await tester.pumpAndSettle();

      final grid =
          tester.widget<DartInputGridWidget>(find.byType(DartInputGridWidget));
      grid.onSegmentTapped('T20');
      await tester.pumpAndSettle();

      // Correction path → correctTurnDart, never the manual-entry capture seam.
      expect(notifier.correctedDarts, isNotEmpty);
      expect(sink.manualEntries, isEmpty);
    });
  });

  group('CountUpBoardPage exit flow (#706)', () {
    _FakeActiveCountUpNotifier freshNotifier() =>
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: _countUpState()));

    testWidgets('AppBar back → End Game abandons and lands Home in one pass',
        (tester) async {
      final notifier = freshNotifier();
      await tester.pumpWidget(_buildApp(notifier, locale: const Locale('en')));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('End Game?'), findsOneWidget);

      // A SINGLE confirm: abandons the game, the route guard short-circuits
      // (no second dialog), and we land Home.
      await tester.tap(find.text('End Game'));
      await tester.pumpAndSettle();

      expect(notifier.endGameCalls, 1);
      expect(find.text('End Game?'), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('overflow-menu End Game abandons and lands Home in one pass',
        (tester) async {
      final notifier = freshNotifier();
      await tester.pumpWidget(_buildApp(notifier, locale: const Locale('en')));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('End Game').last);
      await tester.pumpAndSettle();
      expect(find.text('End Game?'), findsOneWidget);

      await tester.tap(find.text('End Game'));
      await tester.pumpAndSettle();

      expect(notifier.endGameCalls, 1);
      expect(find.text('End Game?'), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('Cancel keeps the player on the board', (tester) async {
      final notifier = freshNotifier();
      await tester.pumpWidget(_buildApp(notifier, locale: const Locale('en')));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(notifier.endGameCalls, 0);
      expect(find.text('home'), findsNothing);
      expect(find.byType(CountUpBoardPage), findsOneWidget);
    });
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

      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: _countUpState())),
        cameraFirst: true,
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
            of: find.byType(CameraFirstBody), matching: find.byType(Scrollable)),
        findsNothing,
      );
      for (final type in [HeroMetricWidget, ProminentDartBandWidget]) {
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

  group('CountUpBoardPage live PPR covers the whole game', () {
    // Ann 180 then 60; Bob (handicap +100) 60 then 180; Ann has thrown one
    // dart of her 3rd visit. Both have averaged 120 points per round.
    final gs = _playCountUp([
      ('ann', ['T20', 'T20', 'T20']),
      ('bob', ['20', '20', '20']),
      ('ann', ['20', '20', '20']),
      ('bob', ['T20', 'T20', 'T20']),
      ('ann', ['MISS']),
    ]);
    final annPpr = StatFormatter.fmtDouble(240 / 7 * 3);
    final bobPpr = StatFormatter.fmtDouble(120);

    testWidgets('manual layout: PPR averages every visit, mid-turn too',
        (tester) async {
      expect(gs.competitors.map((c) => c.score), [240, 340]);
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: gs)),
      ));
      await tester.pumpAndSettle();

      // Only the player at the oche shows a PPR on the manual board.
      expect(find.text('PPR $annPpr'), findsOneWidget,
          reason: 'Ann: 240 points over 7 darts, not "—" mid-visit');
      expect(find.text('240'), findsOneWidget);
      expect(find.text('340'), findsOneWidget);
    });

    testWidgets('camera-first layout: hero and opponents strip agree',
        (tester) async {
      await tester.pumpWidget(_buildApp(
        _FakeActiveCountUpNotifier(ActiveCountUpState(gameState: gs)),
        cameraFirst: true,
      ));
      await tester.pumpAndSettle();

      expect(find.text('PPR $annPpr'), findsOneWidget);
      expect(find.text('PPR $bobPpr'), findsOneWidget);
    });
  });
}

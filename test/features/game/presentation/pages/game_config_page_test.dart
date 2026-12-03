// Widget tests for GameConfigPanel — focused on per-game-type fields.
// Around the Clock variant selector (#257) is the headline coverage here:
// the panel rendered an empty body for ATC before this PR.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/domain/usecases/create_game_use_case.dart';
import 'package:dart_lodge/features/game/presentation/pages/game_config_page.dart';

import '../../domain/usecases/create_game_use_case_test.mocks.dart';

Future<GameConfig?> _openPanel(
  WidgetTester tester, {
  required GameConfig initial,
}) async {
  GameConfig? returned;
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: kSupportedLocales,
    theme: AppTheme.light(),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              returned = await showModalBottomSheet<GameConfig>(
                context: context,
                isScrollControlled: true,
                builder: (_) => GameConfigPanel(initialConfig: initial),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();

  // Wait for the panel to fully build.
  expect(find.text('GAME CONFIG'), findsOneWidget);
  // Return-from-future is set when the user taps APPLY; the caller drives that.
  return returned;
}

/// Opens the sheet on [initial], runs [interact], taps APPLY and returns the
/// config the sheet popped (null if APPLY stayed disabled).
Future<GameConfig?> _applyFromPanel(
  WidgetTester tester, {
  required GameConfig initial,
  required Future<void> Function() interact,
}) async {
  GameConfig? applied;
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: kSupportedLocales,
    theme: AppTheme.light(),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              applied = await showModalBottomSheet<GameConfig>(
                context: context,
                isScrollControlled: true,
                builder: (_) => GameConfigPanel(initialConfig: initial),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  await interact();
  await tester.tap(find.text('APPLY'));
  await tester.pumpAndSettle();
  return applied;
}

GameConfig _x01(int startingScore) => GameConfig.x01(
      startingScore: startingScore,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );

/// Whether the segment labelled [label] is drawn as the selected one.
bool _isSegmentSelected(WidgetTester tester, String label) {
  final material = tester.widget<Material>(
    find
        .ancestor(of: find.text(label), matching: find.byType(Material))
        .first,
  );
  final context = tester.element(find.text(label));
  return material.color == Theme.of(context).colorScheme.primaryFixed;
}

void main() {
  group('X01 starting score', () {
    testWidgets('offers exactly x01StartingScores, with no custom score field',
        (tester) async {
      await _openPanel(tester, initial: _x01(501));

      for (final score in GameConfigurationConstants.x01StartingScores) {
        expect(find.text('$score'), findsOneWidget);
      }
      // The labels appear in the list's order on one row.
      final xs = [
        for (final score in GameConfigurationConstants.x01StartingScores)
          tester.getCenter(find.text('$score')).dx,
      ];
      expect(xs, orderedEquals([...xs]..sort()));
      expect(find.text('SET'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('a 901 config opens with the 901 segment selected',
        (tester) async {
      await _openPanel(tester, initial: _x01(901));

      expect(_isSegmentSelected(tester, '901'), isTrue);
      expect(_isSegmentSelected(tester, '501'), isFalse);
    });

    // Contract: every starting score the sheet can return is one that
    // CreateGameUseCase accepts, so no choice ends in "Could not start game".
    for (final score in GameConfigurationConstants.x01StartingScores) {
      testWidgets('choosing $score returns a config that starts a game',
          (tester) async {
        // Open from another score so tapping [score] is a change and APPLY
        // is enabled.
        final initial = _x01(score == 501 ? 301 : 501);
        final applied = await _applyFromPanel(
          tester,
          initial: initial,
          interact: () async {
            await tester.tap(find.text('$score'));
            await tester.pumpAndSettle();
          },
        );

        expect(applied, isNotNull);
        expect(
          applied!.maybeMap(x01: (c) => c.startingScore, orElse: () => null),
          score,
        );

        final gameRepo = MockGameRepository();
        final eventRepo = MockGameEventRepository();
        final playerRepo = MockPlayerRepository();
        when(gameRepo.createGame(any, any)).thenAnswer((_) async {});
        when(eventRepo.getLatestSequence(any)).thenAnswer((_) async => 0);
        when(eventRepo.appendEvent(any)).thenAnswer((_) async {});
        when(playerRepo.touchPlayer(any)).thenAnswer((_) async {});

        await tester.runAsync(() async {
          await expectLater(
            CreateGameUseCase(gameRepo, eventRepo, playerRepo).execute(
              Game(
                gameId: 'g1',
                gameType: GameType.x01,
                config: applied,
                startTime: DateTime(2026),
              ),
              const [
                Competitor(
                  competitorId: 'c0',
                  gameId: 'g1',
                  type: CompetitorType.solo,
                  name: 'Ana',
                  players: [
                    CompetitorPlayer(playerId: 'p0', rotationPosition: 0),
                  ],
                ),
              ],
            ),
            completes,
          );
        });
      });
    }
  });

  group('Around the Clock variant selector (#257)', () {
    testWidgets('renders STANDARD / REVERSE / DOUBLES ONLY options',
        (tester) async {
      await _openPanel(tester, initial: const GameConfig.aroundTheClock());

      expect(find.text('VARIANT'), findsOneWidget);
      expect(find.text('STANDARD'), findsOneWidget);
      expect(find.text('REVERSE'), findsOneWidget);
      expect(find.text('DOUBLES ONLY'), findsOneWidget);
    });

    testWidgets('selecting REVERSE flips config.variant and enables APPLY',
        (tester) async {
      GameConfig? applied;
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  applied = await showModalBottomSheet<GameConfig>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const GameConfigPanel(
                      initialConfig: GameConfig.aroundTheClock(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('REVERSE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('APPLY'));
      await tester.pumpAndSettle();

      expect(applied, isNotNull);
      applied!.maybeMap(
        aroundTheClock: (c) => expect(c.variant, 'reverse'),
        orElse: () => fail('Returned config was not ATC'),
      );
    });

    testWidgets('Shanghai rounds dropdown includes 7 (the default)',
        (tester) async {
      // Regression for #259: the chip says "7 Rounds" because that's
      // the `ShanghaiGameConfig.totalRounds` default, but the dropdown
      // only listed [10, 15, 20, 25, 50] — leaving the user unable to
      // re-select 7 after editing.
      await _openPanel(tester, initial: const GameConfig.shanghai());

      expect(find.text('ROUNDS'), findsOneWidget);
      // Open the dropdown. `_RoundsDropdown` wraps `DropdownButton<int?>`.
      await tester.tap(find.byType(DropdownButton<int?>));
      await tester.pumpAndSettle();

      // 7 must appear in the menu (regression: it was missing from the
      // hardcoded items list before #259).
      expect(find.text('7'), findsWidgets);
      expect(find.text('10'), findsWidgets);
      expect(find.text('15'), findsWidgets);
    });

    testWidgets('Shanghai rounds dropdown stops at 20 (no 25 or 50)',
        (tester) async {
      // Round n targets board number n, and the board has no number above
      // 20, so rounds 21+ could never be scored. The menu must not offer
      // them.
      await _openPanel(tester, initial: const GameConfig.shanghai());

      await tester.tap(find.byType(DropdownButton<int?>));
      await tester.pumpAndSettle();

      for (final rounds in const ['7', '10', '15', '20']) {
        expect(find.text(rounds), findsWidgets, reason: 'menu offers $rounds');
      }
      expect(find.text('25'), findsNothing);
      expect(find.text('50'), findsNothing);
    });

    testWidgets('Shanghai draft above 20 rounds opens and shows 20',
        (tester) async {
      // `DropdownButton` asserts when its value is not one of its items,
      // so a config that still carries 25 rounds must not break the sheet.
      await _openPanel(
        tester,
        initial: const GameConfig.shanghai(totalRounds: 25),
      );

      expect(tester.takeException(), isNull);
      final dropdown = tester.widget<DropdownButton<int?>>(
        find.byType(DropdownButton<int?>),
      );
      expect(dropdown.value, 20);
      expect(find.text('20'), findsOneWidget);
      expect(find.text('25'), findsNothing);
    });

    testWidgets('DOUBLES ONLY selection persists', (tester) async {
      GameConfig? applied;
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  applied = await showModalBottomSheet<GameConfig>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const GameConfigPanel(
                      initialConfig: GameConfig.aroundTheClock(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('DOUBLES ONLY'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('APPLY'));
      await tester.pumpAndSettle();

      applied!.maybeMap(
        aroundTheClock: (c) => expect(c.variant, 'doublesOnly'),
        orElse: () => fail('Returned config was not ATC'),
      );
    });
  });

  group('LEGS TO WIN stepper accessible names (#666)', () {
    testWidgets('X01 +/- buttons expose increment/decrement semantic labels',
        (tester) async {
      await _openPanel(
        tester,
        initial: const GameConfig.x01(
          startingScore: 501,
          inStrategy: 'straight',
          outStrategy: 'double',
        ),
      );

      expect(find.text('LEGS TO WIN'), findsOneWidget);
      expect(find.bySemanticsLabel('Increase legs to win'), findsOneWidget);
      expect(find.bySemanticsLabel('Decrease legs to win'), findsOneWidget);
    });

    testWidgets('Cricket +/- buttons expose increment/decrement semantic labels',
        (tester) async {
      await _openPanel(tester, initial: const GameConfig.cricket());

      expect(find.text('LEGS TO WIN'), findsOneWidget);
      expect(find.bySemanticsLabel('Increase legs to win'), findsOneWidget);
      expect(find.bySemanticsLabel('Decrease legs to win'), findsOneWidget);
    });
  });

  // ── Large text (DESIGN_SYSTEM §13) ────────────────────────────────────────

  group('Sheet title at large text', () {
    const titles = {
      'fr': 'CONFIGURATION',
      'de': 'KONFIGURATION',
      'it': 'CONFIGURAZIONE',
    };
    for (final entry in titles.entries) {
      testWidgets('${entry.key} title "${entry.value}" stays on one line at '
          '2.0x', (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(entry.key),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: kSupportedLocales,
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => showModalBottomSheet<GameConfig>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const GameConfigPanel(
                        initialConfig: GameConfig.x01(
                          startingScore: 501,
                          inStrategy: 'straight',
                          outStrategy: 'double',
                          legsToWin: 1,
                        ),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final title = tester.renderObject<RenderParagraph>(
          find.text(entry.value),
        );
        expect(
          _lineCount(title),
          1,
          reason: 'the title must not break mid-word',
        );
        final rect = _globalRect(title);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(412));
      });
    }
  });
}

/// The number of laid-out lines of [p]: its height over one line's height.
int _lineCount(RenderParagraph p) {
  final oneLine = TextPainter(
    text: p.text,
    textScaler: p.textScaler,
    textDirection: p.textDirection,
    maxLines: 1,
  )..layout();
  final lines = (p.size.height / oneLine.height).round();
  oneLine.dispose();
  return lines;
}

/// [box]'s painted rect in global coordinates (including FittedBox scaling).
Rect _globalRect(RenderBox box) =>
    MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);

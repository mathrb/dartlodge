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
import 'package:dart_lodge/features/game/presentation/widgets/config_stepper_widget.dart';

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
  expect(find.text('Configuration'), findsOneWidget);
  // Return-from-future is set when the user taps Apply; the caller drives that.
  return returned;
}

/// Opens the sheet on [initial], runs [interact], taps Apply and returns the
/// config the sheet popped (null if Apply stayed disabled).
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
  await tester.tap(find.text('Apply'));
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
  return material.color == Theme.of(context).colorScheme.onSurface;
}

/// The +/- icon of the Custom starting score stepper.
Finder _scoreStepper(String semanticLabel) => find.byWidgetPredicate(
      (w) => w is Icon && w.semanticLabel == semanticLabel,
    );

const _increaseScore = 'Increase starting score';
const _decreaseScore = 'Decrease starting score';

/// Whether the stepper button holding [icon] can be tapped.
bool _stepperEnabled(WidgetTester tester, Finder icon) => tester
    .widget<IconButton>(
      find.ancestor(of: icon, matching: find.byType(IconButton)),
    )
    .onPressed != null;

/// Asserts that CreateGameUseCase starts a solo game from [config].
Future<void> _expectStartsAGame(WidgetTester tester, GameConfig config) async {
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
          config: config,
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
}

void main() {
  group('X01 starting score', () {
    testWidgets('offers the presets then Custom, with the stepper hidden',
        (tester) async {
      await _openPanel(tester, initial: _x01(501));

      final labels = [
        for (final score in GameConfigurationConstants.x01StartingScores)
          '$score',
        'Custom',
      ];
      for (final label in labels) {
        expect(find.text(label), findsOneWidget);
      }
      // The labels appear in this order on one row.
      final xs = [for (final l in labels) tester.getCenter(find.text(l)).dx];
      expect(xs, orderedEquals([...xs]..sort()));
      final ys = {for (final l in labels) tester.getCenter(find.text(l)).dy};
      expect(ys, hasLength(1));
      expect(_scoreStepper(_increaseScore), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('a 901 config opens with the 901 segment selected',
        (tester) async {
      await _openPanel(tester, initial: _x01(901));

      expect(_isSegmentSelected(tester, '901'), isTrue);
      expect(_isSegmentSelected(tester, 'Custom'), isFalse);
      expect(_scoreStepper(_increaseScore), findsNothing);
    });

    testWidgets('a 1101 config opens with Custom selected and 1101 shown',
        (tester) async {
      await _openPanel(tester, initial: _x01(1101));

      expect(_isSegmentSelected(tester, 'Custom'), isTrue);
      expect(find.text('1101'), findsOneWidget);
      expect(_scoreStepper(_increaseScore), findsOneWidget);
    });

    testWidgets('a stored off-grid score (1450) opens snapped to 1401',
        (tester) async {
      final applied = await _applyFromPanel(
        tester,
        initial: _x01(1450),
        interact: () async {
          expect(_isSegmentSelected(tester, 'Custom'), isTrue);
          expect(find.text('1401'), findsOneWidget);
        },
      );
      expect(
        applied!.maybeMap(x01: (c) => c.startingScore, orElse: () => null),
        1401,
      );
      await _expectStartsAGame(tester, applied);
    });

    testWidgets('Custom starts at 1001 and steps by 100', (tester) async {
      final applied = await _applyFromPanel(
        tester,
        initial: _x01(501),
        interact: () async {
          await tester.tap(find.text('Custom'));
          await tester.pumpAndSettle();
          expect(find.text('1001'), findsOneWidget);
          await tester.tap(_scoreStepper(_increaseScore));
          await tester.pumpAndSettle();
        },
      );
      expect(
        applied!.maybeMap(x01: (c) => c.startingScore, orElse: () => null),
        1101,
      );
    });

    testWidgets('the stepper - is disabled at 201', (tester) async {
      await _openPanel(tester, initial: _x01(201));
      expect(_stepperEnabled(tester, _scoreStepper(_decreaseScore)), isFalse);
      expect(_stepperEnabled(tester, _scoreStepper(_increaseScore)), isTrue);
    });

    testWidgets('the stepper + is disabled at 1501', (tester) async {
      await _openPanel(tester, initial: _x01(1501));
      expect(_stepperEnabled(tester, _scoreStepper(_increaseScore)), isFalse);
      expect(_stepperEnabled(tester, _scoreStepper(_decreaseScore)), isTrue);
    });

    testWidgets('stepping Custom onto a preset keeps Custom and the stepper',
        (tester) async {
      await _openPanel(tester, initial: _x01(501));
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();

      // 1001 -> 901 -> 701: both are presets, Custom must not collapse.
      for (final expected in [901, 801, 701]) {
        await tester.tap(_scoreStepper(_decreaseScore));
        await tester.pumpAndSettle();
        expect(_isSegmentSelected(tester, 'Custom'), isTrue);
        expect(_scoreStepper(_decreaseScore), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ConfigStepperWidget).first,
            matching: find.text('$expected'),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('re-selecting Custom restores the last custom score',
        (tester) async {
      await _openPanel(tester, initial: _x01(501));
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.tap(_scoreStepper(_increaseScore));
      await tester.pumpAndSettle();
      await tester.tap(find.text('301'));
      await tester.pumpAndSettle();
      expect(_scoreStepper(_increaseScore), findsNothing);

      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(find.text('1101'), findsOneWidget);
    });

    // Contract: every starting score the sheet can return is one that
    // CreateGameUseCase accepts, so no choice ends in "Could not start game".
    for (final score in GameConfigurationConstants.x01AllowedStartingScores) {
      final preset =
          GameConfigurationConstants.x01StartingScores.contains(score);
      testWidgets(
          '$score is reachable${preset ? '' : ' through Custom'} and starts a '
          'game', (tester) async {
        // Open from another score so the choice is a change and Apply
        // is enabled.
        final initial = _x01(score == 501 ? 301 : 501);
        final applied = await _applyFromPanel(
          tester,
          initial: initial,
          interact: () async {
            if (preset) {
              await tester.tap(find.text('$score'));
              await tester.pumpAndSettle();
              return;
            }
            await tester.tap(find.text('Custom'));
            await tester.pumpAndSettle();
            var current = 1001;
            while (current != score) {
              final up = score > current;
              await tester.tap(
                _scoreStepper(up ? _increaseScore : _decreaseScore),
              );
              await tester.pumpAndSettle();
              current += up ? 100 : -100;
            }
          },
        );

        expect(applied, isNotNull);
        expect(
          applied!.maybeMap(x01: (c) => c.startingScore, orElse: () => null),
          score,
        );
        await _expectStartsAGame(tester, applied);
      });
    }

    for (final locale in kSupportedLocales) {
      testWidgets(
          '${locale.languageCode}: the Type row and stepper fit at 2.0x on '
          '412 dp', (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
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
                      builder: (_) => GameConfigPanel(
                        initialConfig: _x01(1501),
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

        expect(tester.takeException(), isNull);
        final l10n = lookupAppLocalizations(locale);
        for (final label in [
          for (final s in GameConfigurationConstants.x01StartingScores) '$s',
          l10n.setupCustomScore,
        ]) {
          final rect = tester.getRect(find.text(label));
          expect(rect.left, greaterThanOrEqualTo(0), reason: label);
          expect(rect.right, lessThanOrEqualTo(412), reason: label);
        }
        final stepper = tester.getRect(find.byType(ConfigStepperWidget).first);
        expect(stepper.left, greaterThanOrEqualTo(0));
        expect(stepper.right, lessThanOrEqualTo(412));
      });
    }
  });

  group('Around the Clock variant selector (#257)', () {
    testWidgets('renders the three options',
        (tester) async {
      await _openPanel(tester, initial: const GameConfig.aroundTheClock());

      expect(find.text('Variant'), findsOneWidget);
      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('Reverse'), findsOneWidget);
      expect(find.text('Doubles only'), findsOneWidget);
    });

    testWidgets('selecting Reverse flips config.variant and enables Apply',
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

      await tester.tap(find.text('Reverse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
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

      expect(find.text('Rounds'), findsOneWidget);
      // Open the dropdown. `_NumberField` wraps `DropdownButton<int?>`.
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

    testWidgets('Doubles only selection persists', (tester) async {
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

      await tester.tap(find.text('Doubles only'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      applied!.maybeMap(
        aroundTheClock: (c) => expect(c.variant, 'doublesOnly'),
        orElse: () => fail('Returned config was not ATC'),
      );
    });
  });

  group('Legs to win stepper accessible names (#666)', () {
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

      expect(find.text('Legs to win'), findsOneWidget);
      expect(find.bySemanticsLabel('Increase legs to win'), findsOneWidget);
      expect(find.bySemanticsLabel('Decrease legs to win'), findsOneWidget);
    });

    testWidgets('Cricket +/- buttons expose increment/decrement semantic labels',
        (tester) async {
      await _openPanel(tester, initial: const GameConfig.cricket());

      expect(find.text('Legs to win'), findsOneWidget);
      expect(find.bySemanticsLabel('Increase legs to win'), findsOneWidget);
      expect(find.bySemanticsLabel('Decrease legs to win'), findsOneWidget);
    });
  });

  group('Config dropdown accessible names', () {
    testWidgets('Checkout Practice dropdowns name their own field',
        (tester) async {
      await _openPanel(tester, initial: const GameConfig.checkoutPractice());

      expect(find.bySemanticsLabel(RegExp(r'^170\nOptions: Checkout$')),
          findsOneWidget);
      expect(find.bySemanticsLabel(
              RegExp(r'^No limit\nOptions: Target successes$')),
          findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('rounds', caseSensitive: false)),
          findsNothing);
    });

    testWidgets('Random Checkout Practice names FROM and TO', (tester) async {
      await _openPanel(
        tester,
        initial: const GameConfig.checkoutPractice(targetMode: 'random'),
      );

      expect(find.bySemanticsLabel(RegExp(r'\nOptions: From$')),
          findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'\nOptions: To$')), findsOneWidget);
    });

    testWidgets('the ∞ option is announced as "No limit"', (tester) async {
      await _openPanel(tester, initial: const GameConfig.checkoutPractice());

      expect(find.bySemanticsLabel(RegExp(r'^No limit\n')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('∞')), findsNothing);
    });

    testWidgets('the X01 rounds dropdown still names Rounds', (tester) async {
      await _openPanel(
        tester,
        initial: const GameConfig.x01(
          startingScore: 501,
          inStrategy: 'straight',
          outStrategy: 'double',
        ),
      );

      expect(find.bySemanticsLabel(RegExp(r'^No limit\nOptions: Rounds$')),
          findsOneWidget);
    });
  });

  // ── Every sheet on a small phone ──────────────────────────────────────────

  group('on a 360 x 640 phone', () {
    const configs = {
      'X01': GameConfig.x01(
        startingScore: 601,
        inStrategy: 'straight',
        outStrategy: 'double',
      ),
      'Cricket': GameConfig.cricket(
        scoring: 'cut-throat',
        targetMode: 'random',
        numbers: GameConfigurationConstants.cricketNumbers,
      ),
      'Around the Clock': GameConfig.aroundTheClock(variant: 'doublesOnly'),
      'Shanghai': GameConfig.shanghai(),
      'Checkout fixed': GameConfig.checkoutPractice(),
      'Checkout progressive':
          GameConfig.checkoutPractice(targetMode: 'progressive'),
    };
    for (final MapEntry(key: name, value: config) in configs.entries) {
      testWidgets('$name fits and scrolls in every language', (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        for (final locale in kSupportedLocales) {
          for (final scale in [1.0, 1.4]) {
            await tester.pumpWidget(MaterialApp(
              key: ValueKey('$locale $scale'),
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: kSupportedLocales,
              theme: AppTheme.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: GameConfigPanel(initialConfig: config),
                ),
              ),
            ));
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull, reason: '$locale $scale');
            final apply = find.widgetWithText(
              FilledButton,
              lookupAppLocalizations(locale).setupApply,
            );
            expect(tester.getRect(apply).bottom, lessThanOrEqualTo(640));
          }
        }
      });
    }
  });

  // ── Large text (DESIGN_SYSTEM §13) ────────────────────────────────────────

  group('Sheet title at large text', () {
    const titles = {
      'fr': 'Configuration',
      'de': 'Konfiguration',
      'it': 'Configurazione',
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

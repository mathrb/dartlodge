import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/presentation/pages/variant_selection_page.dart';
import 'package:dart_lodge/features/game/presentation/providers/game_setup_provider.dart';
import 'package:dart_lodge/features/game/presentation/state/game_setup_state.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/players/domain/repositories/player_repository.dart';

// ── Fakes ────────────────────────────────────────────────────────────────────

class _FakePlayerRepository implements PlayerRepository {
  @override
  Future<List<Player>> getAllPlayers() async => [];
  @override
  Future<Player?> getPlayer(String playerId) async => null;
  @override
  Future<void> createPlayer(Player player) async {}
  @override
  Future<void> updatePlayerName(String playerId, String name) async {}
  @override
  Future<void> touchPlayer(String playerId) async {}
  @override
  Future<bool> hasGameHistory(String playerId) async => false;
  @override
  Future<void> deletePlayer(String playerId) async {}
  @override
  Stream<List<Player>> watchAllPlayers() => const Stream.empty();
}

/// Notifier override that starts in a fixed state (no init side-effects).
class _FixedGameSetupNotifier extends GameSetupNotifier {
  _FixedGameSetupNotifier(this._fixedState);
  final GameSetupState _fixedState;

  @override
  GameSetupState build() => _fixedState;
}

/// Last-played override: always reports [_config], no SharedPreferences.
class _FixedLastGameConfig extends LastGameConfig {
  _FixedLastGameConfig(this._config);
  final GameConfig _config;

  @override
  Future<GameConfig?> build(String category) async => _config;
}

// ── Helpers ───────────────────────────────────────────────────────────────────

/// Builds a testable app for [category] with optional [setupState].
/// Exposes [pushedRoutes] to verify navigation.
Widget _buildApp(
  String category, {
  GameSetupState? setupState,
  List<String>? pushedRoutes,
  Locale? locale,
  bool dark = false,
  GameConfig? lastConfig,
}) {
  final captured = pushedRoutes ?? [];
  final router = GoRouter(
    initialLocation: '/game/variant-selection/$category',
    routes: [
      GoRoute(
        path: '/game/variant-selection/:category',
        builder: (context, state) => VariantSelectionPage(
          category: state.pathParameters['category'] ?? category,
        ),
      ),
      GoRoute(
        path: '/game/player-selection',
        builder: (_, __) {
          captured.add('/game/player-selection');
          return const Scaffold(body: Text('player-selection'));
        },
      ),
    ],
  );

  final initialState = setupState ?? const GameSetupState.selectingType();

  return ProviderScope(
    overrides: [
      playerRepositoryProvider.overrideWithValue(_FakePlayerRepository()),
      gameSetupProvider.overrideWith(() => _FixedGameSetupNotifier(initialState)),
      if (lastConfig != null)
        lastGameConfigProvider.overrideWith(() => _FixedLastGameConfig(lastConfig)),
    ],
    child: MaterialApp.router(theme: dark ? AppTheme.dark() : AppTheme.light(), locale: locale, localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: kSupportedLocales, routerConfig: router),
  );
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  group('VariantSelectionPage — X01', () {
    testWidgets('renders 4 enabled rows and no Custom row', (tester) async {
      await tester.pumpWidget(_buildApp('x01'));
      await tester.pumpAndSettle();

      expect(find.text('501'), findsOneWidget);
      expect(find.text('301'), findsOneWidget);
      expect(find.text('701'), findsOneWidget);
      expect(find.text('901'), findsOneWidget);
      expect(find.text('Custom', skipOffstage: false), findsNothing);
    });

    testWidgets('page title "X01" is displayed', (tester) async {
      await tester.pumpWidget(_buildApp('x01'));
      await tester.pumpAndSettle();

      expect(find.text('X01'), findsOneWidget);
    });

    testWidgets('tapping 501 row navigates to /game/player-selection',
        (tester) async {
      final pushed = <String>[];
      await tester.pumpWidget(_buildApp('x01', pushedRoutes: pushed));
      await tester.pumpAndSettle();

      await tester.tap(find.text('501'));
      await tester.pumpAndSettle();

      expect(find.text('player-selection'), findsOneWidget);
    });
  });

  group('VariantSelectionPage — Cricket', () {
    testWidgets('renders enabled rows and no Custom row', (tester) async {
      await tester.pumpWidget(_buildApp('cricket'));
      await tester.pumpAndSettle();

      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('No Score'), findsOneWidget);
      expect(find.text('Cut Throat', skipOffstage: false), findsOneWidget);
      expect(find.text('Custom', skipOffstage: false), findsNothing);
    });

    testWidgets('page title "Cricket" is displayed', (tester) async {
      await tester.pumpWidget(_buildApp('cricket'));
      await tester.pumpAndSettle();

      expect(find.text('Cricket'), findsOneWidget);
    });
  });

  group('VariantSelectionPage — Practice', () {
    testWidgets('renders 4 drill rows (no Shanghai or Count-Up)', (tester) async {
      await tester.pumpWidget(_buildApp('practice'));
      await tester.pumpAndSettle();

      expect(find.text('Around the Clock'), findsOneWidget);
      expect(find.text('Catch 40', skipOffstage: false), findsOneWidget);
      expect(find.text("Bob's 27", skipOffstage: false), findsOneWidget);
      expect(find.text('Checkout', skipOffstage: false), findsOneWidget);

      // Shanghai and Count-Up moved to the Casual category.
      expect(find.text('Shanghai', skipOffstage: false), findsNothing);
      expect(find.text('Count-Up', skipOffstage: false), findsNothing);
    });

    testWidgets('no disabled rows in practice', (tester) async {
      await tester.pumpWidget(_buildApp('practice'));
      await tester.pumpAndSettle();

      final opacities = tester.widgetList<Opacity>(find.byType(Opacity));
      expect(opacities.where((o) => o.opacity == 0.38), isEmpty);
    });

    testWidgets('page title "Practice" is displayed', (tester) async {
      await tester.pumpWidget(_buildApp('practice'));
      await tester.pumpAndSettle();

      expect(find.text('Practice'), findsOneWidget);
    });
  });

  group('VariantSelectionPage — Casual', () {
    testWidgets('renders Shanghai and Count-Up only', (tester) async {
      await tester.pumpWidget(_buildApp('casual'));
      await tester.pumpAndSettle();

      expect(find.text('Shanghai'), findsOneWidget);
      expect(find.text('Count-Up'), findsOneWidget);

      // Drills do not appear under Casual.
      expect(find.text('Around the Clock', skipOffstage: false), findsNothing);
      expect(find.text('Catch 40', skipOffstage: false), findsNothing);
      expect(find.text("Bob's 27", skipOffstage: false), findsNothing);
      expect(find.text('170 Checkout', skipOffstage: false), findsNothing);
    });

    testWidgets('no disabled rows in casual', (tester) async {
      await tester.pumpWidget(_buildApp('casual'));
      await tester.pumpAndSettle();

      final opacities = tester.widgetList<Opacity>(find.byType(Opacity));
      expect(opacities.where((o) => o.opacity == 0.38), isEmpty);
    });

    testWidgets('page title "Casual" is displayed', (tester) async {
      await tester.pumpWidget(_buildApp('casual'));
      await tester.pumpAndSettle();

      expect(find.text('Casual'), findsOneWidget);
    });
  });

  group('VariantSelectionPage — latest played', () {
    const config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 2,
      totalRounds: 15,
    );

    testWidgets('shows the last configuration and starts from it',
        (tester) async {
      await tester.pumpWidget(_buildApp('x01', lastConfig: config));
      await tester.pumpAndSettle();

      for (final text in ['Latest played', 'In', 'Out', 'Legs', 'Rounds']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Bo3'), findsOneWidget);

      await tester.tap(find.text('Latest played'));
      await tester.pumpAndSettle();
      expect(find.text('player-selection'), findsOneWidget);
    });

    testWidgets('large text wraps instead of overflowing, in every locale',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final locale in kSupportedLocales) {
        for (final category in ['x01', 'cricket', 'casual', 'practice']) {
          await tester.pumpWidget(KeyedSubtree(
            key: ValueKey('$locale $category'),
            child: _buildApp(
              category,
              locale: locale,
              lastConfig: category == 'x01' ? config : null,
            ),
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$locale $category');
        }
      }
    });
  });

  group('VariantSelectionPage — localized category title', () {
    for (final (category, locale, expected) in const [
      ('casual', Locale('fr'), 'Détente'),
      ('practice', Locale('fr'), 'Entraînement'),
      ('practice', Locale('es'), 'Entrenamiento'),
      ('practice', Locale('de'), 'Übung'),
    ]) {
      testWidgets(
          '$category title is "$expected" in ${locale.languageCode} and stays '
          'on one line on a phone', (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_buildApp(category, locale: locale));
        await tester.pumpAndSettle();

        final title = find.text(expected);
        expect(title, findsOneWidget);
        expect(find.text(category == 'casual' ? 'Casual' : 'Practice'), findsNothing);

        // Laid out at its full one-line width (no mid-word break) and
        // painted inside the screen.
        final paragraph = tester.renderObject<RenderParagraph>(title);
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(
              paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5),
        );
        final rect = tester.getRect(title);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(412));
      });
    }
  });

  group('VariantSelectionPage — rules info icon', () {
    testWidgets('each enabled X01 row has an info icon', (tester) async {
      await tester.pumpWidget(_buildApp('x01'));
      await tester.pumpAndSettle();

      // 4 enabled X01 rows × 1 info_outline each.
      expect(find.byIcon(Icons.info_outline), findsNWidgets(4));
    });

    testWidgets('tapping info icon opens rules sheet without navigating',
        (tester) async {
      final pushed = <String>[];
      await tester.pumpWidget(_buildApp('cricket', pushedRoutes: pushed));
      await tester.pumpAndSettle();

      // Tap the info icon next to "Standard".
      final standardRow = find.ancestor(
        of: find.text('Standard'),
        matching: find.byType(Row),
      ).first;
      final infoIcon = find.descendant(
        of: standardRow,
        matching: find.byIcon(Icons.info_outline),
      );
      await tester.tap(infoIcon);
      await tester.pumpAndSettle();

      expect(find.text('Cricket: Standard'), findsOneWidget);
      expect(find.text('player-selection'), findsNothing);
    });
  });
  // The variant chosen before coming back to this page keeps the accent. It is
  // accent TEXT, so it goes through `AppTheme.accentForeground`.
  group('VariantSelectionPage — accent text colour', () {
    const config501 = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );
    // A different last-played config, so the selected row's "501" title is
    // the only "501" text on the page.
    const config301 = GameConfig.x01(
      startingScore: 301,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );
    const selected = GameSetupState.configuringGame(
      gameType: GameType.x01,
      config: config501,
    );

    Color? colourOf(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style?.color;

    testWidgets('light theme: the selected title is primary', (tester) async {
      await tester.pumpWidget(
          _buildApp('x01', setupState: selected, lastConfig: config301));
      await tester.pumpAndSettle();

      expect(colourOf(tester, '501'), AppColors.primary);
    });

    testWidgets('dark theme: it keeps the accent', (tester) async {
      await tester.pumpWidget(_buildApp('x01',
          setupState: selected, lastConfig: config301, dark: true));
      await tester.pumpAndSettle();

      expect(colourOf(tester, '501'), AppColorsDark.primaryFixed);
    });
  });
}

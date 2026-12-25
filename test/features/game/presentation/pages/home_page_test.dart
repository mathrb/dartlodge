import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:dart_lodge/features/game/presentation/pages/home_page.dart';
import 'package:dart_lodge/features/game/presentation/providers/game_setup_provider.dart';
import 'package:dart_lodge/features/game/presentation/state/game_setup_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/game_category_icon_widget.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/players/domain/repositories/player_repository.dart';

// ── Fakes ─────────────────────────────────────────────────────────────────────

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

class _FixedGameSetupNotifier extends GameSetupNotifier {
  @override
  GameSetupState build() => const GameSetupState.selectingType();
}

// ── Helpers ───────────────────────────────────────────────────────────────────

Widget _buildApp({GoRouter? router, Locale? locale}) {
  final r = router ??
      GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, __) => const HomePage()),
        ],
      );

  return ProviderScope(
    overrides: [
      playerRepositoryProvider.overrideWithValue(_FakePlayerRepository()),
      gameSetupProvider.overrideWith(() => _FixedGameSetupNotifier()),
    ],
    child: MaterialApp.router(
      routerConfig: r,
      theme: AppTheme.light(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
    ),
  );
}

/// A phone of [size] with a status bar and a three-button navigation bar.
void _useScreen(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
  addTearDown(tester.view.reset);
}

/// Builds an app whose router captures which page was navigated to.
GoRouter _navRouter(List<String> captured) => GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, __) => const HomePage()),
        GoRoute(
          path: '/game/variant-selection/:category',
          builder: (_, s) {
            final cat = s.pathParameters['category']!;
            captured.add('/game/variant-selection/$cat');
            return Scaffold(body: Text('variant-selection-$cat'));
          },
        ),
        GoRoute(
          path: '/history',
          builder: (_, __) {
            captured.add('/history');
            return const Scaffold(body: Text('history'));
          },
        ),
        GoRoute(
          path: '/players',
          builder: (_, __) {
            captured.add('/players');
            return const Scaffold(body: Text('players'));
          },
        ),
        GoRoute(
          path: '/settings',
          builder: (_, __) {
            captured.add('/settings');
            return const Scaffold(body: Text('settings'));
          },
        ),
        GoRoute(
          path: '/stats',
          builder: (_, __) {
            captured.add('/stats');
            return const Scaffold(body: Text('stats'));
          },
        ),
      ],
    );

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── Render tests ────────────────────────────────────────────────────────────

  group('HomePage — render', () {
    testWidgets('renders DartLodge app title in header', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      expect(find.text('DartLodge'), findsOneWidget);
    });

    testWidgets('renders all four game cards', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      expect(find.text('X01'), findsOneWidget);
      expect(find.text('Cricket'), findsOneWidget);
      expect(find.text('Casual'), findsOneWidget);
      expect(find.text('Practice'), findsOneWidget);
    });

    testWidgets('renders nav rows for Statistics, History, Players',
        (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Statistics'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Players'), findsOneWidget);
    });

    testWidgets('renders descriptor labels for nav rows', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Analyze Data'), findsOneWidget);
      expect(find.text('Sessions'), findsOneWidget);
      expect(find.text('Roster'), findsOneWidget);
    });

    testWidgets('AppBar displays settings icon with Settings tooltip',
        (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      expect(find.byTooltip('Settings'), findsOneWidget);
    });

    testWidgets('subtitles/descriptors + Settings are localized (fr) — #612',
        (tester) async {
      await tester.pumpWidget(_buildApp(locale: const Locale('fr')));
      await tester.pumpAndSettle();

      // Subtitles/descriptors render the French values, and the
      // English literals are gone.
      expect(find.text('Jeu stratégique'), findsOneWidget); // Cricket subtitle
      expect(find.text('Analyser les données'), findsOneWidget); // Statistics
      expect(find.text('Effectif'), findsOneWidget); // Players "Roster"
      expect(find.text('Strategic Play'), findsNothing);
      expect(find.text('Roster'), findsNothing);
      expect(find.byTooltip('Paramètres'), findsOneWidget);
    });

    testWidgets('category and nav-row titles are localized (fr)',
        (tester) async {
      await tester.pumpWidget(_buildApp(locale: const Locale('fr')));
      await tester.pumpAndSettle();

      expect(find.text('Détente'), findsOneWidget);
      expect(find.text('Entraînement'), findsOneWidget);
      expect(find.text('Statistiques'), findsOneWidget);
      expect(find.text('Historique'), findsOneWidget);
      expect(find.text('Joueurs'), findsOneWidget);
      // Game names stay as they are.
      expect(find.text('X01'), findsOneWidget);
      expect(find.text('Cricket'), findsOneWidget);
      for (final english in [
        'Casual',
        'Practice',
        'Statistics',
        'History',
        'Players',
      ]) {
        expect(find.text(english), findsNothing, reason: english);
      }
    });

    testWidgets('nav-row titles match the destination page titles in every '
        'locale', (tester) async {
      for (final locale in kSupportedLocales) {
        await tester.pumpWidget(_buildApp(locale: locale));
        await tester.pumpAndSettle();
        final l10n = await AppLocalizations.delegate.load(locale);
        for (final title in [
          l10n.statsTitle,
          l10n.historyTitle,
          l10n.playersTitle,
          l10n.homeCategoryCasual,
          l10n.homeCategoryPractice,
        ]) {
          expect(find.text(title), findsOneWidget,
              reason: '${locale.toLanguageTag()}: $title');
        }
      }
    });

    testWidgets('each game card draws its own glyph', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      final glyphs = tester
          .widgetList<GameCategoryIcon>(find.byType(GameCategoryIcon))
          .map((w) => w.glyph);
      expect(glyphs, GameCategoryGlyph.values);
    });

    testWidgets('fits a 360 x 640 phone with its system bars, in every locale',
        (tester) async {
      _useScreen(tester, const Size(360, 640));
      for (final locale in kSupportedLocales) {
        await tester.pumpWidget(_buildApp(locale: locale));
        await tester.pumpAndSettle();
        final position =
            tester.state<ScrollableState>(find.byType(Scrollable)).position;
        expect(position.maxScrollExtent, 0, reason: locale.toLanguageTag());
      }
    });

    testWidgets('large text wraps instead of overflowing, in every locale',
        (tester) async {
      _useScreen(tester, const Size(360, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final locale in kSupportedLocales) {
        await tester.pumpWidget(_buildApp(locale: locale));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: locale.toLanguageTag());
        final l10n = await AppLocalizations.delegate.load(locale);
        await tester.ensureVisible(find.text(l10n.playersTitle));
        expect(find.text(l10n.playersTitle).hitTestable(), findsOneWidget);
      }
    });
  });

  // ── Navigation tests ─────────────────────────────────────────────────────────

  group('HomePage — navigation', () {
    testWidgets('tapping X01 row navigates to /game/variant-selection/x01',
        (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('X01'));
      await tester.pumpAndSettle();

      expect(find.text('variant-selection-x01'), findsOneWidget);
    });

    testWidgets(
        'tapping Cricket row navigates to /game/variant-selection/cricket',
        (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cricket'));
      await tester.pumpAndSettle();

      expect(find.text('variant-selection-cricket'), findsOneWidget);
    });

    testWidgets(
        'tapping Casual row navigates to /game/variant-selection/casual',
        (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Casual'));
      await tester.pumpAndSettle();

      expect(find.text('variant-selection-casual'), findsOneWidget);
    });

    testWidgets(
        'tapping Practice row navigates to /game/variant-selection/practice',
        (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();

      expect(find.text('variant-selection-practice'), findsOneWidget);
    });

    testWidgets('tapping Statistics row navigates to /stats', (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Statistics'));
      await tester.pumpAndSettle();

      expect(find.text('stats'), findsOneWidget);
    });

    testWidgets('tapping History row navigates to /history', (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();

      expect(find.text('history'), findsOneWidget);
    });

    testWidgets('tapping Players row navigates to /players', (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Players'));
      await tester.tap(find.text('Players'));
      await tester.pumpAndSettle();

      expect(find.text('players'), findsOneWidget);
    });

    testWidgets('tapping settings icon navigates to /settings', (tester) async {
      final captured = <String>[];
      await tester.pumpWidget(_buildApp(router: _navRouter(captured)));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('settings'), findsOneWidget);
    });
  });

  // ── Chevron tests ──────────────────────────────────────────────────────────

  group('HomePage — chevrons', () {
    testWidgets('game cards each have a chevron_right icon', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      final chevrons = tester.widgetList<Icon>(
        find.byWidgetPredicate(
          (w) => w is Icon && w.icon == Icons.chevron_right,
        ),
      );
      // Four game cards each have a chevron.
      expect(chevrons.length, greaterThanOrEqualTo(4));
    });
  });
}

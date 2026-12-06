// The Player Statistics page is the only player page: its header carries an
// Edit action next to the Achievements trophy. Edit pushes the Edit Player
// route with the current name; when that page reports the player was deleted
// (pops `true`), the statistics page closes too.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/statistics/domain/entities/dart_position.dart';
import 'package:dart_lodge/features/statistics/domain/entities/player_leg_snapshot.dart';
import 'package:dart_lodge/features/statistics/domain/entities/player_stats.dart';
import 'package:dart_lodge/features/statistics/presentation/pages/player_stats_page.dart';
import 'package:dart_lodge/features/statistics/presentation/providers/dart_heatmap_provider.dart';
import 'package:dart_lodge/features/statistics/presentation/providers/player_stats_page_provider.dart'
    show
        filteredPlayerStatsProvider,
        playerLegHistoryProvider,
        playerX01StartingScoresProvider;
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

const _stats = PlayerStats(
  playerId: 'p1',
  gameType: GameType.x01,
  totalGames: 0,
  gamesWon: 0,
  winRate: 0,
  threeDartAverage: 0,
  checkoutPercentage: 0,
  highestTurnScore: 0,
  totalDartsThrown: 0,
  dartsPerLeg: 0,
  bustRate: 0,
  legsPlayed: 0,
  legsWon: 0,
  sixtyPlusTurns: 0,
  oneHundredPlusTurns: 0,
  oneFortyPlusTurns: 0,
  oneEightyTurns: 0,
);

final _ann = Player(
  playerId: 'p1',
  name: 'Ann',
  createdAt: DateTime(2026),
  lastActive: DateTime(2026),
);

/// What the stub edit route received.
class _EditCall {
  _EditCall(this.playerId, this.extra);
  final String playerId;
  final Object? extra;
}

Finder _editButton() => find.byTooltip('Edit Player');

IconButton _editIconButton(WidgetTester tester) => tester.widget<IconButton>(
      find.ancestor(of: _editButton(), matching: find.byType(IconButton)),
    );

/// Pumps a list stub at /players with the stats page pushed on top, and a
/// stub edit route offering "deleted" (pops true) and "cancel" (pops null).
Future<(GoRouter, List<_EditCall>)> _pump(
  WidgetTester tester, {
  required Future<Player?> Function() player,
  Locale locale = const Locale('en'),
  double scale = 1.0,
  bool settle = true,
  bool pushStats = true,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final calls = <_EditCall>[];
  final router = GoRouter(
    initialLocation:
        pushStats ? GameRoutes.players : GameRoutes.playerStats('p1'),
    routes: [
      GoRoute(
        path: GameRoutes.players,
        builder: (_, _) => const Scaffold(body: Text('player list')),
        routes: [
          GoRoute(
            path: ':playerId/edit',
            builder: (context, s) {
              calls.add(_EditCall(s.pathParameters['playerId']!, s.extra));
              return Scaffold(
                body: Column(
                  children: [
                    TextButton(
                      onPressed: () => context.pop(true),
                      child: const Text('deleted'),
                    ),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('cancel'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: '/stats/player/:playerId',
        builder: (_, s) =>
            PlayerStatsPage(playerId: s.pathParameters['playerId']!),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        playerProvider('p1').overrideWith((ref) => player()),
        filteredPlayerStatsProvider('p1').overrideWith((ref) async => _stats),
        playerX01StartingScoresProvider('p1')
            .overrideWith((ref) async => const <int>[]),
        playerLegHistoryProvider('p1')
            .overrideWith((ref) async => const <PlayerLegSnapshot>[]),
        dartHeatmapProvider
            .overrideWith((ref, filter) => const <DartPosition>[]),
      ],
      child: MaterialApp.router(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        theme: AppTheme.light(),
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: c!,
        ),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (!pushStats) return (router, calls);
  router.push(GameRoutes.playerStats('p1'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // Let the push transition finish; slower providers stay pending.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
  return (router, calls);
}

void main() {
  group('PlayerStatsPage Edit action', () {
    testWidgets('sits next to the Achievements trophy', (tester) async {
      await _pump(tester, player: () async => _ann);

      expect(_editButton(), findsOneWidget);
      final edit = tester.getRect(_editButton());
      final trophy = tester.getRect(find.byTooltip('Achievements'));
      expect(edit.right, lessThanOrEqualTo(trophy.left + 0.5));
      expect((edit.center.dy - trophy.center.dy).abs(), lessThan(0.5));
      expect(_editIconButton(tester).onPressed, isNotNull);
    });

    testWidgets('pushes Edit Player with the current name', (tester) async {
      final (_, calls) = await _pump(tester, player: () async => _ann);

      await tester.tap(_editButton());
      await tester.pumpAndSettle();

      expect(calls, hasLength(1));
      expect(calls.single.playerId, 'p1');
      expect(calls.single.extra, 'Ann');
    });

    testWidgets('closes the stats page when the player was deleted',
        (tester) async {
      await _pump(tester, player: () async => _ann);

      await tester.tap(_editButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('deleted'));
      await tester.pumpAndSettle();

      expect(find.byType(PlayerStatsPage), findsNothing);
      expect(find.text('player list'), findsOneWidget);
    });

    testWidgets('stays on the stats page when Edit is closed otherwise',
        (tester) async {
      await _pump(tester, player: () async => _ann);

      await tester.tap(_editButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('cancel'));
      await tester.pumpAndSettle();

      expect(find.byType(PlayerStatsPage), findsOneWidget);
    });

    testWidgets(
        'a delete closes the stats page to the Player List when it is the '
        'only route', (tester) async {
      await _pump(tester, player: () async => _ann, pushStats: false);

      await tester.tap(_editButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('deleted'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(PlayerStatsPage), findsNothing);
      expect(find.text('player list'), findsOneWidget);
    });

    testWidgets('is disabled while the player loads', (tester) async {
      await _pump(
        tester,
        player: () => Future<Player?>.delayed(
          const Duration(seconds: 2),
          () => _ann,
        ),
        settle: false,
      );
      expect(_editIconButton(tester).onPressed, isNull);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(_editIconButton(tester).onPressed, isNotNull);
    });

    testWidgets('is disabled when the player does not exist', (tester) async {
      await _pump(tester, player: () async => null);
      expect(_editIconButton(tester).onPressed, isNull);
    });

    testWidgets('is disabled when the player fails to load', (tester) async {
      await _pump(tester, player: () async => throw Exception('db down'));
      expect(_editIconButton(tester).onPressed, isNull);
    });

    for (final locale in const [Locale('de'), Locale('fr')]) {
      testWidgets(
          'both header actions fit at 2.0x (${locale.languageCode}, 412 px)',
          (tester) async {
        await _pump(
          tester,
          player: () async => _ann,
          locale: locale,
          scale: 2.0,
        );
        expect(tester.takeException(), isNull);
        final l10n = await AppLocalizations.delegate.load(locale);
        final edit = tester.getRect(find.byTooltip(l10n.playersEditPlayer));
        final trophy =
            tester.getRect(find.byTooltip(l10n.achievementsPageTitle));
        expect(edit.left, greaterThanOrEqualTo(0));
        expect(trophy.right, lessThanOrEqualTo(412 + 0.5));
        expect(edit.right, lessThanOrEqualTo(trophy.left + 0.5));
      });
    }
  });

  group('PlayerStatsPage Back', () {
    testWidgets('pops to the previous screen', (tester) async {
      await _pump(tester, player: () async => _ann);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(PlayerStatsPage), findsNothing);
      expect(find.text('player list'), findsOneWidget);
    });

    testWidgets(
        'goes to the Player List when the page is the only route '
        '(deep link, web reload, app restoration)', (tester) async {
      await _pump(tester, player: () async => _ann, pushStats: false);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(PlayerStatsPage), findsNothing);
      expect(find.text('player list'), findsOneWidget);
    });
  });
}

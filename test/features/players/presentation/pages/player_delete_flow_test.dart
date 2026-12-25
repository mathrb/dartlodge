// Delete-player flow: a player with game history can never be deleted, so
// the app explains that up front (info dialog with Rename, disabled edit-page
// button) instead of a "This cannot be undone" confirmation that only fails
// afterwards. The confirm dialog remains for players with no games.

import 'dart:async';

import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/error/repository_exception.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/players/domain/repositories/player_repository.dart';
import 'package:dart_lodge/features/players/presentation/pages/edit_player_page.dart';
import 'package:dart_lodge/features/players/presentation/pages/player_list_page.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakePlayerRepository implements PlayerRepository {
  _FakePlayerRepository(List<Player> players)
      : _players = [...players];

  final List<Player> _players;
  final _controller = StreamController<List<Player>>.broadcast();

  /// Ids the history check reports as having games.
  Set<String> withHistory = {};

  /// When set, [hasGameHistory] throws this.
  Exception? historyError;

  /// When set, [hasGameHistory] waits for this before answering.
  Completer<void>? historyGate;

  /// When true, [deletePlayer] refuses every player (the race where a game
  /// starts between the check and the delete).
  bool deleteRefusesWithHistory = false;

  final List<String> deleteCalls = [];

  @override
  Future<bool> hasGameHistory(String playerId) async {
    if (historyGate != null) await historyGate!.future;
    if (historyError != null) throw historyError!;
    return withHistory.contains(playerId);
  }

  @override
  Future<void> deletePlayer(String playerId) async {
    deleteCalls.add(playerId);
    if (deleteRefusesWithHistory || withHistory.contains(playerId)) {
      throw PlayerHasGameHistoryException('Player $playerId has game history');
    }
    _players.removeWhere((p) => p.playerId == playerId);
    _controller.add([..._players]);
  }

  @override
  Stream<List<Player>> watchAllPlayers() async* {
    yield [..._players];
    yield* _controller.stream;
  }

  @override
  Future<List<Player>> getAllPlayers() async => [..._players];
  @override
  Future<Player?> getPlayer(String playerId) async =>
      _players.where((p) => p.playerId == playerId).firstOrNull;
  @override
  Future<void> createPlayer(Player player) async {}
  @override
  Future<void> updatePlayerName(String playerId, String name) async {}
  @override
  Future<void> touchPlayer(String playerId) async {}
}

Player _player(String id, String name) => Player(
      playerId: id,
      name: name,
      createdAt: DateTime(2026),
      lastActive: DateTime(2026),
    );

List<RouteBase> _routes() => [
      GoRoute(
        path: GameRoutes.players,
        builder: (_, _) => const PlayerListPage(),
        routes: [
          GoRoute(
            path: ':playerId/edit',
            builder: (_, s) => EditPlayerPage(
              playerId: s.pathParameters['playerId']!,
              currentName: s.extra as String? ?? '',
            ),
          ),
        ],
      ),
    ];

Future<GoRouter> _pumpApp(
  WidgetTester tester,
  _FakePlayerRepository repo, {
  String initialLocation = GameRoutes.players,
  Object? initialExtra,
  bool settle = true,
}) async {
  final router = GoRouter(
    initialLocation: initialLocation,
    initialExtra: initialExtra,
    routes: _routes(),
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [playerRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp.router(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      routerConfig: router,
    ),
  ));
  if (settle) await tester.pumpAndSettle();
  return router;
}

/// Opens the only player card's 3-dot menu and taps Delete.
Future<void> _openMenuDelete(WidgetTester tester, String name) async {
  expect(find.text(name), findsOneWidget);
  await tester.tap(find.byType(PopupMenuButton<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete').last);
  await tester.pumpAndSettle();
}

Finder _deleteButton() =>
    find.widgetWithText(OutlinedButton, 'Delete player');

void main() {
  group('player list menu', () {
    testWidgets('no history: confirm dialog, Delete removes the player',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Ann')]);
      await _pumpApp(tester, repo);

      await _openMenuDelete(tester, 'Ann');

      expect(find.text('Delete player?'), findsOneWidget);
      expect(find.text('Delete Ann? This cannot be undone.'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(repo.deleteCalls, ['p1']);
      expect(find.text('Ann'), findsNothing);
    });

    testWidgets(
        'with history: info dialog, no destructive button, OK deletes nothing',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Bo')])
        ..withHistory = {'p1'};
      await _pumpApp(tester, repo);

      await _openMenuDelete(tester, 'Bo');

      expect(find.text("Can't delete Bo"), findsOneWidget);
      expect(find.textContaining('Bo has played games.'), findsOneWidget);
      expect(find.text('Delete player?'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Delete'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, 'Rename'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'OK'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(repo.deleteCalls, isEmpty);
      expect(find.text('Bo'), findsOneWidget);
    });

    testWidgets('with history: Rename opens the edit page for that player',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Bo')])
        ..withHistory = {'p1'};
      await _pumpApp(tester, repo);

      await _openMenuDelete(tester, 'Bo');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Rename'));
      await tester.pumpAndSettle();

      expect(find.byType(EditPlayerPage), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Bo'), findsOneWidget);
      expect(repo.deleteCalls, isEmpty);
    });

    testWidgets('history check fails: the confirm dialog still appears',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Ann')])
        ..historyError = Exception('db down');
      await _pumpApp(tester, repo);

      await _openMenuDelete(tester, 'Ann');

      expect(find.text('Delete player?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, ['p1']);
    });

    testWidgets(
        'race: check says no history but the delete is refused, '
        'the snackbar explains it', (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Ann')])
        ..deleteRefusesWithHistory = true;
      await _pumpApp(tester, repo);

      await _openMenuDelete(tester, 'Ann');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Cannot delete a player with game history'),
          findsOneWidget);
      expect(find.text('Ann'), findsOneWidget);
    });
  });

  group('edit page', () {
    testWidgets('with history: Delete player is disabled with a hint',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Bo')])
        ..withHistory = {'p1'};
      await _pumpApp(tester, repo,
          initialLocation: '/players/p1/edit', initialExtra: 'Bo');

      final button = tester.widget<OutlinedButton>(_deleteButton());
      expect(button.onPressed, isNull);
      expect(find.text("Players with games can't be deleted."), findsOneWidget);
    });

    testWidgets('no history: Delete player is enabled, no hint',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Ann')]);
      await _pumpApp(tester, repo,
          initialLocation: '/players/p1/edit', initialExtra: 'Ann');

      final button = tester.widget<OutlinedButton>(_deleteButton());
      expect(button.onPressed, isNotNull);
      expect(find.text("Players with games can't be deleted."), findsNothing);
    });

    testWidgets('no history: a delete pops the edit page with true',
        (tester) async {
      // The Player Statistics page pushes Edit and closes itself on `true`,
      // so it never shows a player that no longer exists.
      final repo = _FakePlayerRepository([_player('p1', 'Ann')]);
      final router = await _pumpApp(tester, repo);
      final result =
          router.push<bool>(GameRoutes.editPlayer('p1'), extra: 'Ann');
      await tester.pumpAndSettle();

      await tester.tap(_deleteButton());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(repo.deleteCalls, ['p1']);
      expect(await result, isTrue);
      expect(find.byType(EditPlayerPage), findsNothing);
    });

    testWidgets('Save pops the edit page without the deleted flag',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Ann')]);
      final router = await _pumpApp(tester, repo);
      final result =
          router.push<bool>(GameRoutes.editPlayer('p1'), extra: 'Ann');
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Anna');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(await result, isNot(isTrue));
      expect(find.byType(EditPlayerPage), findsNothing);
    });

    testWidgets('while the check loads: Delete player is disabled',
        (tester) async {
      final gate = Completer<void>();
      final repo = _FakePlayerRepository([_player('p1', 'Ann')])
        ..historyGate = gate;
      await _pumpApp(tester, repo,
          initialLocation: '/players/p1/edit',
          initialExtra: 'Ann',
          settle: false);
      await tester.pump();

      expect(tester.widget<OutlinedButton>(_deleteButton()).onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();
      expect(
          tester.widget<OutlinedButton>(_deleteButton()).onPressed, isNotNull);
    });

    testWidgets('history check fails: Delete player stays enabled',
        (tester) async {
      final repo = _FakePlayerRepository([_player('p1', 'Ann')])
        ..historyError = Exception('db down');
      await _pumpApp(tester, repo,
          initialLocation: '/players/p1/edit', initialExtra: 'Ann');

      expect(
          tester.widget<OutlinedButton>(_deleteButton()).onPressed, isNotNull);
    });
  });
}

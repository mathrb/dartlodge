// Player Repository Contract Tests

import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/core/persistence/drift/database.dart' as drift_db;
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/players/domain/repositories/player_repository.dart';
import 'package:dart_lodge/core/error/repository_exception.dart';
import '../hybrid_test_runner.dart';

void main() {
  runHybridTests('Player Repository Contract Tests', (base) {
    late PlayerRepository repo;

    setUp(() async {
      repo = await base.createPlayerRepository();
    });

    group('getAllPlayers', () {
      test('should return empty list when no players exist', () async {
        expect(await repo.getAllPlayers(), isEmpty);
      });

      test('should return players ordered by lastActive DESC', () async {
        final p1 = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now().subtract(const Duration(hours: 1)),
        );
        final p2 = Player(
          playerId: 'p2',
          name: 'Bob',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        );

        await repo.createPlayer(p1);
        await repo.createPlayer(p2);

        final players = await repo.getAllPlayers();
        expect(players.length, 2);
        expect(players[0].playerId, 'p2'); // Most active first
        expect(players[1].playerId, 'p1');
      });
    });

    group('createPlayer and getPlayer', () {
      test('should create and retrieve a player', () async {
        final player = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        );

        await repo.createPlayer(player);
        final retrieved = await repo.getPlayer('p1');

        expect(retrieved, isNotNull);
        expect(retrieved?.name, 'Alice');
      });

      test('should throw DuplicatePlayerException on duplicate ID', () async {
        final player = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        );

        await repo.createPlayer(player);

        expect(
          () => repo.createPlayer(player.copyWith(name: 'Bob')),
          throwsA(isA<DuplicatePlayerException>()),
        );
      });

      test('should return null for non-existent player', () async {
        expect(await repo.getPlayer('unknown'), isNull);
      });
    });

    group('updatePlayerName', () {
      test('should update name and lastActive', () async {
        final player = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now().subtract(const Duration(days: 1)),
        );

        await repo.createPlayer(player);
        await repo.updatePlayerName('p1', 'Alice Updated');

        final updated = await repo.getPlayer('p1');
        expect(updated?.name, 'Alice Updated');
        expect(updated!.lastActive.isAfter(player.lastActive), isTrue);
      });

      test('should throw PlayerNotFoundException for unknown player', () async {
        expect(
          () => repo.updatePlayerName('unknown', 'New Name'),
          throwsA(isA<PlayerNotFoundException>()),
        );
      });
    });

    group('touchPlayer', () {
      test('should update lastActive to now', () async {
        final player = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now().subtract(const Duration(days: 1)),
        );

        await repo.createPlayer(player);
        await repo.touchPlayer('p1');

        final updated = await repo.getPlayer('p1');
        expect(updated!.lastActive.isAfter(player.lastActive), isTrue);
      });
    });

    group('deletePlayer', () {
      test('should delete a player with no history', () async {
        final player = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        );

        await repo.createPlayer(player);
        await repo.deletePlayer('p1');

        expect(await repo.getPlayer('p1'), isNull);
      });

      test('should throw PlayerNotFoundException for unknown player', () async {
        expect(
          () => repo.deletePlayer('unknown'),
          throwsA(isA<PlayerNotFoundException>()),
        );
      });

      test('should throw PlayerHasGameHistoryException when history exists',
          () async {
        final player = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        );

        await repo.createPlayer(player);
        await _insertHistory(base, 'p1');

        expect(
          () => repo.deletePlayer('p1'),
          throwsA(isA<PlayerHasGameHistoryException>()),
        );
      });

      test(
          'should leave player row intact when delete is rejected by FK / history check',
          () async {
        final player = Player(
          playerId: 'p1',
          name: 'Alice',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        );

        await repo.createPlayer(player);
        await _insertHistory(base, 'p1');

        await expectLater(
          () => repo.deletePlayer('p1'),
          throwsA(isA<PlayerHasGameHistoryException>()),
        );

        // The transactional guard means the player row must still be there.
        final retrieved = await repo.getPlayer('p1');
        expect(retrieved, isNotNull);
        expect(retrieved!.playerId, 'p1');
      });
    });

    group('hasGameHistory', () {
      Player alice() => Player(
            playerId: 'p1',
            name: 'Alice',
            createdAt: DateTime.now(),
            lastActive: DateTime.now(),
          );

      test('is false for a player who never played', () async {
        await repo.createPlayer(alice());
        expect(await repo.hasGameHistory('p1'), isFalse);
      });

      test('is false for an unknown player id (does not throw)', () async {
        expect(await repo.hasGameHistory('unknown'), isFalse);
      });

      test('is true once the player is in a competitor of an in-progress game',
          () async {
        await repo.createPlayer(alice());
        await _insertHistory(base, 'p1', isComplete: false);
        expect(await repo.hasGameHistory('p1'), isTrue);
      });

      test('is true for a player of a completed game', () async {
        await repo.createPlayer(alice());
        await _insertHistory(base, 'p1');
        expect(await repo.hasGameHistory('p1'), isTrue);
      });

      test('is not affected by another player\'s history', () async {
        await repo.createPlayer(alice());
        await repo.createPlayer(Player(
          playerId: 'p2',
          name: 'Bob',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        ));
        await _insertHistory(base, 'p2');
        expect(await repo.hasGameHistory('p1'), isFalse);
        expect(await repo.hasGameHistory('p2'), isTrue);
      });

      test('is true exactly when deletePlayer refuses the player', () async {
        await repo.createPlayer(alice());
        await repo.createPlayer(Player(
          playerId: 'p2',
          name: 'Bob',
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
        ));
        await _insertHistory(base, 'p2');

        for (final id in ['p1', 'p2']) {
          final predicted = await repo.hasGameHistory(id);
          var refused = false;
          try {
            await repo.deletePlayer(id);
          } on PlayerHasGameHistoryException {
            refused = true;
          }
          expect(refused, predicted, reason: 'player $id');
        }
      });
    });
  });
}

Future<void> _insertHistory(
  DriftTestBase base,
  String playerId, {
  bool isComplete = true,
}) async {
  // Insert in FK order: games → competitors → competitor_players.
  await base.db.into(base.db.games).insert(
        drift_db.GamesCompanion.insert(
          gameId: 'g1',
          gameType: 'x01',
          configJson: '{}',
          startTime: DateTime.now().toIso8601String(),
          isComplete: drift.Value(isComplete ? 1 : 0),
        ),
      );
  await base.db.into(base.db.competitors).insert(
        drift_db.CompetitorsCompanion.insert(
          competitorId: 'c1',
          gameId: 'g1',
          type: 'human',
          name: 'Alice',
        ),
      );
  await base.db.into(base.db.competitorPlayers).insert(
        drift_db.CompetitorPlayersCompanion.insert(
          competitorId: 'c1',
          playerId: playerId,
          rotationPosition: 0,
        ),
      );
}

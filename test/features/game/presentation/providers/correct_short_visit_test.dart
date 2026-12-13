// Correcting a dart of a visit that busted or checked out in under 3 darts.
//
// The engines report `dartsThrownInTurn == 3` for such a visit and pad its
// slots, but the padding is never persisted as `DartThrown` events. The
// correction must still resolve the visit's real darts, never a dart of the
// previous visit, and a padded slot must not be correctable.
//
// Real notifiers and use cases; mocked repositories that record the log.
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/presentation/providers/active_game_provider.dart';
import 'package:dart_lodge/features/game/presentation/providers/active_practice_provider.dart';

import 'active_game_notifier_test.mocks.dart';

void main() {
  late ProviderContainer container;
  late MockGameRepository mockGameRepo;
  late MockGameEventRepository mockEventRepo;
  late MockDartThrowRepository mockDartRepo;
  late List<GameEvent> persisted;
  late int latestSeq;

  ProviderContainer newContainer() => ProviderContainer(overrides: [
        gameRepositoryProvider.overrideWithValue(mockGameRepo),
        gameEventRepositoryProvider.overrideWithValue(mockEventRepo),
        dartThrowRepositoryProvider.overrideWithValue(mockDartRepo),
      ]);

  void wire(Game game, int players) {
    persisted = [
      GameEvent(
        eventId: 'e-turn-1',
        gameId: 'g1',
        eventType: 'TurnStarted',
        localSequence: 1,
        occurredAt: DateTime(2025),
        payload: const {'competitor_id': 'c0', 'turn_index': 0, 'leg_index': 0},
        synced: false,
        actorId: 'system',
        source: EventSource.client,
      ),
    ];
    latestSeq = 1;
    mockGameRepo = MockGameRepository();
    mockEventRepo = MockGameEventRepository();
    mockDartRepo = MockDartThrowRepository();
    when(mockGameRepo.getGame('g1')).thenAnswer((_) async => game);
    when(mockGameRepo.getCompetitors('g1')).thenAnswer((_) async => [
          for (var i = 0; i < players; i++)
            Competitor(
              competitorId: 'c$i',
              gameId: 'g1',
              type: CompetitorType.solo,
              name: 'Player $i',
              players: [CompetitorPlayer(playerId: 'p$i', rotationPosition: i)],
            ),
        ]);
    when(mockEventRepo.getEventsForGame('g1'))
        .thenAnswer((_) async => List.of(persisted));
    when(mockEventRepo.getLatestSequence(any))
        .thenAnswer((_) async => latestSeq);
    when(mockDartRepo.insertDart(any)).thenAnswer((_) async {});
    when(mockDartRepo.deleteDart(any)).thenAnswer((_) async {});
    when(mockEventRepo.appendEvent(any)).thenAnswer((inv) async {
      final e = inv.positionalArguments[0] as GameEvent;
      persisted.add(e);
      if (e.localSequence > latestSeq) latestSeq = e.localSequence;
    });
    when(mockEventRepo.appendEvents(any)).thenAnswer((inv) async {
      final evs = (inv.positionalArguments[0] as List).cast<GameEvent>();
      persisted.addAll(evs);
      for (final e in evs) {
        if (e.localSequence > latestSeq) latestSeq = e.localSequence;
      }
    });
    container = newContainer();
  }

  void reopen() {
    container.dispose();
    container = newContainer();
  }

  tearDown(() => container.dispose());

  Game x01Game() => Game(
        gameId: 'g1',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 101,
          inStrategy: 'straight',
          outStrategy: 'double',
          legsToWin: 1,
        ),
        startTime: DateTime(2025),
        isComplete: false,
      );

  Game checkoutGame() => Game(
        gameId: 'g1',
        gameType: GameType.checkoutPractice,
        config: const GameConfig.checkoutPractice(fixedTarget: 40),
        startTime: DateTime(2025),
        isComplete: false,
      );

  group('X01', () {
    ActiveGameNotifier notifier() =>
        container.read(activeGameProvider('g1').notifier);

    /// P0: 20 20 20 (41), NEXT. P1: 1 1 1 (98), NEXT.
    Future<void> playFirstRound() async {
      await container.read(activeGameProvider('g1').future);
      for (final s in ['20', '20', '20']) {
        await notifier().processDart(s);
      }
      await notifier().advanceTurn();
      for (final s in ['1', '1', '1']) {
        await notifier().processDart(s);
      }
      await notifier().advanceTurn();
    }

    test('1-dart bust in a later visit: the bust dart is corrected', () async {
      wire(x01Game(), 2);
      await playFirstRound();
      await notifier().processDart('T20'); // 41 - 60: bust
      var gs = container.read(activeGameProvider('g1')).value!.gameState;
      expect(gs.competitors[0].score, 41);
      expect(gs.dartsThrownInTurn, 3);

      await notifier().correctTurnDart(0, '20');

      final st = container.read(activeGameProvider('g1'));
      expect(st.hasError, isFalse);
      gs = st.value!.gameState;
      expect(gs.currentTurnIndex, 0);
      expect(gs.competitors[0].score, 21);
      expect(gs.competitors[1].score, 98, reason: "P1's visit must survive");
      expect(gs.dartsThrownInTurn, 1);
      expect(gs.turnActive, isTrue);
    });

    test('padded slots after a 1-dart bust are not correctable', () async {
      wire(x01Game(), 2);
      await playFirstRound();
      await notifier().processDart('T20'); // bust

      expect(await notifier().canCorrectTurnDart(0), isTrue);
      expect(await notifier().canCorrectTurnDart(1), isFalse);
      expect(await notifier().canCorrectTurnDart(2), isFalse);

      final before = persisted.length;
      await notifier().correctTurnDart(2, '20');
      expect(persisted.length, before, reason: 'a padded slot writes nothing');
      final gs = container.read(activeGameProvider('g1')).value!.gameState;
      expect(gs.competitors.map((c) => c.score), [41, 98]);
    });

    test('2-dart bust in a later visit: dart 1 and dart 2 are both its own',
        () async {
      wire(x01Game(), 2);
      await playFirstRound();
      await notifier().processDart('1'); // 40
      await notifier().processDart('T20'); // bust, back to 41

      expect(await notifier().canCorrectTurnDart(1), isTrue);
      expect(await notifier().canCorrectTurnDart(2), isFalse);

      // Fix dart 2: 41 - 1 - 20 = 20, dart 3 to throw.
      await notifier().correctTurnDart(1, '20');
      var gs = container.read(activeGameProvider('g1')).value!.gameState;
      expect(gs.competitors[0].score, 20);
      expect(gs.dartsThrownInTurn, 2);
      expect(gs.competitors[1].score, 98);

      // Then dart 1 of the same visit: 41 - 5 - 20 = 16.
      await notifier().correctTurnDart(0, '5');
      gs = container.read(activeGameProvider('g1')).value!.gameState;
      expect(gs.competitors[0].score, 16);
      expect(gs.dartsThrownInTurn, 2);
      expect(gs.competitors[1].score, 98);
    });

    test('1-dart bust on the first visit of the game is corrected', () async {
      wire(x01Game(), 2);
      await container.read(activeGameProvider('g1').future);
      await notifier().processDart('T20'); // 41
      await notifier().processDart('T20'); // 41 - 60: bust, back to 101
      var gs = container.read(activeGameProvider('g1')).value!.gameState;
      expect(gs.competitors[0].score, 101);
      expect(gs.dartsThrownInTurn, 3);

      await notifier().correctTurnDart(1, '20');
      gs = container.read(activeGameProvider('g1')).value!.gameState;
      expect(persisted.where((e) => e.eventType == 'DartCorrected'),
          isNotEmpty);
      expect(gs.competitors[0].score, 21);
      expect(gs.dartsThrownInTurn, 2);
    });

    test('after a reopen, the bust dart is still the one corrected', () async {
      wire(x01Game(), 2);
      await playFirstRound();
      await notifier().processDart('T20'); // bust
      reopen();
      await container.read(activeGameProvider('g1').future);
      expect(await notifier().canCorrectTurnDart(1), isFalse);

      await notifier().correctTurnDart(0, '20');
      final gs = container.read(activeGameProvider('g1')).value!.gameState;
      expect(gs.competitors.map((c) => c.score), [21, 98]);
      expect(gs.dartsThrownInTurn, 1);
    });
  });

  group('Checkout Practice', () {
    ActivePracticeNotifier notifier() =>
        container.read(activePracticeProvider('g1').notifier);

    test('a bust in a later visit corrects its own dart', () async {
      wire(checkoutGame(), 1);
      await container.read(activePracticeProvider('g1').future);
      for (final s in ['1', '1', '1']) {
        await notifier().processDart(s); // 37
      }
      await notifier().startNextTurn();
      await notifier().processDart('20'); // 17
      await notifier().processDart('T20'); // bust, back to 37

      expect(await notifier().canCorrectTurnDart(1), isTrue);
      expect(await notifier().canCorrectTurnDart(2), isFalse);

      await notifier().correctTurnDart(1, '1');
      final st = container.read(activePracticeProvider('g1'));
      expect(st.hasError, isFalse);
      final gs = st.value!.gameState;
      expect(gs.competitors[0].score, 16);
      expect(gs.dartsThrownInTurn, 2);
    });

    test('a bust on the first visit is corrected', () async {
      wire(checkoutGame(), 1);
      await container.read(activePracticeProvider('g1').future);
      await notifier().processDart('20'); // 20
      await notifier().processDart('T20'); // bust, back to 40

      await notifier().correctTurnDart(0, '10');
      final gs = container.read(activePracticeProvider('g1')).value!.gameState;
      expect(persisted.where((e) => e.eventType == 'DartCorrected'),
          isNotEmpty);
      // 10 + T20 still busts from 40.
      expect(gs.competitors[0].score, 40);
      expect(gs.competitors[0].dartThrows.take(2), ['10', 'T20']);
    });

    test('a 1-dart checkout can be corrected to a miss; padding cannot',
        () async {
      wire(checkoutGame(), 1);
      await container.read(activePracticeProvider('g1').future);
      await notifier().processDart('D20'); // checkout
      var gs = container.read(activePracticeProvider('g1')).value!.gameState;
      expect(gs.dartsThrownInTurn, 3);
      expect(await notifier().canCorrectTurnDart(0), isTrue);
      expect(await notifier().canCorrectTurnDart(1), isFalse);

      await notifier().correctTurnDart(0, 'MISS');
      gs = container.read(activePracticeProvider('g1')).value!.gameState;
      expect(gs.competitors[0].score, 40);
      expect(gs.dartsThrownInTurn, 1);
    });
  });
}

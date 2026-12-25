// Fast taps at the end of a visit, and resuming a game between the visit's
// last dart and NEXT.
//
// 1. Taps queued behind the ActionSerializer before the board rebuilds reach
//    the notifier after the 3rd dart ended the turn. They must be dropped,
//    not turned into an AsyncError that replaces the whole board.
// 2. X01, Cricket and Count-Up persist the visit-closing TurnEnded with the
//    3rd dart but apply it only on NEXT. A cold load (Retry, reopened URL)
//    must land on the same "visit done, NEXT enabled" board, not on a rotated
//    board where no input works.
//
// The tests drive the real notifiers against mocked repositories that record
// the persisted log, then rebuild the board in a fresh container from that
// log, the path a resumed board takes (activeXProvider -> loadedGameState).
//
// The mocks are reused from `active_game_notifier_test.mocks.dart`;
// `GameRepository`/`GameEventRepository`/`DartThrowRepository` are
// interface-generic.

import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:riverpod/riverpod.dart';

import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/presentation/providers/active_count_up_provider.dart';
import 'package:dart_lodge/features/game/presentation/providers/active_cricket_game_provider.dart';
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

  List<Competitor> competitors(int count) => [
        for (var i = 0; i < count; i++)
          Competitor(
            competitorId: 'c$i',
            gameId: 'g1',
            type: CompetitorType.solo,
            name: 'Player $i',
            players: [CompetitorPlayer(playerId: 'p$i', rotationPosition: i)],
          ),
      ];

  GameEvent turnStarted() => GameEvent(
        eventId: 'e-turn-1',
        gameId: 'g1',
        eventType: 'TurnStarted',
        localSequence: 1,
        occurredAt: DateTime(2025),
        payload: const {
          'competitor_id': 'c0',
          'turn_index': 0,
          'leg_index': 0,
        },
        synced: false,
        actorId: 'system',
        source: EventSource.client,
      );

  ProviderContainer newContainer() => ProviderContainer(
        overrides: [
          gameRepositoryProvider.overrideWithValue(mockGameRepo),
          gameEventRepositoryProvider.overrideWithValue(mockEventRepo),
          dartThrowRepositoryProvider.overrideWithValue(mockDartRepo),
        ],
      );

  /// Wires the mocks for [game] with a log holding one TurnStarted. Every
  /// append lands in [persisted], which `getEventsForGame` returns, so a fresh
  /// container sees exactly what the live session wrote.
  void wire(Game game, {int players = 3}) {
    persisted = [turnStarted()];
    latestSeq = 1;

    mockGameRepo = MockGameRepository();
    mockEventRepo = MockGameEventRepository();
    mockDartRepo = MockDartThrowRepository();

    when(mockGameRepo.getGame('g1')).thenAnswer((_) async => game);
    when(mockGameRepo.getCompetitors('g1'))
        .thenAnswer((_) async => competitors(players));
    when(mockEventRepo.getEventsForGame('g1'))
        .thenAnswer((_) async => List.of(persisted));
    when(mockEventRepo.getLatestSequence(any))
        .thenAnswer((_) async => latestSeq);
    when(mockDartRepo.insertDart(any)).thenAnswer((_) async {});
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

  /// "Close the app" and reopen the same game in a fresh container.
  void reopen() {
    container.dispose();
    container = newContainer();
  }

  int countOf(String type) =>
      persisted.where((e) => e.eventType == type).length;

  tearDown(() => container.dispose());

  Game x01Game() => Game(
        gameId: 'g1',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 501,
          inStrategy: 'straight',
          outStrategy: 'double',
          legsToWin: 1,
        ),
        startTime: DateTime(2025),
        isComplete: false,
      );

  Game cricketGame({int? totalRounds}) => Game(
        gameId: 'g1',
        gameType: GameType.cricket,
        config: GameConfig.cricket(totalRounds: totalRounds),
        startTime: DateTime(2025),
        isComplete: false,
      );

  Game countUpGame() => Game(
        gameId: 'g1',
        gameType: GameType.countUp,
        config: const GameConfig.countUp(),
        startTime: DateTime(2025),
        isComplete: false,
      );

  Game atcGame() => Game(
        gameId: 'g1',
        gameType: GameType.aroundTheClock,
        config: const GameConfig.aroundTheClock(),
        startTime: DateTime(2025),
        isComplete: false,
      );

  group('fast taps after the 3rd dart are dropped', () {
    test('X01: 5 unawaited taps keep the board with 3 darts', () async {
      wire(x01Game());
      await container.read(activeGameProvider('g1').future);
      final notifier = container.read(activeGameProvider('g1').notifier);

      await Future.wait([for (var i = 0; i < 5; i++) notifier.processDart('T20')]);

      final state = container.read(activeGameProvider('g1'));
      expect(state.hasError, isFalse);
      final gs = state.value!.gameState;
      expect(gs.currentTurnIndex, 0);
      expect(gs.dartsThrownInTurn, 3);
      expect(gs.turnActive, isFalse);
      expect(gs.competitors[0].score, 321);
      expect(countOf('DartThrown'), 3);
      expect(countOf('TurnEnded'), 1);
    });

    test('Cricket: 5 unawaited taps keep the board with 3 darts', () async {
      wire(cricketGame());
      await container.read(activeCricketGameProvider('g1').future);
      final notifier =
          container.read(activeCricketGameProvider('g1').notifier);

      await Future.wait([for (var i = 0; i < 5; i++) notifier.processDart('T20')]);

      final state = container.read(activeCricketGameProvider('g1'));
      expect(state.hasError, isFalse);
      final gs = state.value!.gameState;
      expect(gs.currentTurnIndex, 0);
      expect(gs.dartsThrownInTurn, 3);
      expect(gs.turnActive, isFalse);
      expect(countOf('DartThrown'), 3);
    });

    test('Count-Up: 5 unawaited taps keep the board with 3 darts', () async {
      wire(countUpGame());
      await container.read(activeCountUpProvider('g1').future);
      final notifier = container.read(activeCountUpProvider('g1').notifier);

      await Future.wait([for (var i = 0; i < 5; i++) notifier.processDart('T20')]);

      final state = container.read(activeCountUpProvider('g1'));
      expect(state.hasError, isFalse);
      final gs = state.value!.gameState;
      expect(gs.dartsThrownInTurn, 3);
      expect(gs.turnActive, isFalse);
      expect(countOf('DartThrown'), 3);
    });

    test('Around the Clock: 5 unawaited taps keep the board with 3 darts',
        () async {
      wire(atcGame());
      await container.read(activePracticeProvider('g1').future);
      final notifier = container.read(activePracticeProvider('g1').notifier);

      await Future.wait([for (var i = 0; i < 5; i++) notifier.processDart('MISS')]);

      final state = container.read(activePracticeProvider('g1'));
      expect(state.hasError, isFalse);
      final gs = state.value!.gameState;
      expect(gs.currentTurnIndex, 0);
      expect(gs.dartsThrownInTurn, 3);
      expect(gs.turnActive, isFalse);
      expect(countOf('DartThrown'), 3);
    });
  });

  group('a board reopened after a full visit and before NEXT', () {
    test('X01: matches the live board and NEXT starts the next player',
        () async {
      wire(x01Game());
      await container.read(activeGameProvider('g1').future);
      final notifier = container.read(activeGameProvider('g1').notifier);
      for (var i = 0; i < 3; i++) {
        await notifier.processDart('T20');
      }
      final live = container.read(activeGameProvider('g1')).value!.gameState;

      reopen();
      final resumed =
          (await container.read(activeGameProvider('g1').future))!.gameState;
      expect(resumed.currentTurnIndex, live.currentTurnIndex);
      expect(resumed.dartsThrownInTurn, 3);
      expect(resumed.turnActive, isFalse);
      expect(resumed.competitors[0].score, 321);

      await container.read(activeGameProvider('g1').notifier).advanceTurn();
      final next = container.read(activeGameProvider('g1'));
      expect(next.hasError, isFalse);
      expect(next.value!.gameState.currentTurnIndex, 1);
      expect(next.value!.gameState.turnActive, isTrue);
      expect(next.value!.gameState.dartsThrownInTurn, 0);
      expect(countOf('TurnEnded'), 1,
          reason: 'NEXT must not persist a second TurnEnded for the visit');

      // The next player can throw.
      await container
          .read(activeGameProvider('g1').notifier)
          .processDart('20');
      expect(
          container.read(activeGameProvider('g1')).value!.gameState
              .competitors[1].score,
          481);
    });

    test('X01: a bust visit resumes on the thrower with the score restored',
        () async {
      wire(Game(
        gameId: 'g1',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 40,
          inStrategy: 'straight',
          outStrategy: 'double',
          legsToWin: 1,
        ),
        startTime: DateTime(2025),
        isComplete: false,
      ));
      await container.read(activeGameProvider('g1').future);
      await container.read(activeGameProvider('g1').notifier).processDart('T20');

      reopen();
      final resumed =
          (await container.read(activeGameProvider('g1').future))!.gameState;
      expect(resumed.currentTurnIndex, 0);
      expect(resumed.turnActive, isFalse);
      expect(resumed.competitors[0].score, 40);

      await container.read(activeGameProvider('g1').notifier).advanceTurn();
      final next = container.read(activeGameProvider('g1')).value!.gameState;
      expect(next.currentTurnIndex, 1);
      expect(next.turnActive, isTrue);
      expect(countOf('TurnEnded'), 1);
    });

    test('Cricket: matches the live board and NEXT starts the next player',
        () async {
      wire(cricketGame());
      await container.read(activeCricketGameProvider('g1').future);
      final notifier =
          container.read(activeCricketGameProvider('g1').notifier);
      for (var i = 0; i < 3; i++) {
        await notifier.processDart('T20');
      }
      final live =
          container.read(activeCricketGameProvider('g1')).value!.gameState;

      reopen();
      final resumed = (await container
              .read(activeCricketGameProvider('g1').future))!
          .gameState;
      expect(resumed.currentTurnIndex, live.currentTurnIndex);
      expect(resumed.dartsThrownInTurn, 3);
      expect(resumed.turnActive, isFalse);

      await container
          .read(activeCricketGameProvider('g1').notifier)
          .nextPlayer();
      final next = container.read(activeCricketGameProvider('g1'));
      expect(next.hasError, isFalse);
      expect(next.value!.gameState.currentTurnIndex, 1,
          reason: 'NEXT must not skip a player');
      expect(next.value!.gameState.turnActive, isTrue);
      expect(countOf('TurnEnded'), 1);
      expect(countOf('DartThrown'), 3,
          reason: 'NEXT must not fill MISS darts for the next player');
    });

    test('Cricket: a tied round cap reached before the reload opens the picker',
        () async {
      wire(cricketGame(totalRounds: 1));
      await container.read(activeCricketGameProvider('g1').future);
      for (var p = 0; p < 3; p++) {
        final notifier =
            container.read(activeCricketGameProvider('g1').notifier);
        for (var i = 0; i < 3; i++) {
          await notifier.processDart('MISS');
        }
        if (p < 2) await notifier.nextPlayer();
      }

      reopen();
      await container.read(activeCricketGameProvider('g1').future);
      await container
          .read(activeCricketGameProvider('g1').notifier)
          .nextPlayer();
      final s = container.read(activeCricketGameProvider('g1'));
      expect(s.hasError, isFalse);
      expect(s.value!.pendingCapSelection, isTrue);
      expect(countOf('DartThrown'), 9,
          reason: 'NEXT must not fill MISS darts for a player who did not throw');
      expect(countOf('TurnEnded'), 3);
    });

    test('Count-Up: matches the live board and NEXT starts the next player',
        () async {
      wire(countUpGame());
      await container.read(activeCountUpProvider('g1').future);
      final notifier = container.read(activeCountUpProvider('g1').notifier);
      for (var i = 0; i < 3; i++) {
        await notifier.processDart('T20');
      }
      final live = container.read(activeCountUpProvider('g1')).value!.gameState;

      reopen();
      final resumed =
          (await container.read(activeCountUpProvider('g1').future))!.gameState;
      expect(resumed.currentTurnIndex, live.currentTurnIndex);
      expect(resumed.dartsThrownInTurn, 3);
      expect(resumed.turnActive, isFalse);

      await container.read(activeCountUpProvider('g1').notifier).advanceTurn();
      final next = container.read(activeCountUpProvider('g1'));
      expect(next.hasError, isFalse);
      expect(next.value!.gameState.currentTurnIndex, 1);
      expect(next.value!.gameState.turnActive, isTrue);
      expect(countOf('TurnEnded'), 1);
    });
  });

  // Around the Clock and Shanghai took any number of players before the cap of
  // six: a game saved with more still opens, plays on and replays.
  for (final (type, config) in [
    (
      GameType.aroundTheClock,
      const GameConfig.aroundTheClock(variant: 'standard'),
    ),
    (GameType.shanghai, const GameConfig.shanghai()),
  ]) {
    test('${type.name}: a 7-player game resumes and rotates', () async {
      wire(
        Game(
          gameId: 'g1',
          gameType: type,
          config: config,
          startTime: DateTime(2025),
          isComplete: false,
        ),
        players: 7,
      );
      final sub = container.listen(activePracticeProvider('g1'), (_, __) {});
      final first = await container.read(activePracticeProvider('g1').future);
      expect(first!.gameState.competitors, hasLength(7));

      // Everybody hits 1 once, then the first player is up again.
      for (var i = 0; i < 7; i++) {
        final notifier = container.read(activePracticeProvider('g1').notifier);
        await notifier.processDart('1');
        await notifier.startNextTurn();
        final live = container.read(activePracticeProvider('g1')).value!;
        expect(live.gameState.currentTurnIndex, (i + 1) % 7);
      }
      sub.close();

      reopen();
      container.listen(activePracticeProvider('g1'), (_, __) {});
      final gs =
          (await container.read(activePracticeProvider('g1').future))!.gameState;
      expect(gs.competitors, hasLength(7));
      expect(gs.currentTurnIndex, 0);
      expect(
        [for (final c in gs.competitors) c.dartThrows.first],
        everyElement('1'),
      );
    });
  }
}

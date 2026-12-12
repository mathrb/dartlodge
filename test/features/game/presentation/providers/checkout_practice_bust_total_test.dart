// Checkout Practice: a busted visit scored 0, so the status-bar turn total
// reads 0 instead of the raw dart sum (#604). The readout is derived from the
// game state (`checkoutPracticeTurnScoredZero`), so it must hold live, after
// a correction that keeps the bust, and after the board is reopened before
// NEXT ROUND — the cases a provider-only flag lost.
//
// The tests drive the real notifier against mocked repositories that record
// the persisted log, then rebuild the board in a fresh container from that
// log, the path a resumed board takes (activePracticeProvider ->
// loadedGameState). The mocks are reused from
// `active_game_notifier_test.mocks.dart`.

import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:riverpod/riverpod.dart';

import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/providers/active_practice_provider.dart';
import 'package:dart_lodge/features/game/presentation/widgets/checkout_practice_turn_total.dart';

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

  setUp(() {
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
    when(mockGameRepo.getGame('g1')).thenAnswer((_) async => Game(
          gameId: 'g1',
          gameType: GameType.checkoutPractice,
          config: const GameConfig.checkoutPractice(fixedTarget: 40),
          startTime: DateTime(2025),
          isComplete: false,
        ));
    when(mockGameRepo.getCompetitors('g1')).thenAnswer((_) async => [
          Competitor(
            competitorId: 'c0',
            gameId: 'g1',
            type: CompetitorType.solo,
            name: 'Player 0',
            players: [CompetitorPlayer(playerId: 'p0', rotationPosition: 0)],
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
  });

  tearDown(() => container.dispose());

  void reopen() {
    container.dispose();
    container = newContainer();
  }

  Future<ActivePracticeNotifier> start() async {
    await container.read(activePracticeProvider('g1').future);
    return container.read(activePracticeProvider('g1').notifier);
  }

  GameState current() =>
      container.read(activePracticeProvider('g1')).value!.gameState;

  test('a bust reads 0 right after the busting dart', () async {
    final n = await start();
    await n.processDart('20');
    await n.processDart('T20');
    final gs = current();
    expect(gs.competitors[0].score, 40);
    expect(gs.dartsThrownInTurn, 3);
    expect(checkoutPracticeTurnScoredZero(gs), isTrue);
  });

  test('a normal visit in progress does not read 0', () async {
    final n = await start();
    await n.processDart('20');
    final gs = current();
    expect(gs.competitors[0].score, 20);
    expect(checkoutPracticeTurnScoredZero(gs), isFalse);
  });

  test('a checkout does not read 0', () async {
    final n = await start();
    await n.processDart('D20');
    final gs = current();
    expect(gs.competitors[0].practiceSuccesses, 1);
    expect(checkoutPracticeTurnScoredZero(gs), isFalse);
  });

  test('a 3-dart bust still reads 0 after correcting one of its darts',
      () async {
    final n = await start();
    await n.processDart('10');
    await n.processDart('10');
    await n.processDart('T20');
    expect(checkoutPracticeTurnScoredZero(current()), isTrue);
    // 10 -> 5: 5 + 10 + T20 still busts from 40.
    await n.correctTurnDart(0, '5');
    final gs = current();
    expect(gs.competitors[0].score, 40);
    expect(gs.dartsThrownInTurn, 3);
    expect(checkoutPracticeTurnScoredZero(gs), isTrue);
  });

  test('a bust still reads 0 after the board is reopened before NEXT',
      () async {
    final n = await start();
    await n.processDart('20');
    await n.processDart('T20');
    reopen();
    final s = await container.read(activePracticeProvider('g1').future);
    final gs = s!.gameState;
    expect(gs.competitors[0].score, 40);
    expect(gs.dartsThrownInTurn, 3);
    expect(checkoutPracticeTurnScoredZero(gs), isTrue);
  });

  test('the next visit starts at 0 darts and does not read 0', () async {
    final n = await start();
    await n.processDart('20');
    await n.processDart('T20');
    await n.startNextTurn();
    expect(checkoutPracticeTurnScoredZero(current()), isFalse);
  });
}

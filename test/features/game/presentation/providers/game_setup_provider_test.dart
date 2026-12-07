import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:dart_lodge/core/error/repository_exception.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/domain/usecases/create_game_use_case.dart';
import 'package:dart_lodge/features/game/presentation/providers/game_setup_provider.dart';
import 'package:dart_lodge/features/game/presentation/state/game_setup_state.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/repositories/game_event_repository.dart';
import 'package:dart_lodge/features/game/domain/repositories/game_repository.dart';
import 'package:dart_lodge/features/players/domain/repositories/player_repository.dart';
import 'package:riverpod/riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_setup_provider_test.mocks.dart';

@GenerateMocks([
  PlayerRepository,
  CreateGameUseCase,
  GameRepository,
  GameEventRepository,
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late MockPlayerRepository mockPlayerRepo;
  late MockCreateGameUseCase mockCreateGameUseCase;
  late MockGameRepository mockGameRepo;

  // _init() chains up to two awaits (getCompletedGames → getCompetitors or
  // getAllPlayers). Drain via microtasks only: Future.delayed(Duration.zero)
  // would yield to the timer queue and trip the autoDispose of
  // gameSetupProvider, recreating the notifier mid-test.
  Future<void> drainInit() async {
    for (var i = 0; i < 6; i++) {
      await Future<void>.microtask(() {});
    }
  }

  ProviderContainer makeContainer(
    MockPlayerRepository mock,
    MockCreateGameUseCase mockUseCase,
    MockGameRepository mockGameRepo,
  ) {
    return ProviderContainer(
      overrides: [
        playerRepositoryProvider.overrideWithValue(mock),
        createGameUseCaseProvider.overrideWithValue(mockUseCase),
        gameRepositoryProvider.overrideWithValue(mockGameRepo),
      ],
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockPlayerRepo = MockPlayerRepository();
    mockCreateGameUseCase = MockCreateGameUseCase();
    mockGameRepo = MockGameRepository();
    // Default: no players — _lockedPlayerIds stays empty
    when(mockPlayerRepo.getAllPlayers()).thenAnswer((_) async => []);
    // Default: no active or completed games
    when(mockGameRepo.getActiveGame()).thenAnswer((_) async => null);
    when(mockGameRepo.getCompletedGames(
      limit: anyNamed('limit'),
      offset: anyNamed('offset'),
      filterByType: anyNamed('filterByType'),
    )).thenAnswer((_) async => []);
    when(mockGameRepo.getCompetitors(any)).thenAnswer((_) async => []);
    container = makeContainer(mockPlayerRepo, mockCreateGameUseCase, mockGameRepo);
  });

  tearDown(() => container.dispose());

  // ── build() ─────────────────────────────────────────────────────────────────

  group('build()', () {
    test('returns GameSetupState.selectingType() immediately', () {
      final state = container.read(gameSetupProvider);
      expect(state, equals(const GameSetupState.selectingType()));
    });
  });

  // ── selectGameType ──────────────────────────────────────────────────────────

  group('selectGameType', () {
    test('X01 → configuringGame with 501 / straight / double / 1 leg', () {
      container.read(gameSetupProvider.notifier).selectGameType(GameType.x01);

      final state = container.read(gameSetupProvider);
      expect(
        state,
        equals(GameSetupState.configuringGame(
          gameType: GameType.x01,
          config: const GameConfig.x01(
            startingScore: 501,
            inStrategy: 'straight',
            outStrategy: 'double',
            legsToWin: 1,
          ),
        )),
      );
    });

    test('Cricket → configuringGame with standard cricket defaults', () {
      container
          .read(gameSetupProvider.notifier)
          .selectGameType(GameType.cricket);

      final state = container.read(gameSetupProvider);
      state.maybeMap(
        configuringGame: (s) {
          expect(s.gameType, GameType.cricket);
          s.config.maybeMap(
            cricket: (c) {
              expect(c.scoring, 'standard');
              expect(c.numbers, GameConfigurationConstants.cricketNumbers);
              expect(c.legsToWin, 1);
            },
            orElse: () => fail('Expected cricket config'),
          );
        },
        orElse: () => fail('Expected configuringGame state'),
      );
    });

    test('aroundTheClock → configuringGame with aroundTheClock config', () {
      container
          .read(gameSetupProvider.notifier)
          .selectGameType(GameType.aroundTheClock);

      final state = container.read(gameSetupProvider);
      state.maybeMap(
        configuringGame: (s) {
          expect(s.gameType, GameType.aroundTheClock);
          expect(s.config, const GameConfig.aroundTheClock());
        },
        orElse: () => fail('Expected configuringGame state'),
      );
    });

  });

  // ── selectVariant ───────────────────────────────────────────────────────────

  group('selectVariant', () {
    const x01Config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );

    test(
        'from selectingType → selectingPlayers, no locked player ⇒ empty ids',
        () {
      container.read(gameSetupProvider.notifier).selectVariant(x01Config);

      container.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) {
              expect(s.gameType, GameType.x01);
              expect(s.config, x01Config);
              expect(s.selectedPlayerIds, isEmpty);
            },
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('from configuringGame → selectingPlayers, config replaced', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectGameType(GameType.x01);

      const newConfig = GameConfig.x01(
        startingScore: 301,
        inStrategy: 'double',
        outStrategy: 'double',
        legsToWin: 3,
      );
      n.selectVariant(newConfig);

      container.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) {
              expect(s.gameType, GameType.x01);
              expect(s.config, newConfig);
            },
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('from selectingPlayers → stays selectingPlayers, config updated', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config); // → selectingPlayers
      n.togglePlayer('p99'); // add extra player to verify ids are preserved

      const updatedConfig = GameConfig.x01(
        startingScore: 701,
        inStrategy: 'straight',
        outStrategy: 'straight',
        legsToWin: 2,
      );
      n.selectVariant(updatedConfig);

      container.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) {
              expect(s.config, updatedConfig);
              expect(s.selectedPlayerIds, contains('p99'));
            },
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('from formingTeams / ready → no-op (code coverage)', () {
      // No public method leads to formingTeams/ready in EPIC-004.
      // This group just confirms the code compiles and the happy-path transitions
      // above cover the map branches.
    });
  });

  // ── togglePlayer ────────────────────────────────────────────────────────────

  group('togglePlayer', () {
    const x01Config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );

    test('adds player id not already in list', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config); // → selectingPlayers, empty ids
      n.togglePlayer('p1');

      container.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) => expect(s.selectedPlayerIds, ['p1']),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('removes player id already in list', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      n.togglePlayer('p1');
      n.togglePlayer('p2');
      n.togglePlayer('p1'); // remove p1

      container.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) {
              expect(s.selectedPlayerIds, isNot(contains('p1')));
              expect(s.selectedPlayerIds, contains('p2'));
            },
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('no-op when called from selectingType', () {
      container.read(gameSetupProvider.notifier).togglePlayer('p1');
      expect(
          container.read(gameSetupProvider), const GameSetupState.selectingType());
    });

    test('no-op when called from configuringGame', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectGameType(GameType.x01);
      n.togglePlayer('p1');
      container.read(gameSetupProvider).maybeMap(
            configuringGame: (_) {}, // still configuringGame — correct
            orElse: () => fail('Expected configuringGame'),
          );
    });
  });

  // ── updateConfig ─────────────────────────────────────────────────────────────

  group('updateConfig', () {
    const x01Config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );
    const updatedConfig = GameConfig.x01(
      startingScore: 301,
      inStrategy: 'double',
      outStrategy: 'double',
      legsToWin: 3,
    );

    test('from selectingType → no-op, stays selectingType', () {
      container.read(gameSetupProvider.notifier).updateConfig(x01Config);
      expect(container.read(gameSetupProvider), const GameSetupState.selectingType());
    });

    test('from configuringGame → config replaced, stays configuringGame', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectGameType(GameType.x01);
      n.updateConfig(updatedConfig);

      container.read(gameSetupProvider).maybeMap(
            configuringGame: (s) => expect(s.config, updatedConfig),
            orElse: () => fail('Expected configuringGame'),
          );
    });

    test('from selectingPlayers → config replaced, stays selectingPlayers', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      n.updateConfig(updatedConfig);

      container.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) => expect(s.config, updatedConfig),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });
  });

  group('updateConfig and X01 handicaps', () {
    GameConfig x01At({required int startingScore}) => GameConfig.x01(
          startingScore: startingScore,
          inStrategy: 'straight',
          outStrategy: 'double',
        );

    Map<String, int> handicaps() => container.read(gameSetupProvider).maybeMap(
          selectingPlayers: (s) => s.playerHandicaps,
          orElse: () => fail('Expected selectingPlayers'),
        );

    test('a start of 201 lowers -200 and -150 to -100 and keeps -50', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01At(startingScore: 501));
      n.setPlayerHandicap('p1', -200);
      n.setPlayerHandicap('p2', -150);
      n.setPlayerHandicap('p3', -50);

      n.updateConfig(x01At(startingScore: 201));

      expect(handicaps(), {'p1': -100, 'p2': -100, 'p3': -50});
    });

    test('a start that allows every handicap keeps them unchanged', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01At(startingScore: 501));
      n.setPlayerHandicap('p1', -200);

      n.updateConfig(x01At(startingScore: 301));

      expect(handicaps(), {'p1': -200});
    });
  });

  // ── reset() ─────────────────────────────────────────────────────────────────

  group('reset()', () {
    test('returns state to selectingType()', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectGameType(GameType.x01);
      expect(
        container.read(gameSetupProvider),
        isNot(const GameSetupState.selectingType()),
      );

      n.reset();

      expect(container.read(gameSetupProvider), const GameSetupState.selectingType());
    });
  });

  // ── canStart ─────────────────────────────────────────────────────────────────

  group('canStart', () {
    const x01Config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );

    test('false in selectingType', () {
      expect(container.read(gameSetupProvider.notifier).canStart, isFalse);
    });

    test('false in configuringGame', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectGameType(GameType.x01);
      expect(n.canStart, isFalse);
    });

    test('false in selectingPlayers with empty list', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      // _lockedPlayerId is null (no players returned), so list is empty
      expect(n.canStart, isFalse);
    });

    test('true in selectingPlayers with ≥1 player', () {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      n.togglePlayer('p1');
      expect(n.canStart, isTrue);
    });
  });

  // ── Locked player (via mocked PlayerRepository) ───────────────────────────

  group('Locked player', () {
    const x01Config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );

    late MockPlayerRepository playersRepo;
    late ProviderContainer lockedContainer;

    setUp(() {
      playersRepo = MockPlayerRepository();
      // getAllPlayers() returns sorted by lastActive DESC — first is most recent
      when(playersRepo.getAllPlayers()).thenAnswer((_) async => [
            Player(
              playerId: 'locked-id',
              name: 'Most Recent',
              createdAt: DateTime(2024),
              lastActive: DateTime(2025),
            ),
            Player(
              playerId: 'other-id',
              name: 'Other',
              createdAt: DateTime(2024),
              lastActive: DateTime(2023),
            ),
          ]);
      final mockGameRepoLocked = MockGameRepository();
      when(mockGameRepoLocked.getActiveGame()).thenAnswer((_) async => null);
      // No completed games → _init() falls back to most-recent player.
      when(mockGameRepoLocked.getCompletedGames(
        limit: anyNamed('limit'),
        offset: anyNamed('offset'),
        filterByType: anyNamed('filterByType'),
      )).thenAnswer((_) async => []);
      when(mockGameRepoLocked.getCompetitors(any)).thenAnswer((_) async => []);
      lockedContainer = makeContainer(playersRepo, MockCreateGameUseCase(), mockGameRepoLocked);
    });

    tearDown(() => lockedContainer.dispose());

    test('locked player is the first player by lastActive DESC', () async {
      lockedContainer.read(gameSetupProvider); // trigger build() + _init()
      await drainInit();

      lockedContainer
          .read(gameSetupProvider.notifier)
          .selectVariant(x01Config);

      lockedContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) =>
                expect(s.selectedPlayerIds.first, 'locked-id'),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('locked player auto-included in selectedPlayerIds on enter', () async {
      lockedContainer.read(gameSetupProvider);
      await drainInit();

      lockedContainer
          .read(gameSetupProvider.notifier)
          .selectVariant(x01Config);

      lockedContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) =>
                expect(s.selectedPlayerIds, contains('locked-id')),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('togglePlayer(lockedPlayerId) removes the locked player (can deselect)',
        () async {
      lockedContainer.read(gameSetupProvider);
      await drainInit();

      final n = lockedContainer.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config); // → selectingPlayers with ['locked-id']
      n.togglePlayer('locked-id'); // should deselect

      lockedContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) =>
                expect(s.selectedPlayerIds, isNot(contains('locked-id'))),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('non-locked player can be toggled normally', () async {
      lockedContainer.read(gameSetupProvider);
      await drainInit();

      final n = lockedContainer.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      n.togglePlayer('other-id'); // add
      n.togglePlayer('other-id'); // remove

      lockedContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) =>
                expect(s.selectedPlayerIds, isNot(contains('other-id'))),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });
  });

  // ── Last roster seeding (most recent completed game) ─────────────────────

  group('Last-roster seeding', () {
    const x01Config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );

    late MockPlayerRepository playersRepo;
    late MockGameRepository gameRepo;
    late ProviderContainer rosterContainer;

    Competitor _soloCompetitor(String compId, String playerId, int pos) =>
        Competitor(
          competitorId: compId,
          gameId: 'g-prev',
          type: CompetitorType.solo,
          name: playerId,
          players: [CompetitorPlayer(playerId: playerId, rotationPosition: pos)],
        );

    setUp(() {
      playersRepo = MockPlayerRepository();
      gameRepo = MockGameRepository();
      when(gameRepo.getActiveGame()).thenAnswer((_) async => null);
      // No fallback needed; the completed game path takes precedence.
      when(playersRepo.getAllPlayers()).thenAnswer((_) async => []);
      rosterContainer =
          makeContainer(playersRepo, MockCreateGameUseCase(), gameRepo);
    });

    tearDown(() => rosterContainer.dispose());

    test('seeds selectedPlayerIds with last game roster in rotation order',
        () async {
      final lastGame = Game(
        gameId: 'g-prev',
        gameType: GameType.x01,
        config: x01Config,
        startTime: DateTime(2026, 4, 20),
        endTime: DateTime(2026, 4, 20, 1),
        isComplete: true,
      );
      when(gameRepo.getCompletedGames(
        limit: anyNamed('limit'),
        offset: anyNamed('offset'),
        filterByType: anyNamed('filterByType'),
      )).thenAnswer((_) async => [lastGame]);
      when(gameRepo.getCompetitors('g-prev')).thenAnswer((_) async => [
            _soloCompetitor('c0', 'alice', 0),
            _soloCompetitor('c1', 'bob', 1),
            _soloCompetitor('c2', 'carol', 2),
          ]);

      rosterContainer.read(gameSetupProvider); // triggers _init()
      await drainInit();

      rosterContainer
          .read(gameSetupProvider.notifier)
          .selectVariant(x01Config);

      rosterContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) =>
                expect(s.selectedPlayerIds, ['alice', 'bob', 'carol']),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test(
        'falls back to single most-recent player when no completed games exist',
        () async {
      when(gameRepo.getCompletedGames(
        limit: anyNamed('limit'),
        offset: anyNamed('offset'),
        filterByType: anyNamed('filterByType'),
      )).thenAnswer((_) async => []);
      when(playersRepo.getAllPlayers()).thenAnswer((_) async => [
            Player(
              playerId: 'top',
              name: 'Top',
              createdAt: DateTime(2024),
              lastActive: DateTime(2026),
            ),
            Player(
              playerId: 'older',
              name: 'Older',
              createdAt: DateTime(2024),
              lastActive: DateTime(2023),
            ),
          ]);

      rosterContainer.read(gameSetupProvider);
      await drainInit();

      rosterContainer
          .read(gameSetupProvider.notifier)
          .selectVariant(x01Config);

      rosterContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) => expect(s.selectedPlayerIds, ['top']),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('truncates roster to gameType.maxPlayers (catch40 max=1)', () async {
      final lastGame = Game(
        gameId: 'g-prev',
        gameType: GameType.x01,
        config: x01Config,
        startTime: DateTime(2026, 4, 20),
        endTime: DateTime(2026, 4, 20, 1),
        isComplete: true,
      );
      when(gameRepo.getCompletedGames(
        limit: anyNamed('limit'),
        offset: anyNamed('offset'),
        filterByType: anyNamed('filterByType'),
      )).thenAnswer((_) async => [lastGame]);
      when(gameRepo.getCompetitors('g-prev')).thenAnswer((_) async => [
            _soloCompetitor('c0', 'alice', 0),
            _soloCompetitor('c1', 'bob', 1),
          ]);

      rosterContainer.read(gameSetupProvider);
      await drainInit();

      rosterContainer
          .read(gameSetupProvider.notifier)
          .selectVariant(const GameConfig.catch40(startingPlayerId: ''));

      rosterContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) {
              expect(s.gameType, GameType.catch40);
              expect(s.selectedPlayerIds, ['alice']);
            },
            orElse: () => fail('Expected selectingPlayers'),
          );
    });

    test('flattens team competitors into rotation-ordered player list',
        () async {
      final lastGame = Game(
        gameId: 'g-prev',
        gameType: GameType.x01,
        config: x01Config,
        startTime: DateTime(2026, 4, 20),
        isComplete: true,
      );
      when(gameRepo.getCompletedGames(
        limit: anyNamed('limit'),
        offset: anyNamed('offset'),
        filterByType: anyNamed('filterByType'),
      )).thenAnswer((_) async => [lastGame]);
      when(gameRepo.getCompetitors('g-prev')).thenAnswer((_) async => [
            const Competitor(
              competitorId: 'team-a',
              gameId: 'g-prev',
              type: CompetitorType.team,
              name: 'Team A',
              players: [
                CompetitorPlayer(playerId: 'a2', rotationPosition: 1),
                CompetitorPlayer(playerId: 'a1', rotationPosition: 0),
              ],
            ),
            const Competitor(
              competitorId: 'team-b',
              gameId: 'g-prev',
              type: CompetitorType.team,
              name: 'Team B',
              players: [
                CompetitorPlayer(playerId: 'b1', rotationPosition: 0),
              ],
            ),
          ]);

      rosterContainer.read(gameSetupProvider);
      await drainInit();

      rosterContainer
          .read(gameSetupProvider.notifier)
          .selectVariant(x01Config);

      rosterContainer.read(gameSetupProvider).maybeMap(
            selectingPlayers: (s) =>
                expect(s.selectedPlayerIds, ['a1', 'a2', 'b1']),
            orElse: () => fail('Expected selectingPlayers'),
          );
    });
  });

  // ── startGame() ───────────────────────────────────────────────────────────

  group('startGame()', () {
    const x01Config = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
      legsToWin: 1,
    );

    Game _fakeGame(String gameId) => Game(
          gameId: gameId,
          gameType: GameType.x01,
          config: x01Config,
          startTime: DateTime(2025),
        );

    test('returns null when not in selectingPlayers (selectingType)', () async {
      // State is selectingType — canStart is false
      final result =
          await container.read(gameSetupProvider.notifier).startGame();
      expect(result, isNull);
      verifyNever(mockCreateGameUseCase.execute(any, any));
    });

    test('returns null when canStart is false (empty player list)', () async {
      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config); // selectingPlayers but no players selected
      // _lockedPlayerId is null, selectedPlayerIds is empty → canStart = false
      final result = await n.startGame();
      expect(result, isNull);
      verifyNever(mockCreateGameUseCase.execute(any, any));
    });

    test('calls execute() and returns gameId on success', () async {
      const returnedGameId = 'game-abc-123';
      when(mockCreateGameUseCase.execute(any, any)).thenAnswer(
        (_) async => _fakeGame(returnedGameId),
      );

      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      n.togglePlayer('p1'); // canStart = true

      final result = await n.startGame();

      expect(result, isNotNull);
      verify(mockCreateGameUseCase.execute(any, any)).called(1);
    });

    test('returns null on ValidationException (does not rethrow)', () async {
      when(mockCreateGameUseCase.execute(any, any))
          .thenThrow(const ValidationException('bad config'));

      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      n.togglePlayer('p1');

      final result = await n.startGame();
      expect(result, isNull);
    });

    test('rethrows non-ValidationException (e.g. DatabaseException)', () async {
      when(mockCreateGameUseCase.execute(any, any))
          .thenThrow(const DatabaseException('db exploded'));

      final n = container.read(gameSetupProvider.notifier);
      n.selectVariant(x01Config);
      n.togglePlayer('p1');

      expect(n.startGame(), throwsA(isA<DatabaseException>()));
    });

    group('abandons a lingering active game', () {
      late MockGameEventRepository mockEventRepo;
      late ProviderContainer abandonContainer;
      final lastPlayedAt = DateTime(2026, 11, 10, 21, 5);

      GameEvent storedEvent(int seq, String type, DateTime at) => GameEvent(
            eventId: 'old-e$seq',
            gameId: 'g-stale',
            eventType: type,
            localSequence: seq,
            occurredAt: at,
            payload: const {},
            synced: false,
            actorId: 'p1',
            source: EventSource.client,
          );

      setUp(() {
        mockEventRepo = MockGameEventRepository();
        when(mockGameRepo.getActiveGame()).thenAnswer((_) async => Game(
              gameId: 'g-stale',
              gameType: GameType.x01,
              config: x01Config,
              startTime: DateTime(2026, 11, 10, 21),
            ));
        when(mockEventRepo.getEventsForGame('g-stale')).thenAnswer(
          (_) async => [
            storedEvent(1, 'GameCreated', DateTime(2026, 11, 10, 21)),
            storedEvent(2, 'TurnStarted', DateTime(2026, 11, 10, 21, 1)),
            storedEvent(3, 'DartThrown', lastPlayedAt),
          ],
        );
        when(mockGameRepo.appendEventsAndCompleteGame(
          events: anyNamed('events'),
          gameId: anyNamed('gameId'),
          winnerCompetitorId: anyNamed('winnerCompetitorId'),
          endTime: anyNamed('endTime'),
        )).thenAnswer((_) async {});
        when(mockCreateGameUseCase.execute(any, any))
            .thenAnswer((_) async => _fakeGame('g-new'));
        abandonContainer = ProviderContainer(
          overrides: [
            playerRepositoryProvider.overrideWithValue(mockPlayerRepo),
            createGameUseCaseProvider.overrideWithValue(mockCreateGameUseCase),
            gameRepositoryProvider.overrideWithValue(mockGameRepo),
            gameEventRepositoryProvider.overrideWithValue(mockEventRepo),
          ],
        );
      });

      tearDown(() => abandonContainer.dispose());

      Future<String?> start() {
        final n = abandonContainer.read(gameSetupProvider.notifier);
        n.selectVariant(x01Config);
        n.togglePlayer('p1');
        return n.startGame();
      }

      test(
          'writes GameCompleted(winner=null) after its last event, '
          'dated at its last event', () async {
        expect(await start(), 'g-new');

        final captured = verify(mockGameRepo.appendEventsAndCompleteGame(
          events: captureAnyNamed('events'),
          gameId: 'g-stale',
          winnerCompetitorId: null,
          endTime: captureAnyNamed('endTime'),
        )).captured;
        final events = captured[0] as List<GameEvent>;
        expect(events, hasLength(1));
        expect(events.single.eventType, 'GameCompleted');
        expect(events.single.gameId, 'g-stale');
        expect(events.single.localSequence, 4);
        expect(events.single.payload['winner_competitor_id'], isNull);
        expect(captured[1], lastPlayedAt);
        verifyNever(mockGameRepo.completeGame(
          gameId: anyNamed('gameId'),
          winnerCompetitorId: anyNamed('winnerCompetitorId'),
          endTime: anyNamed('endTime'),
        ));
      });

      test(
          'only marks complete, with the recorded winner, when the game '
          'already holds its GameCompleted', () async {
        // A win whose events were written but whose completeGame() never ran
        // (app killed between the two steps).
        final wonAt = DateTime(2026, 11, 10, 21, 30);
        when(mockEventRepo.getEventsForGame('g-stale')).thenAnswer(
          (_) async => [
            storedEvent(1, 'GameCreated', DateTime(2026, 11, 10, 21)),
            storedEvent(2, 'LegCompleted', wonAt),
            GameEvent(
              eventId: 'old-e3',
              gameId: 'g-stale',
              eventType: 'GameCompleted',
              localSequence: 3,
              occurredAt: wonAt,
              payload: const {'winner_competitor_id': 'c-winner'},
              synced: false,
              actorId: 'system',
              source: EventSource.client,
            ),
          ],
        );
        when(mockGameRepo.completeGame(
          gameId: anyNamed('gameId'),
          winnerCompetitorId: anyNamed('winnerCompetitorId'),
          endTime: anyNamed('endTime'),
        )).thenAnswer((_) async {});

        expect(await start(), 'g-new');

        verify(mockGameRepo.completeGame(
          gameId: 'g-stale',
          winnerCompetitorId: 'c-winner',
          endTime: wonAt,
        )).called(1);
        verifyNever(mockGameRepo.appendEventsAndCompleteGame(
          events: anyNamed('events'),
          gameId: anyNamed('gameId'),
          winnerCompetitorId: anyNamed('winnerCompetitorId'),
          endTime: anyNamed('endTime'),
        ));
      });

      test('still starts the new game when the stale one is already complete',
          () async {
        when(mockGameRepo.appendEventsAndCompleteGame(
          events: anyNamed('events'),
          gameId: anyNamed('gameId'),
          winnerCompetitorId: anyNamed('winnerCompetitorId'),
          endTime: anyNamed('endTime'),
        )).thenThrow(const GameAlreadyCompleteException('g-stale'));

        expect(await start(), 'g-new');
        verify(mockCreateGameUseCase.execute(any, any)).called(1);
      });
    });
  });
}

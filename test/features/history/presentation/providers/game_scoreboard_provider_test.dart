import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/models/game_result.dart';
import 'package:dart_lodge/features/game/domain/usecases/get_game_result_use_case.dart';
import 'package:dart_lodge/features/history/domain/game_scoreboard.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_scoreboard_provider.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';
import 'package:dart_lodge/features/statistics/domain/repositories/statistics_repository.dart';

import 'game_scoreboard_provider_test.mocks.dart';

@GenerateMocks([StatisticsRepository, GetGameResultUseCase])
void main() {
  late MockStatisticsRepository repository;
  late MockGetGameResultUseCase useCase;
  late ProviderContainer container;

  setUp(() {
    repository = MockStatisticsRepository();
    useCase = MockGetGameResultUseCase();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        statisticsRepositoryProvider.overrideWithValue(repository),
        getGameResultUseCaseProvider.overrideWithValue(useCase),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<GameScoreboard?> read(GameType type) async {
    final provider = gameScoreboardProvider('g1', type);
    final subscription = container.listen(provider, (_, _) {});
    try {
      return await container.read(provider.future);
    } finally {
      subscription.close();
      await container.pump();
    }
  }

  test('a finished game is read once', () async {
    when(repository.getGameStats('g1')).thenAnswer(
      (_) async =>
          const GameStats(gameId: 'g1', gameType: 'x01', byCompetitor: []),
    );
    expect(await read(GameType.x01), isNotNull);
    expect(await read(GameType.x01), isNotNull);
    verify(repository.getGameStats('g1')).called(1);
  });

  test('a failed read is not kept', () async {
    when(repository.getGameStats('g1')).thenAnswer(
      (_) async => throw StateError('no such game'),
    );
    await expectLater(read(GameType.x01), throwsStateError);
    await expectLater(read(GameType.x01), throwsStateError);
    verify(repository.getGameStats('g1')).called(2);
  });

  const results = <GameType, GameResult>{
    GameType.aroundTheClock: GameResult.aroundTheClock(
      competitors: [],
      winnerCompetitorId: null,
      doublesOnly: false,
    ),
    GameType.catch40: GameResult.catch40(
      competitorName: 'Ann',
      score: 6,
      targetsCleared: 2,
    ),
    GameType.bobs27: GameResult.bobs27(
      competitorName: 'Ann',
      finalScore: 40,
      roundReached: 21,
      bustedToZero: false,
    ),
    GameType.checkoutPractice: GameResult.checkoutPractice(
      competitorName: 'Ann',
      attempts: 4,
      successes: 3,
      dartsThrown: 12,
      fromScore: 170,
    ),
  };
  for (final MapEntry(key: type, value: result) in results.entries) {
    test('${type.name} reads its result once', () async {
      when(useCase.execute('g1')).thenAnswer((_) async => result);
      final board = await read(type);
      expect(await read(type), same(board));
      expect(board?.endedEarly, type == GameType.aroundTheClock);
      expect(board?.soloScore, switch (type) {
        GameType.catch40 => 6,
        GameType.bobs27 => 40,
        _ => null,
      });
      expect(board?.checkouts, type == GameType.checkoutPractice ? 3 : null);
      verify(useCase.execute('g1')).called(1);
      verifyZeroInteractions(repository);
    });
  }

  test('a drill without a result has no scoreboard', () async {
    when(useCase.execute('g1')).thenAnswer((_) async => null);
    expect(await read(GameType.catch40), isNull);
  });
}

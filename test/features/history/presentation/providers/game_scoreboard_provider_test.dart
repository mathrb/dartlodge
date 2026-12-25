import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_scoreboard_provider.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';
import 'package:dart_lodge/features/statistics/domain/repositories/statistics_repository.dart';

import 'game_scoreboard_provider_test.mocks.dart';

@GenerateMocks([StatisticsRepository])
void main() {
  late MockStatisticsRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = MockStatisticsRepository();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [statisticsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
  });

  Future<Object?> read(GameType type) async {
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

  test('a drill has no scoreboard and reads nothing', () async {
    for (final type in [
      GameType.aroundTheClock,
      GameType.bobs27,
      GameType.catch40,
      GameType.checkoutPractice,
    ]) {
      expect(await read(type), isNull);
    }
    verifyZeroInteractions(repository);
  });
}

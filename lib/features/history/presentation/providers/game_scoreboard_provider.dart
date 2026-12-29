import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/history/domain/game_scoreboard.dart';

part 'game_scoreboard_provider.g.dart';

/// The scores of one finished game of the history list, null when its result
/// cannot be replayed.
///
/// Each one replays the events of its game, so the list only asks for the
/// cards it builds. The result is kept: a completed game never changes.
@riverpod
Future<GameScoreboard?> gameScoreboard(
  Ref ref,
  String gameId,
  GameType gameType,
) async {
  final GameScoreboard? scoreboard;
  switch (gameType) {
    case GameType.x01:
    case GameType.cricket:
    case GameType.countUp:
      final repository = ref.read(statisticsRepositoryProvider);
      scoreboard = GameScoreboard.fromStats(
        await repository.getGameStats(gameId),
      );
    case GameType.shanghai:
    case GameType.aroundTheClock:
    case GameType.catch40:
    case GameType.bobs27:
    case GameType.checkoutPractice:
      final result = await ref
          .read(getGameResultUseCaseProvider)
          .execute(gameId);
      scoreboard = result == null ? null : GameScoreboard.fromResult(result);
  }
  if (ref.mounted) ref.keepAlive();
  return scoreboard;
}

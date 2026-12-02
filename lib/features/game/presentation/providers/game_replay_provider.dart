import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../domain/engines/event_replay.dart';
import '../../domain/models/game_state.dart';
import '../../../../core/persistence/database_provider.dart';
import '../../../../core/utils/constants.dart';

part 'game_replay_provider.g.dart';

/// Loads a game from persistence and replays all recorded events to produce
/// the current [GameState]. Returns null when no game exists for [gameId].
/// A trailing visit-closing `TurnEnded` is held back (see
/// [holdPendingTurnEnd]) so a resumed board can still tap NEXT.
///
/// Each active-game notifier delegates its [build] to this provider so the
/// fetch → initial-state → replay sequence lives in exactly one place.
@riverpod
Future<GameState?> loadedGameState(Ref ref, String gameId) async {
  // Capture all provider references synchronously before any async gaps,
  // so we don't call ref.read() after the provider has been disposed.
  final gameRepo = ref.read(gameRepositoryProvider);
  final eventRepo = ref.read(gameEventRepositoryProvider);
  final engines = {
    GameType.x01: ref.read(x01EngineProvider),
    GameType.cricket: ref.read(cricketEngineProvider),
    GameType.aroundTheClock: ref.read(aroundTheClockEngineProvider),
    GameType.bobs27: ref.read(bobs27EngineProvider),
    GameType.shanghai: ref.read(shanghaiEngineProvider),
    GameType.catch40: ref.read(catch40EngineProvider),
    GameType.checkoutPractice: ref.read(checkoutPracticeEngineProvider),
    GameType.countUp: ref.read(countUpEngineProvider),
  };

  final game = await gameRepo.getGame(gameId);
  if (game == null) return null;

  final engine = engines[game.gameType];
  if (engine == null) {
    throw UnsupportedError('No engine for: ${game.gameType}');
  }

  final competitors = await gameRepo.getCompetitors(gameId);
  final events = await eventRepo.getEventsForGame(gameId);

  // Hold a trailing visit-closing TurnEnded so the resumed board matches the
  // live one (visit done, NEXT enabled) instead of a rotated, input-less one.
  return replayEvents(
    initial: GameState.initial(game, competitors),
    events: holdPendingTurnEnd(events, game.gameType),
    engine: engine,
  );
}

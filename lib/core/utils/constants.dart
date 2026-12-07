// App Constants and Enums
// Centralized constants and enumerations used throughout the application

// Game Types
enum GameType {
  x01,
  cricket,
  aroundTheClock,
  shanghai,
  catch40,
  bobs27,
  checkoutPractice,
  countUp;

  /// Maximum number of players allowed for this game type, or null if unlimited.
  /// Exhaustive over every enum case so that adding a new GameType is a
  /// compile error here rather than a silent default to "unlimited" (#169).
  int? get maxPlayers => switch (this) {
        GameType.x01 => 6,
        GameType.cricket => 6,
        GameType.aroundTheClock => null,
        GameType.shanghai => null,
        GameType.catch40 => 1,
        GameType.bobs27 => 1,
        GameType.checkoutPractice => 1,
        GameType.countUp => 6,
      };
}

// Competitor Types
enum CompetitorType { solo, team }

// Event Source Enum
enum EventSource {
  client(0),
  server(1),
  vision(2);

  final int value;
  const EventSource(this.value);

  static EventSource fromValue(int value) {
    switch (value) {
      case 0:
        return EventSource.client;
      case 1:
        return EventSource.server;
      case 2:
        return EventSource.vision;
      default:
        throw ArgumentError('Invalid EventSource value: $value');
    }
  }
}

// Database Constants
class DatabaseConstants {
  static const String databaseName = 'darts_app.db';
  // v2 (#522): add unlocked_achievements (first schema migration).
  static const int databaseVersion = 2;
}

// Game Configuration Constants
class GameConfigurationConstants {
  /// The preset starting scores, offered as one-tap segments in the X01
  /// config sheet. Every preset is also in [x01AllowedStartingScores].
  static const List<int> x01StartingScores = [301, 501, 701, 901];

  /// Custom starting scores (SET) run from [x01MinStartingScore] to
  /// [x01MaxStartingScore] in steps of [x01StartingScoreStep].
  static const int x01MinStartingScore = 201;
  static const int x01MaxStartingScore = 1501;
  static const int x01StartingScoreStep = 100;

  /// Every starting score a game can start from (201, 301, ... 1501).
  /// CreateGameUseCase validates against [isValidX01StartingScore].
  static final List<int> x01AllowedStartingScores = List.unmodifiable([
    for (int s = x01MinStartingScore;
        s <= x01MaxStartingScore;
        s += x01StartingScoreStep)
      s,
  ]);

  static bool isValidX01StartingScore(int score) =>
      score >= x01MinStartingScore &&
      score <= x01MaxStartingScore &&
      (score - x01MinStartingScore) % x01StartingScoreStep == 0;

  /// The allowed starting score nearest to [score] (clamped to the range,
  /// rounded to the step), for stored configs that predate the range.
  static int nearestX01StartingScore(int score) {
    final clamped = score.clamp(x01MinStartingScore, x01MaxStartingScore);
    final steps = ((clamped - x01MinStartingScore) / x01StartingScoreStep)
        .round();
    return x01MinStartingScore + steps * x01StartingScoreStep;
  }

  /// X01 handicaps offered per player (each subtracts from the start).
  static const List<int> x01HandicapValues = [0, -50, -100, -150, -200];

  /// Lowest start a player may have after the handicap. It keeps every leg
  /// finishable under double/master out (a start of 1 can never check out)
  /// and matches the old floor (301 - 200).
  static const int x01MinHandicappedStartingScore = 101;

  /// The [x01HandicapValues] that keep [startingScore] + handicap at or above
  /// [x01MinHandicappedStartingScore] (201 offers 0 / -50 / -100).
  static List<int> x01HandicapsFor(int startingScore) => [
        for (final h in x01HandicapValues)
          if (startingScore + h >= x01MinHandicappedStartingScore) h,
      ];

  static const List<String> x01InStrategies = ['straight', 'double', 'master'];
  static const List<String> x01OutStrategies = ['straight', 'double', 'master'];

  static const List<String> cricketNumbers = [
    '15',
    '16',
    '17',
    '18',
    '19',
    '20',
    'bull',
  ];

  // Shanghai: round n targets board number n, and the board stops at 20,
  // so a game can have at most 20 rounds. 7 is the default.
  static const List<int> shanghaiAllowedRounds = [7, 10, 15, 20];

  // Count-up game (rounds-based, additive scoring with optional handicap).
  static const List<int> countUpAllowedRounds = [8, 12, 16, 20];
  static const int countUpDefaultRounds = 8;
  static const List<int> countUpAllowedHandicaps = [0, 50, 100, 150, 200];
}

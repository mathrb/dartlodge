// PlayerStatsAssembler
// Pure-Dart projection-replay layer shared between repository backends.
//
// Takes already-loaded events and metadata; returns a PlayerStats snapshot.
// Owns:
//   - projection runner wiring (X01 / cricket / practice)
//   - DartCorrected replay handling
//   - snapshot → PlayerStats mapping
//
// Does NOT own:
//   - loading events / counting darts / listing games (platform repo job)
//   - leg-limit event trimming (caller passes already-trimmed events)
//   - reactivity / streams (platform repo job)

import 'package:dart_lodge/core/utils/checkout_table.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/utils/cricket_segment_utils.dart';
import 'package:dart_lodge/features/game/domain/engines/event_replay.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/statistics/domain/entities/leg_stats_breakdown.dart';
import 'package:dart_lodge/features/statistics/domain/game_completion.dart';
import 'package:dart_lodge/features/statistics/domain/entities/player_leg_snapshot.dart';
import 'package:dart_lodge/features/statistics/domain/engines/count_up/count_up_average_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/count_up/count_up_first_nine_ppr_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/count_up/count_up_high_score_buckets_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_best_game_hit_rate_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_closure_tracker.dart';
import 'package:dart_lodge/features/statistics/domain/engines/segment_utils.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_first_nine_mpr_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_targets_mixin.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_best_leg_mpt_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_hit_rate_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_legs_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_mark_buckets_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_marks_per_turn_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/cricket/cricket_win_rate_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/projection_engine.dart';
import 'package:dart_lodge/features/statistics/domain/engines/projection_runner.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_average_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_avg_checkout_score_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_best_game_checkout_percentage_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_best_leg_ppr_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_bust_padding.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_bust_rate_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_checkout_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_darts_per_leg_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_double_out_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_first_dart_in_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_finish_tracker.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_first_nine_ppr_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/games_501_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/nine_darter_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_high_score_buckets_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_highest_checkout_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_highest_turn_score_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_legs_projection.dart';
import 'package:dart_lodge/features/statistics/domain/engines/x01/x01_win_rate_projection.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';
import 'package:dart_lodge/features/statistics/domain/entities/player_stats.dart';

/// The cross-type metric bundle for achievement evaluation (#521/#524).
///
/// A statistics-owned record (not the achievements feature's `AchievementMetrics`)
/// so the statistics layer never imports the achievements feature — the
/// achievements watcher (SI-4) maps this record to `AchievementMetrics`,
/// keeping the dependency one-way (achievements → statistics).
typedef AchievementMetricsData = ({
  int total180s,
  int highestCheckout,
  int totalWins,
  int totalDartsThrown,
  int games501Played,
  bool hasNineDarter,
});

class PlayerStatsAssembler {
  const PlayerStatsAssembler();

  static const Set<GameType> _practiceGameTypes = {
    GameType.aroundTheClock,
    GameType.bobs27,
    GameType.shanghai,
    GameType.catch40,
    GameType.checkoutPractice,
  };

  /// True for the practice drill types, whose engines end a drill with
  /// `GameCompleted` alone (no `LegCompleted`).
  static bool isPracticeGameType(GameType gameType) =>
      _practiceGameTypes.contains(gameType);

  /// Computes the cross-type achievement metric bundle for [playerId] (#524).
  ///
  /// [events] is the player's full history across ALL game types, sorted
  /// `(game_id, local_sequence)`; [gameTypesById] maps each gameId to its type
  /// so X01-only projections see only X01 events (a cricket turn scoring 180
  /// points must not inflate the 180 count). [totalDartsThrown] is supplied by
  /// the repository (a `dart_throws` row count), not derived here.
  ///
  /// - total180s: X01 + Count-Up `oneEightyTurns` (both score-max formats).
  /// - highestCheckout / games501Played / hasNineDarter: X01 only.
  /// - totalWins: every `GameCompleted` the player won against at least one
  ///   opponent, across all types. A win needs at least one opponent: solo
  ///   games of any type never count, whatever winner the engine records
  ///   (see [_competitorCountsByGame]).
  AchievementMetricsData achievementMetricsFromEvents({
    required String playerId,
    required List<GameEvent> events,
    required int totalDartsThrown,
    required Map<String, GameType> gameTypesById,
  }) {
    final stripped = _stripCorrectedDarts(events);
    final x01Events = [
      for (final e in stripped)
        if (gameTypesById[e.gameId] == GameType.x01) e
    ];
    final countUpEvents = [
      for (final e in stripped)
        if (gameTypesById[e.gameId] == GameType.countUp) e
    ];

    final x01Runner = ProjectionRunner([
      X01HighScoreBucketsProjection(),
      X01HighestCheckoutProjection(),
      NineDarterProjection(),
      Games501Projection(),
    ])
      ..init(ProjectionContext(
        playerId: playerId,
        gameType: GameType.x01,
        inStrategy: 'straight',
        outStrategy: 'double',
      ));
    x01Runner.run(x01Events);
    final xs = x01Runner.snapshot();

    final countUpRunner = ProjectionRunner([CountUpHighScoreBucketsProjection()])
      ..init(ProjectionContext(
        playerId: playerId,
        gameType: GameType.countUp,
        inStrategy: 'straight',
        outStrategy: 'double',
      ));
    countUpRunner.run(countUpEvents);
    final cus = countUpRunner.snapshot();

    final total180s = (xs['x01.highScoreBuckets']?['oneEightyTurns'] as int? ?? 0) +
        (cus['count_up.highScoreBuckets']?['oneEightyTurns'] as int? ?? 0);
    final competitorCounts = _competitorCountsByGame(stripped);
    final totalWins = stripped
        .where((e) =>
            e.eventType == 'GameCompleted' &&
            e.payload['winner_player_id'] == playerId &&
            (competitorCounts[e.gameId] ?? 0) >= 2)
        .length;

    return (
      total180s: total180s,
      highestCheckout: (xs['x01_highest_checkout']?['highestCheckout'] as int?) ?? 0,
      totalWins: totalWins,
      totalDartsThrown: totalDartsThrown,
      games501Played: (xs['x01.games501']?['games501Played'] as int? ?? 0),
      hasNineDarter: (xs['x01.nineDarter']?['hasNineDarter'] as bool? ?? false),
    );
  }

  /// Number of competitors per gameId, used to tell a contest from a solo
  /// game for the achievement win count.
  ///
  /// Read from the `GameCreated` payload's `competitors` list, which
  /// `CreateGameUseCase` writes for every game type (a team counts as one
  /// competitor). A game whose events carry no `GameCreated` (or an empty
  /// `competitors` list) falls back to the number of distinct competitors on
  /// its `TurnStarted` events: `competitor_id`, or `player_id` when a turn
  /// has no `competitor_id`.
  static Map<String, int> _competitorCountsByGame(List<GameEvent> events) {
    final declared = <String, int>{};
    final turnCompetitors = <String, Set<String>>{};
    for (final e in events) {
      if (e.eventType == 'GameCreated') {
        final competitors = e.payload['competitors'];
        if (competitors is List && competitors.isNotEmpty) {
          declared[e.gameId] = competitors.length;
        }
      } else if (e.eventType == 'TurnStarted') {
        final id = e.payload['competitor_id'] ?? e.payload['player_id'];
        if (id is String) {
          (turnCompetitors[e.gameId] ??= <String>{}).add(id);
        }
      }
    }
    return {
      for (final entry in turnCompetitors.entries)
        entry.key: entry.value.length,
      ...declared,
    };
  }

  /// Computes the canonical Bob's 27 score for one leg of events, scoped to
  /// [playerId]. Mirrors the bonus/penalty replay in `_computeBobs27Stats`:
  /// starts at 27, adds `turnDoubleHits * pointsPerHit` per turn that landed at
  /// least one hit on the round's target, otherwise subtracts `pointsPerHit`.
  /// Rounds 1–20 target the round's double (`D{n}`, worth `n*2`); round 21 is
  /// the Double-Bull finale (`DB`, worth 50) — see `_bobs27Match`/`_bobs27Points`.
  /// Returns null if no player turns were observed. See #190 / #588.
  static int? _bobs27LegScore(List<GameEvent> legEvents, String playerId) {
    int score = 27;
    int currentRound = 1;
    int turnDoubleHits = 0;
    int turnDarts = 0;
    bool inPlayerTurn = false;
    bool sawAnyTurn = false;

    void settleRound() {
      inPlayerTurn = false;
      score += _bobs27RoundDelta(turnDoubleHits, currentRound);
      currentRound++;
    }

    for (final event in legEvents) {
      final epid = event.payload['player_id'] as String?;
      switch (event.eventType) {
        case 'TurnStarted':
          if (epid != playerId) break;
          inPlayerTurn = true;
          turnDoubleHits = 0;
          turnDarts = 0;
          sawAnyTurn = true;
        case 'DartThrown':
          if (!inPlayerTurn || epid != playerId) break;
          turnDarts++;
          final seg = (event.payload['segment'] as num?)?.toInt() ?? 0;
          final mult = (event.payload['multiplier'] as num?)?.toInt() ?? 1;
          if (_bobs27Match(seg, mult, currentRound)) turnDoubleHits++;
        case 'TurnEnded':
          if (!inPlayerTurn || epid != playerId) break;
          settleRound();
      }
    }

    // The drill-ending dart is followed by GameCompleted with no TurnEnded
    // (see `_bobs27EndsOpenRound`): settle that final round too.
    if (_bobs27EndsOpenRound(inPlayerTurn, turnDarts)) settleRound();

    return sawAnyTurn ? score : null;
  }

  /// Shanghai points for one dart `(segment, multiplier)` thrown in [round],
  /// as `StatelessShanghaiEngine` scores it: only a hit on the round's number
  /// counts, worth `number * multiplier`; Bull, misses and other numbers score
  /// 0. The DartThrown payload's `score` is the raw dart value (a T20 in
  /// round 1 = 60), which is not the drill score.
  static int _shanghaiDartScore(int segment, int multiplier, int round) =>
      segment == round && segment != 0 && segment != 25
          ? segment * multiplier
          : 0;

  /// Canonical Shanghai score for one leg of events, scoped to [playerId]
  /// (same rule as `_computeShanghaiStats`). Returns null if no player turns
  /// were observed.
  static int? _shanghaiLegScore(List<GameEvent> legEvents, String playerId) {
    int score = 0;
    int currentRound = 1;
    bool inPlayerTurn = false;
    bool sawAnyTurn = false;
    for (final event in legEvents) {
      final epid = event.payload['player_id'] as String?;
      switch (event.eventType) {
        case 'TurnStarted':
          if (epid != playerId) break;
          inPlayerTurn = true;
          sawAnyTurn = true;
        case 'DartThrown':
          if (!inPlayerTurn || epid != playerId) break;
          final seg = (event.payload['segment'] as num?)?.toInt() ?? 0;
          final mult = (event.payload['multiplier'] as num?)?.toInt() ?? 1;
          score += _shanghaiDartScore(seg, mult, currentRound);
        case 'TurnEnded':
          if (!inPlayerTurn || epid != playerId) break;
          inPlayerTurn = false;
          currentRound++;
      }
    }
    return sawAnyTurn ? score : null;
  }

  /// Score change for one finished Bob's 27 round: `hits * points` when the
  /// round's target was hit at least once, otherwise `-points`.
  static int _bobs27RoundDelta(int hits, int round) {
    final pts = _bobs27Points(round);
    return hits > 0 ? hits * pts : -pts;
  }

  /// True when the player's open turn is a fully thrown round that the
  /// engine already scored. `ProcessPracticeDartUseCase` writes the
  /// drill-ending dart (bust at <= 0, or the end of the Double-Bull round)
  /// as `DartThrown` + `GameCompleted` with no `TurnEnded`, so projections
  /// must settle that round themselves. A shorter open turn (the drill was
  /// ended early) was never scored by the engine and is left unscored.
  static bool _bobs27EndsOpenRound(bool inPlayerTurn, int turnDarts) =>
      inPlayerTurn && turnDarts >= 3;

  /// True when a dart `(segment, multiplier)` hits the Bob's 27 target for
  /// [round]: the round's double for rounds 1–20, the Double Bull for round 21.
  static bool _bobs27Match(int segment, int multiplier, int round) =>
      round >= _bobs27FinalRound
          ? (segment == 25 && multiplier == 2)
          : (multiplier == 2 && segment == round);

  /// Points a single target hit (or whitewash penalty) is worth for the given
  /// Bob's 27 [round]: `round*2` for rounds 1–20, 50 for the Double-Bull round.
  static int _bobs27Points(int round) =>
      round >= _bobs27FinalRound ? 50 : round * 2;

  /// The last Bob's 27 round: the Double-Bull finale (docs/games/bobs-27.md §3).
  static const int _bobs27FinalRound = 21;

  /// Computes the canonical Catch 40 score for one drill of events, scoped to
  /// [playerId]: the checkout points the engine awards (docs/games/catch-40.md
  /// §4), not the raw dart sum. Returns null if no player turns were observed.
  static int? _catch40DrillScore(List<GameEvent> drillEvents, String playerId) {
    int score = 0;
    int targetsPassed = 0;
    int turnDarts = 0;
    bool inPlayerTurn = false;
    bool sawAnyTurn = false;

    for (final event in drillEvents) {
      final epid = event.payload['player_id'] as String?;
      switch (event.eventType) {
        case 'TurnStarted':
          if (epid != playerId) break;
          inPlayerTurn = true;
          turnDarts = 0;
          sawAnyTurn = true;
        case 'DartThrown':
          if (!inPlayerTurn || epid != playerId) break;
          turnDarts++;
        case 'TurnEnded':
          if (!inPlayerTurn || epid != playerId) break;
          inPlayerTurn = false;
          final reason = event.payload['reason'] as String?;
          if (!_catch40ClosesTarget(reason)) break;
          score += _catch40TargetPoints(
            reason: reason,
            dartsOnTarget: _catch40DartsOnTarget(event, turnDarts),
            target: 61 + targetsPassed,
          );
          targetsPassed++;
      }
    }

    return sawAnyTurn ? score : null;
  }

  /// True when a Catch 40 `TurnEnded` [reason] closes the current target
  /// (`checkout` or `failed`); a `normal` TurnEnded between the two visits of
  /// one target keeps the same target.
  static bool _catch40ClosesTarget(String? reason) =>
      reason == 'checkout' || reason == 'failed';

  /// Darts spent on the target a Catch 40 `TurnEnded` closes. The payload's
  /// `darts_on_target` covers checkouts that straddle two visits (3 darts in
  /// visit 1 + 1 in visit 2 = 4); legacy events without it fall back to the
  /// darts of the closing visit, [turnDarts].
  static int _catch40DartsOnTarget(GameEvent turnEnded, int turnDarts) =>
      (turnEnded.payload['darts_on_target'] as num?)?.toInt() ?? turnDarts;

  /// Points one closed Catch 40 [target] is worth, mirroring the engine's
  /// `_computePoints` (docs/games/catch-40.md §4): a checkout in 1–2 darts = 3,
  /// in 3 darts = 2 (3 for out 99, which cannot be finished in 2), in 4–6
  /// darts = 1; a failed target = 0.
  static int _catch40TargetPoints({
    required String? reason,
    required int dartsOnTarget,
    required int target,
  }) {
    if (reason != 'checkout') return 0;
    if (dartsOnTarget <= 2) return 3;
    if (dartsOnTarget == 3) return target == 99 ? 3 : 2;
    return 1;
  }

  /// Strips events superseded by any DartCorrected payload. Two flavours
  /// of skip:
  ///
  ///   * `original_event_id` — the corrected `DartThrown` event; remove
  ///     the original dart from the stream so projections see only the
  ///     replacement (#187).
  ///   * `superseded_event_ids` — turn-boundary events (TurnEnded /
  ///     TurnStarted) that bracketed a cross-turn undo. Without removing
  ///     these, a per-turn projection like Cricket's
  ///     `CricketMarksPerTurnProjection` double-counts the closing
  ///     TurnEnded of the undone turn and inflates the turn denominator,
  ///     dragging AVG MPR below the true value (#321). `event_replay.dart`
  ///     already honours both sets on cold-load; this brings the
  ///     assembler in line so subsequent projection passes agree.
  ///
  /// Applied at every public method entry that consumes raw events, not
  /// just the career path. Delegates to the shared [stripSupersededEvents]
  /// (single source of truth for DartCorrected skip handling).
  static List<GameEvent> _stripCorrectedDarts(List<GameEvent> events) =>
      stripSupersededEvents(events);

  /// Builds a PlayerStats snapshot from events the caller has already
  /// loaded, filtered to the player's completed games of [gameType], and
  /// (if applicable) leg-limit-trimmed.
  ///
  /// [inStrategy] / [outStrategy] are extracted by the caller from the
  /// latest game's config. The assembler does no JSON parsing.
  ///
  /// Around the Clock replays each drill with its own variant:
  /// [atcVariantsByGameId] maps a gameId to that drill's config `variant`,
  /// and [atcVariant] is the fallback for a gameId missing from the map.
  PlayerStats fromEvents({
    required String playerId,
    required GameType gameType,
    required List<GameEvent> events,
    required int totalGames,
    required int totalDartsThrown,
    String inStrategy = 'straight',
    String outStrategy = 'double',
    String atcVariant = 'standard',
    Map<String, String> atcVariantsByGameId = const {},
    Set<String> soloGameIds = const {},
  }) {
    // Strip corrected darts upfront so both the practice branch and the
    // X01/cricket/countUp branch below see post-correction events (#187).
    final stripped = _stripCorrectedDarts(events);

    if (_practiceGameTypes.contains(gameType)) {
      return _buildPracticeStats(
        playerId: playerId,
        gameType: gameType,
        events: stripped,
        totalGames: totalGames,
        totalDartsThrown: totalDartsThrown,
        atcVariant: atcVariant,
        atcVariantsByGameId: atcVariantsByGameId,
      );
    }

    final isCricket = gameType == GameType.cricket;
    final isCountUp = gameType == GameType.countUp;
    final context = ProjectionContext(
      playerId: playerId,
      gameType: gameType,
      inStrategy: inStrategy,
      outStrategy: outStrategy,
      soloGameIds: soloGameIds,
    );

    final runner = isCricket
        ? ProjectionRunner([
            CricketMarksPerTurnProjection(),
            CricketHitRateProjection(),
            CricketMarkBucketsProjection(),
            CricketFirstNineMprProjection(),
            CricketLegsProjection(),
            CricketWinRateProjection(),
            CricketBestLegMptProjection(),
            CricketBestGameHitRateProjection(),
          ])
        : isCountUp
            ? ProjectionRunner([
                CountUpAverageProjection(),
                CountUpFirstNinePprProjection(),
                CountUpHighScoreBucketsProjection(),
              ])
            : ProjectionRunner([
                X01AverageProjection(),
                X01BustRateProjection(),
                X01CheckoutProjection(),
                X01DartsPerLegProjection(),
                X01DoubleOutProjection(),
                X01FirstDartInProjection(),
                X01HighestCheckoutProjection(),
                X01HighestTurnScoreProjection(),
                X01LegsProjection(),
                X01WinRateProjection(),
                X01HighScoreBucketsProjection(),
                X01FirstNinePprProjection(),
                X01BestLegPprProjection(),
                X01AvgCheckoutScoreProjection(),
                X01BestGameCheckoutPercentageProjection(),
              ]);

    // `stripped` (computed above) has already removed corrected DartThrown
    // events — replay-aware code mirrors UndoLastDartUseCase.
    final filteredEvents = stripped;

    // One pass over filteredEvents is sufficient: corrected DartThrown events
    // are already excluded, so the snapshot reflects post-correction state.
    //
    // A second replayFrom(filteredEvents, fromSequencePerGame) pass used to
    // run here, but it re-initialised every engine and replayed only events
    // with localSequence >= DartCorrected.localSequence — silently dropping
    // every earlier event (including TurnStarted at the start of the leg)
    // from the snapshot. See #164.
    runner.init(context);
    runner.run(filteredEvents);

    final snap = runner.snapshot();

    if (isCountUp) {
      final avgSnap = snap['count_up.average'] ?? {};
      final firstNineSnap = snap['count_up.firstNineAverage'] ?? {};
      final bucketsSnap = snap['count_up.highScoreBuckets'] ?? {};

      return PlayerStats(
        playerId: playerId,
        gameType: gameType,
        totalGames: totalGames,
        totalDartsThrown: totalDartsThrown,
        threeDartAverage:
            (avgSnap['threeDartAverage'] as num?)?.toDouble() ?? 0.0,
        bustRate: 0.0,
        highestTurnScore: 0,
        dartsPerLeg: 0.0,
        winRate: 0.0,
        gamesWon: 0,
        legsPlayed: 0,
        legsWon: 0,
        firstNinePpr: (firstNineSnap['firstNinePpr'] as num?)?.toDouble(),
        sixtyPlusTurns: bucketsSnap['sixtyPlusTurns'] as int? ?? 0,
        oneHundredPlusTurns: bucketsSnap['oneHundredPlusTurns'] as int? ?? 0,
        oneFortyPlusTurns: bucketsSnap['oneFortyPlusTurns'] as int? ?? 0,
        oneEightyTurns: bucketsSnap['oneEightyTurns'] as int? ?? 0,
      );
    }

    if (isCricket) {
      final mptSnap = snap['cricket.mpt'] ?? {};
      final hitRateSnap = snap['cricket.hitRate'] ?? {};
      final bucketsSnap = snap['cricket.markBuckets'] ?? {};
      final firstNineSnap = snap['cricket.firstNineMpr'] ?? {};
      final legsSnap = snap['cricket.legs'] ?? {};
      final winSnap = snap['cricket.winRate'] ?? {};
      final bestLegMptSnap = snap['cricket.bestLegMpt'] ?? {};
      final bestGameHitRateSnap = snap['cricket.bestGameHitRate'] ?? {};

      return PlayerStats(
        playerId: playerId,
        gameType: gameType,
        totalGames: totalGames,
        totalDartsThrown: totalDartsThrown,
        threeDartAverage: 0.0,
        bustRate: 0.0,
        highestTurnScore: 0,
        dartsPerLeg: 0.0,
        winRate: (winSnap['winRate'] as num?)?.toDouble() ?? 0.0,
        gamesWon: winSnap['gamesWon'] as int? ?? 0,
        legsPlayed: legsSnap['legsPlayed'] as int? ?? 0,
        legsWon: legsSnap['legsWon'] as int? ?? 0,
        marksPerTurn: (mptSnap['marksPerTurn'] as num?)?.toDouble(),
        hitRate: (hitRateSnap['hitRate'] as num?)?.toDouble(),
        fiveMarkTurns: bucketsSnap['fiveMarkTurns'] as int? ?? 0,
        sixMarkTurns: bucketsSnap['sixMarkTurns'] as int? ?? 0,
        sevenMarkTurns: bucketsSnap['sevenMarkTurns'] as int? ?? 0,
        eightMarkTurns: bucketsSnap['eightMarkTurns'] as int? ?? 0,
        nineMarkTurns: bucketsSnap['nineMarkTurns'] as int? ?? 0,
        bestLegMpt: (bestLegMptSnap['bestLegMpt'] as num?)?.toDouble(),
        bestGameHitRate:
            (bestGameHitRateSnap['bestGameHitRate'] as num?)?.toDouble(),
        firstNineMpr: (firstNineSnap['firstNineMpr'] as num?)?.toDouble(),
        bestFirstNineMpr:
            (firstNineSnap['bestFirstNineMpr'] as num?)?.toDouble(),
      );
    }

    final avgSnap = snap['x01_average'] ?? {};
    final bustSnap = snap['x01_bust_rate'] ?? {};
    final checkoutSnap = snap['x01_checkout'] ?? {};
    final dartsPerLegSnap = snap['x01.dartsPerLeg'] ?? {};
    final highestCheckoutSnap = snap['x01_highest_checkout'] ?? {};
    final highestTurnSnap = snap['x01_highest_turn_score'] ?? {};
    final winSnap = snap['x01.winRate'] ?? {};
    final legsSnap = snap['x01.legs'] ?? {};
    final bucketsSnap = snap['x01.highScoreBuckets'] ?? {};
    final firstNineSnap = snap['x01.firstNinePpr'] ?? {};
    final bestLegPprSnap = snap['x01.bestLegPpr'] ?? {};
    final avgCheckoutSnap = snap['x01.avgCheckoutScore'] ?? {};
    final bestGameCoSnap = snap['x01.bestGameCheckoutPercentage'] ?? {};
    final doubleOutSnap = snap['x01.doubleOut'] ?? {};
    final firstDartInSnap = snap['x01.firstDartIn'] ?? {};

    return PlayerStats(
      playerId: playerId,
      gameType: gameType,
      totalGames: totalGames,
      totalDartsThrown: totalDartsThrown,
      threeDartAverage: (avgSnap['threeDartAverage'] as num?)?.toDouble() ?? 0.0,
      bustRate: (bustSnap['bustRate'] as num?)?.toDouble() ?? 0.0,
      checkoutPercentage:
          (checkoutSnap['checkoutPercentage'] as num?)?.toDouble(),
      highestCheckout: highestCheckoutSnap['highestCheckout'] as int?,
      highestTurnScore: highestTurnSnap['highestTurnScore'] as int? ?? 0,
      dartsPerLeg: (dartsPerLegSnap['dartsPerLeg'] as num?)?.toDouble() ?? 0.0,
      winRate: (winSnap['winRate'] as num?)?.toDouble() ?? 0.0,
      gamesWon: winSnap['gamesWon'] as int? ?? 0,
      legsPlayed: legsSnap['legsPlayed'] as int? ?? 0,
      legsWon: legsSnap['legsWon'] as int? ?? 0,
      sixtyPlusTurns: bucketsSnap['sixtyPlusTurns'] as int? ?? 0,
      oneHundredPlusTurns: bucketsSnap['oneHundredPlusTurns'] as int? ?? 0,
      oneFortyPlusTurns: bucketsSnap['oneFortyPlusTurns'] as int? ?? 0,
      oneEightyTurns: bucketsSnap['oneEightyTurns'] as int? ?? 0,
      firstNinePpr: (firstNineSnap['firstNinePpr'] as num?)?.toDouble(),
      bestLegPpr: (bestLegPprSnap['bestLegPpr'] as num?)?.toDouble(),
      bestFirstNinePpr:
          (bestLegPprSnap['bestFirstNinePpr'] as num?)?.toDouble(),
      avgCheckoutScore:
          (avgCheckoutSnap['avgCheckoutScore'] as num?)?.toDouble(),
      bestGameCheckoutPercentage:
          (bestGameCoSnap['bestGameCheckoutPercentage'] as num?)?.toDouble(),
      doubleOutSuccessRate:
          (doubleOutSnap['doubleOutSuccessRate'] as num?)?.toDouble(),
      firstDartInSuccessRate:
          (firstDartInSnap['firstDartInSuccessRate'] as num?)?.toDouble(),
    );
  }

  // ── Per-game stats ─────────────────────────────────────────────────────────

  /// Builds a GameStats snapshot from one game's events + dart throws.
  ///
  /// [throws] is a flat list of dart throws across all competitors and
  /// players in the game. The assembler groups them itself.
  /// [competitorNames] maps competitorId → display name, for every
  /// competitor of the game in game order. It decides which competitors are
  /// listed and in which order: a competitor with no dart still gets a
  /// zero-filled entry, and a thrower missing from the map is skipped.
  /// [handicaps] maps competitorId → Count-Up starting score (the config's
  /// `handicaps`; omitted competitors start at 0). Only read for Count-Up,
  /// where it feeds [CompetitorStats.finalScore].
  GameStats gameStatsFromEvents({
    required String gameId,
    required GameType gameType,
    required List<({String competitorId, String playerId, int score})> throws,
    required Map<String, String> competitorNames,
    required List<GameEvent> events,
    String outStrategy = 'double',
    Map<String, int> handicaps = const {},
  }) {
    // Strip corrected darts so per-game stats reflect post-undo state (#187).
    events = _stripCorrectedDarts(events);
    final completion = gameCompletionFromEvents(events);

    // Group throws by competitor → by player.
    final Map<String, Map<String, List<int>>> byCompetitor = {};
    for (final t in throws) {
      byCompetitor
          .putIfAbsent(t.competitorId, () => {})
          .putIfAbsent(t.playerId, () => [])
          .add(t.score);
    }

    final isX01 = gameType == GameType.x01;
    final isCricket = gameType == GameType.cricket;
    final isCountUp = gameType == GameType.countUp;

    final List<CompetitorStats> competitorStats = [];
    for (final nameEntry in competitorNames.entries) {
      final competitorId = nameEntry.key;
      final competitorName = nameEntry.value;

      final byPlayer = byCompetitor[competitorId] ?? const <String, List<int>>{};
      final List<PlayerTurnStats> playerTurnStats = [];
      int competitorDarts = 0;
      // Raw dart-score aggregates (per player + competitor). Used for the
      // count-up/cricket AVG and as the X01 fallback; the X01 AVG itself is
      // sourced from X01AverageProjection below so busted turns score 0 per
      // §5.2 (#610), consistent with the career AVERAGE.
      final playerDartsByPlayer = <String, int>{};
      final playerDartSumByPlayer = <String, int>{};
      int competitorDartSum = 0;
      for (final playerEntry in byPlayer.entries) {
        final playerId = playerEntry.key;
        final playerScores = playerEntry.value;
        final playerDarts = playerScores.length;
        final playerTotal =
            playerScores.fold<int>(0, (sum, s) => sum + s);
        playerDartsByPlayer[playerId] = playerDarts;
        playerDartSumByPlayer[playerId] = playerTotal;
        competitorDarts += playerDarts;
        competitorDartSum += playerTotal;
      }
      // X01 per-player AVG from X01AverageProjection (turn_score delta, bust=0).
      // Populated in the isX01 projection block below; empty for other types.
      final x01AvgByPlayer = <String, double>{};
      int x01CompetitorPoints = 0;
      int x01CompetitorDarts = 0;
      // Padded denominator for the competitor-level three-dart average (#634):
      // busted visits count as 3 darts. Separate from x01CompetitorDarts, which
      // stays the raw actual-darts count.
      int x01CompetitorAvgDarts = 0;

      // Legs won — count LegCompleted events with this competitor as winner.
      final legsWon = events.where((e) {
        if (e.eventType != 'LegCompleted') return false;
        return e.payload['winner_competitor_id'] == competitorId;
      }).length;

      // Per-player projection aggregates.
      int totalOneEighty = 0,
          totalSixtyPlus = 0,
          totalHundredPlus = 0,
          totalFortyPlus = 0;
      int totalCheckoutAttempts = 0, totalSuccessfulCheckouts = 0;
      int? competitorHighestCheckout;
      int totalMarks = 0, totalTurns = 0;
      int firstNineMarksTotal = 0, firstNineLegsTotal = 0;
      int cricketFiveMark = 0,
          cricketSixMark = 0,
          cricketSevenMark = 0,
          cricketEightMark = 0,
          cricketNineMark = 0;

      final playerIds = byPlayer.keys.toList();

      // Per-player engine instances. We walk `events` ONCE and dispatch each
      // event to every player's engine set — the engines already filter on
      // `context.playerId`, so this is the cheapest way to keep the existing
      // snapshot contract while eliminating the O(P × E) re-pass that
      // `ProjectionRunner.run(events)` would impose per player. (Issue #137
      // sub-task 4.)
      if (isX01) {
        final perPlayer = <String, List<ProjectionEngine>>{};
        for (final playerId in playerIds) {
          final engines = <ProjectionEngine>[
            X01AverageProjection(),
            X01CheckoutProjection(),
            X01HighScoreBucketsProjection(),
            X01HighestCheckoutProjection(),
          ];
          for (final engine in engines) {
            engine.init(ProjectionContext(
              playerId: playerId,
              gameType: GameType.x01,
              inStrategy: 'straight',
              // #637: checkout-attempt detection is out-strategy-aware.
              outStrategy: outStrategy,
            ));
          }
          perPlayer[playerId] = engines;
        }
        _runMultiPlayer(events, perPlayer.values);
        for (final pe in perPlayer.entries) {
          final engines = pe.value;
          final snap = <String, Map<String, dynamic>>{
            for (final e in engines) e.descriptor.id: e.snapshot(),
          };

          // Per-game AVG (turn_score delta → bust turns score 0, §5.2 / #610).
          final avgSnap = snap['x01_average'] ?? const {};
          x01AvgByPlayer[pe.key] =
              (avgSnap['threeDartAverage'] as num?)?.toDouble() ?? 0.0;
          x01CompetitorPoints += (avgSnap['totalScoredPoints'] as int? ?? 0);
          x01CompetitorDarts += (avgSnap['totalDartsThrown'] as int? ?? 0);
          x01CompetitorAvgDarts += (avgSnap['avgDartsDenominator'] as int? ??
              avgSnap['totalDartsThrown'] as int? ??
              0);

          final buckets = snap['x01.highScoreBuckets'] ?? const {};
          totalOneEighty += (buckets['oneEightyTurns'] as int? ?? 0);
          totalFortyPlus += (buckets['oneFortyPlusTurns'] as int? ?? 0);
          totalHundredPlus += (buckets['oneHundredPlusTurns'] as int? ?? 0);
          totalSixtyPlus += (buckets['sixtyPlusTurns'] as int? ?? 0);

          final checkout = snap['x01_checkout'] ?? const {};
          totalCheckoutAttempts += (checkout['checkoutAttempts'] as int? ?? 0);
          totalSuccessfulCheckouts +=
              (checkout['successfulCheckouts'] as int? ?? 0);

          final hcSnap = snap['x01_highest_checkout'] ?? const {};
          final hc = hcSnap['highestCheckout'] as int?;
          if (hc != null &&
              (competitorHighestCheckout == null ||
                  hc > competitorHighestCheckout)) {
            competitorHighestCheckout = hc;
          }
        }
      } else if (isCountUp) {
        final perPlayer = <String, List<ProjectionEngine>>{};
        for (final playerId in playerIds) {
          final engines = <ProjectionEngine>[
            CountUpHighScoreBucketsProjection(),
          ];
          for (final engine in engines) {
            engine.init(ProjectionContext(
              playerId: playerId,
              gameType: GameType.countUp,
              inStrategy: 'straight',
              outStrategy: 'straight',
            ));
          }
          perPlayer[playerId] = engines;
        }
        _runMultiPlayer(events, perPlayer.values);
        for (final engines in perPlayer.values) {
          final snap = <String, Map<String, dynamic>>{
            for (final e in engines) e.descriptor.id: e.snapshot(),
          };
          final buckets = snap['count_up.highScoreBuckets'] ?? const {};
          totalOneEighty += (buckets['oneEightyTurns'] as int? ?? 0);
          totalFortyPlus += (buckets['oneFortyPlusTurns'] as int? ?? 0);
          totalHundredPlus += (buckets['oneHundredPlusTurns'] as int? ?? 0);
          totalSixtyPlus += (buckets['sixtyPlusTurns'] as int? ?? 0);
        }
      } else if (isCricket) {
        final perPlayer = <String, List<ProjectionEngine>>{};
        for (final playerId in playerIds) {
          final engines = <ProjectionEngine>[
            CricketMarksPerTurnProjection(),
            CricketMarkBucketsProjection(),
            CricketFirstNineMprProjection(),
          ];
          for (final engine in engines) {
            engine.init(ProjectionContext(
              playerId: playerId,
              gameType: GameType.cricket,
              inStrategy: 'straight',
              outStrategy: 'straight',
            ));
          }
          perPlayer[playerId] = engines;
        }
        _runMultiPlayer(events, perPlayer.values);
        for (final engines in perPlayer.values) {
          final snap = <String, Map<String, dynamic>>{
            for (final e in engines) e.descriptor.id: e.snapshot(),
          };
          final mptSnap = snap['cricket.mpt'] ?? const {};
          totalMarks += (mptSnap['totalMarks'] as int? ?? 0);
          totalTurns += (mptSnap['totalTurns'] as int? ?? 0);

          final bucketsSnap = snap['cricket.markBuckets'] ?? const {};
          cricketFiveMark += (bucketsSnap['fiveMarkExact'] as int? ?? 0);
          cricketSixMark += (bucketsSnap['sixMarkExact'] as int? ?? 0);
          cricketSevenMark += (bucketsSnap['sevenMarkExact'] as int? ?? 0);
          cricketEightMark += (bucketsSnap['eightMarkExact'] as int? ?? 0);
          cricketNineMark += (bucketsSnap['nineMarkExact'] as int? ?? 0);

          final fn9Snap = snap['cricket.firstNineMpr'] ?? const {};
          firstNineMarksTotal += (fn9Snap['totalFirstNineMarks'] as int? ?? 0);
          firstNineLegsTotal += (fn9Snap['totalFirstNineLegs'] as int? ?? 0);
        }
      }

      // Build per-player AVG + competitor AVG. X01 uses the bust-aware
      // turn_score-delta average from X01AverageProjection; cricket/count-up
      // keep the raw dart-score sum (count-up has no busts, cricket's AVG is
      // not PPR-shaped). (#610)
      // When the events carry darts, X01 uses the projection (bust=0); when
      // they don't (fixtures inserting dart_throws without DartThrown events),
      // fall back to the raw dart aggregate — same contract as
      // playerStatsForGameFromEvents.
      final useX01Projection = isX01 && x01CompetitorDarts > 0;
      for (final playerId in playerIds) {
        final darts = playerDartsByPlayer[playerId] ?? 0;
        final dartSum = playerDartSumByPlayer[playerId] ?? 0;
        final avg = useX01Projection
            ? (x01AvgByPlayer[playerId] ?? 0.0)
            : (darts > 0 ? (dartSum / darts) * 3 : 0.0);
        playerTurnStats.add(PlayerTurnStats(
          playerId: playerId,
          threeDartAverage: avg,
          dartsThrown: darts,
        ));
      }
      final competitorAvg = useX01Projection
          ? (x01CompetitorAvgDarts > 0
              ? (x01CompetitorPoints / x01CompetitorAvgDarts) * 3
              : 0.0)
          : (competitorDarts > 0
              ? (competitorDartSum / competitorDarts) * 3
              : 0.0);

      final checkoutPercentage = totalCheckoutAttempts > 0
          ? (totalSuccessfulCheckouts / totalCheckoutAttempts) * 100
          : null;
      final cricketMpr = totalTurns > 0 ? totalMarks / totalTurns : null;
      final cricketFirstNineMpr = firstNineLegsTotal > 0
          ? firstNineMarksTotal / (firstNineLegsTotal * 3)
          : null;

      competitorStats.add(CompetitorStats(
        competitorId: competitorId,
        competitorName: competitorName,
        byPlayer: playerTurnStats,
        threeDartAverage: competitorAvg,
        legsWon: legsWon,
        totalDartsThrown: competitorDarts,
        checkoutPercentage: checkoutPercentage,
        highestCheckout: competitorHighestCheckout,
        oneEightyTurns: totalOneEighty,
        sixtyPlusTurns: totalSixtyPlus,
        oneHundredPlusTurns: totalHundredPlus,
        oneFortyPlusTurns: totalFortyPlus,
        marksPerRound: cricketMpr,
        firstNineMarksPerRound: cricketFirstNineMpr,
        fiveMarkTurns: cricketFiveMark,
        sixMarkTurns: cricketSixMark,
        sevenMarkTurns: cricketSevenMark,
        eightMarkTurns: cricketEightMark,
        nineMarkTurns: cricketNineMark,
        // Count-Up has no busts, so the score is the handicap plus the raw
        // dart sum (count-up.md §3: score starts at the handicap).
        finalScore: isCountUp
            ? (handicaps[competitorId] ?? 0) + competitorDartSum
            : null,
      ));
    }

    return GameStats(
      gameId: gameId,
      byCompetitor: competitorStats,
      gameType: gameType.name,
      winnerCompetitorId: completion.winnerCompetitorId,
      endedEarly: completion.endedEarly,
    );
  }

  // ── Per-leg checkout stats (single player) ─────────────────────────────────

  /// Computes X01 checkout stats for ONE leg's events for [playerId].
  ///
  /// Runs a fresh [X01CheckoutProjection] over the supplied leg-scoped
  /// events. The projection is cumulative by design (its `reset(leg)` is a
  /// no-op), but feeding it a single leg's events makes its snapshot
  /// leg-scoped in practice. The returned percentage is
  /// `successes / attempts * 100` (null when there are no attempts).
  ///
  /// Used by the leg-history loader to render the per-leg checkout %
  /// series — the loader has the per-leg event slice already, so passing
  /// it here keeps the computation in the assembler (single source of
  /// truth) and replaces the historical bogus formula `(1 / attempts) * 100`.
  ({int attempts, int successes, double? percentage})
      legCheckoutStatsFromEvents({
    required String playerId,
    required List<GameEvent> legEvents,
    String outStrategy = 'double',
  }) {
    final projection = X01CheckoutProjection();
    projection.init(ProjectionContext(
      playerId: playerId,
      gameType: GameType.x01,
      inStrategy: 'straight',
      // #637: checkout-attempt detection is out-strategy-aware.
      outStrategy: outStrategy,
    ));
    // Strip corrected darts so an undo inside the leg doesn't double-count
    // the corrected DartThrown and its replacement (#187).
    legEvents = _stripCorrectedDarts(legEvents);
    for (final event in legEvents) {
      if (projection.descriptor.consumedEventTypes.contains(event.eventType)) {
        projection.apply(event);
      }
    }
    final snap = projection.snapshot();
    return (
      attempts: snap['checkoutAttempts'] as int? ?? 0,
      successes: snap['successfulCheckouts'] as int? ?? 0,
      percentage: (snap['checkoutPercentage'] as num?)?.toDouble(),
    );
  }

  // ── Per-leg competitor stats ───────────────────────────────────────────────

  /// Builds per-competitor stats for a single leg's worth of events.
  ///
  /// AVG uses [X01AverageProjection] (events-driven; busted turns score 0 per
  /// §5.2). The
  /// caller is responsible for slicing all-game events into per-leg windows
  /// before calling this method (see `ComputeLegStatsUseCase`).
  ///
  /// [allPlayerIds] is the full list of player IDs across the game's
  /// competitors — required by the ProjectionContext so projections can
  /// distinguish "this player" from "any player".
  LegCompetitorStats legCompetitorStatsFromEvents({
    required List<GameEvent> events,
    required Competitor competitor,
    required List<String> allPlayerIds,
    required GameType gameType,
    String outStrategy = 'double',
    // #638: full competitor roster, used to seed dead-number detection for
    // per-leg slices that carry no `GameCreated` (leg 2+). Empty → the closure
    // tracker falls back to never-suppress (safe), or auto-captures from
    // `GameCreated` when the slice includes it (leg 1).
    Set<String> allCompetitorIds = const {},
  }) {
    final playerIds = competitor.players.map((p) => p.playerId).toList();

    // Strip corrected darts so per-leg stats reflect post-undo state (#187).
    events = _stripCorrectedDarts(events);

    var darts = 0;
    for (final e in events) {
      if (e.eventType != 'DartThrown') continue;
      if (e.payload['competitor_id'] == competitor.competitorId) darts++;
    }

    if (playerIds.isEmpty) {
      return LegCompetitorStats(
        competitorId: competitor.competitorId,
        competitorName: competitor.name,
        dartsThrown: darts,
      );
    }

    if (gameType == GameType.countUp) {
      var scoredPoints = 0;
      var scoringDarts = 0;
      var oneEighty = 0, sixtyPlus = 0, hundredPlus = 0, fortyPlus = 0;

      final perPlayer = <String, List<ProjectionEngine>>{};
      for (final playerId in playerIds) {
        final engines = <ProjectionEngine>[
          CountUpAverageProjection(),
          CountUpHighScoreBucketsProjection(),
        ];
        for (final engine in engines) {
          engine.init(ProjectionContext(
            playerId: playerId,
            gameType: GameType.countUp,
            inStrategy: 'straight',
            outStrategy: 'straight',
          ));
        }
        perPlayer[playerId] = engines;
      }
      _runMultiPlayer(events, perPlayer.values);
      for (final engines in perPlayer.values) {
        final snap = <String, Map<String, dynamic>>{
          for (final e in engines) e.descriptor.id: e.snapshot(),
        };
        final avg = snap['count_up.average'] ?? const {};
        scoredPoints += (avg['totalScoredPoints'] as int? ?? 0);
        scoringDarts += (avg['totalDartsThrown'] as int? ?? 0);

        final buckets = snap['count_up.highScoreBuckets'] ?? const {};
        oneEighty += (buckets['oneEightyTurns'] as int? ?? 0);
        sixtyPlus += (buckets['sixtyPlusTurns'] as int? ?? 0);
        hundredPlus += (buckets['oneHundredPlusTurns'] as int? ?? 0);
        fortyPlus += (buckets['oneFortyPlusTurns'] as int? ?? 0);
      }

      return LegCompetitorStats(
        competitorId: competitor.competitorId,
        competitorName: competitor.name,
        dartsThrown: darts,
        threeDartAverage:
            scoringDarts > 0 ? (scoredPoints / scoringDarts) * 3 : null,
        oneEightyTurns: oneEighty,
        sixtyPlusTurns: sixtyPlus,
        oneHundredPlusTurns: hundredPlus,
        oneFortyPlusTurns: fortyPlus,
      );
    }

    if (gameType == GameType.x01) {
      var scoredPoints = 0;
      // Three-dart-average denominator with busted visits padded to 3 darts
      // (#634). Uses the projection's padded `avgDartsDenominator`, not the raw
      // dart count. (The leg's raw dart count for display is `darts` below.)
      var scoringAvgDarts = 0;
      var checkoutAttempts = 0;
      var successfulCheckouts = 0;
      int? highestCheckout;
      var oneEighty = 0, sixtyPlus = 0, hundredPlus = 0, fortyPlus = 0;

      final perPlayer = <String, List<ProjectionEngine>>{};
      for (final playerId in playerIds) {
        final engines = <ProjectionEngine>[
          X01AverageProjection(),
          X01CheckoutProjection(),
          X01HighestCheckoutProjection(),
          X01HighScoreBucketsProjection(),
        ];
        for (final engine in engines) {
          engine.init(ProjectionContext(
            playerId: playerId,
            gameType: GameType.x01,
            inStrategy: 'straight',
            // #637: checkout-attempt detection is out-strategy-aware.
            outStrategy: outStrategy,
          ));
        }
        perPlayer[playerId] = engines;
      }
      _runMultiPlayer(events, perPlayer.values);
      for (final engines in perPlayer.values) {
        final snap = <String, Map<String, dynamic>>{
          for (final e in engines) e.descriptor.id: e.snapshot(),
        };
        final avg = snap['x01_average'] ?? const {};
        scoredPoints += (avg['totalScoredPoints'] as int? ?? 0);
        scoringAvgDarts += (avg['avgDartsDenominator'] as int? ??
            avg['totalDartsThrown'] as int? ??
            0);

        final ch = snap['x01_checkout'] ?? const {};
        checkoutAttempts += (ch['checkoutAttempts'] as int? ?? 0);
        successfulCheckouts += (ch['successfulCheckouts'] as int? ?? 0);

        final hc = (snap['x01_highest_checkout'] ?? const {})['highestCheckout']
            as int?;
        if (hc != null && (highestCheckout == null || hc > highestCheckout)) {
          highestCheckout = hc;
        }

        final buckets = snap['x01.highScoreBuckets'] ?? const {};
        oneEighty += (buckets['oneEightyTurns'] as int? ?? 0);
        sixtyPlus += (buckets['sixtyPlusTurns'] as int? ?? 0);
        hundredPlus += (buckets['oneHundredPlusTurns'] as int? ?? 0);
        fortyPlus += (buckets['oneFortyPlusTurns'] as int? ?? 0);
      }

      return LegCompetitorStats(
        competitorId: competitor.competitorId,
        competitorName: competitor.name,
        dartsThrown: darts,
        threeDartAverage:
            scoringAvgDarts > 0 ? (scoredPoints / scoringAvgDarts) * 3 : null,
        checkoutPercentage: checkoutAttempts > 0
            ? (successfulCheckouts / checkoutAttempts) * 100
            : null,
        highestCheckout: highestCheckout,
        oneEightyTurns: oneEighty,
        sixtyPlusTurns: sixtyPlus,
        oneHundredPlusTurns: hundredPlus,
        oneFortyPlusTurns: fortyPlus,
      );
    }

    // Cricket
    var totalMarks = 0;
    var totalTurns = 0;
    var fiveMarks = 0,
        sixMarks = 0,
        sevenMarks = 0,
        eightMarks = 0,
        nineMarks = 0;
    var firstNineMarks = 0;
    var firstNineLegs = 0;

    final perPlayer = <String, List<ProjectionEngine>>{};
    for (final playerId in playerIds) {
      final engines = <ProjectionEngine>[
        CricketMarksPerTurnProjection(),
        CricketMarkBucketsProjection(),
        CricketFirstNineMprProjection(),
      ];
      for (final engine in engines) {
        engine.init(ProjectionContext(
          playerId: playerId,
          gameType: GameType.cricket,
          inStrategy: 'straight',
          outStrategy: 'straight',
        ));
        // #638: seed the dead-number roster for leg slices lacking GameCreated.
        if (engine is CricketTargetsTracker && allCompetitorIds.isNotEmpty) {
          (engine as CricketTargetsTracker).seedCricketRoster(allCompetitorIds);
        }
      }
      perPlayer[playerId] = engines;
    }
    _runMultiPlayer(events, perPlayer.values);
    for (final engines in perPlayer.values) {
      final snap = <String, Map<String, dynamic>>{
        for (final e in engines) e.descriptor.id: e.snapshot(),
      };

      final mpt = snap['cricket.mpt'] ?? const {};
      totalMarks += (mpt['totalMarks'] as int? ?? 0);
      totalTurns += (mpt['totalTurns'] as int? ?? 0);

      final buckets = snap['cricket.markBuckets'] ?? const {};
      fiveMarks += (buckets['fiveMarkExact'] as int? ?? 0);
      sixMarks += (buckets['sixMarkExact'] as int? ?? 0);
      sevenMarks += (buckets['sevenMarkExact'] as int? ?? 0);
      eightMarks += (buckets['eightMarkExact'] as int? ?? 0);
      nineMarks += (buckets['nineMarkExact'] as int? ?? 0);

      final fn9 = snap['cricket.firstNineMpr'] ?? const {};
      firstNineMarks += (fn9['totalFirstNineMarks'] as int? ?? 0);
      firstNineLegs += (fn9['totalFirstNineLegs'] as int? ?? 0);
    }

    return LegCompetitorStats(
      competitorId: competitor.competitorId,
      competitorName: competitor.name,
      dartsThrown: darts,
      marksPerRound: totalTurns > 0 ? totalMarks / totalTurns : null,
      firstNineMarksPerRound:
          firstNineLegs > 0 ? firstNineMarks / (firstNineLegs * 3) : null,
      fiveMarkTurns: fiveMarks,
      sixMarkTurns: sixMarks,
      sevenMarkTurns: sevenMarks,
      eightMarkTurns: eightMarks,
      nineMarkTurns: nineMarks,
    );
  }

  // ── Per-leg history (single player × single game) ──────────────────────────

  /// Builds a `List<PlayerLegSnapshot>` for one player across one game.
  ///
  /// Walks [events] in order, tracking per-leg accumulators (PPR, MPT,
  /// ATC hit-rate, X01 checkout score/percentage) and emitting one snapshot
  /// at every `LegCompleted`. The returned list reflects whichever legs
  /// completed within [events] — caller is responsible for cross-game
  /// concatenation and any global limit slicing.
  ///
  /// Scope is `(playerId, gameId)`: all output snapshots inherit [gameId],
  /// [gameDate] and [startingScore]; only events whose `player_id` matches
  /// [playerId] feed the player-scoped accumulators (darts/score/marks).
  /// Events with no `player_id` (e.g. `LegCompleted`) still drive leg-end
  /// emission.
  ///
  /// Behaviour preserved from the historical drift-loader implementation
  /// (issue #137 §legHistoryFromEvents):
  ///   - PPR = (legScoreTotal / legDartCount) * 3, zero when no darts.
  ///   - MPT = legTotalMarks / legTotalTurns, null when no turns.
  ///   - X01 checkout-% goes through [legCheckoutStatsFromEvents] (real
  ///     successes ÷ attempts) — never the legacy `(1 / attempts) * 100`.
  ///   - X01 `checkoutScore` is the player's most recent `TurnStarted`
  ///     `starting_score` BEFORE `LegCompleted` IFF that player won the leg
  ///     with a checkout — a leg won on the round cap has none
  ///     ([X01FinishTracker]).
  ///   - ATC practice score = atcHits / atcDartsAtTarget for current player.
  ///     All three ATC variants (`standard`, `reverse`, `doublesOnly`) are
  ///     supported — target progression and hit detection mirror
  ///     `StatelessAroundTheClockEngine` (issue #157).
  ///   - Checkout Practice score = the drill's success rate, successes /
  ///     attempts (null with no attempt). The other practice types use their
  ///     canonical drill score (see the switch at the snapshot).
  ///
  /// A leg closes on `LegCompleted`. Practice drills write no
  /// `LegCompleted` (their engines never advance the leg index), so a
  /// practice drill also closes on its `GameCompleted`, once, and only for a
  /// player who took a turn in it.
  ///
  /// [gameType] selects the practice-score branch. Pass `null` to treat the
  /// game as non-practice (no `practiceScore`). [atcVariant] is consulted only
  /// when [gameType] is [GameType.aroundTheClock]; valid values are
  /// `'standard'`, `'reverse'`, `'doublesOnly'`. Defaults to `'standard'`.
  List<PlayerLegSnapshot> legHistoryFromEvents({
    required String playerId,
    required String gameId,
    required DateTime gameDate,
    required GameType? gameType,
    required int? startingScore,
    required List<GameEvent> events,
    int startingLegIndex = 0,
    String atcVariant = 'standard',
    String outStrategy = 'double',
  }) {
    // Strip corrected darts so leg-history reflects post-undo state (#187).
    events = _stripCorrectedDarts(events);

    final isPracticeGame =
        gameType != null && _practiceGameTypes.contains(gameType);

    final snapshots = <PlayerLegSnapshot>[];
    int legIndex = startingLegIndex;

    int legDartCount = 0;
    int legScoreTotal = 0;
    // X01 PPR numerator via the turn_score delta (bust turns score 0, §5.2 /
    // #610) — kept separate from `legScoreTotal` (the raw dart sum, which
    // shanghai still uses for its practiceScore). `currentTurnScore`
    // is the per-turn dart-sum fallback for legacy events lacking turn_score.
    final bool isX01Leg = gameType == GameType.x01;
    int legX01Score = 0;
    int currentTurnScore = 0;
    // X01 PPR denominator pads busted visits to a full 3-dart visit (#634);
    // kept separate from `legDartCount` (the raw dart count). `currentTurnDarts`
    // tracks darts in the current turn to size the bust padding.
    int legBustPadDarts = 0;
    int currentTurnDarts = 0;
    int legTotalMarks = 0;
    int legTotalTurns = 0;
    int currentTurnMarks = 0;
    // #638: forward per-competitor closure tracking for dead-number mark
    // suppression in cricket MPR. Mirrors the projection mixin's accumulator.
    final bool isCricketLeg = gameType == GameType.cricket;
    final cricketClosure = CricketClosureTracker();

    // ATC hit-rate tracking (player-scoped). Target progression mirrors
    // `StatelessAroundTheClockEngine`:
    //   - 'standard' / 'doublesOnly': ascend 1 → 20
    //   - 'reverse':                  descend 20 → 1
    // 'doublesOnly' additionally requires `multiplier == 2` to register a hit.
    final bool atcReverse = atcVariant == 'reverse';
    final bool atcDoublesOnly = atcVariant == 'doublesOnly';
    final int atcInitialTarget = atcReverse ? 20 : 1;
    int atcDartsAtTarget = 0;
    int atcHits = 0;
    int atcCurrentTarget = atcInitialTarget;
    bool atcInPlayerTurn = false;

    // X01 checkout-score tracking.
    int? lastPlayerTurnStartingScore;
    final x01Finish = X01FinishTracker(playerId);

    // Active cricket target set for this game. Resets to the canonical
    // fixed set on each `GameCreated`; replaced by the assigned 6 numbers
    // (+ implicit Bull 25) on `CricketTargetsAssigned`. See
    // `docs/plans/2026-05-19-cricket-target-modes-design.md` §6.
    Set<int> activeCricketTargets = kCricketTargets;

    final currentLegEvents = <GameEvent>[];

    // True once [playerId] has started a turn in the open leg (reset when a
    // leg closes). Gates the practice-drill close below.
    bool legHasPlayerTurn = false;

    for (final event in events) {
      currentLegEvents.add(event);
      x01Finish.apply(event);
      final payload = event.payload;
      // Practice drills never advance the leg index, so their engines end
      // with GameCompleted alone (no LegCompleted). Close the drill on that
      // GameCompleted through the LegCompleted branch. A drill that did write
      // LegCompleted was already closed (which cleared `legHasPlayerTurn`),
      // so it is not snapshotted twice; a player with no turn in the drill
      // gets no snapshot. Match types keep LegCompleted-only emission.
      final closesPracticeDrill = isPracticeGame &&
          legHasPlayerTurn &&
          event.eventType == 'GameCompleted';
      switch (closesPracticeDrill ? 'LegCompleted' : event.eventType) {
        case 'GameCreated':
          activeCricketTargets = kCricketTargets;
          cricketClosure.onGameCreated(payload['competitors']); // #638
        case 'CricketTargetsAssigned':
          final raw = payload['targets'] as List<dynamic>;
          activeCricketTargets = {
            for (final t in raw) (t as num).toInt(),
            25,
          };
        case 'CrazyTargetsRolled':
          // Crazy Cricket: targets rotate every turn. Marks here are
          // counted from `DartThrown` payloads within each turn (this
          // assembler is already turn-scoped via `currentTurnMarks`),
          // never from cross-turn board diffs — discard-on-rotate makes
          // cumulative marks non-monotonic. See
          // `docs/statistics/statistics.architecture.md` §7.3.
          final raw = payload['open_targets'] as List<dynamic>;
          activeCricketTargets = {
            for (final t in raw) (t as num).toInt(),
            25,
          };
          cricketClosure.onCrazyRoll(); // #638 discard-on-rotate
        case 'TurnStarted':
          final pid = payload['player_id'] as String?;
          if (pid != playerId) break;
          legHasPlayerTurn = true;
          currentTurnMarks = 0;
          // Reset the X01 per-turn dart-sum fallback too (mirrors the
          // projection engines' turn-scope reset) so a dangling TurnStarted
          // — e.g. after a cross-turn undo strips the TurnEnded — can't bleed
          // the prior turn's darts into this one (#610).
          currentTurnScore = 0;
          currentTurnDarts = 0;
          atcInPlayerTurn = true;
          lastPlayerTurnStartingScore =
              (payload['starting_score'] as num?)?.toInt();
        case 'DartThrown':
          final pid = payload['player_id'] as String?;
          // #638: record EVERY competitor's cricket hit for dead-number
          // detection before the player filter skips opponents' darts.
          if (isCricketLeg && pid != playerId) {
            final os = readSegmentFromPayload(payload);
            if (isCricketTargetNumeric(os.segment,
                targets: activeCricketTargets)) {
              cricketClosure.recordHit(
                  payload['competitor_id'] as String?, os.segment, os.multiplier);
            }
          }
          if (pid != playerId) break;
          legDartCount++;
          currentTurnDarts++;
          final rawSeg = payload['segment'];
          final segInt = rawSeg is num ? rawSeg.toInt() : null;
          final mult = (payload['multiplier'] as num?)?.toInt();
          final score = (segInt != null && mult != null)
              ? segInt * mult
              : (payload['score'] as num?)?.toInt() ?? 0;
          legScoreTotal += score;
          currentTurnScore += score;

          // Cricket marks. For cricket games use the dead-number-aware path
          // (#638): records the player's own hit and credits 0 for a hit on a
          // number already closed by all. For non-cricket games keep the legacy
          // additive count (unused in the snapshot, but preserves behaviour).
          if (isCricketLeg) {
            currentTurnMarks += scopedCricketMarksForDart(
              payload: payload,
              closure: cricketClosure,
              activeTargets: activeCricketTargets,
              scopedPlayerId: playerId,
            );
          } else if (rawSeg is String) {
            currentTurnMarks +=
                cricketMarksForSegment(rawSeg, targets: activeCricketTargets);
          } else if (segInt != null) {
            final multInt = mult ?? 1;
            if (activeCricketTargets.contains(segInt)) {
              currentTurnMarks += multInt.clamp(0, 3);
            }
          }

          // ATC progression (player-scoped). Hit detection and target
          // advancement mirror `StatelessAroundTheClockEngine` (issue #157):
          //   - 'standard' / 'doublesOnly': ascend 1 → 20; complete at 20.
          //   - 'reverse':                  descend 20 → 1; complete at 1.
          //   - 'doublesOnly':              hit requires multiplier == 2.
          // Once the sequence is complete (target stepped past the terminal
          // value) no further darts count toward atcDartsAtTarget — matches
          // the historical "<= 20" gate.
          if (isPracticeGame &&
              gameType == GameType.aroundTheClock &&
              atcInPlayerTurn) {
            final segVal = segInt ?? 0;
            final multVal = mult ?? 1;
            final bool sequenceActive = atcReverse
                ? atcCurrentTarget >= 1
                : atcCurrentTarget <= 20;
            if (sequenceActive) {
              atcDartsAtTarget++;
              final bool segmentMatches = segVal == atcCurrentTarget;
              final bool multiplierOk = !atcDoublesOnly || multVal == 2;
              if (segmentMatches && multiplierOk) {
                atcHits++;
                atcCurrentTarget =
                    atcReverse ? atcCurrentTarget - 1 : atcCurrentTarget + 1;
              }
            }
          }
        case 'TurnEnded':
          final pid = payload['player_id'] as String?;
          if (pid != playerId) break;
          // X01 PPR: add the turn_score delta (0 on a bust), falling back to
          // the per-turn dart-sum for legacy events (#610).
          legX01Score +=
              (payload['turn_score'] as num?)?.toInt() ?? currentTurnScore;
          // X01 PPR denominator pads a busted visit to a full 3-dart visit
          // (#634); raw `legDartCount` is untouched.
          if (isX01Leg) {
            legBustPadDarts +=
                bustDartPadding(payload['reason'] as String?, currentTurnDarts);
          }
          currentTurnScore = 0;
          currentTurnDarts = 0;
          legTotalMarks += currentTurnMarks;
          legTotalTurns++;
          currentTurnMarks = 0;
          atcInPlayerTurn = false;
        case 'LegCompleted':
          legIndex++;
          // X01 PPR uses the bust-aware turn_score sum; other types keep the
          // raw dart sum (count-up has no busts). (#610)
          final pprNumerator = isX01Leg ? legX01Score : legScoreTotal;
          // X01 pads busted visits to 3 darts in the denominator (#634);
          // other types use the raw dart count.
          final pprDenominator =
              legDartCount + (isX01Leg ? legBustPadDarts : 0);
          final ppr =
              pprDenominator > 0 ? (pprNumerator / pprDenominator) * 3 : 0.0;
          final mpt =
              legTotalTurns > 0 ? legTotalMarks / legTotalTurns : null;

          // Checkout % via X01CheckoutProjection (decision 4 of issue #129).
          // For non-X01 games the projection's snapshot stays at zero
          // attempts, so the resulting percentage is null — matching the
          // prior behaviour off-X01.
          final checkoutStats = legCheckoutStatsFromEvents(
            playerId: playerId,
            legEvents: currentLegEvents,
            outStrategy: outStrategy,
          );

          final winnerPlayerId = payload['winner_player_id'] as String?;
          final legCheckoutScore = winnerPlayerId == playerId &&
                  (!isX01Leg || x01Finish.lastVisitCheckedOut)
              ? lastPlayerTurnStartingScore
              : null;

          double? practiceScore;
          if (isPracticeGame) {
            // Per-leg score must match the canonical score the game-specific
            // _compute*Stats methods produce — otherwise the leg-history
            // trend chart plots a different series than the post-game /
            // detail screens (#190).
            //
            // - aroundTheClock: hit ratio (matches _computeAtcStats).
            // - bobs27: bonus/penalty mechanics (matches _computeBobs27Stats);
            //   raw dart sum is WRONG because Bob's 27 doesn't accumulate
            //   dart values — doubles on the current round target add
            //   `currentRound * 2`, misses subtract `currentRound * 2`.
            // - shanghai: only hits on the round's number, number × multiplier
            //   (matches _computeShanghaiStats and the engine).
            // - catch40: checkout points (matches _computeCatch40Stats and
            //   the engine's 3/2/1 table); raw dart sum is WRONG.
            // - checkoutPractice: the drill's success rate, successes /
            //   attempts, counted as _computeCheckoutStats counts them (#635
            //   attempt rule). Null when the drill had no attempt.
            switch (gameType) {
              case GameType.aroundTheClock:
                practiceScore =
                    atcDartsAtTarget > 0 ? atcHits / atcDartsAtTarget : null;
              case GameType.bobs27:
                practiceScore =
                    _bobs27LegScore(currentLegEvents, playerId)?.toDouble();
              case GameType.shanghai:
                practiceScore =
                    _shanghaiLegScore(currentLegEvents, playerId)?.toDouble();
              case GameType.catch40:
                practiceScore =
                    _catch40DrillScore(currentLegEvents, playerId)?.toDouble();
              case GameType.checkoutPractice:
                final (:attempts, :successes) =
                    _checkoutAttempts(playerId, currentLegEvents);
                practiceScore = attempts > 0 ? successes / attempts : null;
              case GameType.x01:
              case GameType.cricket:
              case GameType.countUp:
                // Not practice game types — should be unreachable given the
                // isPracticeGame gate, but kept explicit to satisfy the
                // exhaustive switch.
                practiceScore = null;
            }
          }

          snapshots.add(PlayerLegSnapshot(
            gameId: gameId,
            legIndex: legIndex,
            gameDate: gameDate,
            ppr: ppr,
            checkoutPct: checkoutStats.percentage,
            checkoutScore: legCheckoutScore,
            startingScore: startingScore,
            mpt: mpt,
            practiceScore: practiceScore,
          ));

          // Reset for next leg.
          legDartCount = 0;
          legScoreTotal = 0;
          legX01Score = 0;
          legBustPadDarts = 0;
          currentTurnScore = 0;
          currentTurnDarts = 0;
          legTotalMarks = 0;
          legTotalTurns = 0;
          currentTurnMarks = 0;
          atcDartsAtTarget = 0;
          atcHits = 0;
          atcCurrentTarget = atcInitialTarget;
          atcInPlayerTurn = false;
          lastPlayerTurnStartingScore = null;
          legHasPlayerTurn = false;
          currentLegEvents.clear();
          cricketClosure.onLegReset(); // #638 board resets each leg
      }
    }

    return snapshots;
  }

  // ── Per-game player stats ──────────────────────────────────────────────────

  /// Builds a per-game PlayerStats slice for one player in one game.
  ///
  /// X01 AVG comes from [X01AverageProjection] over [events] (turn_score delta,
  /// bust turns score 0 — §5.2 / #610), falling back to the caller-supplied
  /// dart aggregate when the events carry no darts (fixtures that insert
  /// dart_throws without DartThrown events). Non-X01 AVG uses the caller
  /// aggregate. Other stats come from projections over [events].
  PlayerStats playerStatsForGameFromEvents({
    required String playerId,
    required GameType gameType,
    required int playerDartsInGame,
    required int playerScoreInGame,
    required List<GameEvent> events,
    String outStrategy = 'double',
  }) {
    // Strip corrected darts so per-player-per-game stats reflect post-undo
    // state (#187). Note: AVG uses caller-supplied dart aggregates, so an
    // undo that happened mid-game must also be reflected in
    // playerDartsInGame / playerScoreInGame — those are the caller's
    // responsibility. This filter only governs the projection branches
    // below.
    events = _stripCorrectedDarts(events);

    final threeDartAverage = playerDartsInGame > 0
        ? (playerScoreInGame / playerDartsInGame) * 3
        : 0.0;

    if (gameType == GameType.countUp) {
      final runner = ProjectionRunner([
        CountUpFirstNinePprProjection(),
        CountUpHighScoreBucketsProjection(),
      ]);
      runner.init(ProjectionContext(
        playerId: playerId,
        gameType: GameType.countUp,
        inStrategy: 'straight',
        outStrategy: 'straight',
      ));
      runner.run(events);
      final snap = runner.snapshot();

      final firstNineSnap = snap['count_up.firstNineAverage'] ?? {};
      final bucketsSnap = snap['count_up.highScoreBuckets'] ?? {};

      // count-up has no winner-per-game distinction at the player level
      // (winner is a competitor); the caller can derive it from
      // GameCompleted's winner_id payload instead.
      return PlayerStats(
        playerId: playerId,
        gameType: gameType,
        totalGames: 1,
        gamesWon: 0,
        winRate: 0.0,
        threeDartAverage: threeDartAverage,
        bustRate: 0.0,
        highestTurnScore: 0,
        totalDartsThrown: playerDartsInGame,
        dartsPerLeg: 0.0,
        legsPlayed: 1,
        legsWon: 0,
        firstNinePpr: (firstNineSnap['firstNinePpr'] as num?)?.toDouble(),
        sixtyPlusTurns: bucketsSnap['sixtyPlusTurns'] as int? ?? 0,
        oneHundredPlusTurns: bucketsSnap['oneHundredPlusTurns'] as int? ?? 0,
        oneFortyPlusTurns: bucketsSnap['oneFortyPlusTurns'] as int? ?? 0,
        oneEightyTurns: bucketsSnap['oneEightyTurns'] as int? ?? 0,
      );
    }

    if (gameType == GameType.cricket) {
      // Per-game cricket bundle. Wires the same cricket projections as the
      // career path in `fromEvents`, so per-game `PlayerStats` exposes the
      // same shape (incl. `bestLegMpt` / `bestGameHitRate` — meaningful on
      // a single-game slice for multi-leg cricket). Reads `*Exact` keys for
      // mark buckets, per the per-game "exact-N" convention (see CLAUDE.md
      // "Cricket mark-bucket field overload").
      final runner = ProjectionRunner([
        CricketMarksPerTurnProjection(),
        CricketHitRateProjection(),
        CricketMarkBucketsProjection(),
        CricketLegsProjection(),
        CricketBestLegMptProjection(),
        CricketBestGameHitRateProjection(),
      ]);
      runner.init(ProjectionContext(
        playerId: playerId,
        gameType: GameType.cricket,
        inStrategy: 'straight',
        outStrategy: 'straight',
      ));
      runner.run(events);
      final snap = runner.snapshot();

      final mptSnap = snap['cricket.mpt'] ?? {};
      final hitRateSnap = snap['cricket.hitRate'] ?? {};
      final bucketsSnap = snap['cricket.markBuckets'] ?? {};
      final legsSnap = snap['cricket.legs'] ?? {};
      final bestLegMptSnap = snap['cricket.bestLegMpt'] ?? {};
      final bestGameHitRateSnap = snap['cricket.bestGameHitRate'] ?? {};

      final legsPlayed = legsSnap['legsPlayed'] as int? ?? 0;
      final legsWon = legsSnap['legsWon'] as int? ?? 0;

      return PlayerStats(
        playerId: playerId,
        gameType: gameType,
        totalGames: 1,
        gamesWon: legsWon > 0 ? 1 : 0,
        winRate: legsWon > 0 ? 1.0 : 0.0,
        // threeDartAverage is computed from raw dart scores for parity with
        // the X01/countUp branches. For cricket it has no scoring meaning
        // but callers that render generic per-game tiles still expect it.
        threeDartAverage: threeDartAverage,
        bustRate: 0.0,
        highestTurnScore: 0,
        totalDartsThrown: playerDartsInGame,
        dartsPerLeg: legsPlayed > 0 ? playerDartsInGame / legsPlayed : 0.0,
        legsPlayed: legsPlayed,
        legsWon: legsWon,
        marksPerTurn: (mptSnap['marksPerTurn'] as num?)?.toDouble(),
        hitRate: (hitRateSnap['hitRate'] as num?)?.toDouble(),
        sixMarkTurns: bucketsSnap['sixMarkExact'] as int? ?? 0,
        nineMarkTurns: bucketsSnap['nineMarkExact'] as int? ?? 0,
        bestLegMpt: (bestLegMptSnap['bestLegMpt'] as num?)?.toDouble(),
        bestGameHitRate:
            (bestGameHitRateSnap['bestGameHitRate'] as num?)?.toDouble(),
      );
    }

    final runner = ProjectionRunner([
      X01AverageProjection(),
      X01BustRateProjection(),
      X01CheckoutProjection(),
      X01HighestCheckoutProjection(),
      X01HighestTurnScoreProjection(),
      X01LegsProjection(),
    ]);
    runner.init(ProjectionContext(
      playerId: playerId,
      gameType: gameType,
      inStrategy: 'straight',
      // #637: checkout-attempt detection is out-strategy-aware.
      outStrategy: outStrategy,
    ));
    runner.run(events);
    final snap = runner.snapshot();

    final avgSnap = snap['x01_average'] ?? {};
    final bustRateSnap = snap['x01_bust_rate'] ?? {};
    final checkoutSnap = snap['x01_checkout'] ?? {};
    final highestCheckoutSnap = snap['x01_highest_checkout'] ?? {};
    final highestTurnSnap = snap['x01_highest_turn_score'] ?? {};
    final legsSnap = snap['x01.legs'] ?? {};

    final legsPlayed = legsSnap['legsPlayed'] as int? ?? 0;
    final legsWon = legsSnap['legsWon'] as int? ?? 0;

    // X01 AVG from X01AverageProjection (turn_score delta → bust turns score 0,
    // §5.2 / #610). Falls back to the caller-supplied raw dart aggregate when
    // the events carry no darts (fixtures that insert dart_throws without
    // DartThrown events — see the method doc).
    final x01ProjectedDarts = avgSnap['totalDartsThrown'] as int? ?? 0;
    final x01ThreeDartAverage = x01ProjectedDarts > 0
        ? (avgSnap['threeDartAverage'] as num?)?.toDouble() ?? threeDartAverage
        : threeDartAverage;

    return PlayerStats(
      playerId: playerId,
      gameType: gameType,
      totalGames: 1,
      gamesWon: legsWon > 0 ? 1 : 0,
      winRate: legsWon > 0 ? 1.0 : 0.0,
      threeDartAverage: x01ThreeDartAverage,
      bustRate: (bustRateSnap['bustRate'] as num?)?.toDouble() ?? 0.0,
      checkoutPercentage:
          (checkoutSnap['checkoutPercentage'] as num?)?.toDouble(),
      highestCheckout: highestCheckoutSnap['highestCheckout'] as int?,
      highestTurnScore: highestTurnSnap['highestTurnScore'] as int? ?? 0,
      totalDartsThrown: playerDartsInGame,
      dartsPerLeg:
          legsPlayed > 0 ? playerDartsInGame / legsPlayed : 0.0,
      legsPlayed: legsPlayed,
      legsWon: legsWon,
    );
  }

  // ── Multi-player single-pass projection helper ─────────────────────────────

  /// Single-pass projection driver for multiple per-player engine sets.
  ///
  /// Mirrors `ProjectionRunner.run`'s reset/apply ordering (turn reset on
  /// `TurnStarted`, leg reset on `LegCompleted`, match reset on
  /// `GameCompleted`) but folds all per-player engine sets into one event
  /// walk. The engines already self-filter on `context.playerId`, so it is
  /// safe to dispatch every event to every player's engines; this collapses
  /// the historical O(P × E) "fresh ProjectionRunner per player" loop into
  /// O(E) work (issue #137 sub-task 4).
  ///
  /// Caller is responsible for `init()`-ing each engine with the correct
  /// `ProjectionContext`. Events are sorted by `(gameId, localSequence)`
  /// before the pass — `local_sequence` restarts at 1 per game, so a global
  /// sort interleaves games and corrupts projection state across game
  /// boundaries (per CLAUDE.md "local_sequence is per-game").
  void _runMultiPlayer(
    List<GameEvent> events,
    Iterable<List<ProjectionEngine>> perPlayerEngines,
  ) {
    final sorted = [...events]
      ..sort((a, b) {
        final byGame = a.gameId.compareTo(b.gameId);
        if (byGame != 0) return byGame;
        return a.localSequence.compareTo(b.localSequence);
      });
    final allEngines = perPlayerEngines.expand((e) => e).toList(growable: false);

    String? previousGameId;
    for (final event in sorted) {
      // Game boundary = leg + match boundary, even when the previous game has
      // no terminating GameCompleted (abandoned before that event was
      // written; mirrors ProjectionRunner.run, #280).
      if (previousGameId != null && event.gameId != previousGameId) {
        for (final engine in allEngines) {
          engine.reset(ProjectionScope.leg);
        }
        for (final engine in allEngines) {
          engine.reset(ProjectionScope.match);
        }
      }
      previousGameId = event.gameId;
      if (event.eventType == 'TurnStarted') {
        for (final engine in allEngines) {
          engine.reset(ProjectionScope.turn);
        }
      }
      for (final engine in allEngines) {
        if (engine.descriptor.consumedEventTypes.contains(event.eventType)) {
          engine.apply(event);
        }
      }
      if (event.eventType == 'LegCompleted') {
        for (final engine in allEngines) {
          engine.reset(ProjectionScope.leg);
        }
      } else if (event.eventType == 'GameCompleted') {
        for (final engine in allEngines) {
          engine.reset(ProjectionScope.match);
        }
      }
    }
  }

  // ── Practice statistics ────────────────────────────────────────────────────

  PlayerStats _buildPracticeStats({
    required String playerId,
    required GameType gameType,
    required List<GameEvent> events,
    required int totalGames,
    required int totalDartsThrown,
    required String atcVariant,
    required Map<String, String> atcVariantsByGameId,
  }) {
    return switch (gameType) {
      GameType.aroundTheClock => _computeAtcStats(playerId, events,
          totalGames, totalDartsThrown, atcVariant, atcVariantsByGameId),
      GameType.bobs27 =>
        _computeBobs27Stats(playerId, events, totalGames, totalDartsThrown),
      GameType.shanghai =>
        _computeShanghaiStats(playerId, events, totalGames, totalDartsThrown),
      GameType.catch40 =>
        _computeCatch40Stats(playerId, events, totalGames, totalDartsThrown),
      GameType.checkoutPractice =>
        _computeCheckoutStats(playerId, events, totalGames, totalDartsThrown),
      _ => throw ArgumentError('Not a practice game type: $gameType'),
    };
  }

  PlayerStats _emptyPracticeStats(
          String playerId, GameType gameType, int totalGames, int totalDartsThrown) =>
      PlayerStats(
        playerId: playerId,
        gameType: gameType,
        totalGames: totalGames,
        gamesWon: 0,
        winRate: 0.0,
        threeDartAverage: 0.0,
        highestTurnScore: 0,
        totalDartsThrown: totalDartsThrown,
        dartsPerLeg: 0.0,
        bustRate: 0.0,
      );

  PlayerStats _computeAtcStats(
    String playerId,
    List<GameEvent> events,
    int totalGames,
    int totalDartsThrown,
    String fallbackVariant,
    Map<String, String> variantsByGameId,
  ) {
    // Variant target-progression mirrors StatelessAroundTheClockEngine:
    //   'standard' / 'doublesOnly': ascend 1→20, completion when target > 20
    //   'reverse':                 descend 20→1, completion when target < 1
    // 'doublesOnly' additionally requires multiplier == 2 to register a hit.
    // The variant is per drill: it is re-read at each gameId boundary, so a
    // player who mixes variants gets each drill replayed by its own rules.
    bool isReverse = false;
    bool isDoublesOnly = false;
    int initialTarget = 1;
    void useVariantOf(String? gameId) {
      final variant = variantsByGameId[gameId] ?? fallbackVariant;
      isReverse = variant == 'reverse';
      isDoublesOnly = variant == 'doublesOnly';
      initialTarget = isReverse ? 20 : 1;
    }

    useVariantOf(null);
    bool sequenceActive(int t) => isReverse ? t >= 1 : t <= 20;
    bool sequenceComplete(int t) => isReverse ? t < 1 : t > 20;
    int advance(int t) => isReverse ? t - 1 : t + 1;

    int totalDartsAtTargets = 0;
    int totalHits = 0;
    int completions = 0;
    int totalTurnsForCompletions = 0;
    int? bestTurns;
    final Map<int, int> segHits = {};
    final Map<int, int> segAttempts = {};

    int currentTarget = initialTarget;
    int gameTurns = 0;
    bool inPlayerTurn = false;
    String? currentGameId;

    for (final event in events) {
      // A new drill starts from the first target even when the previous one
      // has no terminating event (abandoned before GameCompleted was
      // written, #280).
      if (event.gameId != currentGameId) {
        currentGameId = event.gameId;
        useVariantOf(currentGameId);
        currentTarget = initialTarget;
        gameTurns = 0;
        inPlayerTurn = false;
      }
      // Gate per-player events on payload.player_id so the loop ignores
      // events from other competitors. ATC is solo-only today, but a
      // future multi-competitor ATC variant (or any shared-event load
      // path) would otherwise count other players' turns into gameTurns
      // and segment-attempts — mirrors _computeBobs27Stats (#191).
      final epid = event.payload['player_id'] as String?;
      switch (event.eventType) {
        case 'TurnStarted':
          if (epid != playerId) break;
          inPlayerTurn = true;
          gameTurns++;
        case 'DartThrown':
          if (!inPlayerTurn || epid != playerId) break;
          final seg = (event.payload['segment'] as num?)?.toInt() ?? 0;
          final mult = (event.payload['multiplier'] as num?)?.toInt() ?? 1;
          if (sequenceActive(currentTarget)) {
            totalDartsAtTargets++;
            segAttempts[currentTarget] = (segAttempts[currentTarget] ?? 0) + 1;
            final hit = isDoublesOnly
                ? (seg == currentTarget && mult == 2)
                : (seg == currentTarget);
            if (hit) {
              totalHits++;
              segHits[currentTarget] = (segHits[currentTarget] ?? 0) + 1;
              currentTarget = advance(currentTarget);
            }
          }
        case 'TurnEnded':
          if (epid != playerId) break;
          inPlayerTurn = false;
        case 'LegCompleted':
          if (sequenceComplete(currentTarget)) {
            completions++;
            totalTurnsForCompletions += gameTurns;
            if (bestTurns == null || gameTurns < bestTurns) {
              bestTurns = gameTurns;
            }
          }
          currentTarget = initialTarget;
          gameTurns = 0;
          inPlayerTurn = false;
        case 'GameCompleted':
          // ATC is a 1-leg practice game: GameCompleted signals drill completion
          // (LegCompleted is never emitted when legsToWin==1).
          if (sequenceComplete(currentTarget)) {
            completions++;
            totalTurnsForCompletions += gameTurns;
            if (bestTurns == null || gameTurns < bestTurns) {
              bestTurns = gameTurns;
            }
          }
          currentTarget = initialTarget;
          gameTurns = 0;
          inPlayerTurn = false;
      }
    }

    final hitRate =
        totalDartsAtTargets > 0 ? totalHits / totalDartsAtTargets : null;
    final avgTurns =
        completions > 0 ? totalTurnsForCompletions / completions : null;

    return _emptyPracticeStats(
      playerId,
      GameType.aroundTheClock,
      totalGames,
      totalDartsThrown,
    ).copyWith(
      atcCompletions: completions,
      atcHitRate: hitRate,
      atcAvgTurns: avgTurns,
      atcBestTurns: bestTurns,
      atcSegmentHits: segHits,
      atcSegmentAttempts: segAttempts,
    );
  }

  PlayerStats _computeBobs27Stats(
    String playerId,
    List<GameEvent> events,
    int totalGames,
    int totalDartsThrown,
  ) {
    int totalScore = 0;
    int? bestScore;
    int completedGames = 0;
    int successfulCompletions = 0;
    int doubleAttempts = 0;
    int doubleHits = 0;

    int currentRound = 1;
    int currentScore = 27;
    int turnDoubleHits = 0;
    int turnDarts = 0;
    bool inPlayerTurn = false;

    void settleRound() {
      inPlayerTurn = false;
      currentScore += _bobs27RoundDelta(turnDoubleHits, currentRound);
      currentRound++;
    }

    String? currentGameId;
    for (final event in events) {
      // Same drill reset as GameCompleted below, for a drill abandoned before
      // that event was written (#280). Such a drill is not scored.
      if (event.gameId != currentGameId) {
        currentGameId = event.gameId;
        currentRound = 1;
        currentScore = 27;
        inPlayerTurn = false;
      }
      final epid = event.payload['player_id'] as String?;
      switch (event.eventType) {
        case 'TurnStarted':
          if (epid != playerId) break;
          inPlayerTurn = true;
          turnDoubleHits = 0;
          turnDarts = 0;
        case 'DartThrown':
          if (!inPlayerTurn || epid != playerId) break;
          turnDarts++;
          final seg = (event.payload['segment'] as num?)?.toInt() ?? 0;
          final mult = (event.payload['multiplier'] as num?)?.toInt() ?? 1;
          // "Doubles Hit Rate" = darts that landed on the round's target
          // double / total darts thrown at the target. The original code
          // gated `doubleAttempts++` on `mult == 2`, so the denominator
          // was "darts that landed on any double" (often a small fraction
          // of total throws), making the rate read implausibly high.
          // Counting every dart as an attempt matches the user-facing
          // expectation (#261): if you throw 60 darts at Bob's 27 and
          // land 19 on the round's double, the rate should be 31.7%, not
          // 19/something-smaller.
          doubleAttempts++;
          if (_bobs27Match(seg, mult, currentRound)) {
            doubleHits++;
            turnDoubleHits++;
          }
        case 'TurnEnded':
          if (!inPlayerTurn || epid != playerId) break;
          settleRound();
        case 'GameCompleted':
          // The drill-ending round has no TurnEnded: settle it here so the
          // final score includes it (see `_bobs27EndsOpenRound`).
          if (_bobs27EndsOpenRound(inPlayerTurn, turnDarts)) settleRound();
          // Bob's 27 ends on either bust (score ≤ 0) or finishing the
          // Double-Bull round (round 21) — both paths emit GameCompleted
          // directly with no preceding
          // LegCompleted (see `StatelessBobs27Engine._applyDartThrown`).
          // Gate score accumulation on GameCompleted, not LegCompleted,
          // and include busted final scores in Best/Avg so the stats
          // don't read as blank ("—") next to a non-zero Drills Played
          // (#292). A successful drill is one that reached the end of the
          // Double-Bull round without busting: the settle above has moved
          // it past round 21. A drill ended early from the menu (End Drill /
          // Back > End Game) writes only GameCompleted and stops at round
          // <= 21, so it is not a success — the same natural-end rule as the
          // ENDED EARLY badge (`GetGameResultUseCase._endedEarly`). Avg/Best
          // still include every closed drill.
          completedGames++;
          totalScore += currentScore;
          if (bestScore == null || currentScore > bestScore) {
            bestScore = currentScore;
          }
          if (currentRound > _bobs27FinalRound && currentScore > 0) {
            successfulCompletions++;
          }
          currentRound = 1;
          currentScore = 27;
          inPlayerTurn = false;
      }
    }

    final avgScore =
        completedGames > 0 ? totalScore / completedGames : null;
    final completionRate =
        completedGames > 0 ? successfulCompletions / completedGames : null;
    final doubleHitRate =
        doubleAttempts > 0 ? doubleHits / doubleAttempts : null;

    return _emptyPracticeStats(
      playerId,
      GameType.bobs27,
      totalGames,
      totalDartsThrown,
    ).copyWith(
      bobs27AvgScore: avgScore,
      bobs27BestScore: bestScore,
      bobs27CompletionRate: completionRate,
      bobs27DoubleHitRate: doubleHitRate,
    );
  }

  PlayerStats _computeShanghaiStats(
    String playerId,
    List<GameEvent> events,
    int totalGames,
    int totalDartsThrown,
  ) {
    int shanghaiCount = 0;
    int gameScore = 0;
    int gamesCompleted = 0;
    int totalScore = 0;
    int? bestScore;

    int currentRound = 1;
    bool inPlayerTurn = false;
    final Set<int> turnMultipliers = {};

    // A Shanghai turn is counted once, either at its TurnEnded or, for the
    // instant win, at the GameCompleted that follows the third dart directly
    // (StatelessShanghaiEngine ends the game on the dart, so no TurnEnded is
    // written for the winning turn).
    void settleTurn() {
      if (!inPlayerTurn) return;
      inPlayerTurn = false;
      if (turnMultipliers.containsAll({1, 2, 3})) shanghaiCount++;
      turnMultipliers.clear();
    }

    // The real flow ends a Shanghai game with GameCompleted only: the engine
    // never advances currentLegIndex, so no LegCompleted is written. Close the
    // game on either event, once per game (same guard as Catch 40, #253).
    String? currentGameId;
    bool gameCounted = false;
    void closeGame() {
      settleTurn();
      if (gameCounted) return;
      gameCounted = true;
      gamesCompleted++;
      totalScore += gameScore;
      final prev = bestScore;
      if (prev == null || gameScore > prev) bestScore = gameScore;
    }

    for (final event in events) {
      if (event.gameId != currentGameId) {
        currentGameId = event.gameId;
        gameCounted = false;
        gameScore = 0;
        currentRound = 1;
        inPlayerTurn = false;
        turnMultipliers.clear();
      }
      final epid = event.payload['player_id'] as String?;
      switch (event.eventType) {
        case 'TurnStarted':
          if (epid != playerId) break;
          inPlayerTurn = true;
          turnMultipliers.clear();
        case 'DartThrown':
          if (!inPlayerTurn || epid != playerId) break;
          final seg = (event.payload['segment'] as num?)?.toInt() ?? 0;
          final mult = (event.payload['multiplier'] as num?)?.toInt() ?? 1;
          final points = _shanghaiDartScore(seg, mult, currentRound);
          if (points > 0) {
            gameScore += points;
            turnMultipliers.add(mult);
          }
        case 'TurnEnded':
          if (!inPlayerTurn || epid != playerId) break;
          settleTurn();
          currentRound++;
        case 'LegCompleted':
        case 'GameCompleted':
          closeGame();
      }
    }

    final avgScore = gamesCompleted > 0 ? totalScore / gamesCompleted : null;

    return _emptyPracticeStats(
      playerId,
      GameType.shanghai,
      totalGames,
      totalDartsThrown,
    ).copyWith(
      shanghaiAvgScore: avgScore,
      shanghaiBestScore: bestScore,
      shanghaiCount: shanghaiCount,
    );
  }

  PlayerStats _computeCatch40Stats(
    String playerId,
    List<GameEvent> events,
    int totalGames,
    int totalDartsThrown,
  ) {
    int totalScore = 0;
    int? bestScore;
    int gamesCompleted = 0;
    int twoDart = 0;
    int threeDart = 0;
    int fourSixDart = 0;
    int failed = 0;

    // Drill score = checkout points (3/2/1 per target, 0 when failed), the
    // engine's score — not the raw dart sum.
    int gameScore = 0;
    int targetsPassed = 0;
    int turnDarts = 0;
    bool inPlayerTurn = false;

    // Catch 40 in production emits GameCompleted on natural drill completion
    // and skips LegCompleted (solo, 1-leg drill). The original projection
    // only counted gamesCompleted on LegCompleted and would silently report
    // `Drills Played: 0` for real drills (#253). Handle both event types so
    // the synthetic-event tests using LegCompleted still pass, while the
    // real flow's GameCompleted also accumulates. `gameCounted` prevents
    // double-counting if a stream ever emits both for the same game; resets
    // per game.
    String? currentGameId;
    bool gameCounted = false;
    void closeGame() {
      if (gameCounted) return;
      gameCounted = true;
      gamesCompleted++;
      totalScore += gameScore;
      final prev = bestScore;
      if (prev == null || gameScore > prev) bestScore = gameScore;
      gameScore = 0;
      targetsPassed = 0;
      inPlayerTurn = false;
    }

    for (final event in events) {
      if (event.gameId != currentGameId) {
        currentGameId = event.gameId;
        gameCounted = false;
        gameScore = 0;
        targetsPassed = 0;
        inPlayerTurn = false;
        turnDarts = 0;
      }
      final epid = event.payload['player_id'] as String?;
      switch (event.eventType) {
        case 'TurnStarted':
          if (epid != playerId) break;
          inPlayerTurn = true;
          turnDarts = 0;
        case 'DartThrown':
          if (!inPlayerTurn || epid != playerId) break;
          turnDarts++;
        case 'TurnEnded':
          if (!inPlayerTurn || epid != playerId) break;
          inPlayerTurn = false;
          final reason = event.payload['reason'] as String?;
          final dartsOnTarget = _catch40DartsOnTarget(event, turnDarts);
          if (_catch40ClosesTarget(reason)) {
            gameScore += _catch40TargetPoints(
              reason: reason,
              dartsOnTarget: dartsOnTarget,
              target: 61 + targetsPassed,
            );
            targetsPassed++;
          }
          if (reason == 'checkout') {
            if (dartsOnTarget <= 2) {
              twoDart++;
            } else if (dartsOnTarget == 3) {
              threeDart++;
            } else if (dartsOnTarget >= 4 && dartsOnTarget <= 6) {
              fourSixDart++;
            }
          } else if (reason == 'failed') {
            failed++;
          }
        case 'LegCompleted':
          closeGame();
        case 'GameCompleted':
          closeGame();
      }
    }

    final avgScore = gamesCompleted > 0 ? totalScore / gamesCompleted : null;

    return _emptyPracticeStats(
      playerId,
      GameType.catch40,
      totalGames,
      totalDartsThrown,
    ).copyWith(
      catch40AvgScore: avgScore,
      catch40BestScore: bestScore,
      catch40TwoDartCheckouts: twoDart,
      catch40ThreeDartCheckouts: threeDart,
      catch40FourSixDartCheckouts: fourSixDart,
      catch40FailedCheckouts: failed,
    );
  }

  PlayerStats _computeCheckoutStats(
    String playerId,
    List<GameEvent> events,
    int totalGames,
    int totalDartsThrown,
  ) {
    final (:attempts, :successes) = _checkoutAttempts(playerId, events);
    final successRate = attempts > 0 ? successes / attempts : null;

    return _emptyPracticeStats(
      playerId,
      GameType.checkoutPractice,
      totalGames,
      totalDartsThrown,
    ).copyWith(
      checkoutAttempts: attempts,
      checkoutSuccesses: successes,
      checkoutSuccessRate: successRate,
    );
  }

  /// Checkout Practice attempts and successes for [playerId] over [events].
  ///
  /// Shared by the career summary ([_computeCheckoutStats]) and the per-drill
  /// trend score ([legHistoryFromEvents]) so both count the same way.
  ({int attempts, int successes}) _checkoutAttempts(
    String playerId,
    List<GameEvent> events,
  ) {
    // #635: a checkout ATTEMPT is a visit in which the player threw at a
    // finishing double (the running score reached a single-dart double-out
    // position), not every visit. Setup/scoring visits don't count, so one
    // checkout completed over several visits reads as 1/1, not 1/N.
    // #636: each run's checkout target (the score you finish FROM) is read from
    // the run-start TurnStarted's `from_score` stamp (varied fixed/random/
    // progressive targets); legacy fixed-170 games carry no stamp → default 170.
    // A run starts at the first turn of a game or the turn after a checkout;
    // mid-run turns keep `remaining`. Reset at each game boundary (career stats
    // span games). `remaining` is reconstructed from events — no stored stat.
    // A visit still open when its game ends (End Drill writes no closing
    // TurnEnded) is flushed at the game boundary and after the loop; it counts
    // when the player threw at a double in it. GameCompleted carries no
    // player_id, so the flush cannot hang off it.
    int attempts = 0;
    int successes = 0;
    var remaining = 170;
    var visitStart = 170;
    var threwAtDouble = false;
    var visitOpen = false;
    var prevWasCheckout = true; // first turn of a game is a run-start
    String? lastGameId;

    void flushOpenVisit() {
      if (visitOpen && threwAtDouble) attempts++;
      visitOpen = false;
    }

    for (final event in events) {
      if (event.gameId != lastGameId) {
        flushOpenVisit();
        lastGameId = event.gameId;
        remaining = 170;
        visitStart = 170;
        threwAtDouble = false;
        prevWasCheckout = true; // first turn of the new game starts a run
      }
      final epid = event.payload['player_id'] as String?;
      if (epid != playerId) continue;
      switch (event.eventType) {
        case 'TurnStarted':
          if (prevWasCheckout) {
            remaining = (event.payload['from_score'] as num?)?.toInt() ?? 170;
          }
          prevWasCheckout = false;
          visitStart = remaining;
          threwAtDouble = false;
          visitOpen = true;
        case 'DartThrown':
          if (isOnADoubleFinish(remaining)) threwAtDouble = true;
          remaining -= (event.payload['score'] as num?)?.toInt() ?? 0;
        case 'TurnEnded':
          visitOpen = false;
          final reason = event.payload['reason'] as String?;
          if (reason == 'checkout') {
            successes++;
            attempts++; // a checkout always finished on a double
            prevWasCheckout = true; // next turn starts a new run
          } else {
            if (remaining < 2) remaining = visitStart; // bust → revert
            if (threwAtDouble) attempts++;
          }
        default:
          break;
      }
    }
    flushOpenVisit();

    return (attempts: attempts, successes: successes);
  }
}

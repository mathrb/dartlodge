import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/history/domain/turn_breakdown.dart';

Competitor _solo(String id, String name, String playerId) => Competitor(
      competitorId: id,
      gameId: 'g',
      type: CompetitorType.solo,
      name: name,
      players: [CompetitorPlayer(playerId: playerId, rotationPosition: 0)],
    );

int _seq = 0;
GameEvent _event(String type, Map<String, dynamic> payload) {
  _seq++;
  return GameEvent(
    eventId: 'evt-$_seq',
    gameId: 'g',
    eventType: type,
    localSequence: _seq,
    occurredAt: DateTime(2024),
    payload: payload,
    synced: false,
    actorId: 'system',
    source: EventSource.client,
  );
}

List<GameEvent> _x01Turn({
  required String competitorId,
  required String playerId,
  required int turnIndex,
  required int legIndex,
  required int startingScore,
  required List<({int segment, int multiplier})> darts,
  String reason = 'normal',
}) {
  return [
    _event('TurnStarted', {
      'competitor_id': competitorId,
      'player_id': playerId,
      'turn_index': turnIndex,
      'leg_index': legIndex,
      'starting_score': startingScore,
    }),
    ...darts.map((d) => _event('DartThrown', {
          'competitor_id': competitorId,
          'player_id': playerId,
          'segment': d.segment,
          'multiplier': d.multiplier,
          'score': d.segment * d.multiplier,
          'input_method': 'manual',
        })),
    _event('TurnEnded', {
      'competitor_id': competitorId,
      'player_id': playerId,
      'reason': reason,
    }),
  ];
}

List<GameEvent> _cricketTurn({
  required String competitorId,
  required String playerId,
  required List<({int segment, int multiplier})> darts,
}) {
  return [
    _event('TurnStarted', {
      'competitor_id': competitorId,
      'player_id': playerId,
    }),
    ...darts.map((d) => _event('DartThrown', {
          'competitor_id': competitorId,
          'player_id': playerId,
          'segment': d.segment,
          'multiplier': d.multiplier,
          'score': d.segment * d.multiplier,
          'input_method': 'camera',
        })),
    _event('TurnEnded', {
      'competitor_id': competitorId,
      'player_id': playerId,
      'reason': 'normal',
    }),
  ];
}

GameEvent _legCompleted(String winnerId) => _event('LegCompleted', {
      'winner_competitor_id': winnerId,
    });

GameEvent _gameCompleted(String? winnerId) => _event('GameCompleted', {
      'winner_id': winnerId,
    });

void main() {
  setUp(() => _seq = 0);

  group('X01 turn breakdown', () {
    test('170 checkout in three darts: T20, T20, DB', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final game = Game(
        gameId: 'g',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 170,
          inStrategy: 'straight',
          outStrategy: 'double',
        ),
        startTime: DateTime(2024),
      );
      final events = <GameEvent>[
        _event('GameCreated', {}),
        ..._x01Turn(
          competitorId: 'c1',
          playerId: 'p1',
          turnIndex: 1,
          legIndex: 0,
          startingScore: 170,
          darts: [
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 3),
            (segment: 25, multiplier: 2),
          ],
        ),
        _legCompleted('c1'),
        _gameCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: game,
        competitors: [c1],
        events: events,
      );

      expect(result, hasLength(1));
      final leg = result[1]!;
      expect(leg.atcSegments, isEmpty);
      expect(leg.turns, hasLength(1));
      final turn = leg.turns.first;
      expect(turn.round, 1);
      expect(turn.competitorId, 'c1');
      expect(turn.darts, ['T20', 'T20', 'DB']);
      expect(turn.turnScore, 170);
      expect(turn.startingScore, 170);
      expect(turn.remainingScore, 0);
      expect(turn.bust, isFalse);
      expect(turn.checkout, isTrue);
    });

    test('bust turn keeps starting score, marks bust=true', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final game = Game(
        gameId: 'g',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 50,
          inStrategy: 'straight',
          outStrategy: 'double',
        ),
        startTime: DateTime(2024),
      );
      final events = <GameEvent>[
        _event('GameCreated', {}),
        ..._x01Turn(
          competitorId: 'c1',
          playerId: 'p1',
          turnIndex: 1,
          legIndex: 0,
          startingScore: 50,
          darts: [
            (segment: 20, multiplier: 3), // T20=60 → bust
          ],
          reason: 'bust',
        ),
        _legCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: game,
        competitors: [c1],
        events: events,
      );

      expect(result, hasLength(1));
      final turn = result[1]!.turns.single;
      expect(turn.bust, isTrue);
      expect(turn.startingScore, 50);
      expect(turn.remainingScore, 50);
    });

    test('Double-In: darts before the player gets in score nothing', () {
      final c1 = _solo('c1', 'Ana', 'p1');
      final c2 = _solo('c2', 'Ben', 'p2');
      final game = Game(
        gameId: 'g',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 301,
          inStrategy: 'double',
          outStrategy: 'master',
        ),
        startTime: DateTime(2024),
      );
      final events = <GameEvent>[
        _event('GameCreated', {}),
        // Ana gets in on D20: 0 + 40 + 60 = 100.
        ..._x01Turn(
          competitorId: 'c1',
          playerId: 'p1',
          turnIndex: 0,
          legIndex: 0,
          startingScore: 301,
          darts: [
            (segment: 20, multiplier: 1),
            (segment: 20, multiplier: 2),
            (segment: 20, multiplier: 3),
          ],
        ),
        // Ben never gets in: T20 x3 scores 0.
        ..._x01Turn(
          competitorId: 'c2',
          playerId: 'p2',
          turnIndex: 1,
          legIndex: 0,
          startingScore: 301,
          darts: [
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 3),
          ],
        ),
        ..._x01Turn(
          competitorId: 'c1',
          playerId: 'p1',
          turnIndex: 0,
          legIndex: 0,
          startingScore: 201,
          darts: [
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 3),
          ],
        ),
        // Ben gets in on the second dart: 0 + 40 + 40 = 80.
        ..._x01Turn(
          competitorId: 'c2',
          playerId: 'p2',
          turnIndex: 1,
          legIndex: 0,
          startingScore: 301,
          darts: [
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 2),
            (segment: 20, multiplier: 2),
          ],
        ),
        _legCompleted('c1'),
      ];

      final turns = const TurnBreakdownBuilder()
          .build(game: game, competitors: [c1, c2], events: events)[1]!
          .turns;

      expect(turns, hasLength(4));
      final ana1 = turns[0];
      expect(ana1.turnScore, 100);
      expect(ana1.startingScore, 301);
      expect(ana1.remainingScore, 201);
      final ben1 = turns[1];
      expect(ben1.turnScore, 0);
      expect(ben1.startingScore, 301);
      expect(ben1.remainingScore, 301);
      expect(ben1.bust, isFalse);
      final ana2 = turns[2];
      expect(ana2.startingScore, 201);
      expect(ana2.turnScore, 180);
      expect(ana2.remainingScore, 21);
      final ben2 = turns[3];
      expect(ben2.startingScore, 301);
      expect(ben2.turnScore, 80);
      expect(ben2.remainingScore, 221);
    });

    test('round cap: the visit that closes the leg keeps its own remaining',
        () {
      // One round cap, two legs to win: Ben's TurnEnded closes round 1, Ana
      // wins the leg on the lower score and the engine resets both scores to
      // 301 for leg 2. Ben's row must still read his own 241.
      final c1 = _solo('c1', 'Ana', 'p1');
      final c2 = _solo('c2', 'Ben', 'p2');
      final game = Game(
        gameId: 'g',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 301,
          inStrategy: 'straight',
          outStrategy: 'double',
          legsToWin: 2,
          totalRounds: 1,
        ),
        startTime: DateTime(2024),
      );
      final events = <GameEvent>[
        _event('GameCreated', {}),
        ..._x01Turn(
          competitorId: 'c1',
          playerId: 'p1',
          turnIndex: 0,
          legIndex: 0,
          startingScore: 301,
          darts: [
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 3),
            (segment: 20, multiplier: 1),
          ],
        ),
        ..._x01Turn(
          competitorId: 'c2',
          playerId: 'p2',
          turnIndex: 1,
          legIndex: 0,
          startingScore: 301,
          darts: [
            (segment: 20, multiplier: 1),
            (segment: 20, multiplier: 1),
            (segment: 20, multiplier: 1),
          ],
        ),
        _legCompleted('c1'),
      ];

      final turns = const TurnBreakdownBuilder()
          .build(game: game, competitors: [c1, c2], events: events)[1]!
          .turns;

      expect(turns, hasLength(2));
      expect(turns[0].turnScore, 140);
      expect(turns[0].remainingScore, 161);
      expect(turns[1].startingScore, 301);
      expect(turns[1].turnScore, 60);
      expect(turns[1].remainingScore, 241);
      expect(turns[1].checkout, isFalse);
    });
  });

  group('Cricket turn breakdown — marks gate by target (#569)', () {
    // Regression for #569: the per-turn marks column summed the multiplier of
    // every non-MISS dart, so auto-scored hits on non-target numbers (4, 6,
    // 10…) were miscounted as marks. Only hits on the active targets
    // (15–20 + Bull) may count.
    Game cricketGame() => Game(
          gameId: 'g',
          gameType: GameType.cricket,
          config: const GameConfig.cricket(
            scoring: 'standard',
            targetMode: 'fixed',
          ),
          startTime: DateTime(2024),
        );

    test('non-target singles score 0 marks, targets count', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final events = <GameEvent>[
        _event('GameCreated', {}),
        // 18 + 4 + 20 → only 18 and 20 are targets → 2 marks (not 3).
        ..._cricketTurn(competitorId: 'c1', playerId: 'p1', darts: [
          (segment: 18, multiplier: 1),
          (segment: 4, multiplier: 1),
          (segment: 20, multiplier: 1),
        ]),
        // 6 + 6 + 1 → no targets → 0 marks (not 3).
        ..._cricketTurn(competitorId: 'c1', playerId: 'p1', darts: [
          (segment: 6, multiplier: 1),
          (segment: 6, multiplier: 1),
          (segment: 1, multiplier: 1),
        ]),
        // 20 + 10 + 1 → only 20 is a target → 1 mark (not 3).
        ..._cricketTurn(competitorId: 'c1', playerId: 'p1', darts: [
          (segment: 20, multiplier: 1),
          (segment: 10, multiplier: 1),
          (segment: 1, multiplier: 1),
        ]),
        _legCompleted('c1'),
        _gameCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: cricketGame(),
        competitors: [c1],
        events: events,
      );

      final turns = result[1]!.turns;
      expect(turns, hasLength(3));
      expect(turns[0].darts, ['18', '4', '20']);
      expect(turns[0].turnScore, 2);
      expect(turns[1].darts, ['6', '6', '1']);
      expect(turns[1].turnScore, 0);
      expect(turns[2].darts, ['20', '10', '1']);
      expect(turns[2].turnScore, 1);
    });

    test('multipliers and bull count; non-target triple scores 0', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final events = <GameEvent>[
        _event('GameCreated', {}),
        // T20 + D15 + SB → 3 + 2 + 1 = 6 marks.
        ..._cricketTurn(competitorId: 'c1', playerId: 'p1', darts: [
          (segment: 20, multiplier: 3),
          (segment: 15, multiplier: 2),
          (segment: 25, multiplier: 1),
        ]),
        // T10 + MISS + DB → 0 (non-target triple) + 0 + 2 = 2 marks.
        ..._cricketTurn(competitorId: 'c1', playerId: 'p1', darts: [
          (segment: 10, multiplier: 3),
          (segment: 0, multiplier: 1),
          (segment: 25, multiplier: 2),
        ]),
        _legCompleted('c1'),
        _gameCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: cricketGame(),
        competitors: [c1],
        events: events,
      );

      final turns = result[1]!.turns;
      expect(turns, hasLength(2));
      expect(turns[0].darts, ['T20', 'D15', 'SB']);
      expect(turns[0].turnScore, 6);
      expect(turns[1].darts, ['T10', 'MISS', 'DB']);
      expect(turns[1].turnScore, 2);
    });
  });

  group('Cricket turn breakdown — corrections (#597 / F-010)', () {
    Game cricketGame() => Game(
          gameId: 'g',
          gameType: GameType.cricket,
          config: const GameConfig.cricket(
            scoring: 'standard',
            targetMode: 'fixed',
          ),
          startTime: DateTime(2024),
        );

    test('shows the corrected dart, not the superseded original', () {
      // Repro: T20, 5, single-19 → undo single-19 → re-throw T19. The
      // breakdown must show T19 (the replacement) and 6 marks, matching the
      // board/post-game — not the stale single-19 with 4 marks.
      final c1 = _solo('c1', 'Alice', 'p1');
      final events = <GameEvent>[];
      events.add(_event('GameCreated', {}));
      events.add(_event('TurnStarted', {
        'competitor_id': 'c1',
        'player_id': 'p1',
      }));
      events.add(_event('DartThrown', {
        'competitor_id': 'c1',
        'player_id': 'p1',
        'segment': 20,
        'multiplier': 3,
        'score': 60,
        'input_method': 'camera',
      }));
      events.add(_event('DartThrown', {
        'competitor_id': 'c1',
        'player_id': 'p1',
        'segment': 5,
        'multiplier': 1,
        'score': 5,
        'input_method': 'camera',
      }));
      final stale = _event('DartThrown', {
        'competitor_id': 'c1',
        'player_id': 'p1',
        'segment': 19,
        'multiplier': 1,
        'score': 19,
        'input_method': 'camera',
      });
      events.add(stale);
      events.add(_event('DartCorrected', {
        'original_event_id': stale.eventId,
      }));
      events.add(_event('DartThrown', {
        'competitor_id': 'c1',
        'player_id': 'p1',
        'segment': 19,
        'multiplier': 3,
        'score': 57,
        'input_method': 'camera',
      }));
      events.add(_event('TurnEnded', {
        'competitor_id': 'c1',
        'player_id': 'p1',
        'reason': 'normal',
      }));
      events.add(_legCompleted('c1'));
      events.add(_gameCompleted('c1'));

      final result = const TurnBreakdownBuilder().build(
        game: cricketGame(),
        competitors: [c1],
        events: events,
      );

      final turns = result[1]!.turns;
      expect(turns, hasLength(1));
      // The superseded single-19 is gone; the replacement T19 is shown.
      expect(turns[0].darts, ['T20', '5', 'T19']);
      // T20 (3) + 5 (0, non-target) + T19 (3) = 6 marks (was 4 with the stale).
      expect(turns[0].turnScore, 6);
    });
  });

  group('Around-the-Clock per-segment hit rate', () {
    test('counts attempts/hits per current target', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final game = Game(
        gameId: 'g',
        gameType: GameType.aroundTheClock,
        config: const GameConfig.aroundTheClock(),
        startTime: DateTime(2024),
      );
      // Player attempts target 1: misses, then hits → target advances to 2.
      // Then attempts target 2: hits immediately.
      final events = <GameEvent>[
        _event('GameCreated', {}),
        _event('TurnStarted', {
          'competitor_id': 'c1',
          'player_id': 'p1',
          'turn_index': 1,
          'leg_index': 0,
        }),
        _event('DartThrown', {
          'competitor_id': 'c1',
          'segment': 5,
          'multiplier': 1,
          'score': 5,
        }),
        _event('DartThrown', {
          'competitor_id': 'c1',
          'segment': 1,
          'multiplier': 1,
          'score': 1,
        }),
        _event('DartThrown', {
          'competitor_id': 'c1',
          'segment': 2,
          'multiplier': 1,
          'score': 2,
        }),
        _event('TurnEnded', {
          'competitor_id': 'c1',
          'reason': 'normal',
        }),
        _legCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: game,
        competitors: [c1],
        events: events,
      );

      final segments = result[1]!.atcSegments;
      expect(result[1]!.turns, isEmpty);
      // 21 segments emitted: 1..20 + Bull
      expect(segments, hasLength(21));
      final seg1 = segments.firstWhere((s) => s.segmentLabel == '1');
      // 2 attempts on target 1 (the 5 missed and the 1 hit), 1 hit
      expect(seg1.attempts, 2);
      expect(seg1.hits, 1);
      final seg2 = segments.firstWhere((s) => s.segmentLabel == '2');
      // 1 attempt on target 2 (after advance), 1 hit
      expect(seg2.attempts, 1);
      expect(seg2.hits, 1);
    });
  });

  group('Round numbering (#256)', () {
    // Regression for #256. Production providers stamp `turn_index` with the
    // *competitor index* (`newGs.currentTurnIndex`) — so a 3-player X01 game
    // would see turn_index cycle 0, 1, 2, 0, 1, 2, ... The breakdown UI
    // labelled that as ROUND, producing the wrong column. The builder must
    // derive the round by counting how many TurnStarted events the
    // competitor has had since the last LegCompleted.
    test('3-player X01: each row shows the player\'s 1-based round', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final c2 = _solo('c2', 'Bob', 'p2');
      final c3 = _solo('c3', 'Cara', 'p3');
      final game = Game(
        gameId: 'g',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 501,
          inStrategy: 'straight',
          outStrategy: 'double',
        ),
        startTime: DateTime(2024),
      );

      // Three players, two full rounds. turn_index in real production
      // payloads matches the COMPETITOR INDEX (0, 1, 2 cycling), NOT a
      // round. The builder must ignore that and derive the round itself.
      final events = <GameEvent>[
        _event('GameCreated', {}),
        // Round 1
        ..._x01Turn(
          competitorId: 'c1', playerId: 'p1',
          turnIndex: 0, legIndex: 0, startingScore: 501,
          darts: [(segment: 20, multiplier: 1)],
        ),
        ..._x01Turn(
          competitorId: 'c2', playerId: 'p2',
          turnIndex: 1, legIndex: 0, startingScore: 501,
          darts: [(segment: 20, multiplier: 1)],
        ),
        ..._x01Turn(
          competitorId: 'c3', playerId: 'p3',
          turnIndex: 2, legIndex: 0, startingScore: 501,
          darts: [(segment: 20, multiplier: 1)],
        ),
        // Round 2 — turn_index resets to 0/1/2 like production does.
        ..._x01Turn(
          competitorId: 'c1', playerId: 'p1',
          turnIndex: 0, legIndex: 0, startingScore: 481,
          darts: [(segment: 20, multiplier: 1)],
        ),
        ..._x01Turn(
          competitorId: 'c2', playerId: 'p2',
          turnIndex: 1, legIndex: 0, startingScore: 481,
          darts: [(segment: 20, multiplier: 1)],
        ),
        ..._x01Turn(
          competitorId: 'c3', playerId: 'p3',
          turnIndex: 2, legIndex: 0, startingScore: 481,
          darts: [(segment: 20, multiplier: 1)],
        ),
        _legCompleted('c1'),
        _gameCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: game,
        competitors: [c1, c2, c3],
        events: events,
      );
      final turns = result[1]!.turns;
      expect(turns.map((t) => t.competitorId).toList(),
          ['c1', 'c2', 'c3', 'c1', 'c2', 'c3']);
      expect(turns.map((t) => t.round).toList(), [1, 1, 1, 2, 2, 2]);
    });

    test('per-competitor round counter resets on LegCompleted', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final c2 = _solo('c2', 'Bob', 'p2');
      final game = Game(
        gameId: 'g',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 50,
          inStrategy: 'straight',
          outStrategy: 'double',
          legsToWin: 2,
        ),
        startTime: DateTime(2024),
      );

      final events = <GameEvent>[
        _event('GameCreated', {}),
        // Leg 1 — 2 rounds.
        ..._x01Turn(
          competitorId: 'c1', playerId: 'p1',
          turnIndex: 0, legIndex: 0, startingScore: 50,
          darts: [(segment: 1, multiplier: 1)],
        ),
        ..._x01Turn(
          competitorId: 'c2', playerId: 'p2',
          turnIndex: 1, legIndex: 0, startingScore: 50,
          darts: [(segment: 25, multiplier: 2)], // DB = 50 → checkout
        ),
        _legCompleted('c2'),
        // Leg 2 — Alice goes first, one round.
        ..._x01Turn(
          competitorId: 'c1', playerId: 'p1',
          turnIndex: 0, legIndex: 1, startingScore: 50,
          darts: [(segment: 25, multiplier: 2)],
        ),
        _legCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: game,
        competitors: [c1, c2],
        events: events,
      );
      // Round counters reset per leg.
      expect(result[1]!.turns.map((t) => (t.competitorId, t.round)).toList(),
          [('c1', 1), ('c2', 1)]);
      expect(result[2]!.turns.map((t) => (t.competitorId, t.round)).toList(),
          [('c1', 1)]);
    });
  });

  group('Count-Up turn breakdown (#256)', () {
    test('3-player count-up: round + total per row', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final c2 = _solo('c2', 'Bob', 'p2');
      final c3 = _solo('c3', 'Cara', 'p3');
      final game = Game(
        gameId: 'g',
        gameType: GameType.countUp,
        config: const GameConfig.countUp(totalRounds: 2),
        startTime: DateTime(2024),
      );

      // turn_index cycles 0/1/2 in production — builder must derive the
      // round itself. Each row's TOTAL is the running cumulative score.
      List<GameEvent> turn({
        required String compId,
        required String pId,
        required int compIdx,
        required List<({int segment, int multiplier})> darts,
      }) {
        return [
          _event('TurnStarted', {
            'competitor_id': compId,
            'player_id': pId,
            'turn_index': compIdx,
            'leg_index': 0,
          }),
          ...darts.map((d) => _event('DartThrown', {
                'competitor_id': compId,
                'player_id': pId,
                'segment': d.segment,
                'multiplier': d.multiplier,
                'score': d.segment * d.multiplier,
                'input_method': 'manual',
              })),
          _event('TurnEnded', {
            'competitor_id': compId,
            'player_id': pId,
            'reason': 'normal',
          }),
        ];
      }

      final events = <GameEvent>[
        _event('GameCreated', {}),
        // Round 1: Alice 60, Bob 20, Cara 25.
        ...turn(compId: 'c1', pId: 'p1', compIdx: 0, darts: [
          (segment: 20, multiplier: 1),
          (segment: 20, multiplier: 1),
          (segment: 20, multiplier: 1),
        ]),
        ...turn(compId: 'c2', pId: 'p2', compIdx: 1, darts: [
          (segment: 20, multiplier: 1),
          (segment: 0, multiplier: 1),
          (segment: 0, multiplier: 1),
        ]),
        ...turn(compId: 'c3', pId: 'p3', compIdx: 2, darts: [
          (segment: 25, multiplier: 1),
          (segment: 0, multiplier: 1),
          (segment: 0, multiplier: 1),
        ]),
        // Round 2: Alice 60, Bob 25, Cara 0.
        ...turn(compId: 'c1', pId: 'p1', compIdx: 0, darts: [
          (segment: 20, multiplier: 1),
          (segment: 20, multiplier: 1),
          (segment: 20, multiplier: 1),
        ]),
        ...turn(compId: 'c2', pId: 'p2', compIdx: 1, darts: [
          (segment: 25, multiplier: 1),
          (segment: 0, multiplier: 1),
          (segment: 0, multiplier: 1),
        ]),
        ...turn(compId: 'c3', pId: 'p3', compIdx: 2, darts: [
          (segment: 0, multiplier: 1),
          (segment: 0, multiplier: 1),
          (segment: 0, multiplier: 1),
        ]),
        _legCompleted('c1'),
        _gameCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: game,
        competitors: [c1, c2, c3],
        events: events,
      );
      final turns = result[1]!.turns;
      // Round numbers are 1-based per competitor.
      expect(turns.map((t) => (t.competitorId, t.round)).toList(),
          [('c1', 1), ('c2', 1), ('c3', 1), ('c1', 2), ('c2', 2), ('c3', 2)]);
      // Running totals accumulate per competitor.
      expect(turns.map((t) => (t.competitorId, t.runningTotal)).toList(), [
        ('c1', 60),
        ('c2', 20),
        ('c3', 25),
        ('c1', 120),
        ('c2', 45),
        ('c3', 25),
      ]);
    });
  });

  // History builds the breakdown from the stored game row, which is
  // isComplete=true for every finished game. The replay must still apply
  // every event: the Count-Up engine ignores events once the state is
  // complete, so seeding from the completed row froze every TOTAL.
  group('Completed game replay', () {
    List<GameEvent> turn({
      required String compId,
      required String pId,
      required int compIdx,
      required List<({int segment, int multiplier})> darts,
    }) {
      return [
        _event('TurnStarted', {
          'competitor_id': compId,
          'player_id': pId,
          'turn_index': compIdx,
          'leg_index': 0,
        }),
        ...darts.map((d) => _event('DartThrown', {
              'competitor_id': compId,
              'player_id': pId,
              'segment': d.segment,
              'multiplier': d.multiplier,
              'score': d.segment * d.multiplier,
              'input_method': 'manual',
            })),
        _event('TurnEnded', {
          'competitor_id': compId,
          'player_id': pId,
          'reason': 'normal',
        }),
      ];
    }

    test('Count-Up: TOTAL accumulates from the handicap on a completed game',
        () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final c2 = _solo('c2', 'Bob', 'p2');
      final game = Game(
        gameId: 'g',
        gameType: GameType.countUp,
        config: const GameConfig.countUp(
          totalRounds: 2,
          handicaps: {'c1': 0, 'c2': 50},
        ),
        startTime: DateTime(2024),
        isComplete: true,
        winnerCompetitorId: 'c2',
      );

      final events = <GameEvent>[
        _event('GameCreated', {}),
        ...turn(compId: 'c1', pId: 'p1', compIdx: 0, darts: [
          (segment: 5, multiplier: 1),
          (segment: 1, multiplier: 1),
          (segment: 0, multiplier: 1),
        ]),
        ...turn(compId: 'c2', pId: 'p2', compIdx: 1, darts: [
          (segment: 20, multiplier: 1),
          (segment: 10, multiplier: 2),
          (segment: 0, multiplier: 1),
        ]),
        ...turn(compId: 'c1', pId: 'p1', compIdx: 0, darts: [
          (segment: 20, multiplier: 3),
          (segment: 20, multiplier: 1),
          (segment: 0, multiplier: 1),
        ]),
        ...turn(compId: 'c2', pId: 'p2', compIdx: 1, darts: [
          (segment: 25, multiplier: 1),
          (segment: 0, multiplier: 1),
          (segment: 0, multiplier: 1),
        ]),
        _legCompleted('c2'),
        _gameCompleted('c2'),
      ];

      final turns = const TurnBreakdownBuilder()
          .build(game: game, competitors: [c1, c2], events: events)[1]!
          .turns;
      expect(
          turns
              .map((t) => (t.competitorId, t.turnScore, t.runningTotal))
              .toList(),
          [
            ('c1', 6, 6),
            ('c2', 40, 90),
            ('c1', 80, 86),
            ('c2', 25, 115),
          ]);
    });
  });

  group('multi-leg slicing', () {
    test('emits one breakdown entry per LegCompleted', () {
      final c1 = _solo('c1', 'Alice', 'p1');
      final game = Game(
        gameId: 'g',
        gameType: GameType.x01,
        config: const GameConfig.x01(
          startingScore: 50,
          inStrategy: 'straight',
          outStrategy: 'double',
          legsToWin: 2,
        ),
        startTime: DateTime(2024),
      );

      final events = <GameEvent>[
        _event('GameCreated', {}),
        ..._x01Turn(
          competitorId: 'c1',
          playerId: 'p1',
          turnIndex: 1,
          legIndex: 0,
          startingScore: 50,
          darts: [
            (segment: 25, multiplier: 2), // DB = 50 → checkout
          ],
        ),
        _legCompleted('c1'),
        ..._x01Turn(
          competitorId: 'c1',
          playerId: 'p1',
          turnIndex: 1,
          legIndex: 1,
          startingScore: 50,
          darts: [
            (segment: 20, multiplier: 1),
            (segment: 25, multiplier: 1),
            (segment: 5, multiplier: 1),
          ],
        ),
        _legCompleted('c1'),
      ];

      final result = const TurnBreakdownBuilder().build(
        game: game,
        competitors: [c1],
        events: events,
      );
      expect(result.keys, [1, 2]);
      expect(result[1]!.turns.single.checkout, isTrue);
      expect(result[2]!.turns.single.checkout, isFalse);
    });
  });

  group('Catch 40 turn breakdown', () {
    List<GameEvent> visit(
      List<(int, int)> darts, {
      String? reason = 'normal',
    }) => [
      _event('TurnStarted', {'competitor_id': 'c1', 'player_id': 'p1'}),
      for (final (segment, multiplier) in darts)
        _event('DartThrown', {
          'competitor_id': 'c1',
          'player_id': 'p1',
          'segment': segment,
          'multiplier': multiplier,
          'score': segment * multiplier,
          'input_method': 'manual',
        }),
      if (reason != null)
        _event('TurnEnded', {
          'competitor_id': 'c1',
          'player_id': 'p1',
          'reason': reason,
        }),
    ];

    Map<int, LegTurnBreakdown> build(List<GameEvent> events) =>
        const TurnBreakdownBuilder().build(
          game: Game(
            gameId: 'g',
            gameType: GameType.catch40,
            config: const GameConfig.catch40(),
            startTime: DateTime(2024),
            // History passes the finished row.
            isComplete: true,
          ),
          competitors: [_solo('c1', 'Fay', 'p1')],
          events: [_event('GameCreated', {}), ...events, _gameCompleted(null)],
        );

    test('one row per target, with its points and the running total', () {
      final turns = build([
        // 61 in 2 darts: 3 points.
        ...visit([(15, 3), (8, 2)], reason: 'checkout'),
        // 62 missed over two visits: 0 points.
        ...visit([(10, 1), (0, 0), (0, 0)]),
        ...visit([(12, 1), (0, 0), (0, 0)]),
        // 63 in 4 darts: 1 point.
        ...visit([(13, 1), (10, 1), (0, 0)]),
        ...visit([(20, 2)], reason: 'checkout'),
      ])[1]!.turns;

      expect(turns.map((t) => t.targetValue), [61, 62, 63]);
      expect(turns.map((t) => t.darts), [
        ['T15', 'D8'],
        ['10', 'MISS', 'MISS', '12', 'MISS', 'MISS'],
        ['13', '10', 'MISS', 'D20'],
      ]);
      expect(turns.map((t) => t.turnScore), [3, 0, 1]);
      expect(turns.map((t) => t.runningTotal), [3, 3, 4]);
      expect(turns.map((t) => t.targetCompleted), [true, false, true]);
    });

    test('a target left open by End Drill keeps the darts thrown at it', () {
      final turns = build([
        ...visit([(20, 1), (0, 0), (0, 0)]),
        ...visit([(1, 1)], reason: null),
      ])[1]!.turns;

      expect(turns, hasLength(1));
      expect(turns.single.darts, ['20', 'MISS', 'MISS', '1']);
      expect(turns.single.targetCompleted, isFalse);
      expect(turns.single.turnScore, 0);
    });

    test('no dart thrown: no breakdown', () {
      expect(build(visit([], reason: null)), isEmpty);
    });
  });

  group('Checkout Practice turn breakdown', () {
    Game practiceGame({String targetMode = 'fixed'}) => Game(
      gameId: 'g',
      gameType: GameType.checkoutPractice,
      config: GameConfig.checkoutPractice(
        targetMode: targetMode,
        fixedTarget: 80,
        targetSuccesses: 3,
      ),
      startTime: DateTime(2024),
    );

    GameEvent turnStarted({int? fromScore}) => _event('TurnStarted', {
      'competitor_id': 'c1',
      'player_id': 'p1',
      'from_score': ?fromScore,
    });

    GameEvent dart(int segment, int multiplier) => _event('DartThrown', {
      'competitor_id': 'c1',
      'player_id': 'p1',
      'segment': segment,
      'multiplier': multiplier,
      'score': segment * multiplier,
      'input_method': 'manual',
    });

    // The board writes 'checkout' or 'normal' only, never 'bust'.
    GameEvent turnEnded({bool checkout = false}) => _event('TurnEnded', {
      'competitor_id': 'c1',
      'player_id': 'p1',
      'reason': checkout ? 'checkout' : 'normal',
    });

    List<TurnRow> build(List<GameEvent> events, {Game? game}) =>
        const TurnBreakdownBuilder()
            .build(
              game: game ?? practiceGame(),
              competitors: [_solo('c1', 'Fay', 'p1')],
              events: [_event('GameCreated', {}), ...events],
            )[1]!
            .turns;

    test('the visit after a checkout starts at the run target, not 0', () {
      final turns = build([
        turnStarted(fromScore: 80),
        dart(20, 1),
        dart(20, 1),
        dart(20, 2),
        turnEnded(checkout: true),
        turnStarted(fromScore: 80),
        dart(20, 1),
        dart(20, 1),
        dart(0, 0),
        turnEnded(),
      ]);

      expect(turns, hasLength(2));
      expect(turns[0].startingScore, 80);
      expect(turns[0].endingScore, 0);
      expect(turns[0].checkout, isTrue);
      expect(turns[1].startingScore, 80);
      expect(turns[1].turnScore, 40);
      expect(turns[1].endingScore, 40);
      expect(turns[1].checkout, isFalse);
      expect(turns[1].bust, isFalse);
    });

    test('a random run starts at its own from_score', () {
      final turns = build(game: practiceGame(targetMode: 'random'), [
        turnStarted(fromScore: 80),
        dart(20, 3),
        dart(10, 2),
        turnEnded(checkout: true),
        turnStarted(fromScore: 121),
        dart(20, 3),
        dart(17, 3),
        dart(5, 1),
        turnEnded(),
      ]);

      expect(turns[1].startingScore, 121);
      expect(turns[1].turnScore, 116);
      expect(turns[1].endingScore, 5);
    });

    test('a bust on 1 is flagged, scores 0 and ends where it started', () {
      final turns = build([
        turnStarted(fromScore: 80),
        dart(20, 1), dart(20, 1), dart(20, 2),
        turnEnded(checkout: true),
        turnStarted(fromScore: 80),
        dart(20, 3), dart(19, 1), // 80 -> 20 -> 1
        turnEnded(),
      ]);

      expect(turns[1].darts, ['T20', '19']);
      expect(turns[1].startingScore, 80);
      expect(turns[1].bust, isTrue);
      expect(turns[1].checkout, isFalse);
      expect(turns[1].turnScore, 0);
      expect(turns[1].endingScore, 80);
    });

    test('a bust to 0 on a single and an overshoot are busts', () {
      final turns = build([
        turnStarted(fromScore: 80),
        dart(20, 3), dart(20, 1), // 80 -> 20 -> 0 on a single
        turnEnded(),
        turnStarted(),
        dart(20, 3), dart(20, 3), // 80 -> 20 -> -40
        turnEnded(),
      ]);

      expect(turns, hasLength(2));
      for (final row in turns) {
        expect(row.bust, isTrue);
        expect(row.turnScore, 0);
        expect(row.startingScore, 80);
        expect(row.endingScore, 80);
      }
    });

    test('a visit after a non-checkout visit starts at the carried score', () {
      final turns = build([
        turnStarted(fromScore: 80),
        dart(20, 1),
        dart(20, 1),
        dart(0, 0),
        turnEnded(),
        turnStarted(),
        dart(20, 2),
        turnEnded(checkout: true),
      ]);

      expect(turns[1].startingScore, 40);
      expect(turns[1].turnScore, 40);
      expect(turns[1].endingScore, 0);
      expect(turns[1].checkout, isTrue);
      expect(turns[1].bust, isFalse);
    });

    test('End Drill keeps the open visit as the last row', () {
      final turns = build([
        turnStarted(fromScore: 80),
        dart(20, 1), dart(20, 1), dart(20, 2),
        turnEnded(checkout: true),
        turnStarted(fromScore: 80),
        dart(20, 3),
        _event('GameCompleted', {'winner_id': null}),
      ]);

      expect(turns, hasLength(2));
      expect(turns[1].darts, ['T20']);
      expect(turns[1].startingScore, 80);
      expect(turns[1].turnScore, 60);
      expect(turns[1].endingScore, 20);
      expect(turns[1].bust, isFalse);
      expect(turns[1].checkout, isFalse);
    });

    test('End Drill after a bust keeps the busted visit, flagged', () {
      final turns = build([
        turnStarted(fromScore: 80),
        dart(20, 3), dart(20, 1), // 80 -> 20 -> 0 on a single
        _event('GameCompleted', {'winner_id': null}),
      ]);

      expect(turns, hasLength(1));
      expect(turns[0].bust, isTrue);
      expect(turns[0].turnScore, 0);
      expect(turns[0].endingScore, 80);
    });

    test('End Drill right after NEXT adds no empty row', () {
      final turns = build([
        turnStarted(fromScore: 80),
        dart(20, 1), dart(20, 1), dart(0, 0),
        turnEnded(),
        turnStarted(),
        _event('GameCompleted', {'winner_id': null}),
      ]);

      expect(turns, hasLength(1));
    });

    test('a bust corrected into a checkout shows the checkout', () {
      final events = <GameEvent>[turnStarted(fromScore: 80), dart(20, 3)];
      final bustDart = dart(19, 1); // 20 -> 1 = bust
      final bustEnd = turnEnded();
      final nextStart = turnStarted();
      events.addAll([bustDart, bustEnd, nextStart]);
      events.add(
        _event('DartCorrected', {
          'original_event_id': bustDart.eventId,
          'superseded_event_ids': [bustEnd.eventId, nextStart.eventId],
        }),
      );
      events.addAll([dart(10, 2), turnEnded(checkout: true)]);

      final turns = build(events);

      expect(turns, hasLength(1));
      expect(turns[0].darts, ['T20', 'D10']);
      expect(turns[0].bust, isFalse);
      expect(turns[0].checkout, isTrue);
      expect(turns[0].turnScore, 80);
      expect(turns[0].endingScore, 0);
    });
  });
}

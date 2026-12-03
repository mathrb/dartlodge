import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/live_average.dart';
import 'package:flutter_test/flutter_test.dart';

CompetitorState _cs(List<String> dartThrows) => CompetitorState(
      competitorId: 'c1',
      name: 'Alice',
      playerIds: const [],
      score: 501,
      dartThrows: dartThrows,
    );

void main() {
  group('x01LivePprDisplay', () {
    CompetitorState x01(
      List<String> darts, {
      required int score,
      int startingScore = 501,
    }) =>
        CompetitorState(
          competitorId: 'c1',
          name: 'Alice',
          playerIds: const [],
          startingScore: startingScore,
          score: score,
          dartThrows: darts,
        );

    test('returns the em-dash until a full visit (3 darts) is thrown', () {
      expect(x01LivePprDisplay(x01(const [], score: 501)), '—');
      expect(x01LivePprDisplay(x01(const ['T20', '20'], score: 421)), '—');
    });

    test('is the 3-dart average of what the darts scored', () {
      // 501 -> 321 = 180 over 3 darts -> 180.
      expect(
        x01LivePprDisplay(x01(const ['T20', 'T20', 'T20'], score: 321)),
        '180',
      );
      // 60 + 20 + 0 (miss) = 80 over 3 darts -> 80.
      expect(
        x01LivePprDisplay(x01(const ['T20', '20', 'MISS'], score: 421)),
        '80',
      );
    });

    test('a double-in visit that never got in scores 0, not its pins', () {
      // T20 T20 T20 before getting in: the engine keeps the score at 301.
      expect(
        x01LivePprDisplay(
          x01(const ['T20', 'T20', 'T20'], score: 301, startingScore: 301),
        ),
        '0',
      );
    });

    test('darts before getting in count as darts but not as points', () {
      // 20 (not in), D20 (in, 40), T20 (60): 301 -> 201 = 100, not 120.
      expect(
        x01LivePprDisplay(
          x01(const ['20', 'D20', 'T20'], score: 201, startingScore: 301),
        ),
        '100',
      );
    });

    test('a bust scores 0 over the 3 darts of its padded visit (§5.2)', () {
      // Visit 1 scored 160 (301 -> 141). Visit 2 busts after T20 T20: the
      // engine restores 141 and pads the visit to 3 darts with MISS.
      // 160 over 6 darts -> 80 (the pin sum would read 200).
      expect(
        x01LivePprDisplay(
          x01(
            const ['T20', 'T20', 'D20', 'T20', 'T20', 'MISS'],
            score: 141,
            startingScore: 301,
          ),
        ),
        '80',
      );
    });

    test('a handicap is not credited as points (#246)', () {
      // Handicapped start 551 in a 501 game: one 60 visit reads 60, not 110.
      expect(
        x01LivePprDisplay(
          x01(const ['20', '20', '20'], score: 491, startingScore: 551),
        ),
        '60',
      );
    });
  });

  group('countUpLivePprDisplay', () {
    test('returns the em-dash until a full visit (3 darts) is thrown', () {
      expect(countUpLivePprDisplay(_cs(const [])), '—');
      expect(countUpLivePprDisplay(_cs(const ['T20', '20'])), '—');
    });

    test('is the 3-dart average of dart values', () {
      // 60+60+60 = 180 over 3 darts → 180/3*3 = 180.
      expect(countUpLivePprDisplay(_cs(const ['T20', 'T20', 'T20'])), '180');
      // 60+20+0 (miss) = 80 over 3 darts → 80.
      expect(countUpLivePprDisplay(_cs(const ['T20', '20', 'MISS'])), '80');
    });
  });

  group('cricketLiveMpr', () {
    final fixed = {15, 16, 17, 18, 19, 20, 25};

    test('is 0 until a full round is thrown', () {
      expect(cricketLiveMpr(_cs(const ['T20', 'T20']), targets: fixed), 0.0);
      expect(cricketLiveMprDisplay(_cs(const []), targets: fixed), '0');
    });

    test('counts marks over rounds, including overflow on a closed number', () {
      // 1 round of three T20 = 9 marks → 9.0.
      expect(cricketLiveMpr(_cs(const ['T20', 'T20', 'T20']), targets: fixed),
          9.0);
      // 2 rounds of T20 = 18 marks / 2 → 9.0 (overflow still counts).
      expect(
        cricketLiveMpr(
            _cs(const ['T20', 'T20', 'T20', 'T20', 'T20', 'T20']),
            targets: fixed),
        9.0,
      );
    });

    test('leaves the visit in progress out, so it never exceeds 9', () {
      // Round 1: T20 T20 MISS (6 marks). Round 2 so far: T19 T19 (6 marks).
      // The partial round must not be divided by the single full round
      // (that read 12).
      expect(
        cricketLiveMpr(_cs(const ['T20', 'T20', 'MISS', 'T19', 'T19']),
            targets: fixed),
        6.0,
      );
      expect(
        cricketLiveMpr(_cs(const ['T20', 'T20', 'MISS', 'T19']),
            targets: fixed),
        6.0,
      );
      // Once the 3rd dart lands the visit counts: 12 marks / 2 rounds.
      expect(
        cricketLiveMpr(_cs(const ['T20', 'T20', 'MISS', 'T19', 'T19', 'MISS']),
            targets: fixed),
        6.0,
      );
      // Worst case: a 9-mark round, then two more triples mid-visit.
      expect(
        cricketLiveMpr(_cs(const ['T20', 'T20', 'T20', 'T19', 'T19']),
            targets: fixed),
        9.0,
      );
    });

    test('respects a non-fixed target set (Random/Crazy)', () {
      final crazy = {10, 11, 12, 13, 14, 25};
      // T10 is a target here (3 marks); T20 is NOT → 0 marks.
      expect(
        cricketLiveMpr(_cs(const ['T10', 'MISS', 'MISS']), targets: crazy),
        3.0,
      );
      expect(
        cricketLiveMpr(_cs(const ['T20', 'MISS', 'MISS']), targets: crazy),
        0.0,
      );
    });

    test('display formats via StatFormatter (trailing zeros stripped)', () {
      expect(cricketLiveMprDisplay(_cs(const ['T20', '20', 'MISS']),
              targets: fixed),
          '4'); // (3+1+0)/1 = 4.0 → '4'
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/widgets/app_header.dart';
import 'package:dart_lodge/core/widgets/game_summary_section_widget.dart';
import 'package:dart_lodge/core/widgets/post_game_hero_card_widget.dart';
import 'package:dart_lodge/core/widgets/post_game_stats_breakdown_widget.dart';
import 'package:dart_lodge/features/statistics/domain/entities/game_stats.dart';

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    );

GameStats _statsForX01() => GameStats(
      gameId: 'g1',
      gameType: GameType.x01.name,
      byCompetitor: [
        CompetitorStats(
          competitorId: 'c1',
          competitorName: 'Alice',
          byPlayer: const [],
          threeDartAverage: 75.5,
          legsWon: 1,
          totalDartsThrown: 21,
          checkoutPercentage: 50.0,
          highestCheckout: 64,
          oneEightyTurns: 1,
        ),
        CompetitorStats(
          competitorId: 'c2',
          competitorName: 'Bob',
          byPlayer: const [],
          threeDartAverage: 60.0,
          legsWon: 0,
          totalDartsThrown: 27,
        ),
      ],
    );

GameStats _statsForCricket() => GameStats(
      gameId: 'g1',
      gameType: GameType.cricket.name,
      byCompetitor: [
        CompetitorStats(
          competitorId: 'c1',
          competitorName: 'Alice',
          byPlayer: const [],
          threeDartAverage: 0,
          marksPerRound: 2.5,
          legsWon: 1,
          totalDartsThrown: 30,
        ),
      ],
    );

void main() {
  group('GameSummarySectionWidget — extracted-chrome regression', () {
    testWidgets('x01 multi-competitor renders hero, opponents, breakdown',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: _statsForX01(),
      )));

      // Hero card (winner)
      expect(find.byType(PostGameHeroCard), findsOneWidget);
      expect(find.text('WINNER'), findsWidgets);
      expect(find.text('ALICE'), findsWidgets);
      // "AVG PPR" / "DARTS" appear in the hero card, opponent card, and
      // breakdown table — just assert presence.
      expect(find.text('AVG PPR'), findsWidgets);
      expect(find.text('DARTS'), findsWidgets);

      // Breakdown table
      expect(find.byType(PostGameStatsBreakdown), findsOneWidget);
      expect(find.text('STATISTICS BREAKDOWN'), findsOneWidget);
      // X01 rows present
      expect(find.text('AVG PPR'), findsWidgets);
      expect(find.text('CHECKOUT'), findsOneWidget);
      expect(find.text('BEST OUT'), findsOneWidget);
      expect(find.text('180S'), findsOneWidget);
    });

    testWidgets('cricket hero uses AVG MPR label', (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: _statsForCricket(),
      )));

      expect(find.text('AVG MPR'), findsWidgets);
      expect(find.text('AVG PPR'), findsNothing);
      // Cricket-specific breakdown rows
      expect(find.text('FIRST 9 MPR'), findsOneWidget);
      expect(find.text('5 MARKS'), findsOneWidget);
      expect(find.text('9 MARKS'), findsOneWidget);
    });

    testWidgets('count-up omits LEGS WON subline on winner card',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          byCompetitor: [
            CompetitorStats(
              competitorId: 'c1',
              competitorName: 'Alice',
              byPlayer: const [],
              threeDartAverage: 80.0,
              legsWon: 1,
              totalDartsThrown: 24,
            ),
          ],
        ),
      )));

      expect(find.text('1 LEG WON'), findsNothing);
      expect(find.text('ALICE'), findsWidgets);
    });

    testWidgets('no winner (no legs won) hides the hero card',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.x01.name,
          byCompetitor: [
            CompetitorStats(
              competitorId: 'c1',
              competitorName: 'Alice',
              byPlayer: const [],
              threeDartAverage: 0,
              legsWon: 0,
              totalDartsThrown: 0,
            ),
            CompetitorStats(
              competitorId: 'c2',
              competitorName: 'Bob',
              byPlayer: const [],
              threeDartAverage: 0,
              legsWon: 0,
              totalDartsThrown: 0,
            ),
          ],
        ),
      )));

      expect(find.byType(PostGameHeroCard), findsNothing);
      expect(find.text('WINNER'), findsNothing);
      // Breakdown still rendered.
      expect(find.byType(PostGameStatsBreakdown), findsOneWidget);
    });

    // Regression for #261: runner-ups on Count-Up were all labelled
    // "OPPONENT" with no rank distinction. They're now sorted by PPR
    // descending (proxy for total score, since count-up always plays the
    // same dart count per competitor) and labelled 2ND / 3RD.
    testWidgets('count-up ranks runner-ups 2ND / 3RD instead of OPPONENT',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          byCompetitor: [
            // Winner.
            CompetitorStats(
              competitorId: 'c1',
              competitorName: 'Alice',
              byPlayer: const [],
              threeDartAverage: 90.0,
              legsWon: 1,
              totalDartsThrown: 24,
            ),
            // 3rd by score.
            CompetitorStats(
              competitorId: 'c3',
              competitorName: 'Cara',
              byPlayer: const [],
              threeDartAverage: 50.0,
              legsWon: 0,
              totalDartsThrown: 24,
            ),
            // 2nd by score.
            CompetitorStats(
              competitorId: 'c2',
              competitorName: 'Bob',
              byPlayer: const [],
              threeDartAverage: 75.0,
              legsWon: 0,
              totalDartsThrown: 24,
            ),
          ],
        ),
      )));

      // Both the opponent card AND the breakdown column subtitle use
      // ordinal labels — expect at least one of each, none of "OPPONENT".
      expect(find.text('#2'), findsWidgets);
      expect(find.text('#3'), findsWidgets);
      expect(find.text('OPPONENT'), findsNothing);
      // Bob (75 PPR) and Cara (50 PPR) both render on the page. Ordering
      // is implied by the ordinal labels above — explicit positional
      // assertions are brittle against table-layout changes.
      expect(find.text('BOB'), findsOneWidget);
      expect(find.text('CARA'), findsOneWidget);
    });

    // With handicaps, PPR and final score disagree: Bob (+200) scored the
    // fewest points per visit but finished 2nd. The ranking follows the
    // final score, and the score itself is shown on every card and in
    // the breakdown.
    testWidgets('count-up ranks runner-ups by final score, not PPR',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          byCompetitor: [
            CompetitorStats(
              competitorId: 'c1',
              competitorName: 'Ann',
              byPlayer: const [],
              threeDartAverage: 80.0,
              legsWon: 1,
              totalDartsThrown: 24,
              finalScore: 640,
            ),
            CompetitorStats(
              competitorId: 'c2',
              competitorName: 'Bob',
              byPlayer: const [],
              threeDartAverage: 50.0,
              legsWon: 0,
              totalDartsThrown: 24,
              finalScore: 600,
            ),
            CompetitorStats(
              competitorId: 'c3',
              competitorName: 'Cy',
              byPlayer: const [],
              threeDartAverage: 70.0,
              legsWon: 0,
              totalDartsThrown: 24,
              finalScore: 560,
            ),
          ],
        ),
      )));

      // Opponent cards: Bob is #2 and comes before Cy (#3).
      final bobCard = find.ancestor(
        of: find.text('BOB'),
        matching: find.byType(Container),
      );
      expect(
        find.descendant(of: bobCard.first, matching: find.text('#2')),
        findsOneWidget,
      );
      final cyCard = find.ancestor(
        of: find.text('CY'),
        matching: find.byType(Container),
      );
      expect(
        find.descendant(of: cyCard.first, matching: find.text('#3')),
        findsOneWidget,
      );
      expect(tester.getTopLeft(find.text('BOB')).dy,
          lessThan(tester.getTopLeft(find.text('CY')).dy));

      // Breakdown columns follow the same order: Ann, Bob, Cy.
      final ann = tester.getTopLeft(find.text('Ann')).dx;
      final bob = tester.getTopLeft(find.text('Bob')).dx;
      final cy = tester.getTopLeft(find.text('Cy')).dx;
      expect(ann, lessThan(bob));
      expect(bob, lessThan(cy));

      // Each final score shows on its card and in the Score row.
      expect(find.text('640'), findsNWidgets(2));
      expect(find.text('600'), findsNWidgets(2));
      expect(find.text('560'), findsNWidgets(2));
      // Hero + 2 opponent cards + the breakdown row label.
      expect(find.text('SCORE'), findsNWidgets(4));
    });

    // A Count-Up tie has no winner, so the opponents list is every
    // competitor. Sorting it used to mutate the unmodifiable
    // `byCompetitor` list and threw during build (grey error box on the
    // post-game summary and on History game detail). Without final scores
    // (older games) there is nothing to detect a tie from, so the cards
    // keep their position ordinals.
    testWidgets(
        'count-up with no winner and no final scores ranks every competitor '
        'from #1', (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          byCompetitor: List.unmodifiable([
            CompetitorStats(
              competitorId: 'c1',
              competitorName: 'Alice',
              byPlayer: const [],
              threeDartAverage: 60.0,
              legsWon: 0,
              totalDartsThrown: 24,
            ),
            CompetitorStats(
              competitorId: 'c2',
              competitorName: 'Bob',
              byPlayer: const [],
              threeDartAverage: 72.5,
              legsWon: 0,
              totalDartsThrown: 24,
            ),
          ]),
        ),
      )));

      expect(tester.takeException(), isNull);
      expect(find.byType(PostGameHeroCard), findsNothing);
      expect(find.text('WINNER'), findsNothing);
      expect(find.text('ALICE'), findsOneWidget);
      expect(find.text('BOB'), findsOneWidget);
      // No winner card, so the cards number from #1 like the breakdown
      // columns do: one card + one column each.
      expect(find.text('#1'), findsNWidgets(2));
      expect(find.text('#2'), findsNWidgets(2));
      expect(find.text('#3'), findsNothing);
      expect(find.text('TIE'), findsNothing);
    });

    CompetitorStats countUp(String id, String name,
            {required int score, required double ppr, int legsWon = 0}) =>
        CompetitorStats(
          competitorId: id,
          competitorName: name,
          byPlayer: const [],
          threeDartAverage: ppr,
          legsWon: legsWon,
          totalDartsThrown: 24,
          finalScore: score,
        );

    // Handicaps 0 / +50 / +100: Ana and Ben both finish on 817, so the game
    // records a tie with no winner. Ana's higher PPR orders her first, but
    // it must not rank her above Ben.
    testWidgets('count-up tie at the top shows TIE / No winner and shared #1',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          byCompetitor: List.unmodifiable([
            countUp('c3', 'Cy', score: 797, ppr: 87.4),
            countUp('c2', 'Ben', score: 817, ppr: 95.9),
            countUp('c1', 'Ana', score: 817, ppr: 102.1),
          ]),
        ),
      )));

      expect(tester.takeException(), isNull);
      final hero = find.byType(PostGameHeroCard);
      expect(hero, findsOneWidget);
      final heroCard = tester.widget<PostGameHeroCard>(hero);
      expect(heroCard.muted, isTrue);
      expect(find.descendant(of: hero, matching: find.text('TIE')),
          findsOneWidget);
      expect(find.descendant(of: hero, matching: find.text('NO WINNER')),
          findsOneWidget);
      expect(find.descendant(of: hero, matching: find.text('817')),
          findsOneWidget);
      expect(find.text('WINNER'), findsNothing);
      // 2 cards + 2 breakdown columns share #1; Cy is #3, nobody is #2.
      expect(find.text('#1'), findsNWidgets(4));
      expect(find.text('#2'), findsNothing);
      expect(find.text('#3'), findsNWidgets(2));
      // PPR orders the tied players: Ana's card comes before Ben's, and the
      // columns read Ana, Ben, Cy.
      expect(tester.getTopLeft(find.text('ANA')).dy,
          lessThan(tester.getTopLeft(find.text('BEN')).dy));
      final ana = tester.getTopLeft(find.text('Ana')).dx;
      final ben = tester.getTopLeft(find.text('Ben')).dx;
      final cy = tester.getTopLeft(find.text('Cy')).dx;
      expect(ana, lessThan(ben));
      expect(ben, lessThan(cy));
      // Nobody won, so no column is emphasized.
      final breakdown = tester.widget<PostGameStatsBreakdown>(
          find.byType(PostGameStatsBreakdown));
      expect(breakdown.columns.any((c) => c.emphasize), isFalse);
      // The Score row highlights both tied leaders, the PPR row nobody.
      final scoreRow = breakdown.rows.firstWhere((r) => r.category == 'Score');
      expect(scoreRow.highlights, [true, true, false]);
      final pprRow = breakdown.rows.firstWhere((r) => r.category == 'Avg PPR');
      expect(pprRow.highlights, [false, false, false]);
    });

    testWidgets('count-up runners-up on the same score share an ordinal',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          winnerCompetitorId: 'c1',
          byCompetitor: [
            countUp('c1', 'Ann', score: 640, ppr: 80.0, legsWon: 1),
            countUp('c2', 'Bob', score: 600, ppr: 50.0),
            countUp('c3', 'Cy', score: 600, ppr: 70.0),
          ],
        ),
      )));

      expect(find.text('TIE'), findsNothing);
      // Hero badge + the winner's column.
      expect(find.text('WINNER'), findsNWidgets(2));
      expect(find.text('#2'), findsNWidgets(4));
      expect(find.text('#3'), findsNothing);
    });

    // Inconsistent or legacy rows: the recorded winner stays authoritative.
    testWidgets('a recorded count-up winner on a shared score keeps #1 alone',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          winnerCompetitorId: 'c1',
          byCompetitor: [
            countUp('c1', 'Ann', score: 600, ppr: 70.0, legsWon: 1),
            countUp('c2', 'Bob', score: 600, ppr: 50.0),
          ],
        ),
      )));

      expect(find.text('TIE'), findsNothing);
      expect(find.text('#1'), findsNothing);
      // Bob's card + column.
      expect(find.text('#2'), findsNWidgets(2));
    });

    testWidgets('a recorded winner missing from the list never shows a TIE',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          winnerCompetitorId: 'gone',
          byCompetitor: [
            countUp('c1', 'Ann', score: 600, ppr: 70.0),
            countUp('c2', 'Bob', score: 600, ppr: 50.0),
          ],
        ),
      )));

      expect(find.text('TIE'), findsNothing);
      expect(find.byType(PostGameHeroCard), findsNothing);
    });

    testWidgets('count-up ended early on equal scores stays ENDED EARLY',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.countUp.name,
          endedEarly: true,
          byCompetitor: [
            countUp('c1', 'Ann', score: 300, ppr: 75.0),
            countUp('c2', 'Bob', score: 300, ppr: 60.0),
          ],
        ),
      )));

      expect(find.byType(PostGameHeroCard), findsOneWidget);
      expect(find.text('ENDED EARLY'), findsOneWidget);
      expect(find.text('TIE'), findsNothing);
      expect(find.text('#1'), findsNothing);
      expect(find.text('#2'), findsNothing);
    });
  });

  group('GameSummarySectionWidget — ended early / authoritative winner', () {
    CompetitorStats comp(String id, String name,
            {int legsWon = 0, int darts = 9, double avg = 50.0,
            double? mpr}) =>
        CompetitorStats(
          competitorId: id,
          competitorName: name,
          byPlayer: const [],
          threeDartAverage: avg,
          legsWon: legsWon,
          totalDartsThrown: darts,
          marksPerRound: mpr,
        );

    testWidgets('X01 first to 2 ended at 1-0 shows ENDED EARLY, no WINNER',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.x01.name,
          endedEarly: true,
          byCompetitor: [
            comp('c1', 'Chloe', legsWon: 1),
            comp('c2', 'Ann'),
          ],
        ),
      )));

      expect(find.text('WINNER'), findsNothing);
      expect(find.text('OPPONENT'), findsNothing);
      expect(find.text('ENDED EARLY'), findsOneWidget);
      expect(find.text('NO WINNER'), findsOneWidget);
      final hero =
          tester.widget<PostGameHeroCard>(find.byType(PostGameHeroCard));
      expect(hero.muted, isTrue);
      // The 1-0 stays visible on the leader's card and column.
      expect(find.text('1 LEG WON'), findsWidgets);
      expect(find.text('CHLOE'), findsOneWidget);
      expect(find.text('ANN'), findsOneWidget);
    });

    testWidgets('3-player Cricket ended early labels nobody OPPONENT',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.cricket.name,
          endedEarly: true,
          byCompetitor: [
            comp('c1', 'Chloe', mpr: 3.0, avg: 0),
            comp('c2', 'Bart', mpr: 3.0, avg: 0),
            comp('c3', 'Ann', mpr: 0.0, avg: 0),
          ],
        ),
      )));

      expect(find.text('OPPONENT'), findsNothing);
      expect(find.text('WINNER'), findsNothing);
      expect(find.text('ENDED EARLY'), findsOneWidget);
      expect(find.text('CHLOE'), findsOneWidget);
      expect(find.text('BART'), findsOneWidget);
      expect(find.text('ANN'), findsOneWidget);
    });

    testWidgets('a competitor with no dart keeps a card with a dash PPR',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.x01.name,
          endedEarly: true,
          byCompetitor: [
            comp('c1', 'Chloe', avg: 60.0),
            comp('c2', 'Ann', darts: 0, avg: 0),
          ],
        ),
      )));

      expect(find.text('ANN'), findsOneWidget);
      expect(find.text('0'), findsWidgets); // DARTS 0 on Ann's card
      expect(find.text('—'), findsWidgets);
      expect(find.text('60'), findsWidgets);
    });

    testWidgets('the recorded winner wins over a legs-won tie',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.x01.name,
          winnerCompetitorId: 'c2',
          byCompetitor: [
            comp('c1', 'Chloe', legsWon: 1),
            comp('c2', 'Ann', legsWon: 1),
          ],
        ),
      )));

      final hero =
          tester.widget<PostGameHeroCard>(find.byType(PostGameHeroCard));
      expect(hero.headline, 'Ann');
      expect(hero.muted, isFalse);
      expect(find.text('ENDED EARLY'), findsNothing);
      expect(find.text('OPPONENT'), findsWidgets);
    });

    testWidgets('a recorded winner missing from the list falls back to '
        'the legs leader', (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.x01.name,
          winnerCompetitorId: 'c9',
          byCompetitor: [
            comp('c1', 'Chloe', legsWon: 2),
            comp('c2', 'Ann', legsWon: 1),
          ],
        ),
      )));

      final hero =
          tester.widget<PostGameHeroCard>(find.byType(PostGameHeroCard));
      expect(hero.headline, 'Chloe');
    });

    testWidgets('a natural win still shows WINNER and OPPONENT',
        (tester) async {
      await tester.pumpWidget(_wrap(GameSummarySectionWidget(
        gameStats: GameStats(
          gameId: 'g1',
          gameType: GameType.x01.name,
          winnerCompetitorId: 'c1',
          byCompetitor: [
            comp('c1', 'Chloe', legsWon: 2),
            comp('c2', 'Ann', legsWon: 1),
          ],
        ),
      )));

      expect(find.text('WINNER'), findsWidgets);
      expect(find.text('OPPONENT'), findsWidgets);
      expect(find.text('ENDED EARLY'), findsNothing);
    });
  });

  group('PostGameHeroCard — large text (DESIGN_SYSTEM §13)', () {
    for (final locale in const [Locale('en'), Locale('de')]) {
      for (final scale in const [1.0, 1.4, 2.0]) {
        testWidgets('winner hero never breaks a word or clips the pill '
            '(${locale.languageCode}, ${scale}x, 412 px)', (tester) async {
          // The hero alone, built with the same localized strings as
          // GameSummarySectionWidget's winner card.
          await _pumpScaled(
            tester,
            child: Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context);
                return PostGameHeroCard(
                  badge: l10n.summaryWinner.toUpperCase(),
                  badgeIcon: Icons.stars,
                  backgroundIcon: Icons.emoji_events,
                  headline: 'Alexandra',
                  subline: l10n.summaryLegsWon(1).toUpperCase(),
                  sideStats: [
                    PostGameHeroStat(
                      label: l10n.statAvgPpr.toUpperCase(),
                      value: '75.5',
                      emphasize: true,
                    ),
                    PostGameHeroStat(
                      label: l10n.summaryDarts.toUpperCase(),
                      value: '21',
                    ),
                  ],
                );
              },
            ),
            locale: locale,
            scale: scale,
          );
          expect(tester.takeException(), isNull);
          _expectHeroTextIntact(tester);
        });
      }
    }

    testWidgets('practice hero with a multi-word headline wraps at spaces '
        'only (1.4x)', (tester) async {
      await _pumpScaled(
        tester,
        scale: 1.4,
        child: const PostGameHeroCard(
          badge: 'ENDED EARLY',
          headline: 'Not checked out',
          subline: 'Alexandra',
          muted: true,
          sideStats: [
            PostGameHeroStat(label: 'DARTS', value: '27', emphasize: true),
            PostGameHeroStat(label: 'FROM', value: '170'),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      _expectHeroTextIntact(tester);
    });

    testWidgets('a hero without side stats still spans the full width',
        (tester) async {
      await _pumpScaled(
        tester,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [PostGameHeroCard(headline: 'No winner', muted: true)],
        ),
      );
      expect(tester.getSize(find.byType(PostGameHeroCard)).width, 380);
    });

    testWidgets('keeps the side-by-side layout when it fits', (tester) async {
      await _pumpScaled(
        tester,
        gameStats: _statsForX01Named('Alexandra', 'Bartholomew'),
        width: 900,
      );
      _expectHeroTextIntact(tester);
      final card = tester.getRect(find.byType(PostGameHeroCard));
      final name = tester.getRect(find.text('ALEXANDRA'));
      final avg = tester.getRect(
        find
            .descendant(
              of: find.byType(PostGameHeroCard),
              matching: find.text('75.5'),
            )
            .first,
      );
      expect(
        avg.left,
        greaterThan(name.right),
        reason: 'stats sit to the right of the name',
      );
      expect(
        avg.top,
        lessThan(card.top + card.height / 2),
        reason: 'stats share the header row',
      );
    });

    testWidgets('stacks the stats below the name when they do not fit', (
      tester,
    ) async {
      await _pumpScaled(
        tester,
        gameStats: _statsForX01Named('Alexandra', 'Bartholomew'),
        scale: 2.0,
      );
      final subline = tester.getRect(find.text('1 LEG WON'));
      final avg = tester.getRect(
        find
            .descendant(
              of: find.byType(PostGameHeroCard),
              matching: find.text('75.5'),
            )
            .first,
      );
      expect(
        avg.top,
        greaterThanOrEqualTo(subline.bottom),
        reason: 'stats sit below the whole header block',
      );
    });
  });

  group('PostGameStatsBreakdown — large text (DESIGN_SYSTEM §13)', () {
    final fixtures = <String, GameStats Function()>{
      'X01': () => _statsForX01Named('Alexandra', 'Bartholomew'),
      'Cricket': _statsForCricketNamed,
    };
    for (final entry in fixtures.entries) {
      for (final locale in const [Locale('en'), Locale('de')]) {
        for (final scale in const [1.0, 1.4, 2.0]) {
          testWidgets('${entry.key} breakdown never overflows or breaks a word '
              '(${locale.languageCode}, ${scale}x, 412 px)', (tester) async {
            await _pumpScaled(
              tester,
              gameStats: entry.value(),
              locale: locale,
              scale: scale,
            );
            expect(tester.takeException(), isNull);
            _expectTextIntact(tester, find.byType(PostGameStatsBreakdown));
          });
        }
      }
    }

    testWidgets('keeps the column table when it fits', (tester) async {
      await _pumpScaled(
        tester,
        gameStats: _statsForX01Named('Alexandra', 'Bartholomew'),
        width: 900,
      );
      _expectTextIntact(tester, find.byType(PostGameStatsBreakdown));
      // The table's CATEGORY header and one value cell per player and row.
      expect(find.text('CATEGORY'), findsOneWidget);
      expect(find.byType(Table), findsOneWidget);
    });

    testWidgets('stacks one block per category when the columns cannot fit',
        (tester) async {
      await _pumpScaled(
        tester,
        gameStats: _statsForX01Named('Alexandra', 'Bartholomew'),
        scale: 2.0,
      );
      final breakdown = find.byType(PostGameStatsBreakdown);
      expect(
        find.descendant(of: breakdown, matching: find.byType(Table)),
        findsNothing,
      );
      expect(find.text('CATEGORY'), findsNothing);
      // Each category block names both players next to their values.
      final rowCount = tester
          .widget<PostGameStatsBreakdown>(breakdown)
          .rows
          .length;
      expect(
        find.descendant(of: breakdown, matching: find.text('Alexandra')),
        findsNWidgets(rowCount),
      );
      final label = tester.getRect(
        find.descendant(of: breakdown, matching: find.text('AVG PPR')),
      );
      final value = tester.getRect(
        find.descendant(of: breakdown, matching: find.text('75.5')),
      );
      expect(value.top, greaterThanOrEqualTo(label.bottom));
    });

    testWidgets('the DARTLODGE wordmark stays on one line at 2.0x',
        (tester) async {
      await _pumpScaled(
        tester,
        scale: 2.0,
        width: 200,
        child: const AppHeader(trailing: Icon(Icons.close, size: 48)),
      );
      expect(tester.takeException(), isNull);
      _expectTextIntact(tester, find.byType(AppHeader));
    });
  });
}

GameStats _statsForCricketNamed() {
  final base = _statsForCricket();
  final winner = base.byCompetitor[0];
  return base.copyWith(
    byCompetitor: [
      winner.copyWith(competitorName: 'Alexandra'),
      winner.copyWith(
        competitorId: 'c2',
        competitorName: 'Bartholomew',
        marksPerRound: 1.8,
        legsWon: 0,
      ),
    ],
  );
}

GameStats _statsForX01Named(String winner, String loser) {
  final base = _statsForX01();
  return base.copyWith(
    byCompetitor: [
      base.byCompetitor[0].copyWith(competitorName: winner),
      base.byCompetitor[1].copyWith(competitorName: loser),
    ],
  );
}

Future<void> _pumpScaled(
  WidgetTester tester, {
  GameStats? gameStats,
  Widget? child,
  Locale locale = const Locale('en'),
  double scale = 1.0,
  double width = 412,
}) async {
  tester.view.physicalSize = Size(width, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: c!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child ?? GameSummarySectionWidget(gameStats: gameStats!),
        ),
      ),
    ),
  );
}

/// Every text in the hero card stays inside the card, and is laid out at
/// least as wide as its widest word, so no word breaks mid-word. Texts
/// without a space (the pill, numerals, single-word names) therefore stay
/// on one line, unclipped.
void _expectHeroTextIntact(WidgetTester tester) =>
    _expectTextIntact(tester, find.byType(PostGameHeroCard));

/// Every non-icon text under [containerFinder] is painted inside it and laid
/// out at least as wide as its widest word (no mid-word break, no ellipsis).
/// Scaled-down text (FittedBox) is checked at its painted size.
void _expectTextIntact(WidgetTester tester, Finder containerFinder) {
  final cardFinder = containerFinder;
  final cardRect = tester.getRect(cardFinder);
  // Icons render as RichText too; the decorative background trophy is
  // positioned past the card edge on purpose and clipped, so skip icons.
  final icons = tester
      .renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.descendant(of: cardFinder, matching: find.byType(Icon)),
          matching: find.byType(RichText),
        ),
      )
      .toSet();
  final paragraphs = tester
      .renderObjectList<RenderParagraph>(
        find.descendant(of: cardFinder, matching: find.byType(RichText)),
      )
      .where((p) => !icons.contains(p))
      .toList();
  expect(paragraphs, isNotEmpty);
  for (final p in paragraphs) {
    final text = p.text.toPlainText();
    var widestWord = 0.0;
    for (final word in text.split(' ').where((w) => w.isNotEmpty)) {
      final tp = TextPainter(
        text: TextSpan(text: word, style: p.text.style),
        textScaler: p.textScaler,
        textDirection: TextDirection.ltr,
      )..layout();
      if (tp.width > widestWord) widestWord = tp.width;
      tp.dispose();
    }
    expect(
      p.size.width,
      greaterThanOrEqualTo(widestWord - 0.5),
      reason:
          '"$text" is squeezed below its widest word '
          '(${p.size.width} < $widestWord)',
    );
    final rect = MatrixUtils.transformRect(
      p.getTransformTo(null),
      Offset.zero & p.size,
    );
    expect(
      rect.left,
      greaterThanOrEqualTo(cardRect.left - 0.5),
      reason: '"$text" starts outside the card',
    );
    expect(
      rect.right,
      lessThanOrEqualTo(cardRect.right + 0.5),
      reason: '"$text" overflows the card ($rect vs $cardRect)',
    );
  }
}

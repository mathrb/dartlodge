import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/history/domain/game_scoreboard.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_scoreboard_provider.dart';
import 'package:dart_lodge/features/history/presentation/widgets/game_summary_card_widget.dart';
import 'package:dart_lodge/features/history/presentation/widgets/match_result_header_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

Widget _wrap(
  Widget child, {
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  GameScoreboard? scoreboard,
}) =>
    ProviderScope(
      overrides: [
        gameScoreboardProvider.overrideWith((ref, args) async => scoreboard),
      ],
      child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(8),
              children: [child],
            ),
          ),
        ),
      ),
      ),
    );

Game _game(GameType type, GameConfig config, {String? winner}) => Game(
      gameId: 'g1',
      gameType: type,
      config: config,
      startTime: DateTime(2026, 3, 1, 20),
      endTime: DateTime(2026, 3, 1, 21),
      winnerCompetitorId: winner,
      isComplete: true,
    );

Competitor _competitor(String id, String name) => Competitor(
      competitorId: id,
      gameId: 'g1',
      type: CompetitorType.solo,
      name: name,
      players: [CompetitorPlayer(playerId: 'p-$id', rotationPosition: 0)],
    );

void main() {
  group('Around the Clock variant label', () {
    for (final (variant, expected) in const [
      ('standard', 'standard'),
      ('reverse', 'reverse'),
      ('doublesOnly', 'Doubles only'),
    ]) {
      testWidgets('$variant is shown as "$expected"', (tester) async {
        await tester.pumpWidget(_wrap(GameSummaryCardWidget(
          game: _game(
            GameType.aroundTheClock,
            GameConfig.aroundTheClock(variant: variant),
          ),
          competitors: [_competitor('c1', 'Sam')],
          onTap: () {},
        )));

        expect(find.text('Around the Clock $expected', findRichText: true), findsOneWidget);
        expect(find.textContaining('doublesOnly', findRichText: true),
            findsNothing);
      });
    }
  });

  for (final locale in const [Locale('de'), Locale('fr')]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets(
          'long names and the ATC header fit the card '
          '(${locale.languageCode} ${scale}x)', (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const longName = 'Bartholomew Featherstonehaugh';
        await tester.pumpWidget(_wrap(
          GameSummaryCardWidget(
            game: _game(
              GameType.aroundTheClock,
              const GameConfig.aroundTheClock(variant: 'doublesOnly'),
              winner: 'c1',
            ),
            competitors: [
              _competitor('c1', longName),
              _competitor('c2', 'Maximilian Hoffmann-Schwarzenberg'),
            ],
            onTap: () {},
          ),
          locale: locale,
          textScale: scale,
        ));
        await tester.pumpAndSettle();

        // A RenderFlex overflow is reported as a test exception.
        expect(tester.takeException(), isNull);

        // The name and the date stay inside the card.
        final card = tester.getRect(find.byType(Card));
        final name = tester.getRect(find.text(longName));
        expect(name.right, lessThanOrEqualTo(card.right));
        final date = tester.getRect(find.textContaining('2026'));
        expect(date.right, lessThanOrEqualTo(card.right));
      });
    }
  }

  group('score', () {
    const x01 = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
    );

    Future<void> pump(
      WidgetTester tester, {
      required Map<String, int> scores,
      required List<String> names,
      bool isLegs = true,
      String? winner,
    }) async {
      await tester.pumpWidget(_wrap(
        GameSummaryCardWidget(
          game: _game(isLegs ? GameType.x01 : GameType.countUp,
              isLegs ? x01 : const GameConfig.countUp(),
              winner: winner),
          competitors: [
            for (final (i, name) in names.indexed) _competitor('c$i', name),
          ],
          onTap: () {},
        ),
        scoreboard: GameScoreboard(scores: scores, isLegs: isLegs),
      ));
      await tester.pumpAndSettle();
    }

    double top(WidgetTester tester, String text) =>
        tester.getRect(find.text(text)).top;

    testWidgets('two players: the legs of the winner come first',
        (tester) async {
      await pump(tester,
          names: ['Ann', 'Bob'], scores: {'c0': 1, 'c1': 2}, winner: 'c1');

      expect(find.text('2 – 1'), findsOneWidget);
      expect(top(tester, 'Bob'), lessThan(top(tester, 'Ann')));
      expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
    });

    testWidgets('more players: one figure per line, best first',
        (tester) async {
      await pump(tester,
          names: ['Ann', 'Bob', 'Cid'],
          scores: {'c0': 0, 'c1': 1, 'c2': 2},
          winner: 'c2');

      expect(top(tester, 'Cid'), lessThan(top(tester, 'Bob')));
      expect(top(tester, 'Bob'), lessThan(top(tester, 'Ann')));
      for (final score in ['2', '1', '0']) {
        expect(find.text(score), findsOneWidget);
      }
    });

    testWidgets('points have one figure per line, and a tie has no trophy',
        (tester) async {
      await pump(tester,
          names: ['Ann', 'Bob'], scores: {'c0': 412, 'c1': 412}, isLegs: false);

      expect(find.text('412'), findsNWidgets(2));
      expect(find.byIcon(Icons.emoji_events_outlined), findsNothing);
    });

    testWidgets('a game played alone does not show its legs', (tester) async {
      await pump(tester, names: ['Ann'], scores: {'c0': 1}, winner: 'c0');

      expect(find.text('Ann'), findsOneWidget);
      expect(find.text('1'), findsNothing);
    });
  });

  group('time and result', () {
    Future<void> pump(
      WidgetTester tester,
      GameType type,
      GameConfig config,
      GameScoreboard scoreboard, {
      List<String> names = const ['Ann'],
      String? winner,
    }) async {
      await tester.pumpWidget(
        _wrap(
          GameSummaryCardWidget(
            game: _game(type, config, winner: winner),
            competitors: [
              for (final (i, name) in names.indexed) _competitor('c$i', name),
            ],
            onTap: () {},
          ),
          scoreboard: scoreboard,
        ),
      );
      await tester.pumpAndSettle();
    }

    const x01 = GameConfig.x01(
      startingScore: 501,
      inStrategy: 'straight',
      outStrategy: 'double',
    );

    testWidgets('the caption holds the time', (tester) async {
      await pump(
        tester,
        GameType.x01,
        x01,
        const GameScoreboard(scores: {'c0': 1}, isLegs: true),
        winner: 'c0',
      );
      expect(find.text('Mar 1, 2026, 21:00'), findsOneWidget);
    });

    testWidgets('a game ended early says so, without a trophy', (tester) async {
      await pump(
        tester,
        GameType.x01,
        x01,
        const GameScoreboard(
          scores: {'c0': 1, 'c1': 0},
          isLegs: true,
          endedEarly: true,
        ),
        names: ['Ann', 'Bob'],
      );
      expect(find.text('Ended early'), findsOneWidget);
      expect(find.text('1 – 0'), findsOneWidget);
      expect(find.byIcon(Icons.emoji_events_outlined), findsNothing);
    });

    testWidgets('a Count-Up tie says so', (tester) async {
      await pump(
        tester,
        GameType.countUp,
        const GameConfig.countUp(),
        const GameScoreboard(scores: {'c0': 412, 'c1': 412}, isLegs: false),
        names: ['Ann', 'Bob'],
      );
      expect(find.text('Tie'), findsOneWidget);
    });

    testWidgets('a won game has no badge', (tester) async {
      await pump(
        tester,
        GameType.countUp,
        const GameConfig.countUp(),
        const GameScoreboard(scores: {'c0': 412, 'c1': 300}, isLegs: false),
        names: ['Ann', 'Bob'],
        winner: 'c0',
      );
      expect(find.byType(ResultStateBadge), findsNothing);
    });

    testWidgets('a scored drill shows its points, even negative',
        (tester) async {
      await pump(
        tester,
        GameType.bobs27,
        const GameConfig.bobs27(),
        const GameScoreboard(scores: {}, isLegs: false, soloScore: -5),
      );
      expect(find.text('−5'), findsOneWidget);
    });

    testWidgets('Checkout Practice shows its checkouts', (tester) async {
      await pump(
        tester,
        GameType.checkoutPractice,
        const GameConfig.checkoutPractice(),
        const GameScoreboard(scores: {}, isLegs: false, checkouts: 3),
      );
      expect(find.text('3 checkouts'), findsOneWidget);
    });
  });
}

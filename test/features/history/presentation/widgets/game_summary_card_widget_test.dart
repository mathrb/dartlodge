import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/history/presentation/widgets/game_summary_card_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

Widget _wrap(
  Widget child, {
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) =>
    MaterialApp(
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
      ('doublesOnly', 'doubles only'),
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

        expect(find.text(expected), findsOneWidget);
        expect(find.text('doublesOnly'), findsNothing);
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
}

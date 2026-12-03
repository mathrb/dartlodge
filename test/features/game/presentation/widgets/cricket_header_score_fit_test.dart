// The Cricket table header must never clip a player's score: with 3 players
// on a 412 dp phone, "120" painted as a cut-off "1" because the numeral was
// a fixed scoreMedium with no fit. The header now picks one ladder token for
// every column so the widest score fits; past the scoreChip floor the cells
// drop their padding (the columns cannot wrap, and numerals never scale).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/cricket_unified_table_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

const _names = ['Ana', 'Ben', 'Cy', 'Dee', 'Eli', 'Fay'];

GameState _state(List<int> scores, {int active = 0}) => GameState(
  gameId: 'g1',
  gameType: GameType.cricket,
  competitors: [
    for (var i = 0; i < scores.length; i++)
      CompetitorState(
        competitorId: 'c$i',
        name: _names[i],
        playerIds: ['p$i'],
        score: scores[i],
        startingScore: 0,
      ),
  ],
  currentTurnIndex: active,
  dartsThrownInTurn: 0,
  isComplete: false,
  cricketTargets: const [15, 16, 17, 18, 19, 20],
  cricketTargetMode: 'fixed',
  cricketScoring: 'standard',
);

Future<void> _pump(WidgetTester tester, GameState state, double width) async {
  tester.view.physicalSize = Size(width, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: CricketUnifiedTableWidget(
          gameState: state,
          onSegmentTapped: (_) {},
          onMiss: () {},
        ),
      ),
    ),
  );
  await tester.pump();
}

Finder _scoreText(int score) => find.descendant(
  of: find.byType(CricketUnifiedTableWidget),
  matching: find.text('$score'),
);

/// Player [i]'s score must be painted whole, at its token's size, inside
/// that player's column.
void _expectInsideColumn(
  WidgetTester tester,
  int score,
  int occurrence,
  int i,
  int players,
  double width,
) {
  final finder = find
      .descendant(
        of: _scoreText(score).at(occurrence),
        matching: find.byType(RichText),
      )
      .first;
  // A numeral wider than its own box is the silent clip from the bug.
  final p = tester.renderObject<RenderParagraph>(finder);
  expect(
    p.getMaxIntrinsicWidth(double.infinity),
    lessThanOrEqualTo(p.size.width + 0.01),
    reason: 'player $i ($score) is clipped inside its box',
  );
  final rect = tester.getRect(finder);
  // Numerals never scale (docs/rules/ui-design.md): painted at full size.
  expect(
    rect.width,
    closeTo(p.size.width, 0.01),
    reason: 'player $i ($score) is scaled',
  );
  final column = width / (players + 1);
  final left = column * i;
  final right = column * (i + 1);
  expect(
    rect.left,
    greaterThanOrEqualTo(left - 0.01),
    reason: 'player $i ($score) starts at ${rect.left}, column at $left',
  );
  expect(
    rect.right,
    lessThanOrEqualTo(right + 0.01),
    reason: 'player $i ($score) ends at ${rect.right}, column at $right',
  );
}

RenderParagraph _paragraph(WidgetTester tester, int score) =>
    tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: _scoreText(score).first,
            matching: find.byType(RichText),
          )
          .first,
    );

double _fontSize(RenderParagraph p) => (p.text as TextSpan).style!.fontSize!;

void main() {
  setUpAll(() async {
    // Measure with the real Space Grotesk instead of the test font, so the
    // tokens chosen here are the ones a phone gets.
    GoogleFonts.config.allowRuntimeFetching = false;
    final family = AppTextStyles.scoreMedium.fontFamily!;
    final bytes = File('assets/fonts/google_fonts/SpaceGrotesk-Bold.ttf')
        .readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  testWidgets('3 players at 412 dp: the active 120 is not clipped', (
    tester,
  ) async {
    await _pump(tester, _state([120, 0, 0]), 412);
    _expectInsideColumn(tester, 120, 0, 0, 3, 412);
    // The ladder step-down suffices here: no scale-down below the token.
    final p = _paragraph(tester, 120);
    expect(
      p.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(p.size.width + 0.01),
    );
    expect(_fontSize(p), lessThan(AppTextStyles.scoreMedium.fontSize!));
  });

  testWidgets('2 players at 412 dp keep scoreMedium', (tester) async {
    await _pump(tester, _state([120, 444]), 412);
    expect(
      _fontSize(_paragraph(tester, 120)),
      AppTextStyles.scoreMedium.fontSize,
    );
  });

  testWidgets('every column shares one size', (tester) async {
    await _pump(tester, _state([7, 120, 444]), 412);
    final sizes = {
      for (final s in [7, 120, 444]) _fontSize(_paragraph(tester, s)),
    };
    expect(sizes, hasLength(1));
  });

  for (final width in [412.0, 360.0]) {
    for (var players = 1; players <= 6; players++) {
      for (final active in {0, players - 1}) {
        testWidgets(
          '$players players at $width dp, active $active: no score is clipped',
          (tester) async {
            // 444 is about as wide as a Cricket score gets; 120 is the
            // reported case.
            final scores = [
              for (var i = 0; i < players; i++) i.isEven ? 444 : 120,
            ];
            await _pump(tester, _state(scores, active: active), width);
            final seen = <int, int>{};
            for (var i = 0; i < players; i++) {
              final occurrence = seen[scores[i]] ?? 0;
              seen[scores[i]] = occurrence + 1;
              _expectInsideColumn(
                tester,
                scores[i],
                occurrence,
                i,
                players,
                width,
              );
            }
          },
        );
      }
    }
  }
}

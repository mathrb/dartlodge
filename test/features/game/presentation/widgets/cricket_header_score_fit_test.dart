// The Cricket table header must never clip a player's score: with 3 players
// on a 412 dp phone, "120" painted as a cut-off "1" because the numeral was
// a fixed size with no fit. The header picks one size for every column so that
// the widest score fits; numerals never scale.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/chalk.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/cricket_mark_painter.dart';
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

Future<void> _pump(
  WidgetTester tester,
  GameState state,
  double width, {
  ThemeData? theme,
}) async {
  tester.view.physicalSize = Size(width, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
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

/// Left and right edges of player [i]'s column, read from the marks below the
/// header: they are centred in it, and columns touch each other.
(double, double) _column(WidgetTester tester, int i, int players) {
  final marks = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is CricketMarkPainter,
  );
  final center = tester.getCenter(marks.at(i)).dx;
  final width = players == 1
      ? (center - 16) * 2
      : tester.getCenter(marks.at(1)).dx - tester.getCenter(marks.at(0)).dx;
  return (center - width / 2, center + width / 2);
}

/// Player [i]'s score must be painted whole, at its token's size, inside
/// that player's column.
void _expectInsideColumn(
  WidgetTester tester,
  int score,
  int occurrence,
  int i,
  int players,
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
  // Numerals never scale (.claude/rules/ui-design.md): painted at full size.
  expect(
    rect.width,
    closeTo(p.size.width, 0.01),
    reason: 'player $i ($score) is scaled',
  );
  final (left, right) = _column(tester, i, players);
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
  for (final width in [360.0, 412.0]) {
    for (var players = 2; players <= 6; players++) {
      testWidgets(
        'dark theme: the chalk frame clears the scores, $players players at '
        '$width dp',
        (tester) async {
          final scores = [for (var i = 0; i < players; i++) 188 + i];
          await _pump(
            tester,
            _state(scores, active: 1),
            width,
            theme: AppTheme.dark(),
          );
          expect(tester.takeException(), isNull);

          final frame = find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).border is ChalkBorder &&
                (w.decoration as BoxDecoration).border!.top.color ==
                    AppTheme.dark().colorScheme.primary,
          );
          final box = tester.getRect(frame);
          final side = players >= 5 ? 1.7 : 2.5;
          final left = box.left + side / 2;
          final right = box.right - side / 2;
          // Half of the drawn line on each side of its axis.
          final half = (side + 0.5) / 2;

          double lineWidth(Finder text) {
            final p = tester.renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            );
            return p.getMaxIntrinsicWidth(double.infinity);
          }

          for (var i = 0; i < players; i++) {
            final text = _scoreText(188 + i);
            final center = tester.getCenter(text).dx;
            final reach = lineWidth(text) / 2;
            if (i == 1) {
              expect(center - reach, greaterThanOrEqualTo(left + half));
              expect(center + reach, lessThanOrEqualTo(right - half));
            } else if (i == 0) {
              expect(center + reach, lessThanOrEqualTo(left - half));
            } else if (i == 2) {
              expect(center - reach, greaterThanOrEqualTo(right + half));
            }
          }
        },
      );
    }
  }

  for (final (score, size) in [
    (120, 40),
    (1444, 28),
  ]) {
    testWidgets('3 players at 412 dp: the active $score is not clipped', (
      tester,
    ) async {
      await _pump(tester, _state([score, 0, 0]), 412);
      _expectInsideColumn(tester, score, 0, 0, 3);
      // The ladder token suffices here: no scale-down below it.
      final p = _paragraph(tester, score);
      expect(
        p.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(p.size.width + 0.01),
      );
      expect(_fontSize(p), size);
    });
  }

  testWidgets('2 players at 412 dp get the largest size', (tester) async {
    await _pump(tester, _state([120, 444]), 412);
    expect(
      _fontSize(_paragraph(tester, 120)),
      50,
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
              );
            }
          },
        );
      }
    }
  }
}

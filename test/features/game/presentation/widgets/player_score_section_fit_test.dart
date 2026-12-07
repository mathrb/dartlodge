// The player cards' remaining scores must never be clipped: with 4 players
// on a 412 dp phone the active "467" used to paint as "46", and 6 players
// on a 360 dp phone showed "4" for 481. Each card now takes the largest
// score token that fits its width, and the row wraps when even the
// smallest token does not fit.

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
import 'package:dart_lodge/features/game/presentation/widgets/player_score_section_widget.dart';

const _names = ['Alice', 'Bob', 'Charlotte', 'Dmitri', 'Eve', 'Farid'];
const _scores = [467, 501, 501, 501, 481, 501];

GameState _state(int players, {int active = 0, int startingScore = 501}) =>
    GameState(
      gameId: 'g1',
      gameType: GameType.x01,
      competitors: [
        for (var i = 0; i < players; i++)
          CompetitorState(
            competitorId: 'c$i',
            name: _names[i],
            playerIds: ['p$i'],
            score: _scores[i],
            startingScore: startingScore,
          ),
      ],
      currentTurnIndex: active,
      dartsThrownInTurn: 0,
      isComplete: false,
    );

Future<void> _pump(
  WidgetTester tester,
  GameState state,
  double width, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final controller = AnimationController(
    vsync: const TestVSync(),
    duration: const Duration(milliseconds: 200),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: PlayerScoreSectionWidget(
          gameState: state,
          bustFlashAnim: controller,
        ),
      ),
    ),
  );
  await tester.pump();
}

RenderParagraph _scoreParagraph(WidgetTester tester, int competitor) {
  final section = find.byType(PlayerScoreSectionWidget);
  final finder = find.descendant(
    of: section,
    matching: find.text('${_scores[competitor]}'),
  );
  // Several cards can show 501: pick the one in this competitor's card by
  // order (cards are laid out in seat order).
  final index =
      [
        for (var i = 0; i <= competitor; i++)
          if (_scores[i] == _scores[competitor]) i,
      ].length -
      1;
  return tester.renderObject<RenderParagraph>(
    find.descendant(of: finder.at(index), matching: find.byType(RichText)),
  );
}

void _expectNotClipped(RenderParagraph p, String label) {
  // The paragraph's box is bounded by the card; a numeral wider than its
  // box is the silent clip from the bug.
  final needed = p.getMaxIntrinsicWidth(double.infinity);
  expect(
    needed,
    lessThanOrEqualTo(p.size.width + 0.01),
    reason: '$label needs $needed px, box is ${p.size.width} px',
  );
}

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

  for (final width in [412.0, 360.0]) {
    for (var players = 1; players <= 6; players++) {
      testWidgets('$players players at $width dp: no remaining is clipped', (
        tester,
      ) async {
        await _pump(tester, _state(players), width);
        for (var i = 0; i < players; i++) {
          _expectNotClipped(
            _scoreParagraph(tester, i),
            '${_names[i]} (${_scores[i]})',
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  // "4" is Space Grotesk's widest digit, so a 444 is the tightest 3-digit
  // case: a token picked within the card border's 2 px of the limit clips
  // it. Scan phone widths for every player count.
  testWidgets('444 for every player fits at every width from 300 to 480 dp', (
    tester,
  ) async {
    for (var players = 1; players <= 6; players++) {
      final state = _state(players).copyWith(
        competitors: [
          for (final c in _state(players).competitors) c.copyWith(score: 444),
        ],
      );
      for (var width = 300.0; width <= 480; width += 1) {
        await _pump(tester, state, width);
        final paragraphs = tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.text('444'),
            matching: find.byType(RichText),
          ),
        );
        expect(paragraphs, hasLength(players));
        for (final p in paragraphs) {
          _expectNotClipped(p, '$players players at $width dp (444)');
        }
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('1 and 2 players keep the design tokens at 360 dp', (
    tester,
  ) async {
    await _pump(tester, _state(1), 360);
    expect(
      _fontSize(_scoreParagraph(tester, 0)),
      AppTextStyles.scoreActive.fontSize,
    );

    await _pump(tester, _state(2), 360);
    expect(
      _fontSize(_scoreParagraph(tester, 0)),
      AppTextStyles.scoreLarge.fontSize,
    );
    expect(
      _fontSize(_scoreParagraph(tester, 1)),
      AppTextStyles.scoreMedium.fontSize,
    );
  });

  testWidgets('4 players at 412 dp: active steps down to scoreSmall, '
      'cards stay on one row', (tester) async {
    await _pump(tester, _state(4), 412);
    final sizes = [
      for (var i = 0; i < 4; i++) _fontSize(_scoreParagraph(tester, i)),
    ];
    expect(sizes, everyElement(AppTextStyles.scoreSmall.fontSize));
    final tops = {
      for (var i = 0; i < 4; i++)
        tester.getTopLeft(find.text(_names[i].toUpperCase())).dy,
    };
    expect(tops, hasLength(1));
  });

  testWidgets('6 players at 360 dp wrap onto two rows of three', (
    tester,
  ) async {
    await _pump(tester, _state(6, active: 4), 360);
    double top(int i) =>
        tester.getTopLeft(find.text(_names[i].toUpperCase())).dy;
    expect(top(0), top(2));
    expect(top(3), top(5));
    expect(top(3), greaterThan(top(0)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 4-digit starting score sizes the cards for 4 digits', (
    tester,
  ) async {
    await _pump(tester, _state(3), 412);
    expect(
      _fontSize(_scoreParagraph(tester, 0)),
      AppTextStyles.scoreMedium.fontSize,
    );

    // Same 3-digit remainings, but 1001 can show 4 digits: the active card
    // is sized for them from the first dart, not when the score changes.
    await _pump(tester, _state(3, startingScore: 1001), 412);
    expect(
      _fontSize(_scoreParagraph(tester, 0)),
      AppTextStyles.scoreSmall.fontSize,
    );
    expect(tester.takeException(), isNull);
  });

  // SET allows starts up to 1501: an untouched 1501 must fit every card at
  // the largest text size with 2 and 4 players.
  for (final players in [2, 4]) {
    testWidgets('a 1501 start fits $players cards at 2.0x on 412 dp', (
      tester,
    ) async {
      final base = _state(players, startingScore: 1501);
      final state = base.copyWith(
        competitors: [
          for (final c in base.competitors) c.copyWith(score: 1501),
        ],
      );
      await _pump(tester, state, 412, textScale: 2.0);
      final paragraphs = find.descendant(
        of: find.descendant(
          of: find.byType(PlayerScoreSectionWidget),
          matching: find.text('1501'),
        ),
        matching: find.byType(RichText),
      );
      expect(paragraphs, findsNWidgets(players));
      for (var i = 0; i < players; i++) {
        _expectNotClipped(
          tester.renderObject<RenderParagraph>(paragraphs.at(i)),
          '${_names[i]} (1501)',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
}

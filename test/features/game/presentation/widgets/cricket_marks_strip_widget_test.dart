// #444 — the camera-first Cricket layout replaces the full marks table with the
// camera, so this strip keeps every player's marks + score visible. Since #479
// it is the at-distance version: marks are painted glyphs (CricketMarkPainter),
// so tests find cells via their Semantics labels, not text glyphs.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/chalk_bar_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/camera_first_density.dart';
import 'package:dart_lodge/features/game/presentation/widgets/cricket_mark_painter.dart';
import 'package:dart_lodge/features/game/presentation/widgets/cricket_marks_strip_widget.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light(),
    home: Scaffold(body: child),
  );
}

const _targets = [20, 19, 18, 17, 16, 15, 25];

/// The strip's mark painters, keyed by what they render.
Iterable<CricketMarkPainter> _markPainters(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((p) => p.painter)
    .whereType<CricketMarkPainter>();

void main() {
  testWidgets('renders target headers including Bull as "B"', (tester) async {
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [
        (name: 'Alice', marks: [0, 0, 0, 0, 0, 0, 0], score: 0, isActive: true, mpr: '0', legs: null),
      ],
    )));

    expect(find.text('20'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('B'), findsOneWidget); // Bull column header
  });

  testWidgets('maps mark counts to semantics (1 mark / 2 marks / closed)',
      (tester) async {
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [
        (
          name: 'Alice',
          marks: [1, 2, 3, 0, 0, 0, 0],
          score: 41,
          isActive: true,
          mpr: '0',
          legs: null,
        ),
      ],
    )));

    expect(find.bySemanticsLabel('1 mark'), findsOneWidget);
    expect(find.bySemanticsLabel('2 marks'), findsOneWidget);
    expect(find.bySemanticsLabel('closed'), findsOneWidget);
    expect(find.bySemanticsLabel('no marks'), findsNWidgets(4));
  });

  testWidgets('one glyph is painted per target',
      (tester) async {
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [
        (name: 'Alice', marks: [3, 1, 0, 0, 0, 0, 0], score: 0, isActive: true, mpr: '0', legs: null),
      ],
    )));

    final painters = _markPainters(tester).toList();
    expect(painters, hasLength(7)); // one glyph per target
  });

  testWidgets(
      'dead target (closed by all players) strikes its header and greys marks',
      (tester) async {
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [
        // 20 closed by BOTH (dead); 19 closed by Alice only (live closed).
        (name: 'Alice', marks: [3, 3, 0, 0, 0, 0, 0], score: 0, isActive: true, mpr: '0', legs: null),
        (name: 'Bob', marks: [3, 0, 0, 0, 0, 0, 0], score: 0, isActive: false, mpr: '0', legs: null),
      ],
    )));

    // The 20 column is dead → struck-through header.
    final dead = tester.widget<Text>(find.text('20'));
    expect(dead.style?.decoration, TextDecoration.lineThrough);
    // 19 is closed by Alice only → still in play, no strike.
    final alive = tester.widget<Text>(find.text('19'));
    expect(alive.style?.decoration, isNull);

    // Three closed glyphs: two dead (20 column) + one live (Alice's 19).
    // Alice's row is the active one, so her faint colour is not Bob's; her
    // live closed mark differs from both.
    final closed = _markPainters(tester).where((p) => p.marks >= 3).toList();
    expect(closed, hasLength(3));
    final colours = closed.map((p) => p.color).toSet();
    expect(colours, {
      AppColors.activeRowFaint,
      AppColors.outline,
      AppColors.onPrimary,
    });
  });

  testWidgets('dark theme: a chalk bar crosses out a dead target, not its header',
      (tester) async {
    await tester.pumpWidget(_wrap(
      const CricketMarksStripWidget(
        targets: _targets,
        rows: [
          (name: 'Alice', marks: [3, 3, 0, 0, 0, 0, 0], score: 0, isActive: true, mpr: '0', legs: null),
          (name: 'Bob', marks: [3, 0, 0, 0, 0, 0, 0], score: 0, isActive: false, mpr: '0', legs: null),
        ],
      ),
      theme: AppTheme.dark(),
    ));

    final header = tester.widget<Text>(find.text('20')).style!;
    expect(header.decoration, isNull);
    expect(header.color, AppColorsDark.closed);

    final bars = tester
        .widgetList<ChalkBarWidget>(find.byType(ChalkBarWidget))
        .map((b) => b.visible);
    expect(bars, [true, for (final _ in _targets.skip(1)) false]);
    // The frame of the active row takes no room: names and marks stay aligned.
    expect(
      tester.getTopLeft(find.text('Alice')).dx,
      tester.getTopLeft(find.text('Bob')).dx,
    );
    expect(
      tester.getCenter(find.bySemanticsLabel('closed').at(0)).dx,
      tester.getCenter(find.text('20')).dx,
    );
    // Below the header, down to the last row.
    final bar = tester.getRect(find.byType(ChalkBarWidget).first);
    expect(bar.top, greaterThanOrEqualTo(tester.getRect(find.text('20')).bottom));
    expect(bar.bottom, greaterThan(tester.getRect(find.text('Bob')).bottom));
  });

  testWidgets('renders each player name and score', (tester) async {
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [
        (name: 'Alice', marks: [0, 0, 0, 0, 0, 0, 0], score: 41, isActive: true, mpr: '0', legs: null),
        (name: 'Bob', marks: [0, 0, 0, 0, 0, 0, 0], score: 88, isActive: false, mpr: '0', legs: null),
      ],
    )));

    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('41'), findsOneWidget);
    expect(find.text('88'), findsOneWidget);
  });

  testWidgets('rows compress beyond 2 players', (tester) async {
    const row = (
      name: 'P',
      marks: [0, 0, 0, 0, 0, 0, 0],
      score: 0,
      isActive: false,
      mpr: '0',
      legs: null,
    );
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [row, row],
    )));
    final tall =
        tester.getSize(find.bySemanticsLabel('no marks').first).height;

    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [row, row, row],
    )));
    final short =
        tester.getSize(find.bySemanticsLabel('no marks').first).height;

    expect(tall, greaterThan(short));
  });

  testWidgets('showScore:false hides the score column', (tester) async {
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      showScore: false,
      rows: [
        (name: 'Alice', marks: [0, 0, 0, 0, 0, 0, 0], score: 41, isActive: true, mpr: '0', legs: null),
      ],
    )));

    expect(find.text('41'), findsNothing);
  });

  testWidgets('renders nothing when there are no rows', (tester) async {
    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [],
    )));

    expect(find.byType(Text), findsNothing);
  });

  testWidgets('fits a narrow 360 dp screen without horizontal scroll',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const CricketMarksStripWidget(
      targets: _targets,
      rows: [
        (name: 'Annabelle', marks: [3, 2, 1, 0, 0, 0, 0], score: 120, isActive: true, mpr: '0', legs: null),
        (name: 'Bob', marks: [1, 0, 0, 0, 0, 0, 0], score: 85, isActive: false, mpr: '0', legs: null),
      ],
    )));

    // Flex-derived columns: no SingleChildScrollView, no overflow errors.
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scores are painted whole, at one size, beside full glyphs',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final width in [360.0, 412.0]) {
      tester.view.physicalSize = Size(width, 800);
      for (final scores in [
        [444, 0],
        [1444, 88],
        [444, 0, 120, 57],
        [1444, 0, 120, 57, 9, 444],
      ]) {
        await tester.pumpWidget(_wrap(CricketMarksStripWidget(
          targets: _targets,
          rows: [
            for (final s in scores)
              (
                name: 'P',
                marks: const [3, 0, 0, 0, 0, 0, 0],
                score: s,
                isActive: false,
                mpr: '0',
                legs: null,
              ),
          ],
        )));
        final reason = '$scores at $width';
        final widest = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text('${scores.first}'),
            matching: find.byType(RichText),
          ),
        );
        expect(widest.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(widest.size.width + 0.01),
            reason: reason);
        expect(
          {
            for (final s in scores)
              tester.widget<Text>(find.text('$s')).style!.fontSize
          },
          hasLength(1),
          reason: reason,
        );
        expect(tester.getSize(find.bySemanticsLabel('closed').first).width,
            greaterThanOrEqualTo(24),
            reason: reason);
        expect(tester.takeException(), isNull, reason: reason);
      }
    }
  });

  testWidgets('compact: the legs take the place of the MPR', (tester) async {
    Widget strip(String? legs) => _wrap(CameraFirstDensity(
          compact: true,
          child: CricketMarksStripWidget(
            targets: _targets,
            rows: [
              (
                name: 'Alice',
                marks: const [0, 0, 0, 0, 0, 0, 0],
                score: 0,
                isActive: true,
                mpr: '2',
                legs: legs,
              ),
            ],
          ),
        ));
    await tester.pumpWidget(strip(null));
    expect(find.text('MPR 2'), findsOneWidget);
    await tester.pumpWidget(strip('Legs 1'));
    expect(find.text('Legs 1'), findsOneWidget);
    expect(find.text('MPR 2'), findsNothing);
  });
}

// #443 — the camera-first X01 layout shows the active player's score as the
// hero metric and the other players' remaining scores in this compact strip.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/presentation/widgets/camera_first_density.dart';
import 'package:dart_lodge/features/game/presentation/widgets/x01_other_players_strip_widget.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('renders each player name and remaining score',
      (tester) async {
    await tester.pumpWidget(_wrap(const X01OtherPlayersStripWidget(
      players: [
        (name: 'Bob', score: 280, ppr: '0', legs: null),
        (name: 'Carol', score: 412, ppr: '0', legs: null),
      ],
    )));

    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('280'), findsOneWidget);
    expect(find.text('Carol'), findsOneWidget);
    expect(find.text('412'), findsOneWidget);
  });

  testWidgets('renders nothing when the player list is empty', (tester) async {
    await tester.pumpWidget(_wrap(const X01OtherPlayersStripWidget(
      players: [],
    )));

    expect(find.byType(Text), findsNothing);
  });

  // #801: a second row of chips cost the never-scrolling board ~50dp, and with
  // three players that was what pushed the hero score off screen.
  testWidgets('three opponents share one row on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const X01OtherPlayersStripWidget(
      players: [
        (name: 'Charlie', score: 501, ppr: '58.4', legs: null),
        (name: 'Dorothy', score: 501, ppr: '58.4', legs: null),
        (name: 'Eleanor', score: 501, ppr: '58.4', legs: null),
      ],
    )));

    expect(tester.takeException(), isNull);
    final rows = {
      for (final name in ['Charlie', 'Dorothy', 'Eleanor'])
        tester.getRect(find.text(name)).center.dy,
    };
    expect(rows, hasLength(1));
    for (final name in ['Charlie', 'Dorothy', 'Eleanor']) {
      final r = tester.getRect(find.text(name));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
    }
  });

  testWidgets('five opponents share one row at 360 dp, in both sizes',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    const names = ['Bob', 'Charlotte', 'Dimitri', 'Nora', 'Maximilian'];

    for (final compact in [false, true]) {
      await tester.pumpWidget(_wrap(CameraFirstDensity(
        compact: compact,
        child: X01OtherPlayersStripWidget(players: [
          for (final name in names)
            (name: name, score: 444, ppr: '58.4', legs: null),
        ]),
      )));
      expect(tester.takeException(), isNull);
      expect({
        for (final name in names) tester.getRect(find.text(name)).top,
      }, hasLength(1));
      // No room for the PPR in so many chips.
      expect(find.textContaining('PPR'), findsNothing);
    }
  });

  testWidgets('up to three opponents keep their PPR (#696)', (tester) async {
    await tester.pumpWidget(_wrap(X01OtherPlayersStripWidget(players: [
      for (final name in ['Bob', 'Carol', 'Erin'])
        (name: name, score: 444, ppr: '58.4', legs: null),
    ])));
    expect(find.text('PPR 58.4'), findsNWidgets(3));
  });

  testWidgets('a long single opponent name gives way to the score',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const X01OtherPlayersStripWidget(players: [
      (
        name: 'Maximilian-Alexander von Hohenstein the Third',
        score: 501,
        ppr: '58.4',
        legs: 'Legs 1',
      ),
    ])));
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Legs 1')).right, lessThan(360));
    expect(find.text('501'), findsOneWidget);
  });

  testWidgets('1001 with five opponents stays on one row and does not move '
      'once the scores drop', (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    const names = ['Bob', 'Charlotte', 'Dimitri', 'Nora', 'Maximilian'];
    final sizes = <Size>{};
    for (final score in [1001, 444]) {
      await tester.pumpWidget(_wrap(X01OtherPlayersStripWidget(
        sampleValues: const [1001],
        players: [
          for (final name in names)
            (name: name, score: score, ppr: '58.4', legs: null),
        ],
      )));
      expect(tester.takeException(), isNull);
      expect({
        for (final name in names) tester.getRect(find.text(name)).top,
      }, hasLength(1));
      sizes.add(tester.getSize(find.byType(X01OtherPlayersStripWidget)));
    }
    expect(sizes, hasLength(1));
  });

  testWidgets('a single opponent fits at 2x text in a match', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final (size, compact) in [
      (const Size(360, 640), false),
      (const Size(360, 640), true),
      (const Size(320, 568), true),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_wrap(MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: const TextScaler.linear(2),
        ),
        child: CameraFirstDensity(
          compact: compact,
          child: const X01OtherPlayersStripWidget(players: [
            (name: 'Charlotte', score: 444, ppr: '158.4', legs: 'Leg vinti 1'),
          ]),
        ),
      )));
      expect(tester.takeException(), isNull, reason: '$size $compact');
    }
  });

  testWidgets('five opponents: a usual name is shown whole at 360 dp',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(CameraFirstDensity(
      compact: true,
      child: X01OtherPlayersStripWidget(players: [
        for (final name in ['Fallon', 'Charlotte', 'Dimitri', 'Nora', 'Hugo'])
          (name: name, score: 444, ppr: '58.4', legs: null),
      ]),
    )));
    final name = tester.renderObject<RenderParagraph>(find.text('Charlotte'));
    expect(name.didExceedMaxLines, isFalse);
    expect(name.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(name.size.width));
  });
}

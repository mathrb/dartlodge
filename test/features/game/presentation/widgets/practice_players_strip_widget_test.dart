// #445 — the camera-first Practice layout shows the active player's target as
// the hero metric and the other players' progress in this compact strip
// (multi-player ATC / Shanghai).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/presentation/widgets/practice_players_strip_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/x01_opponent_chips_widget.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: child),
  );
}

void main() {
  Finder chips() => find.byType(X01OpponentChipsWidget);

  void setWidth(WidgetTester tester, double width) {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('shows every other player, not the active one', (tester) async {
    await tester.pumpWidget(_wrap(const PracticePlayersStripWidget(
      players: [
        (name: 'Alice', value: 3),
        (name: 'Bob', value: 7),
        (name: 'Carol', value: 12),
      ],
      activeIndex: 0,
    )));

    expect(find.text('Alice'), findsNothing);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Carol'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('renders nothing for a solo player', (tester) async {
    await tester.pumpWidget(_wrap(const PracticePlayersStripWidget(
      players: [(name: 'Alice', value: 3)],
      activeIndex: 0,
    )));

    expect(find.byType(Text), findsNothing);
  });

  testWidgets('one line while the roster fits, whoever is up', (tester) async {
    setWidth(tester, 700);
    for (var active = 0; active < 3; active++) {
      await tester.pumpWidget(_wrap(PracticePlayersStripWidget(
        players: const [
          (name: 'Al', value: 3),
          (name: 'Bob', value: 7),
          (name: 'Cy', value: 12),
        ],
        activeIndex: active,
      )));
      expect(chips(), findsNothing, reason: 'player $active');
    }

    // Too narrow for the two longest names: the same layout on every turn,
    // even when the long name is the one at the oche.
    setWidth(tester, 360);
    for (var active = 0; active < 4; active++) {
      await tester.pumpWidget(_wrap(PracticePlayersStripWidget(
        players: const [
          (name: 'Bartholomew', value: 3),
          (name: 'Christophe Vandenberghe', value: 7),
          (name: 'Fatoumata-Marie', value: 12),
          (name: 'Dominique', value: 5),
        ],
        activeIndex: active,
      )));
      expect(chips(), findsOneWidget, reason: 'player $active');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a lone opponent with a long name keeps the value whole',
      (tester) async {
    setWidth(tester, 320);
    await tester.pumpWidget(_wrap(const PracticePlayersStripWidget(
      players: [
        (name: 'Al', value: 3),
        (name: 'Christophe Vandenberghe de la Tour', value: 128),
      ],
      activeIndex: 0,
    )));
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('128')).right, lessThan(320));
  });

  // Games saved before the cap of six players still open.
  testWidgets('seven to ten players fit a 360 dp screen', (tester) async {
    setWidth(tester, 360);
    for (var n = 7; n <= 10; n++) {
      await tester.pumpWidget(_wrap(PracticePlayersStripWidget(
        players: [for (var i = 0; i < n; i++) (name: 'Player $i', value: 100 + i)],
        activeIndex: 0,
        sampleValues: const [100],
      )));
      expect(tester.takeException(), isNull, reason: '$n players');
      expect(find.text('${100 + n - 1}'), findsOneWidget);
    }
  });
}

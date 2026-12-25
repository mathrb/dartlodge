// Regression test for #261: the Checkout Practice engine pads
// bust/checkout turns to 3 dart slots (so `dartThrows.length` stays
// aligned with `dartsThrownInTurn`). Those slots used to be 'MISS'
// strings and showed up in the status bar as MISS chips the user
// never threw. They're now empty-string sentinels — the status bar
// must render them as the "dart not thrown" placeholder icon.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/presentation/widgets/game_status_bar_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: kSupportedLocales,
    theme: AppTheme.light(),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets(
      'empty-slot sentinels render as "dart not thrown" placeholders (#261)',
      (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: '170',
      roundInLeg: 1,
      currentTurnDarts: ['T20', '', ''],
    )));

    // The lone real dart 'T20' renders as text inside a chip.
    expect(find.text('T20'), findsOneWidget);
    // No phantom MISS chips for the two padded slots.
    expect(find.text('MISS'), findsNothing);
    // Two "dart not thrown" placeholders for the two empty slots.
    expect(
      find.bySemanticsLabel('dart not thrown'),
      findsNWidgets(2),
    );
  });

  testWidgets('empty-slot sentinels do not contribute to the turn sum',
      (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: '170',
      roundInLeg: 1,
      currentTurnDarts: ['T20', '', ''],
    )));

    // Turn sum = 60 (T20), not 60 + parse('') noise.
    expect(find.text('60'), findsOneWidget);
  });

  testWidgets('turnBusted shows the turn sum as 0, not the raw dart sum (#604)',
      (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: '170',
      roundInLeg: 1,
      currentTurnDarts: ['T20', 'T20', 'T20'],
      turnBusted: true,
    )));

    // The busted turn scored 0 — the readout shows 0, not 180.
    expect(find.text('0'), findsOneWidget);
    expect(find.text('180'), findsNothing);
    // The dart chips still render (the darts were thrown).
    expect(find.text('T20'), findsNWidgets(3));
  });

  testWidgets('turnTotal replaces the pin sum (X01 double-in visit)',
      (tester) async {
    // 20 before getting in, then D20 T20: the visit scored 100, pins 120.
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: '301',
      roundInLeg: 1,
      currentTurnDarts: ['20', 'D20', 'T20'],
      turnTotal: 100,
    )));

    expect(find.text('100'), findsOneWidget);
    expect(find.text('120'), findsNothing);
    expect(find.text('D20'), findsOneWidget);
  });

  testWidgets('turnMarks wins over turnTotal', (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: 'Standard',
      roundInLeg: 1,
      currentTurnDarts: ['T20', '20', 'D19'],
      turnMarks: 6,
      turnTotal: 99,
    )));

    expect(find.text('6 M'), findsOneWidget);
    expect(find.text('99'), findsNothing);
  });

  testWidgets('a real MISS still renders as a MISS chip', (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: '170',
      roundInLeg: 1,
      currentTurnDarts: ['T20', 'MISS', 'MISS'],
    )));

    expect(find.text('T20'), findsOneWidget);
    // Real MISS chips render their label.
    expect(find.text('MISS'), findsNWidgets(2));
  });

  testWidgets(
      'camera-first: empty slots are tappable and report their index (#427)',
      (tester) async {
    final tapped = <int>[];
    await tester.pumpWidget(_wrap(GameStatusBarWidget(
      configLabel: '170',
      roundInLeg: 1,
      currentTurnDarts: const ['T20', '', ''],
      tapEmptySlots: true,
      onDartTapped: tapped.add,
    )));

    // Empty slots render the "enter dart" affordance instead of the inert
    // "dart not thrown" placeholder.
    expect(find.bySemanticsLabel('enter dart'), findsNWidgets(2));
    expect(find.bySemanticsLabel('dart not thrown'), findsNothing);

    // Tapping the first empty slot (index 1) reports that index.
    await tester.tap(find.bySemanticsLabel('enter dart').first);
    expect(tapped, [1]);

    // The thrown dart is still tappable for correction.
    await tester.tap(find.text('T20'));
    expect(tapped, [1, 0]);
  });

  testWidgets('without tapEmptySlots, empty slots stay inert placeholders',
      (tester) async {
    await tester.pumpWidget(_wrap(GameStatusBarWidget(
      configLabel: '170',
      roundInLeg: 1,
      currentTurnDarts: const ['T20', '', ''],
      onDartTapped: (_) {},
    )));

    expect(find.bySemanticsLabel('dart not thrown'), findsNWidgets(2));
    expect(find.bySemanticsLabel('enter dart'), findsNothing);
  });

  testWidgets('showDarts:false hides the darts/turn-sum, keeps the metadata',
      (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: '501',
      roundInLeg: 3,
      currentTurnDarts: ['T20', 'T20', '20'],
      showDarts: false,
    )));

    // Metadata still present.
    expect(find.text('501'), findsOneWidget);
    expect(find.text('Round 3'), findsOneWidget);
    // Darts, placeholders and the turn-sum cluster are gone.
    expect(find.text('T20'), findsNothing);
    expect(find.bySemanticsLabel('dart not thrown'), findsNothing);
    expect(find.text('100'), findsNothing); // turn sum (T20+T20+20)
  });

  testWidgets('turnMarks replaces the pin sum with the visit marks', (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: 'Standard',
      roundInLeg: 1,
      currentTurnDarts: ['T20', '20', 'D19'],
      turnMarks: 6,
    )));

    expect(find.text('6 M'), findsOneWidget);
    // The raw pin sum (60 + 20 + 38) is not a Cricket quantity.
    expect(find.text('118'), findsNothing);
    expect(find.text('T20'), findsOneWidget);
  });

  testWidgets('showTurnTotal:false hides the turn total, keeps the darts',
      (tester) async {
    await tester.pumpWidget(_wrap(const GameStatusBarWidget(
      configLabel: "Bob's 27",
      roundInLeg: 5,
      currentTurnDarts: ['20', '20', '20'],
      showTurnTotal: false,
    )));

    expect(find.text('60'), findsNothing);
    expect(find.text('20'), findsNWidgets(3));
  });

  testWidgets('metadata keeps its size on a 360 dp phone, slots included',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final (label, showTotal, leg, marks) in [
      ('501', false, 0, null),
      ('Count-Up', true, null, null),
      ('Standard', true, 1, 6),
    ]) {
      await tester.pumpWidget(_wrap(GameStatusBarWidget(
        configLabel: label,
        roundInLeg: 6,
        currentTurnDarts: const [],
        currentLegIndex: leg,
        maxLegs: leg == null ? null : 3,
        showTurnTotal: showTotal,
        turnMarks: marks,
      )));
      // The visit's marks are on the board already: no room for them here.
      expect(find.text('6 M'), findsNothing);
      final natural = tester.getSize(find.text(label)).height;
      // At least 14 out of 15 once painted (DESIGN_SYSTEM §3.3).
      expect(tester.getRect(find.text(label)).height,
          greaterThanOrEqualTo(natural * 14 / 15),
          reason: label);
    }
  });
}

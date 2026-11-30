// The X01 manual board's spotlight card: name + PPR (+ legs), the remaining
// beside the visit total (or BUST), and the checkout route inside the card.
// The remaining must never clip, at any phone width, for 3- and 4-digit
// scores.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/presentation/widgets/x01_spotlight_card_widget.dart';

Future<void> _pump(
  WidgetTester tester, {
  double width = 412,
  int score = 467,
  int turnTotal = 34,
  bool busted = false,
  String? route,
  String? legsWon,
  bool solo = false,
  Iterable<int> sampleValues = const [501],
  double textScale = 1.0,
  bool dark = false,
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
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 915),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.topCenter,
              child: X01SpotlightCardWidget(
                name: 'Alice',
                pprDisplay: '58.4',
                legsWon: legsWon,
                score: score,
                turnTotal: turnTotal,
                busted: busted,
                checkoutRoute: route,
                turnLabel: 'TURN',
                bustLabel: 'BUST',
                checkoutLabel: 'CHECKOUT',
                bustFlashAnim: controller,
                solo: solo,
                sampleValues: sampleValues,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // Settle the theme and score-numeral animations between pumps.
  await tester.pumpAndSettle();
}

RenderParagraph _paragraph(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );

void _expectNotClipped(RenderParagraph p, String label) {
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
    GoogleFonts.config.allowRuntimeFetching = false;
    final family = AppTextStyles.scoreMedium.fontFamily!;
    final bytes = File('assets/fonts/google_fonts/SpaceGrotesk-Bold.ttf')
        .readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  testWidgets('line 1 shows the name and PPR; legs only in a match', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('ALICE'), findsOneWidget);
    expect(find.text('PPR 58.4'), findsOneWidget);

    // The PPR readout sits at the card's right edge.
    final card = tester.getRect(find.byType(X01SpotlightCardWidget));
    expect(
      tester.getRect(find.text('PPR 58.4')).right,
      closeTo(card.right - 13, 1),
    );

    await _pump(tester, legsWon: 'LEGS 1');
    expect(find.text('PPR 58.4 · LEGS 1'), findsOneWidget);
  });

  testWidgets('the TURN slot shows the total in the board accent', (
    tester,
  ) async {
    await _pump(tester, turnTotal: 34);
    expect(find.text('TURN'), findsOneWidget);
    final total = tester.widget<Text>(find.text('34'));
    expect(total.style?.color, AppColors.primary);

    await _pump(tester, turnTotal: 34, dark: true);
    expect(
      tester.widget<Text>(find.text('34')).style?.color,
      AppColorsDark.primaryFixed,
    );
  });

  testWidgets('a busted visit shows BUST in the error colour', (tester) async {
    await _pump(tester, score: 133, turnTotal: 0, busted: true);
    final bust = tester.widget<Text>(find.text('BUST'));
    expect(bust.style?.color, AppColors.error);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('a reachable route shows; none shows the label alone', (
    tester,
  ) async {
    await _pump(tester, score: 141, route: 'T20 · T19 · D12');
    expect(find.text('CHECKOUT'), findsOneWidget);
    expect(find.text('T20 · T19 · D12'), findsOneWidget);

    final cardFinder = find.byType(X01SpotlightCardWidget);
    final withRoute = tester.getSize(cardFinder).height;
    await _pump(tester, score: 301);
    expect(find.text('CHECKOUT'), findsOneWidget);
    expect(find.text('T20 · T19 · D12'), findsNothing);
    expect(
      tester.getSize(cardFinder).height,
      withRoute,
      reason: 'the checkout line has a fixed height',
    );
  });

  testWidgets('solo uses scoreActive, multiplayer scoreLarge at 412 dp', (
    tester,
  ) async {
    await _pump(tester, solo: true);
    expect(
      _fontSize(_paragraph(tester, '467')),
      AppTextStyles.scoreActive.fontSize,
    );
    await _pump(tester);
    expect(
      _fontSize(_paragraph(tester, '467')),
      AppTextStyles.scoreLarge.fontSize,
    );
  });

  testWidgets('444 and 1001 never clip from 300 to 480 dp', (tester) async {
    for (final (score, start) in [(444, 501), (1001, 1001)]) {
      for (final solo in [true, false]) {
        for (var width = 300.0; width <= 480; width += 2) {
          await _pump(
            tester,
            width: width,
            score: score,
            turnTotal: 180,
            solo: solo,
            sampleValues: [start],
          );
          _expectNotClipped(
            _paragraph(tester, '$score'),
            '$score solo=$solo at $width dp',
          );
          _expectNotClipped(_paragraph(tester, '180'), 'total at $width dp');
        }
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('no overflow at 2.0x text scale on a 360 dp phone', (
    tester,
  ) async {
    await _pump(
      tester,
      width: 360,
      legsWon: 'LEGS 1',
      route: 'T20 · T19 · D12',
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    // Numerals ignore the text scale (DESIGN_SYSTEM §13).
    _expectNotClipped(_paragraph(tester, '467'), '467 at 2.0x');
  });
}

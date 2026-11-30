// The X01 manual board's opponent chips: seat order, 36 px with a single
// opponent, one row up to 5 opponents on a phone, never a clipped digit.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/presentation/widgets/x01_opponent_chips_widget.dart';

const _names = ['Bob', 'Charlotte', 'Dmitri', 'Eve', 'Farid'];

List<({String name, int score, String? legs})> _opponents(
  int n, {
  int score = 501,
  String? legs,
}) => [for (var i = 0; i < n; i++) (name: _names[i], score: score, legs: legs)];

Future<void> _pump(
  WidgetTester tester,
  List<({String name, int score, String? legs})> opponents, {
  double width = 412,
}) async {
  tester.view.physicalSize = Size(width, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.topCenter,
            child: X01OpponentChipsWidget(
              opponents: opponents,
              sampleValues: const [501],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

double _top(WidgetTester tester, String name) =>
    tester.getTopLeft(find.text(name.toUpperCase())).dy;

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

  testWidgets('chips keep the given (seat) order, left to right', (
    tester,
  ) async {
    await _pump(tester, _opponents(3));
    final xs = [
      for (final n in _names.take(3))
        tester.getTopLeft(find.text(n.toUpperCase())).dx,
    ];
    expect(xs, orderedEquals([...xs]..sort()));
  });

  testWidgets('a single opponent uses scoreSmall (36)', (tester) async {
    await _pump(tester, _opponents(1));
    final p = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('501'), matching: find.byType(RichText)),
    );
    expect(
      (p.text as TextSpan).style!.fontSize,
      AppTextStyles.scoreSmall.fontSize,
    );
  });

  testWidgets('5 opponents of 444 share one row at 360 dp', (tester) async {
    await _pump(tester, _opponents(5, score: 444), width: 360);
    final tops = {for (final n in _names) _top(tester, n)};
    expect(tops, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('444 never clips from 300 to 480 dp, 1 to 5 opponents', (
    tester,
  ) async {
    for (var n = 1; n <= 5; n++) {
      for (var width = 300.0; width <= 480; width += 2) {
        await _pump(tester, _opponents(n, score: 444), width: width);
        final paragraphs = tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.text('444'),
            matching: find.byType(RichText),
          ),
        );
        expect(paragraphs, hasLength(n));
        for (final p in paragraphs) {
          final needed = p.getMaxIntrinsicWidth(double.infinity);
          expect(
            needed,
            lessThanOrEqualTo(p.size.width + 0.01),
            reason: '$n opponents at $width dp: $needed > ${p.size.width}',
          );
        }
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the legs line shows only in a match', (tester) async {
    await _pump(tester, _opponents(2));
    expect(find.text('LEGS 1'), findsNothing);
    await _pump(tester, _opponents(2, legs: 'LEGS 1'));
    expect(find.text('LEGS 1'), findsNWidgets(2));
  });
}

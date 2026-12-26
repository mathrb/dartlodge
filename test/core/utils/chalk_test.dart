import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/chalk.dart';
import 'package:dart_lodge/core/widgets/chalk_bar_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _pixels(void Function(Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(120, 80);
  final data = await image.toByteData();
  return data!.buffer.asUint8List();
}

void main() {
  final dark = AppTheme.dark();
  final light = AppTheme.light();
  final border = Border.all(color: Colors.white, width: 1.5);

  test('lines are chalk in the dark theme only', () {
    expect(AppTheme.lines(dark.colorScheme, border), isA<ChalkBorder>());
    expect(AppTheme.lines(light.colorScheme, border), same(border));
    expect(
      AppTheme.outlinedShapeOf(dark.colorScheme),
      isA<ChalkOutlinedBorder>(),
    );
    expect(
      AppTheme.outlinedShapeOf(light.colorScheme),
      isNot(isA<ChalkOutlinedBorder>()),
    );
    expect(AppTheme.tableLines(dark.colorScheme), isA<ChalkTableBorder>());
    expect(
      AppTheme.tableLines(light.colorScheme),
      isNot(isA<ChalkTableBorder>()),
    );
  });

  test('chalk takes the same room as the straight line', () {
    expect(ChalkBorder(border).dimensions, border.dimensions);
  });

  testWidgets('an Ink is not larger in chalk than without an outline',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: dark,
      home: Material(
        child: Center(
          child: Ink(
            decoration: ShapeDecoration(
              shape: AppTheme.blockShape(dark.colorScheme),
            ),
            child: const SizedBox(width: 44, height: 30),
          ),
        ),
      ),
    ));
    expect(tester.getSize(find.byType(Ink)), const Size(44, 30));
  });

  test('a frame is drawn the same every time, wherever it is', () async {
    void frame(Canvas canvas, Offset at) =>
        Chalk.frame(canvas, at & const Size(80, 50), border);
    final first = await _pixels((c) => frame(c, const Offset(10, 10)));
    final again = await _pixels((c) => frame(c, const Offset(10, 10)));
    final scrolled = await _pixels((c) {
      c.translate(0, -7);
      frame(c, const Offset(10, 17));
    });
    expect(first.any((b) => b != 0), isTrue);
    expect(again, first);
    expect(scrolled, first);
  });

  test('the grain thins a stroke without hiding it', () async {
    void draw(Canvas canvas) => Chalk.line(
      canvas,
      const Offset(5, 40),
      const Offset(115, 40),
      Chalk.stroke(dark.colorScheme.onSurface, 6),
    );
    int ink(Uint8List pixels) {
      var sum = 0;
      for (var i = 3; i < pixels.length; i += 4) {
        sum += pixels[i];
      }
      return sum;
    }

    final solid = ink(await _pixels(draw));
    await Chalk.load();
    final grained = ink(await _pixels(draw));
    expect(grained, lessThan(solid));
    expect(grained, greaterThan(solid * 0.7));
  });

  test('a shape stays in chalk while it animates', () {
    const a = ChalkOutlinedBorder(side: BorderSide(color: Colors.white));
    const b = ChalkOutlinedBorder(side: BorderSide(color: Colors.red));
    expect(ShapeBorder.lerp(a, b, 0.5), isA<ChalkOutlinedBorder>());
    const x = ChalkInputBorder(borderSide: BorderSide(color: Colors.white));
    const y = ChalkInputBorder(borderSide: BorderSide(color: Colors.red));
    expect(ShapeBorder.lerp(x, y, 0.5), isA<ChalkInputBorder>());
  });

  test('dartboard drawings keep their hairline on paper', () {
    Paint wire(ColorScheme cs) =>
        AppTheme.drawingStroke(cs, cs.outline, 1, paperWidth: 0);
    expect(wire(light.colorScheme).strokeWidth, 0);
    expect(wire(dark.colorScheme).strokeWidth, 1);
  });

  testWidgets('the bar over a closed number is for the dark theme only', (
    tester,
  ) async {
    Future<CustomPainter?> bar(ThemeData theme, {bool visible = true}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: ChalkBarWidget(visible: visible, child: const SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      return tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(ChalkBarWidget),
              matching: find.byType(CustomPaint),
            ),
          )
          .foregroundPainter;
    }

    expect(await bar(dark), isNotNull);
    expect(await bar(dark, visible: false), isNull);
    expect(await bar(light), isNull);
  });
}

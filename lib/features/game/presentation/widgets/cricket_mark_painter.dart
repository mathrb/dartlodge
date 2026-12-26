import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/utils/chalk.dart';

/// Painted cricket mark glyph: 0 = dot, 1 = slash, 2 = cross, 3+ = circled
/// cross. Shared by the manual table and the camera-first strip: at 2.4 m it
/// is the stroke weight, not a font size, that carries legibility.
class CricketMarkPainter extends CustomPainter {
  const CricketMarkPainter({
    required this.marks,
    required this.color,
    this.chalkSeed,
  });

  final int marks;
  final Color color;

  /// Draws the mark by hand, in chalk (dark theme). Two seeds give two marks
  /// that are not quite the same; one seed always gives the same mark.
  final int? chalkSeed;

  /// Radius of the "nothing here yet" dot, the same at every glyph size.
  static const double _dotRadius = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    if (marks <= 0) {
      canvas.drawCircle(center, _dotRadius, Paint()..color = color);
      return;
    }

    // Drawn on a 24-unit grid, so the stroke follows the size of the glyph.
    final unit = size.shortestSide / 24;
    final arm = 5.5 * unit;
    if (chalkSeed != null) {
      _paintChalk(canvas, center, unit, arm, chalkSeed!);
      return;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5 * unit
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      center + Offset(-arm, arm),
      center + Offset(arm, -arm),
      paint,
    );
    if (marks >= 2) {
      canvas.drawLine(
        center + Offset(-arm, -arm),
        center + Offset(arm, arm),
        paint,
      );
    }
    if (marks >= 3) canvas.drawCircle(center, 10 * unit, paint);
  }

  void _paintChalk(
    Canvas canvas,
    Offset center,
    double unit,
    double arm,
    int seed,
  ) {
    final random = math.Random(seed);
    final paint = Chalk.stroke(color, 3 * unit);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate((random.nextDouble() - 0.5) * 0.25)
      ..scale(1 + (random.nextDouble() - 0.5) * 0.08);
    Chalk.line(canvas, Offset(-arm, arm), Offset(arm, -arm), paint, seed: seed);
    if (marks >= 2) {
      Chalk.line(
        canvas,
        Offset(-arm, -arm),
        Offset(arm, arm),
        paint,
        seed: seed + 1,
      );
    }
    if (marks >= 3) {
      Chalk.circle(canvas, Offset.zero, 10 * unit, paint, seed: seed);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CricketMarkPainter old) =>
      old.marks != marks || old.color != color || old.chalkSeed != chalkSeed;
}

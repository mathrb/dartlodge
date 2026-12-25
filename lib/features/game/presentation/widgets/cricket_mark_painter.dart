import 'package:flutter/material.dart';

/// Painted cricket mark glyph: 0 = dot, 1 = slash, 2 = cross, 3+ = circled
/// cross. Shared by the manual table and the camera-first strip: at 2.4 m it
/// is the stroke weight, not a font size, that carries legibility.
class CricketMarkPainter extends CustomPainter {
  const CricketMarkPainter({required this.marks, required this.color});

  final int marks;
  final Color color;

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

  @override
  bool shouldRepaint(CricketMarkPainter old) =>
      old.marks != marks || old.color != color;
}

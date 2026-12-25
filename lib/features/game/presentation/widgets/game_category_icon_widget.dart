import 'package:flutter/material.dart';

enum GameCategoryGlyph { x01, cricket, casual, practice }

/// Line drawing of a game family (board, crossed board, dice, dart). Material
/// has no glyph for these: its cricket icon is the bat-and-ball sport.
class GameCategoryIcon extends StatelessWidget {
  const GameCategoryIcon(this.glyph, {super.key, this.size = 32});

  final GameCategoryGlyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(glyph, Theme.of(context).colorScheme.onSurface),
      );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final GameCategoryGlyph glyph;
  final Color color;

  static const Offset _center = Offset(12, 12);

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24-unit grid.
    canvas.scale(size.shortestSide / 24);
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    switch (glyph) {
      case GameCategoryGlyph.x01:
        canvas
          ..drawCircle(_center, 9, line)
          ..drawCircle(_center, 2.5, line)
          ..drawLine(const Offset(12, 3), const Offset(12, 9.5), line)
          ..drawLine(const Offset(12, 14.5), const Offset(12, 21), line)
          ..drawLine(const Offset(3, 12), const Offset(9.5, 12), line)
          ..drawLine(const Offset(14.5, 12), const Offset(21, 12), line);
      case GameCategoryGlyph.cricket:
        canvas
          ..drawCircle(_center, 9, line)
          ..drawLine(const Offset(6, 6), const Offset(18, 18), line)
          ..drawLine(const Offset(18, 6), const Offset(6, 18), line);
      case GameCategoryGlyph.casual:
        canvas.drawRect(const Rect.fromLTWH(4, 4, 16, 16), line);
        final pip = Paint()..color = color;
        for (final offset in const [
          Offset(8.5, 8.5),
          Offset(15.5, 8.5),
          _center,
          Offset(8.5, 15.5),
          Offset(15.5, 15.5),
        ]) {
          canvas.drawCircle(offset, 1.25, pip);
        }
      case GameCategoryGlyph.practice:
        final dart = Path()
          ..moveTo(4, 20)
          ..lineTo(15, 9)
          ..lineTo(15, 5)
          ..lineTo(19, 2)
          ..lineTo(19, 5)
          ..lineTo(22, 5)
          ..lineTo(19, 9)
          ..lineTo(15, 9)
          ..moveTo(5.5, 16)
          ..lineTo(4, 20)
          ..lineTo(8, 18.5);
        canvas.drawPath(dart, line);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

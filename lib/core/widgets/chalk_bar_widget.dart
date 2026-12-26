import 'package:flutter/material.dart';

import '../utils/chalk.dart';

/// Crosses out [child] with one stroke of white chalk: a Cricket number closed
/// by every player (DESIGN_SYSTEM.md §2.4). Dark theme only.
class ChalkBarWidget extends StatelessWidget {
  const ChalkBarWidget({
    required this.visible,
    required this.child,
    this.direction = Axis.horizontal,
    super.key,
  });

  final bool visible;
  final Axis direction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      foregroundPainter: visible && cs.brightness == Brightness.dark
          ? _BarPainter(cs.onSurface, direction)
          : null,
      child: child,
    );
  }
}

class _BarPainter extends CustomPainter {
  const _BarPainter(this.color, this.direction);

  final Color color;
  final Axis direction;

  static const double _width = 3;
  static const double _margin = 3;

  /// Half of the slant: nobody draws a level line.
  static const double _slant = 3.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = switch (direction) {
      Axis.horizontal => Offset(center.dx - _margin, -_slant),
      Axis.vertical => Offset(-_slant, center.dy - _margin),
    };
    Chalk.line(
      canvas,
      center - reach,
      center + reach,
      Chalk.stroke(color, _width),
      seed: 5,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.color != color || old.direction != direction;
}

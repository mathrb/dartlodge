import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import '../utils/chalk.dart';

/// A dashed outline around [child]: an empty dart slot (DESIGN_SYSTEM.md §2.5).
class DashedOutlineWidget extends StatelessWidget {
  const DashedOutlineWidget({
    required this.child,
    this.radius = AppTheme.radiusMedium,
    super.key,
  });

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _DashedOutlinePainter(
      color: Theme.of(context).colorScheme.outline,
      radius: radius,
      chalk: Theme.of(context).brightness == Brightness.dark,
    ),
    child: child,
  );
}

class _DashedOutlinePainter extends CustomPainter {
  const _DashedOutlinePainter({
    required this.color,
    required this.radius,
    required this.chalk,
  });

  final Color color;
  final double radius;
  final bool chalk;

  static const double _dash = 5;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    const width = AppTheme.outlineWidth;
    if (chalk) {
      Chalk.dashedFrame(canvas, Offset.zero & size, color, width);
      return;
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(width / 2),
          Radius.circular(radius),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash + _gap) {
        canvas.drawPath(metric.extractPath(at, at + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutlinePainter old) =>
      old.color != color || old.radius != radius || old.chalk != chalk;
}

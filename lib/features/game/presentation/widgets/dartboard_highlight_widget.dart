import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';

/// Clockwise segment order starting from 20 at the top.
const List<int> kDartboardClockOrder = [
  20,
  1,
  18,
  4,
  13,
  6,
  10,
  15,
  2,
  17,
  3,
  19,
  7,
  16,
  8,
  11,
  14,
  9,
  12,
  5,
];

/// Canvas start angle (radians) of the wedge for the segment at [index] in
/// [kDartboardClockOrder]. Segment 20 (index 0) is **centred** at the top
/// (−π/2); each 18° (π/10) wedge starts half a segment (π/20) before its
/// centre, so the board renders with 20 at the top and the 5/20 wire ~9° left
/// of vertical — a standard board (#700). Canvas angles increase clockwise.
double dartboardSegmentStartAngle(int index) =>
    -pi / 2 - pi / 20 + index * pi / 10;

/// Line drawing of a dartboard with the current target filled in the accent
/// (DESIGN_SYSTEM.md §7.1). Drawn in theme colours, not in those of a real
/// board: the target is the only thing that stands out.
class DartboardHighlightWidget extends StatelessWidget {
  const DartboardHighlightWidget({
    super.key,
    required this.currentTarget,
    required this.doublesOnly,
    this.bobs27 = false,
    this.noHighlight = false,
  });

  /// 1–20, or null for the bull.
  final int? currentTarget;

  /// Only the double ring of the target counts, so only it is filled.
  final bool doublesOnly;

  /// Bob's 27 aims at doubles, whatever [doublesOnly] says.
  final bool bobs27;
  final bool noHighlight;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _DartboardPainter(
          currentTarget: currentTarget,
          doubleRingOnly: doublesOnly || bobs27,
          noHighlight: noHighlight,
          colorScheme: Theme.of(context).colorScheme,
        ),
      ),
    );
  }
}

class _DartboardPainter extends CustomPainter {
  _DartboardPainter({
    required this.currentTarget,
    required this.doubleRingOnly,
    required this.noHighlight,
    required this.colorScheme,
    // The numbers are painted text: draw again once the bundled font loads.
  }) : super(repaint: PaintingBinding.instance.systemFonts);

  final int? currentTarget;
  final bool doubleRingOnly;
  final bool noHighlight;
  final ColorScheme colorScheme;

  // The drawing uses a half-width of 180 units, scaled to the size at hand.
  static const double _halfWidth = 180;
  static const double _bull = 6;
  static const double _outerBull = 15;
  static const double _tripleInner = 76;
  static const double _tripleOuter = 86;
  static const double _doubleInner = 132;
  static const double _doubleOuter = 144;
  static const double _numberRadius = 161;
  static const double _numberSize = 19;
  static const double _targetNumberSize = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = size.shortestSide / 2 / _halfWidth;
    final stroke = AppTheme.drawingStroke(colorScheme, colorScheme.outline, 1);
    Paint fill(Color color) => Paint()..color = color;

    for (var i = 0; i < kDartboardClockOrder.length; i++) {
      final number = kDartboardClockOrder[i];
      final isTarget = !noHighlight && number == currentTarget;
      final base = i.isEven
          ? colorScheme.surface
          : colorScheme.surfaceContainer;
      for (final (inner, outer, isDouble) in const [
        (_outerBull, _tripleInner, false),
        (_tripleInner, _tripleOuter, false),
        (_tripleOuter, _doubleInner, false),
        (_doubleInner, _doubleOuter, true),
      ]) {
        final hit = isTarget && (isDouble || !doubleRingOnly);
        final path = _ringSegment(center, inner * unit, outer * unit, i);
        canvas
          ..drawPath(path, fill(hit ? colorScheme.primary : base))
          ..drawPath(path, stroke);
      }
      _paintNumber(canvas, center, unit, i, isTarget: isTarget);
    }

    final bullTarget = !noHighlight && currentTarget == null;
    for (final (radius, color) in [
      (
        _outerBull,
        bullTarget && !doubleRingOnly
            ? colorScheme.primary
            : colorScheme.surface,
      ),
      (_bull, bullTarget ? colorScheme.primary : colorScheme.surfaceContainer),
    ]) {
      canvas
        ..drawCircle(center, radius * unit, fill(color))
        ..drawCircle(center, radius * unit, stroke);
    }
  }

  void _paintNumber(
    Canvas canvas,
    Offset center,
    double unit,
    int index, {
    required bool isTarget,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: '${kDartboardClockOrder[index]}',
        style: AppTextStyles.labelLarge.copyWith(
          fontSize: (isTarget ? _targetNumberSize : _numberSize) * unit,
          fontWeight: isTarget ? FontWeight.w700 : FontWeight.w600,
          height: 1,
          color: isTarget
              ? colorScheme.onSurface
              : colorScheme.onSurfaceVariant,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final angle = dartboardSegmentStartAngle(index) + pi / 20;
    painter
      ..paint(
        canvas,
        center +
            Offset.fromDirection(angle, _numberRadius * unit) -
            painter.size.center(Offset.zero),
      )
      ..dispose();
  }

  Path _ringSegment(Offset center, double inner, double outer, int index) {
    final start = dartboardSegmentStartAngle(index);
    const sweep = pi / 10;
    return Path()
      ..arcTo(
        Rect.fromCircle(center: center, radius: outer),
        start,
        sweep,
        true,
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: inner),
        start + sweep,
        -sweep,
        false,
      )
      ..close();
  }

  @override
  bool shouldRepaint(_DartboardPainter old) =>
      old.currentTarget != currentTarget ||
      old.doubleRingOnly != doubleRingOnly ||
      old.noHighlight != noHighlight ||
      old.colorScheme != colorScheme;
}

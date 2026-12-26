import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/dartboard_face_painter.dart';

/// Hit rate of each number in Around the Clock, written around a line-drawn
/// board, in percent without the sign.
class AtcAnnotatedDartboardWidget extends StatelessWidget {
  const AtcAnnotatedDartboardWidget({
    super.key,
    required this.hits,
    required this.attempts,
  });

  final Map<int, int> hits;
  final Map<int, int> attempts;

  String _rate(int number) {
    final attempted = attempts[number] ?? 0;
    if (attempted == 0) return StatFormatter.fmtInt(null);
    return StatFormatter.fmtDouble(
      (hits[number] ?? 0) / attempted * 100,
      decimals: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final rates = [for (final n in kBoardFaceClockOrder) _rate(n)];
    return Semantics(
      label: [
        for (final (i, n) in kBoardFaceClockOrder.indexed) '$n: ${rates[i]}',
      ].join(', '),
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: _AtcBoardPainter(
            rates: rates,
            colorScheme: Theme.of(context).colorScheme,
          ),
        ),
      ),
    );
  }
}

class _AtcBoardPainter extends CustomPainter {
  _AtcBoardPainter({
    required this.rates,
    required this.colorScheme,
    // The numbers are painted text: draw again once the bundled font loads.
  }) : super(repaint: PaintingBinding.instance.systemFonts);

  /// In the order of [kBoardFaceClockOrder].
  final List<String> rates;
  final ColorScheme colorScheme;

  // The drawing uses a half-width of 157 units, scaled to the size at hand.
  static const double _halfWidth = 157;
  static const double _bull = 12;
  static const double _board = 120;
  static const double _numberRadius = 100;
  static const double _rateRadius = 139;
  static const double _minFontSize = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = size.shortestSide / 2 / _halfWidth;
    final stroke = AppTheme.drawingStroke(
      colorScheme,
      colorScheme.outline,
      1,
      paperWidth: 0,
    );

    for (var i = 0; i < rates.length; i++) {
      final start = boardSegmentStartAngle(i) + kBoardDisplayRotation;
      final wedge = Path()
        ..arcTo(
          Rect.fromCircle(center: center, radius: _board * unit),
          start,
          kBoardSegmentSweep,
          true,
        )
        ..arcTo(
          Rect.fromCircle(center: center, radius: _bull * unit),
          start + kBoardSegmentSweep,
          -kBoardSegmentSweep,
          false,
        )
        ..close();
      canvas
        ..drawPath(
          wedge,
          Paint()
            ..color = i.isEven
                ? colorScheme.surface
                : colorScheme.surfaceContainer,
        )
        ..drawPath(wedge, stroke);

      final angle = start + kBoardSegmentSweep / 2;
      void write(String text, double radius, double fontSize, Color color) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: AppTextStyles.labelMedium.copyWith(
              fontSize: math.max(_minFontSize, fontSize * unit),
              fontWeight: color == colorScheme.onSurface
                  ? FontWeight.w700
                  : FontWeight.w600,
              height: 1,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter
          ..paint(
            canvas,
            center +
                Offset.fromDirection(angle, radius * unit) -
                painter.size.center(Offset.zero),
          )
          ..dispose();
      }

      write(
        '${kBoardFaceClockOrder[i]}',
        _numberRadius,
        17,
        colorScheme.onSurfaceVariant,
      );
      write(rates[i], _rateRadius, 16, colorScheme.onSurface);
    }
  }

  @override
  bool shouldRepaint(_AtcBoardPainter old) =>
      old.rates != rates || old.colorScheme != colorScheme;
}

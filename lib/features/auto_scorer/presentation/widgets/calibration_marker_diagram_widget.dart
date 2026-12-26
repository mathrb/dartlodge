import 'dart:math' as math;

import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import '../../../../core/utils/chalk.dart';
import 'package:dart_lodge/core/widgets/dartboard_face_painter.dart';
import 'package:dart_lodge/features/auto_scorer/domain/framing/recognition_state.dart';
import 'package:flutter/material.dart';

/// The four wire crossings the detector calibrates on, in DeepDarts cal order
/// (`cal1..cal4`, see `domain/scoring/homography.dart`): the wire between 20
/// and 5, between 3 and 17, between 8 and 11, and between 13 and 6 — each taken
/// where it meets the **outer edge of the double ring**.
///
/// These are what the model's `cal1..cal4` classes detect, and what the player
/// is being asked to keep in frame. The word "corner" that used to describe
/// them was wrong twice over: they are not corners, and they are not on the
/// image (#740).
const List<(int, int)> kCalibrationMarkerWires = [
  (20, 5),
  (3, 17),
  (8, 11),
  (13, 6),
];

/// Canvas angle (radians) of the calibration marker at [index] in the **stored
/// canonical frame** — the same frame [boardSegmentStartAngle] uses.
///
/// The marker sits on the wire between the two segments of
/// `kCalibrationMarkerWires[index]`, i.e. at the start angle of whichever of
/// the two wedges follows the other clockwise. In this frame the four angles
/// come out exactly cardinal — top, bottom, left, right — which is the
/// `cal1 → top, cal2 → bottom, cal3 → left, cal4 → right` mapping
/// `canonicalTransform` is built on.
///
/// Add [kBoardDisplayRotation] to place the marker on a board drawn the
/// standard "20 at the top" way.
double calibrationMarkerAngle(int index) {
  final (a, b) = kCalibrationMarkerWires[index];
  final ia = kBoardFaceClockOrder.indexOf(a);
  final ib = kBoardFaceClockOrder.indexOf(b);
  final n = kBoardFaceClockOrder.length;
  if ((ia + 1) % n == ib) return boardSegmentStartAngle(ib);
  if ((ib + 1) % n == ia) return boardSegmentStartAngle(ia);
  throw StateError('Segments $a and $b are not adjacent on a dartboard.');
}

/// Dartboard diagram marking the four calibration points the camera looks for
/// (#740, design S1.4).
///
/// Two forms, one drawing. The default constructor is the static, numbered
/// diagram of the setup-tips screen, shown identically on the game-flow path
/// and in review mode from Settings — no detection state, nothing animated.
/// [CalibrationMarkerDiagram.live] is the same board in the aim view's status
/// banner (#759), stripped of numbers and coloured by what the camera currently
/// sees.
///
/// Pure UI either way, no providers: the caller passes the state in. It is a
/// line drawing in theme colours, from the shared geometry of
/// `dartboard_face_painter.dart`.
///
/// Square by construction; give it a width and it takes the matching height.
class CalibrationMarkerDiagram extends StatelessWidget {
  const CalibrationMarkerDiagram({super.key, required this.semanticsLabel})
      : markers = null;

  /// The same four points, drawn live while aiming (#759): no numbers, and
  /// two plain rings instead of the board face — at the size this
  /// runs at they would crowd out the dots — and each dot filled by whether the
  /// camera has that marker.
  ///
  /// This is deliberately the board's own frame and never the camera image's:
  /// placing a dot where the model saw something would mean mapping detection
  /// space onto the preview, which is the one geometric risk this design keeps
  /// refusing to take. What it can say — WHICH marker is missing, and where it
  /// sits on a board — is what a count of four never said.
  const CalibrationMarkerDiagram.live({
    super.key,
    required this.semanticsLabel,
    required List<MarkerRecognition> this.markers,
  });

  /// Spoken description of the diagram — the drawing carries no text a screen
  /// reader could reach, so the caller passes the localised equivalent.
  final String semanticsLabel;

  /// Per-marker state, in the detector's cal order. Null for the static
  /// diagram of the setup tips, which is about where the points ARE.
  final List<MarkerRecognition>? markers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semanticsLabel,
      image: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: _CalibrationMarkerDiagramPainter(
            markerColor: markers == null
                ? theme.colorScheme.primary
                : AppTheme.success(context),
            missingColor: theme.colorScheme.onSurface,
            markerOutlineColor: theme.colorScheme.surface,
            lineColor: theme.colorScheme.outline,
            chalk: theme.brightness == Brightness.dark,
            boardColor: theme.colorScheme.surfaceContainer,
            markers: markers,
            numberStyle: AppTextStyles.labelSmall.copyWith(
              height: 1,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            neighbourColor: theme.colorScheme.onSurface,
            textScaler: MediaQuery.textScalerOf(context),
          ),
        ),
      ),
    );
  }
}

class _CalibrationMarkerDiagramPainter extends CustomPainter {
  _CalibrationMarkerDiagramPainter({
    required this.markerColor,
    required this.missingColor,
    required this.markerOutlineColor,
    required this.lineColor,
    required this.chalk,
    required this.boardColor,
    required this.markers,
    required this.numberStyle,
    required this.neighbourColor,
    required this.textScaler,
    // The numbers are painted text: draw again once the bundled font loads.
  }) : super(repaint: PaintingBinding.instance.systemFonts);

  /// Per-marker state when drawing live; null draws the static diagram.
  final List<MarkerRecognition>? markers;

  bool get _live => markers != null;

  /// Fill of the marker dots. A theme token, not a board colour: the dots are
  /// app chrome laid over the board, not part of it.
  final Color markerColor;

  /// Outline of a live dot the camera does not have yet.
  final Color missingColor;

  /// Ring drawn around each dot so it stands out from the lines underneath.
  final Color markerOutlineColor;
  final Color lineColor;
  final bool chalk;
  final Color boardColor;
  final TextStyle numberStyle;

  /// Colour of the eight numbers the markers sit between.
  final Color neighbourColor;
  final TextScaler textScaler;

  /// Radius of the live rim as a fraction of half the canvas: the dots sit on
  /// it, and must stay inside.
  static const double _liveRimFraction = 0.75;

  static const double _dotRadius = 6;
  static const double _dotOutline = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final half = math.min(size.width, size.height) / 2;
    if (half <= 0) return;

    if (_live) {
      _paintLive(canvas, center, half);
      return;
    }

    // The board takes what the numbers leave, so large text shrinks it instead
    // of running off the canvas.
    final numberHeight = textScaler.scale(numberStyle.fontSize!);
    final numberRadius = half - numberHeight * 0.7;
    final rim = math.max(
      0.0,
      numberRadius - numberHeight * 0.7 - _dotRadius,
    );

    canvas.drawCircle(center, rim, Paint()..color = boardColor);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(kBoardDisplayRotation)
      ..translate(-center.dx, -center.dy);
    final wire = chalk
        ? Chalk.stroke(lineColor, 1)
        : (Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke);
    paintDartboardWires(canvas, center, rim / kBoardRDoubleOuter, wire);
    canvas.restore();

    final neighbours = {
      for (final (a, b) in kCalibrationMarkerWires) ...[a, b],
    };
    paintDartboardNumbers(
      canvas,
      center,
      numberRadius,
      (number) => neighbours.contains(number)
          ? numberStyle.copyWith(
              color: neighbourColor,
              fontWeight: FontWeight.w700,
            )
          : numberStyle,
      textScaler: textScaler,
    );

    // The markers sit on the outer edge of the double ring, which is where the
    // detector's cal classes are annotated.
    for (var i = 0; i < kCalibrationMarkerWires.length; i++) {
      final dot = center + _direction(i) * rim;
      canvas
        ..drawCircle(
          dot,
          _dotRadius + _dotOutline,
          Paint()..color = markerOutlineColor,
        )
        ..drawCircle(dot, _dotRadius, Paint()..color = markerColor);
    }
  }

  void _paintLive(Canvas canvas, Offset center, double half) {
    final rim = half * _liveRimFraction;
    final ring = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, rim, ring..strokeWidth = half / 16);
    canvas.drawCircle(center, rim * 0.55, ring..strokeWidth = half / 24);
    canvas.drawCircle(center, half / 12, Paint()..color = lineColor);

    final dotRadius = half / 6;
    for (var i = 0; i < kCalibrationMarkerWires.length; i++) {
      final dot = center + _direction(i) * rim;
      final state = i < markers!.length
          ? markers![i]
          : MarkerRecognition.missing;
      if (state == MarkerRecognition.found) {
        canvas.drawCircle(dot, dotRadius * 1.15, Paint()..color = markerColor);
        continue;
      }
      // Hollow when the marker does not count, with a small core when the model
      // sees it below the threshold: the state survives without colour.
      canvas.drawCircle(dot, dotRadius, Paint()..color = markerOutlineColor);
      canvas.drawCircle(
        dot,
        dotRadius,
        Paint()
          ..color = missingColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = half / 19,
      );
      if (state == MarkerRecognition.weak) {
        canvas.drawCircle(dot, dotRadius * 0.45, Paint()..color = missingColor);
      }
    }
  }

  /// Outward unit vector of the marker at [index], on a board drawn the
  /// standard "20 at the top" way.
  Offset _direction(int index) {
    final angle = calibrationMarkerAngle(index) + kBoardDisplayRotation;
    return Offset(math.cos(angle), math.sin(angle));
  }

  @override
  bool shouldRepaint(_CalibrationMarkerDiagramPainter old) =>
      old.markerColor != markerColor ||
      old.missingColor != missingColor ||
      old.markerOutlineColor != markerOutlineColor ||
      old.lineColor != lineColor ||
      old.chalk != chalk ||
      old.boardColor != boardColor ||
      old.numberStyle != numberStyle ||
      old.neighbourColor != neighbourColor ||
      old.textScaler != textScaler ||
      !_sameMarkers(old.markers, markers);

  static bool _sameMarkers(
      List<MarkerRecognition>? a, List<MarkerRecognition>? b) {
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Shared dartboard-face geometry and painting.
///
/// The statistics boards (`HeatmapDartboardWidget`, #571, and
/// `AtcAnnotatedDartboardWidget`) and the auto-assist calibration-marker
/// diagram (`CalibrationMarkerDiagram`, #740) draw lines in theme colours. The
/// geometry lives here so all share one definition of the wedge order, the ring
/// radii and the display rotation.
///
/// Architecture note: this lives in `lib/core/`, which must not import
/// `lib/features/`. `DartboardHighlightWidget` (`features/game`) draws its own
/// board face for the same reason — the duplication across that boundary is
/// deliberate (see the note on [kBoardFaceClockOrder]).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Clockwise segment order beginning with 20 (index 0).
///
/// This is the wedge ORDER, not a positional claim — in the stored frame index
/// 0's wedge starts at the top wire, not centred on it; see
/// [boardSegmentStartAngle] and [kBoardDisplayRotation].
///
/// Mirrors `kDartboardClockOrder` in
/// `lib/features/game/presentation/widgets/dartboard_highlight_widget.dart`.
/// It is duplicated here on purpose: that constant lives in `features/game`,
/// and `lib/core/` must not import `lib/features/` (dependency direction —
/// features depend on core, never the reverse). The order is a fixed property
/// of a regulation dartboard, so the small duplication is the correct trade-off
/// against introducing a core→feature import.
const List<int> kBoardFaceClockOrder = [
  20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5,
];

/// Angular width of one segment wedge: 18° (2π / 20).
const double kBoardSegmentSweep = math.pi / 10;

/// Canvas start angle (radians) of the wedge for the segment at [index] in
/// [kBoardFaceClockOrder], expressed in the **stored canonical frame**.
///
/// That frame is the auto-scorer's scoring frame (`canonicalTransform` /
/// `dartboard_scorer`), which anchors on the detectable **5/20 calibration
/// wire at the top** (`cal1 → top`). Consequently segment 20 spans the bin just
/// clockwise of vertical (`[-π/2, -π/2 + sweep]`, centre at `-π/2 + π/20`), not
/// centred on the top. Index 0 (segment 20) therefore starts at `-π/2` and each
/// subsequent index advances one sweep clockwise (canvas angles increase
/// clockwise, y-down).
///
/// The start angle of wedge `i` is also the wire between segment `i-1` and
/// segment `i` — which is how the calibration markers are placed (#740).
double boardSegmentStartAngle(int index) =>
    -math.pi / 2 + index * kBoardSegmentSweep;

/// Display-only rotation applied to a whole board rendering so the stored
/// canonical frame — which puts the 5/20 wire at the top — renders as a
/// standard board with **segment 20 centred at the top** and the 5/20 wire ~9°
/// left of vertical (#697).
///
/// It is exactly minus half a segment: the scorer's segment-20 centre sits at
/// `-π/2 + π/20` (9° clockwise of vertical), and rotating by `-π/20` brings it
/// to straight up. Apply it to EVERY layer of a rendering (wedges and whatever
/// is plotted in the canonical frame on top) so the layers stay mutually
/// aligned; it changes nothing about stored positions or the scoring frame.
const double kBoardDisplayRotation = -kBoardSegmentSweep / 2;

/// Outer edge of the double ring — the "board radius 1.0" of the canonical
/// scoring frame, and the circle the four calibration markers sit on. The band
/// beyond it (up to the full radius) is the number ring / off-board margin.
const double kBoardRDoubleOuter = 0.900;

// Ring radii as fractions of the total board radius. They are the BDO
// proportions the auto-scorer classifies with (`dartboard_scorer.dart`:
// double 170 mm, treble 107.4 mm, ring width 10 mm, bulls 15.9 / 6.35 mm),
// scaled so the double ring's outer edge sits at [kBoardRDoubleOuter]. The
// heatmap plots scorer positions over these rings, so a dart scored T20 must land
// on the painted treble. The millimetre values are duplicated here because
// `lib/core/` must not import `lib/features/`; a test pins them to the scorer
// (`test/core/widgets/heatmap_board_alignment_test.dart`).
const double _bdoDoubleOuterMm = 170.0;
const double kBoardRDoubleInner =
    kBoardRDoubleOuter * 160.0 / _bdoDoubleOuterMm;
const double kBoardRTripleOuter =
    kBoardRDoubleOuter * 107.4 / _bdoDoubleOuterMm;
const double kBoardRTripleInner =
    kBoardRDoubleOuter * 97.4 / _bdoDoubleOuterMm;
const double kBoardRSingleBull =
    kBoardRDoubleOuter * 15.9 / _bdoDoubleOuterMm;
const double kBoardRDoubleBull =
    kBoardRDoubleOuter * 6.35 / _bdoDoubleOuterMm;

/// Draws the rings and the wires of a board centred on [center], in the stored
/// canonical frame: rotate the canvas by [kBoardDisplayRotation] first to get
/// 20 at the top. [radius] is the full radius, number ring included.
void paintDartboardWires(
  Canvas canvas,
  Offset center,
  double radius,
  Color color,
) {
  final wire = Paint()
    ..color = color
    ..style = PaintingStyle.stroke;
  for (final ring in const [
    kBoardRDoubleBull,
    kBoardRSingleBull,
    kBoardRTripleInner,
    kBoardRTripleOuter,
    kBoardRDoubleInner,
    kBoardRDoubleOuter,
  ]) {
    canvas.drawCircle(center, radius * ring, wire);
  }
  for (var i = 0; i < kBoardFaceClockOrder.length; i++) {
    final direction = Offset.fromDirection(boardSegmentStartAngle(i), radius);
    canvas.drawLine(
      center + direction * kBoardRSingleBull,
      center + direction * kBoardRDoubleOuter,
      wire,
    );
  }
}

/// Writes the twenty numbers on a circle of [numberRadius], 20 at the top. The
/// display rotation is already applied, so the canvas must not be rotated.
void paintDartboardNumbers(
  Canvas canvas,
  Offset center,
  double numberRadius,
  TextStyle Function(int number) styleOf, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  for (final (i, number) in kBoardFaceClockOrder.indexed) {
    final painter = TextPainter(
      text: TextSpan(text: '$number', style: styleOf(number)),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final angle =
        boardSegmentStartAngle(i) +
        kBoardSegmentSweep / 2 +
        kBoardDisplayRotation;
    painter
      ..paint(
        canvas,
        center +
            Offset.fromDirection(angle, numberRadius) -
            painter.size.center(Offset.zero),
      )
      ..dispose();
  }
}

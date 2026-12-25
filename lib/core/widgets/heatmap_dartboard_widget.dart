import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../utils/app_text_styles.dart';
import '../utils/app_theme.dart';
import 'dartboard_face_painter.dart';
import 'heatmap_density.dart';

/// Renders a density heatmap of dart impacts over a dartboard face.
///
/// Input is a list of normalised positions in the canonical board frame (see
/// [HeatPoint] for the exact orientation: `(0,0)` = bull centre, radius `1.0` =
/// outer edge of the double ring, 5/20 wire at top — rendered as a standard
/// "20 at top" board via [kBoardDisplayRotation]). Drive it from a passed-in
/// list — this widget does NO data wiring.
///
/// Empty input renders nothing (a [SizedBox.shrink]) so callers can place it
/// unconditionally and have it disappear for manual-only games.
///
/// The board is a line drawing in theme colours, the density one hue, the
/// accent (DESIGN_SYSTEM.md §7.6). The geometry comes from
/// `dartboard_face_painter.dart`.
class HeatmapDartboardWidget extends StatefulWidget {
  const HeatmapDartboardWidget({
    super.key,
    required this.points,
    this.resolution = kHeatGridResolution,
    this.kernelRadiusCells,
    this.placeholder,
  });

  /// Normalised dart positions to render. Empty → widget hidden.
  final List<HeatPoint> points;

  /// Density grid resolution (cells per axis).
  final int resolution;

  /// Optional explicit gaussian kernel radius (cells). Null = adaptive.
  final int? kernelRadiusCells;

  /// Optional widget shown instead of nothing when [points] is empty.
  final Widget? placeholder;

  @override
  State<HeatmapDartboardWidget> createState() => _HeatmapDartboardWidgetState();
}

class _HeatmapDartboardWidgetState extends State<HeatmapDartboardWidget> {
  ui.Image? _image;
  HeatGrid? _grid;

  @override
  void initState() {
    super.initState();
    _rebuildImage();
  }

  @override
  void didUpdateWidget(covariant HeatmapDartboardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.points, widget.points) ||
        oldWidget.resolution != widget.resolution ||
        oldWidget.kernelRadiusCells != widget.kernelRadiusCells) {
      _rebuildImage();
    }
  }

  Future<void> _rebuildImage() async {
    if (widget.points.isEmpty) {
      _disposeImage();
      if (mounted) setState(() => _grid = null);
      return;
    }

    final grid = computeHeatGrid(
      widget.points,
      resolution: widget.resolution,
      kernelRadiusCells: widget.kernelRadiusCells,
    );
    final rgba = heatGridToRgba(grid);

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      grid.resolution,
      grid.resolution,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;

    if (!mounted) {
      image.dispose();
      return;
    }
    _disposeImage();
    setState(() {
      _grid = grid;
      _image = image;
    });
  }

  void _disposeImage() {
    _image?.dispose();
    _image = null;
  }

  @override
  void dispose() {
    _disposeImage();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) {
      return widget.placeholder ?? const SizedBox.shrink();
    }
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _HeatmapDartboardPainter(
          image: _image,
          extent: _grid?.extent ?? kHeatGridExtent,
          accent: AppTheme.boardAccent(context),
          colorScheme: Theme.of(context).colorScheme,
        ),
      ),
    );
  }
}

class _HeatmapDartboardPainter extends CustomPainter {
  _HeatmapDartboardPainter({
    required this.image,
    required this.extent,
    required this.accent,
    required this.colorScheme,
    // The numbers are painted text: draw again once the bundled font loads.
  }) : super(repaint: PaintingBinding.instance.systemFonts);

  /// The pre-computed density image (resolution × resolution RGBA), or null
  /// while it is still being generated.
  final ui.Image? image;

  /// Canonical half-extent the density image covers (`[-extent, +extent]`).
  final double extent;

  final Color accent;
  final ColorScheme colorScheme;

  /// The numbers sit in the middle of the band beyond the double ring.
  static const double _numberRadius = (1 + kBoardRDoubleOuter) / 2;
  static const double _numberSize = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Rotate the whole rendering (board + density image, drawn in the stored
    // canonical frame) so a standard "20 at the top" board is shown (#697). Both
    // layers share the rotation, so every impact stays inside its wedge.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(kBoardDisplayRotation);
    canvas.translate(-center.dx, -center.dy);

    canvas.drawCircle(
      center,
      radius * kBoardRDoubleOuter,
      Paint()..color = colorScheme.surfaceContainer,
    );

    // Canonical radius 1.0 is the outer edge of the double ring, which is
    // drawn at kBoardRDoubleOuter of the widget radius (the band beyond it is
    // the number ring). The density image spans [-extent, +extent] canonical,
    // i.e. a square of side (2*extent) double-ring radii. Place it centred on
    // the board, clipped to the board disc so off-board misses fade at the rim.
    final img = image;
    if (img != null) {
      final half = radius * kBoardRDoubleOuter * extent;
      final dst = Rect.fromCenter(
        center: center,
        width: half * 2,
        height: half * 2,
      );
      final src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );

      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      );
      // Linear sampling smooths the coarse density grid.
      final paint = Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = ColorFilter.mode(accent, BlendMode.srcIn);
      canvas.drawImageRect(img, src, dst, paint);
      canvas.restore();
    }

    _paintWires(canvas, center, radius);
    canvas.restore(); // display rotation

    _paintNumbers(canvas, center, radius);
  }

  void _paintWires(Canvas canvas, Offset center, double radius) {
    final wire = Paint()
      ..color = colorScheme.outline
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

  void _paintNumbers(Canvas canvas, Offset center, double radius) {
    for (final (i, number) in kBoardFaceClockOrder.indexed) {
      final painter = TextPainter(
        text: TextSpan(
          text: '$number',
          style: AppTextStyles.labelSmall.copyWith(
            fontSize: _numberSize,
            height: 1,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final angle =
          boardSegmentStartAngle(i) +
          kBoardSegmentSweep / 2 +
          kBoardDisplayRotation;
      painter
        ..paint(
          canvas,
          center +
              Offset.fromDirection(angle, _numberRadius * radius) -
              painter.size.center(Offset.zero),
        )
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_HeatmapDartboardPainter old) =>
      !identical(old.image, image) ||
      old.extent != extent ||
      old.accent != accent ||
      old.colorScheme != colorScheme;
}

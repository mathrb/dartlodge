import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Hand-drawn chalk strokes of the dark theme (DESIGN_SYSTEM.md §2.5).
///
/// The shape of a stroke depends only on its size and seed, so it never
/// changes from one frame to the next, nor while it scrolls.
abstract final class Chalk {
  /// Distance between two points of a stroke. Shorter looks nervous.
  static const double _step = 14;

  /// How far a point strays from the straight line, on each side.
  static const double _wobble = 0.45;

  /// How far the sides of a frame run past its corners.
  static const double _overshoot = 1.6;

  static const double _dash = 7;

  static const int _tileSize = 256;

  /// Tile pixels per dp.
  static const double _tileDensity = 2;

  /// Colours that lines are drawn with. Another colour, such as one step of an
  /// animation, is drawn without grain.
  static const _colors = [
    AppColorsDark.onSurface,
    AppColorsDark.onSurfaceVariant,
    AppColorsDark.outlineVariant,
    AppColorsDark.primary,
    AppColorsDark.error,
    AppColorsDark.success,
  ];

  static final Map<int, ui.Shader> _grain = {};

  /// Prepares the grain. Called once at start-up. The app must start whatever
  /// happens here: strokes are solid without the grain.
  static Future<void> load() async {
    try {
      await _load().timeout(const Duration(seconds: 2));
    } on Object catch (e) {
      debugPrint('Chalk grain unavailable: $e');
    }
  }

  static Future<void> _load() async {
    final mask = _grainMask();
    final scale = Matrix4.diagonal3Values(
      1 / _tileDensity,
      1 / _tileDensity,
      1,
    );
    for (final color in _colors) {
      final argb = color.toARGB32();
      _grain[argb] = ui.ImageShader(
        await _tile(mask, argb),
        TileMode.repeated,
        TileMode.repeated,
        scale.storage,
        filterQuality: FilterQuality.low,
      );
    }
  }

  /// Opacity of each pixel of the tile. It wraps, so the tile has no seam.
  static Uint8List _grainMask() {
    const cells = _tileSize ~/ 2;
    final random = math.Random(9);
    final coarse = List.generate(cells * cells, (_) => random.nextDouble());
    final mask = Uint8List(_tileSize * _tileSize);
    for (var y = 0; y < _tileSize; y++) {
      for (var x = 0; x < _tileSize; x++) {
        final (cx, cy) = (x ~/ 2, y ~/ 2);
        double at(int dx, int dy) =>
            coarse[(cy + dy) % cells * cells + (cx + dx) % cells];
        final (fx, fy) = ((x % 2) / 2, (y % 2) / 2);
        final smooth =
            (at(0, 0) * (1 - fx) + at(1, 0) * fx) * (1 - fy) +
            (at(0, 1) * (1 - fx) + at(1, 1) * fx) * fy;
        final noise = smooth * 0.75 + random.nextDouble() * 0.25;
        mask[y * _tileSize + x] = (((0.80 - noise) * 5).clamp(0.0, 1.0) * 255)
            .round();
      }
    }
    return mask;
  }

  static Future<ui.Image> _tile(Uint8List mask, int argb) {
    final pixels = Uint8List(mask.length * 4);
    for (var i = 0; i < mask.length; i++) {
      // Premultiplied, as the engine expects.
      pixels[i * 4] = ((argb >> 16) & 0xFF) * mask[i] ~/ 255;
      pixels[i * 4 + 1] = ((argb >> 8) & 0xFF) * mask[i] ~/ 255;
      pixels[i * 4 + 2] = (argb & 0xFF) * mask[i] ~/ 255;
      pixels[i * 4 + 3] = mask[i];
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      _tileSize,
      _tileSize,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  /// A stroke paint with the grain of chalk.
  static Paint stroke(Color color, double width) => Paint()
    ..color = color
    ..shader = _grain[color.toARGB32()]
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  /// Drawn width of an outline: chalk loses some of its weight to the grain.
  static double _drawnWidth(double width) => switch (width) {
    <= 1 => 1.5,
    <= 1.5 => 2.3,
    _ => width + 0.5,
  };

  /// One stroke from [from] to [to].
  static void line(
    Canvas canvas,
    Offset from,
    Offset to,
    Paint paint, {
    int seed = 0,
  }) {
    final delta = to - from;
    final length = delta.distance;
    if (length == 0) return;
    final normal = Offset(-delta.dy, delta.dx) / length;
    final random = math.Random(length.round() * 31 + seed);
    final steps = math.max(2, (length / _step).round());
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final point =
          from +
          delta * (i / steps) +
          normal * ((random.nextDouble() * 2 - 1) * _wobble);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, paint);
  }

  /// The [sides] of [rect], one stroke each. Two sides that meet cross at the
  /// corner, as they do on a slate.
  static void frame(Canvas canvas, Rect rect, Border sides) {
    canvas.save();
    // Drawn from the corner, so that the grain follows a scrolling frame.
    canvas.translate(rect.left, rect.top);
    final box = Offset.zero & rect.size;
    bool drawn(BorderSide s) => s.style != BorderStyle.none && s.width > 0;
    double over(BorderSide s) => drawn(s) ? _overshoot : 0;
    final top = box.top + sides.top.width / 2;
    final bottom = box.bottom - sides.bottom.width / 2;
    final left = box.left + sides.left.width / 2;
    final right = box.right - sides.right.width / 2;

    void side(BorderSide s, Offset from, Offset to, int seed) {
      if (!drawn(s)) return;
      line(canvas, from, to, stroke(s.color, _drawnWidth(s.width)), seed: seed);
    }

    side(
      sides.top,
      Offset(left - over(sides.left) * 0.3, top),
      Offset(right + over(sides.right), top),
      1,
    );
    side(
      sides.right,
      Offset(right, top - over(sides.top)),
      Offset(right, bottom + over(sides.bottom) * 0.5),
      2,
    );
    side(
      sides.bottom,
      Offset(right + over(sides.right) * 0.5, bottom),
      Offset(left - over(sides.left), bottom),
      3,
    );
    side(
      sides.left,
      Offset(left, bottom + over(sides.bottom)),
      Offset(left, top - over(sides.top) * 0.3),
      4,
    );
    canvas.restore();
  }

  /// Same as [frame] with dashes, the same on every side.
  static void dashedFrame(Canvas canvas, Rect rect, Color color, double width) {
    final paint = stroke(color, _drawnWidth(width));
    final box = rect.deflate(width / 2);
    void side(Offset from, Offset to, int seed) {
      final delta = to - from;
      // An odd number of parts: a dash at both ends.
      final gaps = math.max(1, (delta.distance / (_dash * 2)).round());
      final part = delta / (gaps * 2 + 1);
      for (var i = 0; i <= gaps; i++) {
        final start = from + part * (i * 2.0);
        line(canvas, start, start + part, paint, seed: seed * 100 + i);
      }
    }

    side(box.topLeft, box.topRight, 1);
    side(box.topRight, box.bottomRight, 2);
    side(box.bottomRight, box.bottomLeft, 3);
    side(box.bottomLeft, box.topLeft, 4);
  }

  /// A circle closed by hand: its end runs over its start.
  static void circle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint, {
    int seed = 0,
  }) {
    final random = math.Random(seed);
    final start = random.nextDouble() * math.pi * 2;
    final drift = 1 + (random.nextDouble() - 0.5) * 0.12;
    const steps = 28;
    final path = Path();
    for (var i = 0; i <= steps + 2; i++) {
      final angle = start + math.pi * 2 * i / steps;
      final r = radius * (1 + (drift - 1) * i / steps);
      final point = center + Offset.fromDirection(angle, r);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, paint);
  }
}

/// A [Border] drawn in chalk. It takes the same room; the radius of its box is
/// ignored, since chalk lines cross at the corners.
class ChalkBorder extends Border {
  ChalkBorder(Border sides)
    : super(
        top: sides.top,
        right: sides.right,
        bottom: sides.bottom,
        left: sides.left,
      );

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) => Chalk.frame(canvas, rect, this);
}

/// Outline of a button, card or dialog drawn in chalk.
class ChalkOutlinedBorder extends RoundedRectangleBorder {
  const ChalkOutlinedBorder({
    super.side,
    super.borderRadius = _corner,
    this.topOnly = false,
  });

  /// A bottom sheet: its other sides are the edges of the screen.
  final bool topOnly;

  /// Nearly square, so that the fill does not stop short of the crossing lines.
  static const _corner = BorderRadius.all(Radius.circular(2));

  /// [Ink] pads its child by this much, a [Material] by nothing: without it, a
  /// chip or a dart badge would be larger in chalk than without an outline.
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  ShapeBorder? _chalked(ShapeBorder? shape) => shape is RoundedRectangleBorder
      ? copyWith(side: shape.side, borderRadius: shape.borderRadius)
      : shape;

  @override
  ShapeBorder scale(double t) => _chalked(super.scale(t))!;

  // Material animates from one shape to the next: stay in chalk on the way.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      _chalked(super.lerpFrom(a, t));

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => _chalked(super.lerpTo(b, t));

  @override
  ChalkOutlinedBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => ChalkOutlinedBorder(
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
    topOnly: topOnly,
  );

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      Chalk.frame(
        canvas,
        rect,
        topOnly ? Border(top: side) : Border.fromBorderSide(side),
      );

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is ChalkOutlinedBorder &&
      other.topOnly == topOnly;

  @override
  int get hashCode => Object.hash(super.hashCode, topOnly);
}

/// Outline of a text field drawn in chalk, open where its label sits.
class ChalkInputBorder extends OutlineInputBorder {
  const ChalkInputBorder({super.borderSide, super.gapPadding});

  static ShapeBorder? _chalked(ShapeBorder? shape) =>
      shape is OutlineInputBorder
      ? ChalkInputBorder(
          borderSide: shape.borderSide,
          gapPadding: shape.gapPadding,
        )
      : shape;

  @override
  ChalkInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => ChalkInputBorder(
    borderSide: borderSide ?? this.borderSide,
    gapPadding: gapPadding ?? this.gapPadding,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      _chalked(super.lerpFrom(a, t));

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => _chalked(super.lerpTo(b, t));

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) {
    canvas.save();
    if (gapStart != null && gapExtent > 0 && gapPercentage > 0) {
      final extent = (gapExtent + gapPadding * 2) * gapPercentage;
      final start = textDirection == TextDirection.rtl
          ? gapStart + gapPadding - extent
          : gapStart - gapPadding;
      canvas.clipRect(
        Rect.fromLTWH(rect.left + start, rect.top - 4, extent, 8),
        clipOp: ui.ClipOp.difference,
      );
    }
    Chalk.frame(canvas, rect, Border.fromBorderSide(borderSide));
    canvas.restore();
  }
}

/// Lines between the rows of a [Table], drawn in chalk.
class ChalkTableBorder extends TableBorder {
  const ChalkTableBorder({required BorderSide between})
    : super(horizontalInside: between);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    required Iterable<double> rows,
    required Iterable<double> columns,
  }) {
    for (final y in rows) {
      Chalk.frame(
        canvas,
        Rect.fromLTWH(rect.left, rect.top + y, rect.width, 0),
        Border(top: horizontalInside),
      );
    }
  }
}

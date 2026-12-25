import 'package:flutter/widgets.dart';

/// Whether the camera-first components draw their compact size: set by
/// `CameraFirstBody` on a body too short for the full one, read by the hero,
/// the checkout band, the other players, the Cricket marks and the dart band.
///
/// Without it a short phone (360 x 640 dp) shrinks the whole block to about
/// three quarters, touch targets and outlines included.
class CameraFirstDensity extends InheritedWidget {
  const CameraFirstDensity({
    required this.compact,
    required super.child,
    super.key,
  });

  final bool compact;

  static bool compactOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CameraFirstDensity>()
          ?.compact ??
      false;

  @override
  bool updateShouldNotify(CameraFirstDensity oldWidget) =>
      compact != oldWidget.compact;
}

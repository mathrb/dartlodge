import 'package:flutter/material.dart';

/// Places the blocks laid over the full-screen aim camera: the status banner at
/// the top, the controls at the bottom, and the explanation panel, when there is
/// one, in the room left between the two.
///
/// One column and not three aligned layers, so that the panel can never run
/// under the controls: its two pinned actions are the way out for a player who
/// is stuck. The empty part lets touches through to the camera.
///
/// Pure UI — no camera, which makes the layout testable without a device.
class AimBlocksLayout extends StatelessWidget {
  const AimBlocksLayout({
    super.key,
    required this.banner,
    required this.controls,
    this.panel,
  });

  final Widget banner;
  final Widget controls;
  final Widget? panel;

  /// Widest the blocks get, on a tablet.
  static const double _maxWidth = 480;
  static const double _gap = 10;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Column(
            children: [
              banner,
              const SizedBox(height: _gap),
              Expanded(
                child: panel == null
                    ? const SizedBox.shrink()
                    : Align(alignment: Alignment.topCenter, child: panel),
              ),
              const SizedBox(height: _gap),
              controls,
            ],
          ),
        ),
      ),
    ),
  );
}

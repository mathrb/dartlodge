import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// The controls at the bottom of the aim view: zoom, photo, cancel, and the way
/// into the game, on one opaque block over the camera image.
///
/// Pure UI — no providers, no camera: the aim view owns the state and the
/// actions, which makes this block testable without a device.
class AimControlsWidget extends StatelessWidget {
  const AimControlsWidget({
    super.key,
    required this.zoom,
    required this.zoomMin,
    required this.zoomMax,
    required this.onZoomChanged,
    required this.onZoomChangeEnd,
    required this.capturing,
    required this.onCapture,
    required this.onCancel,
    required this.calibrated,
    required this.onDone,
    required this.onContinueWithout,
  });

  final double zoom;
  final double zoomMin;
  final double zoomMax;
  final ValueChanged<double> onZoomChanged;
  final ValueChanged<double> onZoomChangeEnd;

  /// A photo is being taken: the camera button shows it and ignores taps.
  final bool capturing;
  final VoidCallback onCapture;
  final VoidCallback onCancel;

  /// The four markers are in view, so the primary action is "Done aiming".
  /// Otherwise the player can still go on without auto-scoring: a setup whose
  /// markers never resolve must not be a dead end.
  final bool calibrated;
  final VoidCallback onDone;
  final VoidCallback onContinueWithout;

  static const EdgeInsets _buttonPadding = EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 6,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final outlined = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 56),
      padding: _buttonPadding,
      textStyle: AppTextStyles.labelMedium.copyWith(height: 1.15),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.zoom_out, size: 24, color: scheme.onSurface),
              Expanded(
                child: Slider(
                  value: zoom.clamp(zoomMin, zoomMax),
                  min: zoomMin,
                  max: zoomMax,
                  onChanged: onZoomChanged,
                  onChangeEnd: onZoomChangeEnd,
                ),
              ),
              Text(
                '${StatFormatter.fmtDouble(zoom, decimals: 1)}×',
                style: AppTextStyles.titleMedium.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              IconButton.outlined(
                tooltip: capturing
                    ? l10n.autoScorerCaptureFocusing
                    : l10n.autoScorerCapturePhoto,
                style: IconButton.styleFrom(
                  fixedSize: const Size(48, 48),
                  foregroundColor: scheme.onSurface,
                  side: BorderSide(
                    color: scheme.outline,
                    width: AppTheme.outlineWidth,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  ),
                ),
                onPressed: capturing ? null : onCapture,
                icon: capturing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_camera_outlined),
              ),
            ],
          ),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 110),
                  child: OutlinedButton(
                    style: outlined,
                    onPressed: onCancel,
                    child: Text(l10n.commonCancel),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: calibrated
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 56),
                            padding: _buttonPadding,
                          ),
                          onPressed: onDone,
                          icon: const Icon(Icons.check),
                          label: Text(
                            l10n.autoScorerDoneAiming,
                            textAlign: TextAlign.center,
                          ),
                        )
                      : OutlinedButton(
                          style: outlined,
                          onPressed: onContinueWithout,
                          child: Text(
                            l10n.autoScorerContinueWithoutAutoScoring,
                            textAlign: TextAlign.center,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

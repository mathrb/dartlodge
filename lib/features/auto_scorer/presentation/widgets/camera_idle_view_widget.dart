import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/camera_preview_frame_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// The camera area of a board while the camera is off: what it is, and the
/// button that starts it.
///
/// Pure UI — no providers, no camera.
class CameraIdleView extends StatelessWidget {
  const CameraIdleView({
    super.key,
    required this.error,
    required this.busy,
    required this.onStart,
  });

  /// Why the last start failed — already localised. Null when nothing did.
  final String? error;

  /// The camera is starting, or the aim view is up: a spinner stands in for the
  /// button.
  final bool busy;
  final VoidCallback onStart;

  /// Below this height the icon gives way to the text and the button.
  static const double _iconMinHeight = 180;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // The board can leave as little as 140 dp here, and nothing scrolls:
          // the text gives way, the button keeps its size.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: constraints.maxWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (constraints.maxHeight >= _iconMinHeight) ...[
                      Icon(
                        Icons.videocam_outlined,
                        size: 48,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (error != null)
                      Text(
                        error!,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: scheme.error,
                        ),
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              l10n.autoScorerReady,
                              style: AppTextStyles.titleSmall.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const BetaTag(),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: scheme.surface,
                minimumSize: const Size(0, 52),
                padding: const EdgeInsets.symmetric(horizontal: 22),
              ),
              onPressed: onStart,
              icon: const Icon(Icons.videocam_outlined),
              label: Text(l10n.autoScorerStartCamera),
            ),
        ],
      ),
    );
  }
}

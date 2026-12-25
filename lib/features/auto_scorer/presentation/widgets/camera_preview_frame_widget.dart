import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// The in-game camera preview with its "beta" tag in a corner. The tag is over
/// the image, so it takes no height from the board.
class CameraPreviewFrame extends StatelessWidget {
  const CameraPreviewFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        PositionedDirectional(
          start: 8,
          top: 8,
          child: const IgnorePointer(child: BetaTag()),
        ),
      ],
    );
  }
}

/// The "beta" tag that goes with camera assist wherever the board shows it.
class BetaTag extends StatelessWidget {
  const BetaTag({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Text(
        AppLocalizations.of(context).autoScorerBetaTag,
        style: AppTextStyles.labelSmall.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

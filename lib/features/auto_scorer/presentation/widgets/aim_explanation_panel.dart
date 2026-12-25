import 'dart:math' as math;

import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// Widest the blocks laid over the aim camera get, on a tablet.
const double kAimBlockMaxWidth = 480;

/// The explanation the aim view shows when the board is never recognised
/// (#743, design S2.1 + S2.5).
///
/// Says what is happening, what usually causes it, and that the player can just
/// play — by hand, still usefully. It replaces the hint region **in place**: it
/// is not a dialog and not a pushed route, because the player is holding a
/// phone at a board and an interruption that must be dismissed before
/// re-aiming would be worse than the silence it fixes.
///
/// Pure UI: the caller owns when it appears ([shouldExplainAim]), what the
/// actions do, and whether recording is on. Sits over the live camera, so it
/// paints its own opaque surface.
class AimExplanationPanel extends StatelessWidget {
  const AimExplanationPanel({
    super.key,
    required this.recordingOn,
    required this.onPlayAnyway,
    required this.onKeepAiming,
    required this.onEnableRecording,
    required this.onOpenCommunity,
  });

  /// Whether photos are actually being kept. With it off the panel offers to
  /// turn it on — this is the one moment where the trade-off is self-evident,
  /// and the only place we ask.
  final bool recordingOn;

  /// Primary action: stop aiming and play, scoring by hand.
  final VoidCallback onPlayAnyway;

  /// Secondary action: put the panel away and keep trying to frame the board.
  final VoidCallback onKeepAiming;

  /// Turn recording on from here. Declining must still let the player proceed,
  /// so this is never a precondition of [onPlayAnyway].
  final VoidCallback onEnableRecording;

  /// Open the project's community page. The player whose board is never
  /// recognised is the one worth hearing from, and the page says where camera
  /// assist stands and how to reach the project. A tertiary action: it sits in
  /// the prose, never beside the two pinned ways out.
  final VoidCallback onOpenCommunity;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ConstrainedBox(
      // The status banner stays above this and the aim controls below, on the
      // same screen: cap the panel at the room between them so that they never
      // meet, and scroll the prose inside when it needs more (large text
      // scales, small phones).
      constraints: BoxConstraints(
        maxWidth: kAimBlockMaxWidth,
        maxHeight: _roomFor(context),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          border: Border.all(
            color: theme.colorScheme.outline,
            width: AppTheme.outlineWidth,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Only the prose scrolls. The two actions stay pinned below it,
              // so a small screen (or a large text scale) can never hide the
              // way out of a panel that is itself about being stuck.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.autoScorerExplainTitle,
                          style: theme.textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(l10n.autoScorerExplainCauses,
                          style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 12),
                      Text(l10n.autoScorerExplainLoop,
                          style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 12),
                      // The recording state is part of the honest story: with
                      // it off, playing by hand helps nobody, so say so and
                      // offer the switch.
                      if (recordingOn)
                        Text(l10n.autoScorerExplainRecordingOn,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant))
                      else ...[
                        Text(l10n.autoScorerExplainRecordingOff,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _Link(
                            label: l10n.autoScorerExplainEnableRecording,
                            onPressed: onEnableRecording,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _Link(
                          label: l10n.autoScorerCommunityTitle,
                          onPressed: onOpenCommunity,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          padding: _buttonPadding,
                          textStyle: _buttonText,
                        ),
                        onPressed: onKeepAiming,
                        child: Text(
                          l10n.autoScorerExplainKeepAiming,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          padding: _buttonPadding,
                          textStyle: _buttonText.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: onPlayAnyway,
                        child: Text(
                          l10n.autoScorerExplainPlayAnyway,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Height of the banner, the controls and the margins around the panel at the
  /// normal text size.
  static const double _reserved = 330;

  static double _roomFor(BuildContext context) {
    final media = MediaQuery.of(context);
    final textScale = media.textScaler.scale(16) / 16;
    // Half of what is reserved is text, and grows with it.
    final reserved = _reserved * (1 + (textScale - 1) / 2);
    final height = media.size.height;
    return math.max(
      height * 0.3,
      height - media.viewPadding.vertical - reserved,
    );
  }

  static const EdgeInsets _buttonPadding = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 6,
  );

  static final TextStyle _buttonText = AppTextStyles.labelMedium.copyWith(
    height: 1.15,
  );
}

/// A tertiary action inside the prose: underlined text, full tap height.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: EdgeInsets.zero,
        foregroundColor: color,
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: AppTextStyles.labelMedium.copyWith(
          color: color,
          height: 1.2,
          decoration: TextDecoration.underline,
          decorationColor: color,
        ),
      ),
    );
  }
}

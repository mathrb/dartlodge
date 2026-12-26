import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/domain/framing/recognition_state.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/auto_scorer_recognition_indicators.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/calibration_marker_diagram_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// Diameter of the live board diagram inside the banner: four dots on a rim are
/// told apart from a step away, with the phone already in its mount.
const double kAimBannerDiagramSize = 96;

/// The single status object of the aim view (#759): what the camera sees, and
/// what to do about it, in one opaque block.
///
/// The count and the board diagram carry the state without colour; the frame
/// turns to `success` once the board is recognised and stays neutral before
/// that, because a board that is not framed yet is not a fault. Opaque, so the
/// text does not depend on the picture underneath. And the four dots sit where
/// they sit on a real board, which a row of identical pips could never say.
class AimStatusBanner extends StatelessWidget {
  const AimStatusBanner({
    super.key,
    required this.recognition,
    required this.message,
    required this.diagramSemanticsLabel,
  });

  final RecognitionState recognition;

  /// What the player should do about the state — already localised. Null keeps
  /// the board and the count alone: on a short screen, the escalation panel
  /// (#743) below needs the room, but the live board must stay — that is the
  /// very window in which the player is nudging the camera and wants to watch
  /// the markers come in one by one.
  final String? message;

  /// Spoken description of the board diagram.
  final String diagramSemanticsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: AppTheme.lines(scheme, Border.all(
          color: recognition.grade == RecognitionGrade.ready
              ? AppTheme.success(context)
              : scheme.outline,
          width: kRecognitionHaloWidth,
        )),
      ),
      child: Row(
        children: [
          SizedBox(
            width: kAimBannerDiagramSize,
            height: kAimBannerDiagramSize,
            child: CalibrationMarkerDiagram.live(
              semanticsLabel: diagramSemanticsLabel,
              markers: recognition.markers,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // The diagram already speaks the count.
                ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      AppLocalizations.of(
                        context,
                      ).autoScorerMarkersCount(recognition.foundCount),
                      maxLines: 1,
                      style: AppTextStyles.headlineMedium.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    message!,
                    style: AppTextStyles.bodyLarge.copyWith(
                      color: scheme.onSurface,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

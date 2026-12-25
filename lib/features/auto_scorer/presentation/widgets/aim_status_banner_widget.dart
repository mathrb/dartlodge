import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/domain/framing/recognition_state.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/auto_scorer_recognition_indicators.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/calibration_marker_diagram_widget.dart';
import 'package:flutter/material.dart';

/// Diameter of the live board diagram inside the banner. Big enough that four
/// dots on a rim are told apart at arm's length, small enough to sit on one
/// line of text.
const double kAimBannerDiagramSize = 44;

/// The single status object of the aim view (#759): what the camera sees, and
/// what to do about it, in one opaque block.
///
/// It replaces two things that each said half of it badly — a coloured border
/// around the whole screen that never explained what it stood for, and a line
/// of white text laid straight on the camera image, whose legibility depended
/// on whatever the player happened to have behind their board.
///
/// The frame carries the state, with the colours and the thickness of the
/// in-game camera frame, and the message and the board diagram say it again
/// without colour. The fill is the plain background: a tint of the state colour
/// took the text below 4.5:1. Opaque, so the text does not depend on the
/// picture underneath. And the four dots sit where they sit on a real board,
/// which is the part a row of identical pips could never say.
class AimStatusBanner extends StatelessWidget {
  const AimStatusBanner({
    super.key,
    required this.recognition,
    required this.message,
    required this.diagramSemanticsLabel,
  });

  final RecognitionState recognition;

  /// What the player should do about the state — already localised. Null keeps
  /// the board alone: while the escalation panel (#743) is explaining a
  /// sustained failure, IT carries the words, but the live board must stay —
  /// that is the very window in which the player is nudging the camera and
  /// wants to watch the markers come in one by one.
  final String? message;

  /// Spoken description of the board diagram.
  final String diagramSemanticsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(
          color: recognitionColor(context, recognition.grade),
          width: kRecognitionHaloWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: kAimBannerDiagramSize,
            height: kAimBannerDiagramSize,
            child: CalibrationMarkerDiagram.live(
              semanticsLabel: diagramSemanticsLabel,
              markers: recognition.markers,
              foreground: scheme.onSurface,
            ),
          ),
          if (message != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                message!,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: scheme.onSurface),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

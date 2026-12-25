import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/domain/framing/calibration_alert.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/tracker_status.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// What the camera sees, as a dot (a warning sign for an alert) and a sentence
/// (#382 §5.2): keeps the scoreboard
/// primary while surfacing "2 darts detected" / "camera moved" / "turn full".
/// The phase→text mapping is a pure static ([describe]) so it is testable
/// without pumping a widget.
class AutoScorerStatusChip extends StatelessWidget {
  final TrackerStatus status;

  /// Whether the board has been calibrated at least once in this camera
  /// session. It splits the sustained "no calibration" phase in two (#741):
  /// false → learning mode (calm), true → the board was lost (red alert). See
  /// [calibrationAlertOf].
  final bool everCalibrated;

  const AutoScorerStatusChip({
    super.key,
    required this.status,
    required this.everCalibrated,
  });

  /// Pure presentation mapping for the line. Returns the user-facing (localized)
  /// sentence for the given [status], read through [everCalibrated]
  /// (see the class doc).
  static String describe(
      AppLocalizations l10n, TrackerStatus status,
      {required bool everCalibrated}) {
    switch (status.phase) {
      case TrackerPhase.noCalibration:
        return l10n.autoScorerStatusAim;
      case TrackerPhase.needsCalibration:
        // Never calibrated = the player is scoring by hand on purpose; saying
        // "camera needs calibration" in red for a whole game reads as a fault.
        return everCalibrated
            ? l10n.autoScorerStatusNeedsCal
            : l10n.autoScorerStatusLearningMode;
      case TrackerPhase.idle:
        return l10n.autoScorerStatusReady;
      case TrackerPhase.tracking:
        return l10n.autoScorerStatusDetected(status.dartsOnBoard);
      case TrackerPhase.turnFull:
        return l10n.autoScorerStatusTurnFull;
      case TrackerPhase.cameraMoved:
        return l10n.autoScorerStatusCameraMoved;
      case TrackerPhase.rebaselined:
        return l10n.autoScorerStatusBoardCleared;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = describe(AppLocalizations.of(context), status,
        everCalibrated: everCalibrated);
    // Learning mode is a valid way to play, so it never renders as an alert
    // (#741): only a calibration that was there and went away alarms.
    // A full turn is the normal end of a visit, so it is not an alert either.
    final isAlert = status.phase == TrackerPhase.cameraMoved ||
        calibrationAlertOf(
                phase: status.phase, everCalibrated: everCalibrated) ==
            CalibrationAlert.lost;
    final sees = status.phase == TrackerPhase.idle ||
        status.phase == TrackerPhase.tracking ||
        status.phase == TrackerPhase.rebaselined;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isAlert)
          Icon(Icons.warning_amber_rounded, size: 22, color: scheme.error)
        else
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  sees ? AppTheme.success(context) : scheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(width: 10),
        // titleMedium (#480): this is the at-distance status/alert line.
        //
        // FittedBox(scaleDown) because it shares its row with the contribution
        // counter and the camera menu: the longest labels ("Camera moet
        // gekalibreerd worden", nl) outgrow the width left to them. Shrinking
        // keeps every word (#764); an ellipsis would drop the actionable half
        // of "Turn full — advance". Labels that fit render at full size.
        //
        // Accepted trade-off: scaleDown has no floor, so a large system text
        // scale can be shrunk back below its requested size here.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(label,
                maxLines: 1,
                style: AppTextStyles.titleMedium
                    .copyWith(
                        color: isAlert ? scheme.error : scheme.onSurface)),
          ),
        ),
      ],
    );
  }
}

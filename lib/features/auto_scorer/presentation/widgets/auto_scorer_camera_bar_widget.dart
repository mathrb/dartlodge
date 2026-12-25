import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/domain/framing/calibration_alert.dart';
import 'package:dart_lodge/features/auto_scorer/domain/tracking/tracker_status.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/auto_scorer_status_chip.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/contribution_counter_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// The rare camera actions, behind one labelled menu (#761).
enum CameraBarAction { reAim, removeDarts, stop }

/// The control row under the in-game camera preview while detection runs.
///
/// Pure UI — no providers, no camera: the host owns the state and the actions,
/// which is what makes this row (unlike the rest of the camera path) testable
/// without a device.
class AutoScorerCameraBar extends StatelessWidget {
  const AutoScorerCameraBar({
    super.key,
    required this.status,
    required this.everCalibrated,
    required this.contributions,
    required this.showContributions,
    required this.onReAim,
    required this.onRemoveDarts,
    required this.onStop,
  });

  final TrackerStatus status;
  final bool everCalibrated;
  final int contributions;

  /// Whether training photos are being recorded at all. With the opt-in off
  /// nothing is ever captured, so a counter would promise something that is not
  /// happening.
  final bool showContributions;

  final VoidCallback onReAim;
  final VoidCallback onRemoveDarts;
  final VoidCallback onStop;

  static const double _itemHeight = 52;

  /// Three items and the padding of the menu.
  static const double _menuHeight = 3 * _itemHeight + 16;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final lost =
        calibrationAlertOf(
          phase: status.phase,
          everCalibrated: everCalibrated,
        ) ==
        CalibrationAlert.lost;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: AutoScorerStatusChip(
                  status: status,
                  everCalibrated: everCalibrated,
                ),
              ),
            ),
            // Only once something has actually been captured (#761). In the
            // default "mistakes only" capture mode a zero here is what a
            // WORKING camera looks like — it scores on its own and captures
            // nothing — and a number that never moves reads as a broken
            // feature. (In "all" mode captures do follow every dart, so the
            // count simply starts rising immediately.) The settings tile keeps
            // the all-time device total, which is a different, larger number
            // than this per-game one.
            //
            // Hidden rather than dropped, and kept in the tree: the counter
            // pulses when its count RISES, which it can only notice if it was
            // already mounted at zero. Removing it from the children list
            // instead would build it fresh at 1 and swallow the pulse on the
            // very first capture — the one that proves the whole thing works
            // (#742).
            if (showContributions)
              Visibility(
                visible: contributions > 0,
                maintainState: true,
                maintainAnimation: true,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ContributionCounter(count: contributions),
                ),
              ),
            // Everything else is rare and lives behind one menu with words (#761).
            // Three unlabelled icons — a broom for "I pulled the darts" worst of
            // all — could not be guessed, and they crowded a row whose status text
            // was already being clipped.
            PopupMenuButton<CameraBarAction>(
              tooltip: l10n.autoScorerCameraActions,
              icon: const Icon(Icons.more_vert),
              // Above the row, so the line that says what the camera sees stays
              // readable.
              offset: const Offset(0, -_menuHeight),
              onSelected: (action) {
                switch (action) {
                  case CameraBarAction.reAim:
                    onReAim();
                  case CameraBarAction.removeDarts:
                    onRemoveDarts();
                  case CameraBarAction.stop:
                    onStop();
                }
              },
              itemBuilder: (_) => [
                _item(
                  CameraBarAction.reAim,
                  const Icon(Icons.gps_not_fixed),
                  l10n.autoScorerReAim,
                ),
                _item(
                  CameraBarAction.removeDarts,
                  const _PulledDartIcon(),
                  l10n.autoScorerRemoveDarts,
                ),
                _item(
                  CameraBarAction.stop,
                  const Icon(Icons.stop_circle_outlined),
                  l10n.autoScorerStop,
                ),
              ],
            ),
          ],
        ),
        // Re-aiming is the way OUT of a lost calibration, so it stays one tap
        // while that alert is up (#761) — burying the recovery in a menu at the
        // exact moment it is needed would be worse than the icon wall this
        // replaces.
        //
        // Its OWN line, not a trailing button in the row above: measured at a
        // real row width, a labelled re-aim takes 237-378px depending on the
        // locale and squeezes the status chip to nothing in six of the seven —
        // the chip that is at that very moment saying the board was lost. An
        // unlabelled icon would have fitted, and would have put back exactly
        // the mute button this issue exists to remove.
        if (lost)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: scheme.surface,
                side: BorderSide(
                  color: scheme.error,
                  width: AppTheme.outlineWidth,
                ),
              ),
              onPressed: onReAim,
              icon: const Icon(Icons.gps_not_fixed),
              label: Text(l10n.autoScorerReAim),
            ),
          ),
      ],
    );
  }

  PopupMenuItem<CameraBarAction> _item(
    CameraBarAction value,
    Widget icon,
    String label,
  ) => PopupMenuItem(
    value: value,
    height: _itemHeight,
    child: Row(
      children: [icon, const SizedBox(width: 14), Flexible(child: Text(label))],
    ),
  );
}

/// A dart held by its flight: no Material icon says "take the darts out".
class _PulledDartIcon extends StatelessWidget {
  const _PulledDartIcon();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(24),
    painter: _PulledDartPainter(Theme.of(context).colorScheme.onSurface),
  );
}

class _PulledDartPainter extends CustomPainter {
  const _PulledDartPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(const Offset(5, 20), const Offset(15, 10), stroke)
      ..drawLine(const Offset(13, 4), const Offset(20, 11), stroke)
      ..drawLine(const Offset(11, 9), const Offset(15, 13), stroke);
  }

  @override
  bool shouldRepaint(_PulledDartPainter old) => old.color != color;
}

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// How long the highlight pulse runs when the count goes up (#742, design S2.4).
///
/// Long enough to be noticed at the oche out of the corner of an eye, short
/// enough to be over before the player throws again. Deliberately NOT a
/// SnackBar: manual entry happens up to three times per turn, and three
/// snackbars per turn would cover the board and fight the existing
/// correction/export ones.
///
/// Shorter than the dart band's own flash (#762): that one has to catch a
/// player looking at the board, this one sits under their thumb.
const Duration kContributionPulseDuration = Duration(milliseconds: 600);

/// Compact "training photos captured this game" counter for the in-game camera
/// bar row (#742, design S2.3).
///
/// The capture on manual entry (#537) is otherwise completely silent, so the
/// player has no reason to believe that playing with an unrecognised board is
/// worth anything. This is the acknowledgement: it counts, and it pulses as it
/// increments.
///
/// It is the running total, and it is the recap the band's own flash (#762)
/// points back to, so it reads as a thing at rest — a bordered badge — instead
/// of a stray number in the chrome.
///
/// Pure UI — the caller owns the count (the session counts its own successful
/// persists) and decides whether to show it at all: it must be absent when
/// recording is off.
class ContributionCounter extends StatefulWidget {
  const ContributionCounter({super.key, required this.count});

  /// Frames persisted so far in this game — it accumulates across camera
  /// stop/start, so stopping the camera never appears to undo a contribution.
  final int count;

  @override
  State<ContributionCounter> createState() => _ContributionCounterState();
}

class _ContributionCounterState extends State<ContributionCounter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: kContributionPulseDuration,
  );

  @override
  void didUpdateWidget(covariant ContributionCounter old) {
    super.didUpdateWidget(old);
    // Only a rise is worth acknowledging — a reset (new camera session) is not
    // a contribution.
    if (widget.count > old.count) {
      _pulse
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final highlight = AppTheme.success(context);
    return Semantics(
      // One node reading the whole thing: the bare number inside would
      // otherwise be announced on its own, without saying what it counts.
      container: true,
      excludeSemantics: true,
      label: l10n.autoScorerContributionsSemantics(widget.count),
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, __) {
          // One triangular ramp: out to the highlight and back. `t` is 0 at
          // rest, so the counter sits in the ordinary chrome colours between
          // captures.
          final t = _pulse.value <= 0.5
              ? _pulse.value * 2
              : (1 - _pulse.value) * 2;
          final fg = Color.lerp(scheme.onSurfaceVariant, highlight, t)!;
          return Transform.scale(
            scale: 1 + 0.15 * t,
            child: Container(
              // 6, not the 8 the borderless version had: the resting border and
              // the bigger glyph together cost 4px of the row, and that row's
              // width belongs to the status chip (#767/#771 both had to win it
              // back). Measured at a real row width, this keeps the reinforced
              // counter the same size as the pale one it replaces.
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                // A resting border (and fill on paper) so the number is a countable thing
                // rather than loose chrome (#762); the pulse rides on top of it.
                color: Color.lerp(AppTheme.blockColor(scheme),
                    highlight.withValues(alpha: 0.28), t),
                border: AppTheme.lines(
                  scheme,
                  Border.all(color: Color.lerp(scheme.outline, highlight, t)!),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.photo_camera_back_outlined, size: 18, color: fg),
                  const SizedBox(width: 4),
                  Text(
                    StatFormatter.fmtInt(widget.count),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../domain/models/game_config.dart';

/// Compact status bar shown below the app header on game boards.
///
/// Displays: `[configLabel] · ROUND x [/ y] [· LEG x/y] | [total] [dart badges]`.
/// The trailing `| [total] [dart badges]` cluster is omitted when [showDarts]
/// is false (camera-first layouts, where the darts move to the prominent band).
///
/// The turn total is the visit's pin sum by default (Count-Up and the
/// checkout drills, where it is what the visit scored). X01 passes
/// [turnTotal], the visit's score drop, because a bust or darts thrown before
/// a double-in player gets in score less than their pins. Cricket passes
/// [turnMarks] instead, and games whose score is not the pin sum set
/// [showTurnTotal] false.
///
/// [configLabel] is game-type specific — e.g. `'501'` for X01 or `'Standard'`
/// for Cricket.
/// [totalRounds] is optional; when null the round denominator is omitted.
/// [currentLegIndex] and [maxLegs] are optional; when absent the leg section
/// is hidden (e.g. practice games have no leg concept). [maxLegs] is the most
/// legs the match can last (see `maxLegsInMatch`), not the legs needed to win.
class GameStatusBarWidget extends StatelessWidget {
  const GameStatusBarWidget({
    required this.configLabel,
    required this.roundInLeg,
    required this.currentTurnDarts,
    this.currentLegIndex,
    this.maxLegs,
    this.totalRounds,
    this.onDartTapped,
    this.tapEmptySlots = false,
    this.showDarts = true,
    this.turnBusted = false,
    this.turnTotal,
    this.turnMarks,
    this.showTurnTotal = true,
    super.key,
  });

  final String configLabel;
  final int? currentLegIndex;
  final int? maxLegs;
  final int roundInLeg;
  final int? totalRounds;
  final List<String> currentTurnDarts;

  /// When non-null, each thrown dart badge becomes tappable, invoking this
  /// with the dart's 0-based index in the turn — the entry point for per-dart
  /// correction (#376). Empty (not-yet-thrown) slots stay non-interactive
  /// unless [tapEmptySlots] is set. Pass null on completed/inactive turns to
  /// disable correction.
  final void Function(int index)? onDartTapped;

  /// Camera-first layout (#427): make the empty (not-yet-thrown) slots tappable
  /// too — they call [onDartTapped] so the board can open the manual-entry grid
  /// for a dart the camera missed. Default false keeps the manual layout's
  /// behaviour (only thrown darts are tappable, for correction).
  final bool tapEmptySlots;

  /// When false, the trailing cluster (separator, turn total, and the
  /// three dart slots) is omitted, leaving a metadata-only bar
  /// (`configLabel · ROUND · LEG`). Camera-first layouts set this false because
  /// the darts move to the prominent dart band; default true keeps the manual
  /// status bar unchanged.
  final bool showDarts;

  /// When true, the turn-points readout shows 0 instead of the raw dart sum —
  /// the visit has scored nothing so far: a busted turn, whose darts landed
  /// but scored nothing (#604), or a visit of misses only. Not a bust
  /// indicator on its own, so don't drive bust styling from it.
  final bool turnBusted;

  /// When non-null, the turn-points readout shows this value as-is instead of
  /// the pin sum (X01: what the visit scored, see `x01TurnTotal`). Takes
  /// precedence over [turnBusted]; [turnMarks] takes precedence over it.
  final int? turnTotal;

  /// Cricket: the marks scored in the current visit. When non-null the turn
  /// total reads `<marks> M` (the unit of the MPR next to it) instead of the
  /// pin sum, which is not a Cricket quantity.
  final int? turnMarks;

  /// When false, the turn total is hidden and only the dart badges remain —
  /// for games whose turn score is not the pin sum (Around the Clock, Bob's 27,
  /// Shanghai). Ignored when [showDarts] is false.
  final bool showTurnTotal;

  int get _turnSum => currentTurnDarts.isEmpty
      ? 0
      : currentTurnDarts
          // Empty-slot sentinels (engine padding for bust/checkout turns
          // with fewer than 3 real darts) must not contribute to the
          // turn score (#261). `Segment.parse('')` would throw / score 0
          // anyway, but filter explicitly to keep the intent obvious.
          .where((s) => s.isNotEmpty)
          .map((s) => Segment.parse(s).scoreValue)
          .fold(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final labelStyle = AppTextStyles.labelSmall.copyWith(
      color: cs.onSurfaceVariant,
      letterSpacing: 1.2,
      fontSize: 10,
    );
    final dot = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Container(
        width: 4,
        height: 4,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cs.outlineVariant.withValues(alpha: AppTheme.opacityStatusBarSeparator),
        ),
      ),
    );

    // A busted turn scored 0 — show 0, not the raw sum of the busted darts.
    final shownTotal =
        turnMarks ?? turnTotal ?? (turnBusted ? 0 : _turnSum);
    final turnTotalText =
        turnMarks != null ? l10n.gameTurnMarks(turnMarks!) : '$shownTotal';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow.withValues(alpha: AppTheme.opacityStatusBarBackground),
        border: Border(
          bottom: BorderSide(
            color: cs.outlineVariant.withValues(alpha: AppTheme.opacityGhostBorderLight),
          ),
        ),
      ),
      child: Row(
        children: [
          // The metadata yields to the dart cluster: at large text it scales
          // down on one line, so the dart badges (the entry point for
          // correction) are never pushed off-screen.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(configLabel, style: labelStyle),
                  dot,
                  Text(
                    totalRounds != null
                        ? l10n.gameRoundOf(roundInLeg, totalRounds!)
                        : l10n.gameRound(roundInLeg),
                    style: labelStyle,
                  ),
                  if (currentLegIndex != null && maxLegs != null) ...[
                    dot,
                    Text(l10n.gameLegOf(currentLegIndex! + 1, maxLegs!),
                        style: labelStyle),
                  ],
                ],
              ),
            ),
          ),
          if (showDarts) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: 1,
                height: 16,
                child: ColoredBox(
                  color: cs.outlineVariant.withValues(alpha: AppTheme.opacityGhostBorderStrong),
                ),
              ),
            ),
            if (showTurnTotal) ...[
              Text(
                turnTotalText,
                style: AppTextStyles.labelMedium.copyWith(
                  color: shownTotal > 0
                      ? cs.onSurfaceVariant.withValues(alpha: 0.8)
                      : cs.onSurfaceVariant.withValues(alpha: 0.2),
                ),
              ),
              const SizedBox(width: 8),
            ],
            for (int i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              // A minimum, not a fixed height: a badge grows with the text
              // size instead of being clipped vertically.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 20),
                child: Center(
                  // Checkout-practice engine pads bust/checkout turns with an
                  // empty-slot sentinel so `dartThrows.length` stays at 3 for
                  // its round counter invariants — render those as the
                  // "dart not thrown" placeholder, not as a phantom MISS
                  // (#261).
                  child: currentTurnDarts.length > i &&
                          currentTurnDarts[i].isNotEmpty
                      ? _DartBadge(
                          segment: currentTurnDarts[i],
                          onTap: onDartTapped == null
                              ? null
                              : () => onDartTapped!(i),
                        )
                      : tapEmptySlots && onDartTapped != null
                          // Camera-first: an empty slot is a tap target to enter a
                          // missed dart manually (the standard grid in a modal).
                          ? InkWell(
                              onTap: () => onDartTapped!(i),
                              customBorder: const CircleBorder(),
                              child: Icon(
                                Icons.add_circle_outline,
                                size: 16,
                                color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                                semanticLabel: l10n.gameEnterDartHint,
                              ),
                            )
                          : Icon(
                              Icons.navigation,
                              size: 14,
                              color: cs.onSurfaceVariant.withValues(alpha: 0.3),
                              semanticLabel: l10n.gameDartNotThrown,
                            ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DartBadge extends StatelessWidget {
  const _DartBadge({required this.segment, this.onTap});

  final String segment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: cs.primaryFixed.withValues(alpha: AppTheme.opacityGhostBorderLight),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        border: Border.all(
          color: cs.primaryFixed.withValues(alpha: AppTheme.opacityGhostBorderStrong),
        ),
      ),
      child: Text(
        segment,
        style: AppTextStyles.labelMedium.copyWith(
          color: AppTheme.boardAccent(context),
        ),
      ),
    );
    if (onTap == null) return badge;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: badge,
    );
  }
}

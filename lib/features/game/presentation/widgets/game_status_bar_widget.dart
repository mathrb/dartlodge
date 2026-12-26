import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/dashed_outline_widget.dart';
import '../../domain/models/game_config.dart';

/// Compact status bar shown below the app header on game boards.
///
/// Displays: `[configLabel]  Round x [/ y]  [Leg x / y]  [total] [dart badges]`.
/// The trailing `[total] [dart badges]` cluster is omitted when [showDarts]
/// is false (camera-first layouts, where the darts move to the prominent band).
///
/// The turn total is the visit's pin sum by default (Count-Up and the
/// checkout drills, where it is what the visit scored). Cricket passes
/// [turnMarks] instead. Games whose score is not the pin sum, and X01, whose
/// spotlight card shows what the visit scored, set [showTurnTotal] false.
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

  /// When false, the trailing cluster (turn total and the
  /// three dart slots) is omitted, leaving a metadata-only bar
  /// (configuration, round, leg). Camera-first layouts set this false because
  /// the darts move to the prominent dart band; default true keeps the manual
  /// status bar unchanged.
  final bool showDarts;

  /// When true, the turn-points readout shows 0 instead of the raw dart sum —
  /// the visit has scored nothing so far: a busted turn, whose darts landed
  /// but scored nothing (#604), or a visit of misses only. Not a bust
  /// indicator on its own, so don't drive bust styling from it.
  final bool turnBusted;

  /// When non-null, the turn-points readout shows this value as-is instead of
  /// the pin sum (Catch 40, see `catch40VisitTotal`). Takes precedence over
  /// [turnBusted]; [turnMarks] takes precedence over it.
  final int? turnTotal;

  /// Cricket: the marks scored in the current visit. When non-null the turn
  /// total reads `<marks> M` (the unit of the MPR next to it) instead of the
  /// pin sum, which is not a Cricket quantity. Hidden on a phone narrower than
  /// 400 dp.
  final int? turnMarks;

  /// When false, the turn total is hidden and only the dart badges remain —
  /// for games whose turn score is not the pin sum (Around the Clock, Bob's 27,
  /// Shanghai) or is shown elsewhere (X01). Ignored when [showDarts] is false.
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
    );
    // On a narrow phone the metadata needs the room more than the margins do.
    final narrow = MediaQuery.sizeOf(context).width < 400;
    final gap = SizedBox(width: narrow ? 10 : 14);
    // On Cricket the marks of the visit are already on the board: they give
    // their room to the round and the legs.
    final showTotal = showTurnTotal && !(narrow && turnMarks != null);

    // A busted turn scored 0 — show 0, not the raw sum of the busted darts.
    final shownTotal =
        turnMarks ?? turnTotal ?? (turnBusted ? 0 : _turnSum);
    final turnTotalText =
        turnMarks != null ? l10n.gameTurnMarks(turnMarks!) : '$shownTotal';

    return Container(
      constraints: BoxConstraints(
        minHeight: !showDarts && AppHeader.compactOf(context) ? 34 : 40,
      ),
      // The dart slots bring their own touch margin, vertically and on the
      // right.
      padding: showDarts
          ? EdgeInsets.only(left: narrow ? 16 : 24, right: 13)
          : const EdgeInsets.fromLTRB(24, 4, 16, 4),
      decoration: BoxDecoration(
        border: AppTheme.lines(cs, Border(
          bottom: AppTheme.outline(cs),
        )),
      ),
      child: Row(
        children: [
          // The metadata yields to the dart cluster: at large text it scales
          // down on one line, so the dart badges (the entry point for
          // correction) are never pushed off-screen.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(configLabel, style: labelStyle),
                  gap,
                  Text(
                    totalRounds != null
                        ? l10n.gameRoundOf(roundInLeg, totalRounds!)
                        : l10n.gameRound(roundInLeg),
                    style: labelStyle,
                  ),
                  if (currentLegIndex != null && maxLegs != null) ...[
                    gap,
                    Text(l10n.gameLegOf(currentLegIndex! + 1, maxLegs!),
                        style: labelStyle),
                  ],
                ],
              ),
            ),
          ),
          if (showDarts) ...[
            const SizedBox(width: 12),
            if (showTotal) ...[
              Text(
                turnTotalText,
                style: AppTextStyles.labelMedium.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
            ],
            for (int i = 0; i < 3; i++)
              _DartSlot(
                segment: i < currentTurnDarts.length ? currentTurnDarts[i] : '',
                onTap: onDartTapped == null ? null : () => onDartTapped!(i),
                tapEmpty: tapEmptySlots,
                minWidth: narrow && showTotal ? 36 : 44,
              ),
          ],
        ],
      ),
    );
  }
}

/// One dart of the visit: a tone badge once thrown, a dashed outline before.
/// Its touch area is the whole height of the bar and half of the gap on each
/// side.
class _DartSlot extends StatelessWidget {
  const _DartSlot({
    required this.segment,
    required this.onTap,
    required this.tapEmpty,
    required this.minWidth,
  });

  /// `''` for a dart not thrown. The Checkout Practice engine also pads
  /// bust/checkout visits with it so `dartThrows.length` stays at 3: those
  /// are placeholders too, not phantom MISS badges (#261).
  final String segment;
  final VoidCallback? onTap;
  final bool tapEmpty;
  final double minWidth;

  static const double _gap = 6;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final thrown = segment.isNotEmpty;
    final action = thrown || tapEmpty ? onTap : null;

    // A minimum, not a fixed size: a badge grows with the text size instead of
    // being clipped.
    Widget badge = Container(
      constraints: BoxConstraints(minWidth: minWidth, minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: thrown
            ? Text(
                segment,
                maxLines: 1,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: cs.onSurface,
                ),
              )
            : action != null
            ? Icon(
                Icons.add,
                size: 18,
                color: cs.onSurfaceVariant,
                semanticLabel: l10n.gameEnterDartHint,
              )
            : Semantics(label: l10n.gameDartNotThrown),
      ),
    );
    badge = thrown
        // Ink, not a filled Container, which would hide the ripple.
        ? Ink(
            // The outline must not add to the size: an empty slot has the same.
            padding: EdgeInsets.zero,
            decoration: ShapeDecoration(
              color: AppTheme.blockColor(cs),
              shape: AppTheme.blockShape(cs, radius: AppTheme.radiusSmall),
            ),
            child: badge,
          )
        : DashedOutlineWidget(radius: AppTheme.radiusSmall, child: badge);
    return InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppHeader.compactOf(context) ? 40 : 48,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _gap / 2),
          child: Center(widthFactor: 1, heightFactor: 1, child: badge),
        ),
      ),
    );
  }
}

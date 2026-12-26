import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/app_header.dart';
import 'active_player_name_widget.dart';
import 'animated_score_numeral.dart';
import 'score_numeral_fit.dart';

/// The active player's card on the manual X01 and Count-Up boards (DESIGN_SYSTEM.md §3.2,
/// "X01 manual board"): the remaining score and the running visit total read
/// together, in one glance, with the checkout route inside the card.
///
/// - Line 1: the name, then `PPR 58.4` (plus `· Legs 1` in a multi-leg match).
/// - Line 2: the remaining score, and the visit total at the right edge, or
///   BUST in the error colour once the visit busted.
/// - Line 3: the checkout label and the reachable route, at a fixed height so
///   the card never jumps; the label alone when there is no route to show.
///
/// Game-state-free: the board passes plain, pre-formatted values.
class X01SpotlightCardWidget extends StatelessWidget {
  const X01SpotlightCardWidget({
    required this.name,
    required this.pprDisplay,
    required this.score,
    required this.turnTotal,
    required this.busted,
    this.checkoutRoute,
    required this.turnLabel,
    required this.bustLabel,
    this.checkoutLabel,
    required this.bustFlashAnim,
    this.legsWon,
    this.solo = false,
    this.sampleValues = const [],
    super.key,
  });

  final String name;

  /// Live PPR, already formatted (`'58.4'` or `'—'`).
  final String pprDisplay;

  /// Legs-won readout (`'Legs 1'`); null in a single-leg game, hidden.
  final String? legsWon;

  final int score;

  /// The visit's running total ([x01TurnTotal]); shown unless [busted].
  final int turnTotal;
  final bool busted;

  /// The reachable checkout route, or null (label only).
  final String? checkoutRoute;

  /// Name of the visit total for screen readers.
  final String turnLabel;
  final String bustLabel;

  /// Label of the checkout line; null in a game without a checkout (Count-Up),
  /// where the card has no such line.
  final String? checkoutLabel;
  final Animation<double> bustFlashAnim;

  /// A solo game shows the remaining at `scoreActive`, otherwise at
  /// `scoreLarge` (`scoreMedium` on a short screen); each steps down until the numeral fits.
  final bool solo;

  /// Values the remaining numeral must fit (the starting score, so a 1001
  /// game sizes for 4 digits from the first dart).
  final Iterable<int> sampleValues;

  static const double _slotGap = 12;

  static final List<TextStyle> _ladder = [
    AppTextStyles.scoreActive,
    AppTextStyles.scoreLarge,
    AppTextStyles.scoreInactive,
    AppTextStyles.scoreMedium,
    AppTextStyles.scoreSmall,
    AppTextStyles.scoreCompact,
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final compact = AppHeader.compactOf(context);
    final header = ['PPR $pprDisplay', ?legsWon].join(' · ');

    return AnimatedBuilder(
      animation: bustFlashAnim,
      // A bust turns the outline to the error colour for a moment (§10.5).
      builder: (context, child) => Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: compact ? 6 : 10,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          border: AppTheme.lines(
            cs,
            Border.all(
              color: Color.lerp(cs.primary, cs.error, bustFlashAnim.value)!,
              width: AppTheme.outlineWidthStrong,
            ),
          ),
        ),
        child: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            // The PPR readout sits at the right edge.
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: ActivePlayerNameWidget(name: name, fontSize: 16)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  header,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 0 : 4),
          ListenableBuilder(
            // Numerals are measured, so re-measure once the font loads.
            listenable: PaintingBinding.instance.systemFonts,
            builder: (context, _) => LayoutBuilder(
              builder: (context, constraints) =>
                  _scoreLine(context, constraints.maxWidth, compact),
            ),
          ),
          if (checkoutLabel != null) ...[
            SizedBox(height: compact ? 4 : 8),
            SizedBox(
              // Fixed for a given text size, so the card does not jump
              // when a route appears; it grows with large text.
              height: MediaQuery.textScalerOf(context).scale(compact ? 24 : 28),
              child: Row(
                children: [
                  Text(
                    checkoutLabel!,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (checkoutRoute != null)
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          checkoutRoute!.replaceAll(' · ', ' '),
                          semanticsLabel: checkoutRoute,
                          maxLines: 1,
                          softWrap: false,
                          textScaler: AppTheme.scoreNumeralTextScaler(context),
                          style:
                              (compact
                                      ? AppTextStyles.scoreChip
                                      : AppTextStyles.scoreCompact)
                                  .copyWith(
                                    wordSpacing: 8,
                                    color: cs.onSurface,
                                  ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _scoreLine(BuildContext context, double width, bool compact) {
    final cs = Theme.of(context).colorScheme;
    final turnStyle = compact
        ? AppTextStyles.scoreSmall
        : AppTextStyles.scoreSlot;
    final turnText = busted ? bustLabel : '$turnTotal';
    // The visit slot is sized for its widest content, so the remaining keeps
    // its size whatever the visit total is.
    final slotWidth = [
      scoreNumeralWidth(
        context,
        turnStyle,
        widestScoreNumeral(context, const []),
      ),
      scoreNumeralWidth(context, turnStyle, bustLabel),
    ].reduce((a, b) => a > b ? a : b);
    final sample = widestScoreNumeral(context, [score, ...sampleValues]);
    final available = width.isFinite
        ? width - slotWidth - _slotGap
        : double.infinity;
    final preferred = compact
        ? AppTextStyles.scoreMedium
        : solo
        ? AppTextStyles.scoreActive
        : AppTextStyles.scoreLarge;
    final scoreStyle =
        fitScoreStyle(context, _ladder, preferred, sample, available) ??
        _ladder.last;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: AnimatedScoreNumeral(
              score: score,
              style: scoreStyle.copyWith(
                // Digits have no descender: a tight line keeps the card low.
                height: 0.9,
                color: cs.onSurface,
              ),
            ),
          ),
        ),
        const SizedBox(width: _slotGap),
        SizedBox(
          width: slotWidth,
          child: Semantics(
            // On screen, its place and colour tell what it is.
            label: turnLabel,
            child: Text(
              turnText,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              textScaler: AppTheme.scoreNumeralTextScaler(context),
              style: turnStyle.copyWith(
                color: busted
                    ? cs.error
                    : turnTotal > 0
                    ? cs.primary
                    : cs.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import 'animated_score_numeral.dart';
import 'score_numeral_fit.dart';

/// The active player's card on the manual X01 board (DESIGN_SYSTEM.md §3.2,
/// "X01 manual board"): the remaining score and the running visit total read
/// together, in one glance, with the checkout route inside the card.
///
/// - Line 1: the name, then `PPR 58.4` (plus `· LEGS 1` in a multi-leg match).
/// - Line 2: the remaining score | the TURN over-line above the visit total, or
///   BUST in the error colour once the visit busted.
/// - Line 3: the CHECKOUT label and the reachable route, at a fixed height so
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
    required this.checkoutRoute,
    required this.turnLabel,
    required this.bustLabel,
    required this.checkoutLabel,
    required this.bustFlashAnim,
    this.legsWon,
    this.solo = false,
    this.sampleValues = const [],
    super.key,
  });

  final String name;

  /// Live PPR, already formatted (`'58.4'` or `'—'`).
  final String pprDisplay;

  /// Legs-won readout (`'LEGS 1'`); null in a single-leg game, hidden.
  final String? legsWon;

  final int score;

  /// The visit's running total ([x01TurnTotal]); shown unless [busted].
  final int turnTotal;
  final bool busted;

  /// The reachable checkout route, or null (label only).
  final String? checkoutRoute;

  final String turnLabel;
  final String bustLabel;
  final String checkoutLabel;
  final Animation<double> bustFlashAnim;

  /// A solo game shows the remaining at `scoreActive` (80), otherwise at
  /// `scoreLarge` (64); either steps down until the numeral fits.
  final bool solo;

  /// Values the remaining numeral must fit (the starting score, so a 1001
  /// game sizes for 4 digits from the first dart).
  final Iterable<int> sampleValues;

  static const double _horizontalPadding = 12;
  static const double _borderWidth = 1;
  static const double _slotGap = 12;

  /// Height of the checkout line at 1.0x text, fixed whether a route shows
  /// or not.
  static const double checkoutLineHeight = 24;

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
    final accent = AppTheme.boardAccent(context);
    final header = ['PPR $pprDisplay', ?legsWon].join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(
          color: cs.primaryFixed.withValues(
            alpha: AppTheme.opacityGhostBorderStrong,
          ),
          width: _borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: AppTheme.opacityActiveCardShadow,
            ),
            blurRadius: 24,
            offset: const Offset(0, 4),
            spreadRadius: -4,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _horizontalPadding,
              8,
              _horizontalPadding,
              2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  // The PPR readout sits at the right edge.
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: accent,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        header,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                ListenableBuilder(
                  // Numerals are measured, so re-measure once the font loads.
                  listenable: PaintingBinding.instance.systemFonts,
                  builder: (context, _) => LayoutBuilder(
                    builder: (context, constraints) =>
                        _scoreLine(context, constraints.maxWidth),
                  ),
                ),
                SizedBox(
                  // Fixed for a given text size, so the card does not jump
                  // when a route appears; it grows with large text.
                  height: MediaQuery.textScalerOf(context)
                      .scale(checkoutLineHeight),
                  child: Row(
                    children: [
                      Text(
                        checkoutLabel,
                        style: AppTextStyles.labelSmall.copyWith(
                          // Dimmed while there is no route, still 3:1.
                          color: checkoutRoute != null
                              ? cs.onSurfaceVariant
                              : cs.onSurfaceVariant.withValues(alpha: 0.8),
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (checkoutRoute != null)
                        Expanded(
                          child: Text(
                            checkoutRoute!,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // The route is accent TEXT: the neon on dark,
                            // `primary` on light.
                            style: AppTextStyles.headlineSmall.copyWith(
                              color: accent,
                              height: 1.2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Active-seat cue, as on the old active card.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(width: 4, color: cs.primaryFixed),
          ),
          AnimatedBuilder(
            animation: bustFlashAnim,
            builder: (context, _) {
              if (bustFlashAnim.value == 0.0) return const SizedBox.shrink();
              return Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      color: cs.errorContainer.withValues(
                        alpha: bustFlashAnim.value * 0.12,
                      ),
                      border: Border.all(
                        color: cs.error.withValues(alpha: bustFlashAnim.value),
                        width: 3,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _scoreLine(BuildContext context, double width) {
    final cs = Theme.of(context).colorScheme;
    final turnStyle = AppTextStyles.scoreMedium;
    final turnText = busted ? bustLabel : '$turnTotal';
    // The TURN slot is sized for its widest content, so the remaining keeps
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
    final preferred = solo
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
                color: cs.onSurface,
                shadows: [
                  Shadow(
                    color: cs.primaryFixed.withValues(
                      alpha: AppTheme.opacityScoreNumeralShadow,
                    ),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: _slotGap),
        SizedBox(
          width: slotWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                turnLabel,
                maxLines: 1,
                style: AppTextStyles.labelSmall.copyWith(
                  color: cs.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                turnText,
                maxLines: 1,
                softWrap: false,
                textScaler: AppTheme.scoreNumeralTextScaler(context),
                style: turnStyle.copyWith(
                  height: 1.0,
                  color: busted
                      ? cs.error
                      : turnTotal > 0
                      ? AppTheme.boardAccent(context)
                      : cs.onSurfaceVariant.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

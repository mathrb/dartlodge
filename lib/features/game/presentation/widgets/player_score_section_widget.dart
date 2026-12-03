import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../domain/models/game_state.dart';
import 'animated_score_numeral.dart';
import 'legs_won_label.dart';
import 'live_average.dart';
import 'score_numeral_fit.dart';
import 'x01_turn_total.dart';

class PlayerScoreSectionWidget extends StatelessWidget {
  const PlayerScoreSectionWidget({
    required this.gameState,
    required this.bustFlashAnim,
    super.key,
  });

  final GameState gameState;
  final Animation<double> bustFlashAnim;

  // Live PPR shared with the camera-first layout (#696). The widget's only
  // caller is the Count-Up board, so it uses the Count-Up (pin-sum) figure.
  String _pprDisplay(CompetitorState cs) => countUpLivePprDisplay(cs);

  static const double _sidePadding = 16;
  static const double _gap = 12;

  /// Card padding left and right of the content. Rows of 3+ cards use 6
  /// (still clear of the 4 dp active accent bar) so a 3-digit `scoreSmall`
  /// numeral fits a quarter of a 412 dp screen.
  static double _cardHorizontalPadding(int count) => count <= 2 ? 12 : 6;

  /// Score tokens from largest to smallest (DESIGN_SYSTEM.md §3.2). A card
  /// starts at the token the player count asks for and steps down this
  /// ladder until its widest numeral fits the card.
  static final List<TextStyle> _ladder = [
    AppTextStyles.scoreActive,
    AppTextStyles.scoreLarge,
    AppTextStyles.scoreInactive,
    AppTextStyles.scoreMedium,
    AppTextStyles.scoreSmall,
    AppTextStyles.scoreCompact,
  ];

  TextStyle _preferredActiveStyle() {
    final n = gameState.competitors.length;
    if (n == 1) return AppTextStyles.scoreActive;
    if (n == 2) return AppTextStyles.scoreLarge;
    if (n <= 4) return AppTextStyles.scoreMedium;
    return AppTextStyles.scoreSmall;
  }

  TextStyle _preferredInactiveStyle() {
    final n = gameState.competitors.length;
    if (n == 1) return AppTextStyles.scoreInactive;
    if (n == 2) return AppTextStyles.scoreMedium;
    return AppTextStyles.scoreSmall;
  }

  /// The widest numeral any card in this game shows (see
  /// [widestScoreNumeral]): scores and starting scores alike.
  String _widestNumeral(BuildContext context) => widestScoreNumeral(context, [
    for (final c in gameState.competitors) ...[c.score, c.startingScore],
  ]);

  /// Width left for the numeral in each card when [perRow] cards share a
  /// row of [rowWidth]: the card minus its padding and its 1 dp border
  /// (a decorated Container insets its child by the border width).
  double _contentWidth(double rowWidth, int perRow) {
    final card = (rowWidth - _gap * (perRow - 1)) / perRow;
    return card -
        2 *
            (_cardHorizontalPadding(gameState.competitors.length) +
                _PlayerCard.borderWidth);
  }

  static TextStyle? _fit(
    BuildContext context,
    TextStyle preferred,
    String sample,
    double width,
  ) => fitScoreStyle(context, _ladder, preferred, sample, width);

  // A busted X01 visit scored 0: show 0, not the raw sum of its darts.
  int _roundSum(CompetitorState cs, bool isActive) {
    if (!isActive || x01TurnScoredZero(gameState)) return 0;
    return turnPinSum(gameState);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_sidePadding, 12, _sidePadding, 0),
      // Numerals are measured, so re-measure once the bundled font loads.
      child: ListenableBuilder(
        listenable: PaintingBinding.instance.systemFonts,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) =>
              _buildRows(context, constraints.maxWidth),
        ),
      ),
    );
  }

  /// Score numerals never shrink to fit (DESIGN_SYSTEM §3.2): each card
  /// gets the largest token that fits its width, down to `scoreCompact`.
  /// When even that does not fit one row, the cards wrap onto more rows
  /// (5-6 players on a phone) instead of clipping the last digits.
  Widget _buildRows(BuildContext context, double rowWidth) {
    final count = gameState.competitors.length;
    final sample = _widestNumeral(context);
    final floor = _ladder.last;
    final floorWidth = scoreNumeralWidth(context, floor, sample);

    var perRow = count;
    if (rowWidth.isFinite) {
      var rows = 1;
      while (perRow > 1 && floorWidth > _contentWidth(rowWidth, perRow)) {
        rows++;
        perRow = (count / rows).ceil();
      }
    }
    final width = rowWidth.isFinite
        ? _contentWidth(rowWidth, perRow)
        : double.infinity;
    final activeStyle =
        _fit(context, _preferredActiveStyle(), sample, width) ?? floor;
    final inactiveStyle =
        _fit(context, _preferredInactiveStyle(), sample, width) ?? floor;

    Widget card(int i) {
      final isActive = i == gameState.currentTurnIndex;
      final competitor = gameState.competitors[i];
      return _PlayerCard(
        competitor: competitor,
        isActive: isActive,
        scoreStyle: isActive ? activeStyle : inactiveStyle,
        horizontalPadding: _cardHorizontalPadding(count),
        roundSum: _roundSum(competitor, isActive),
        pprDisplay: _pprDisplay(competitor),
        legsWon: legsWonLabel(context, gameState, competitor),
        bustFlashAnim: bustFlashAnim,
      );
    }

    Widget row(int start) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int slot = 0; slot < perRow; slot++) ...[
          if (slot > 0) const SizedBox(width: _gap),
          // A short last row keeps the card width of the rows above.
          Expanded(
            child: start + slot < count
                ? card(start + slot)
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );

    if (perRow >= count) return row(0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int start = 0; start < count; start += perRow) ...[
          if (start > 0) const SizedBox(height: _gap),
          row(start),
        ],
      ],
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.competitor,
    required this.isActive,
    required this.scoreStyle,
    required this.horizontalPadding,
    required this.roundSum,
    required this.pprDisplay,
    required this.legsWon,
    required this.bustFlashAnim,
  });

  final CompetitorState competitor;
  final bool isActive;
  final TextStyle scoreStyle;
  final double horizontalPadding;
  final int roundSum;
  final String pprDisplay;

  /// Legs-won readout (`'LEGS 1'`); null in a single-leg game, where it is
  /// hidden.
  final String? legsWon;
  final Animation<double> bustFlashAnim;

  /// Width of the card's border, which insets its content.
  static const double borderWidth = 1;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final card = Container(
      decoration: BoxDecoration(
        color: isActive ? cs.surfaceContainerLow : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(
          color: isActive
              ? cs.primaryFixed.withValues(
                  alpha: AppTheme.opacityGhostBorderStrong,
                )
              : cs.outlineVariant.withValues(
                  alpha: AppTheme.opacityGhostBorderLight,
                ),
          width: borderWidth,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: AppTheme.opacityActiveCardShadow,
                  ),
                  blurRadius: 24,
                  offset: const Offset(0, 4),
                  spreadRadius: -4,
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            competitor.name.toUpperCase(),
                            style: AppTextStyles.labelMedium.copyWith(
                              color: isActive
                                  ? AppTheme.boardAccent(context)
                                  : cs.onSurfaceVariant,
                              letterSpacing: 1.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          // Match score in a multi-leg game, under the name.
                          if (legsWon != null)
                            Text(
                              legsWon!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'PPR',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: cs.onSurfaceVariant,
                            fontSize: 8,
                          ),
                        ),
                        Text(
                          pprDisplay,
                          style: AppTextStyles.labelMedium.copyWith(
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (isActive)
                  Text(
                    '$roundSum',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: roundSum > 0
                          ? AppTheme.boardAccent(context, darkAlpha: 0.7)
                          : cs.onSurfaceVariant.withValues(alpha: 0.25),
                    ),
                  ),
                AnimatedScoreNumeral(
                  score: competitor.score,
                  style: scoreStyle.copyWith(
                    color: isActive ? cs.onSurface : cs.onSurfaceVariant,
                    shadows: isActive
                        ? [
                            Shadow(
                              color: cs.primaryFixed.withValues(
                                alpha: AppTheme.opacityScoreNumeralShadow,
                              ),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                ),
              ],
            ),
          ),
          if (isActive)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(width: 4, color: cs.primaryFixed),
            ),
          if (isActive)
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
                          color: cs.error.withValues(
                            alpha: bustFlashAnim.value,
                          ),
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
    return isActive ? card : Opacity(opacity: 0.7, child: card);
  }
}

import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/game_state.dart';
import 'legs_won_label.dart';
import 'live_average.dart';
import 'x01_turn_total.dart';

class PlayerScoreSectionWidget extends StatelessWidget {
  const PlayerScoreSectionWidget({
    required this.gameState,
    required this.bustFlashAnim,
    super.key,
  });

  final GameState gameState;
  final Animation<double> bustFlashAnim;

  // Live PPR shared with the camera-first layout (#696, #246/#247).
  String _pprDisplay(CompetitorState cs) => x01LivePprDisplay(cs);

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

  /// The widest numeral any card in this game shows: its widest digit,
  /// repeated at least 3 times, more when a score or a starting score is
  /// longer (1001, Count-Up past 999). Every card measures the same sample,
  /// so cards of the same kind keep the same size, and the size does not
  /// jump as a score drops below 100.
  String _widestNumeral(BuildContext context) {
    var digits = 3;
    for (final c in gameState.competitors) {
      for (final v in [c.score, c.startingScore]) {
        final len = '${v.abs()}'.length;
        if (len > digits) digits = len;
      }
    }
    var widest = '0';
    var widestWidth = 0.0;
    for (var d = 0; d <= 9; d++) {
      final w = _numeralWidth(context, AppTextStyles.scoreMedium, '$d');
      if (w > widestWidth) {
        widest = '$d';
        widestWidth = w;
      }
    }
    return widest * digits;
  }

  static double _numeralWidth(
    BuildContext context,
    TextStyle style,
    String sample,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: sample, style: style),
      textDirection: Directionality.of(context),
      textScaler: AppTheme.scoreNumeralTextScaler(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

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

  /// The largest token, at most [preferred], whose [sample] fits [width];
  /// null when even the ladder's floor does not fit.
  static TextStyle? _fit(
    BuildContext context,
    TextStyle preferred,
    String sample,
    double width,
  ) {
    final start = _ladder.indexWhere((s) => s.fontSize == preferred.fontSize);
    for (final style in _ladder.skip(start < 0 ? 0 : start)) {
      if (_numeralWidth(context, style, sample) <= width) return style;
    }
    return null;
  }

  int _roundSum(CompetitorState cs, bool isActive) {
    if (!isActive) return 0;
    // A busted X01 visit scored 0 — show 0, not the raw sum of its darts.
    if (x01TurnScoredZero(gameState)) return 0;
    final n = gameState.dartsThrownInTurn;
    if (n == 0) return 0;
    final darts = cs.dartThrows.length < n
        ? cs.dartThrows
        : cs.dartThrows.sublist(cs.dartThrows.length - n);
    return darts
        .map((s) => Segment.parse(s).scoreValue)
        .fold(0, (a, b) => a + b);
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
    final floorWidth = _numeralWidth(context, floor, sample);

    var perRow = count;
    if (rowWidth.isFinite) {
      var rows = 1;
      while (perRow > 1 && floorWidth > _contentWidth(rowWidth, perRow)) {
        rows++;
        perRow = (count / rows).ceil();
      }
    }
    final width =
        rowWidth.isFinite ? _contentWidth(rowWidth, perRow) : double.infinity;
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
              ? cs.primaryFixed.withValues(alpha: AppTheme.opacityGhostBorderStrong)
              : cs.outlineVariant.withValues(alpha: AppTheme.opacityGhostBorderLight),
          width: borderWidth,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: AppTheme.opacityActiveCardShadow),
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
                          style: AppTextStyles.labelMedium
                              .copyWith(color: cs.onSurface),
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
                _AnimatedScore(
                  score: competitor.score,
                  style: scoreStyle.copyWith(
                    color: isActive ? cs.onSurface : cs.onSurfaceVariant,
                    shadows: isActive
                        ? [
                            Shadow(
                              color: cs.primaryFixed.withValues(alpha: AppTheme.opacityScoreNumeralShadow),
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
              child: Container(
                width: 4,
                color: cs.primaryFixed,
              ),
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
                        color: cs.errorContainer
                            .withValues(alpha: bustFlashAnim.value * 0.12),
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
    return isActive ? card : Opacity(opacity: 0.7, child: card);
  }
}

class _AnimatedScore extends StatefulWidget {
  const _AnimatedScore({required this.score, required this.style});

  final int score;
  final TextStyle style;

  @override
  State<_AnimatedScore> createState() => _AnimatedScoreState();
}

class _AnimatedScoreState extends State<_AnimatedScore>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Tween<double> _tween;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _tween = Tween<double>(
      begin: widget.score.toDouble(),
      end: widget.score.toDouble(),
    );
    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(_AnimatedScore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score != widget.score) {
      _tween = Tween<double>(
        begin: oldWidget.score.toDouble(),
        end: widget.score.toDouble(),
      );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Score numerals never scale with the text size nor wrap (DESIGN_SYSTEM §13).
  Widget _numeral(BuildContext context, int value) => Text(
        '$value',
        style: widget.style,
        textScaler: AppTheme.scoreNumeralTextScaler(context),
        maxLines: 1,
        softWrap: false,
      );

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return _numeral(context, widget.score);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) =>
          _numeral(context, _tween.evaluate(_controller).round()),
    );
  }
}

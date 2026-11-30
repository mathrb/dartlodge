import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import 'score_numeral_fit.dart';

/// The non-active players on the manual X01 board, below the spotlight card
/// (DESIGN_SYSTEM.md §3.2, "X01 manual board"): one two-line chip per
/// opponent (name, then remaining score; plus the legs readout in a match),
/// in seat order without the active player, sharing one row.
///
/// The numeral prefers `scoreSmall` (36) with a single opponent and
/// `scoreCompact` (28) otherwise, and steps down to the `scoreChip` (24)
/// floor until it fits. Past the floor the chips wrap onto more rows instead
/// of clipping a digit.
///
/// Game-state-free: the board passes the pre-filtered opponents.
class X01OpponentChipsWidget extends StatelessWidget {
  const X01OpponentChipsWidget({
    required this.opponents,
    this.sampleValues = const [],
    super.key,
  });

  /// The non-active competitors in seat order: display name, remaining score
  /// and the legs-won readout (`'LEGS 1'`; null in a single-leg game).
  final List<({String name, int score, String? legs})> opponents;

  /// Values every chip numeral must fit (the starting score).
  final Iterable<int> sampleValues;

  static const double gap = 6;
  static const double _horizontalPadding = 6;
  static const double _borderWidth = 1;

  static final List<TextStyle> _ladder = [
    AppTextStyles.scoreSmall,
    AppTextStyles.scoreCompact,
    AppTextStyles.scoreChip,
  ];

  double _contentWidth(double rowWidth, int perRow) =>
      (rowWidth - gap * (perRow - 1)) / perRow -
      2 * (_horizontalPadding + _borderWidth);

  @override
  Widget build(BuildContext context) {
    if (opponents.isEmpty) return const SizedBox.shrink();
    return ListenableBuilder(
      // Numerals are measured, so re-measure once the bundled font loads.
      listenable: PaintingBinding.instance.systemFonts,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) =>
            _buildRows(context, constraints.maxWidth),
      ),
    );
  }

  Widget _buildRows(BuildContext context, double rowWidth) {
    final count = opponents.length;
    final sample = widestScoreNumeral(context, [
      for (final o in opponents) o.score,
      ...sampleValues,
    ]);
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
    final preferred = count == 1
        ? AppTextStyles.scoreSmall
        : AppTextStyles.scoreCompact;
    final style =
        fitScoreStyle(context, _ladder, preferred, sample, width) ?? floor;

    Widget row(int start) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int slot = 0; slot < perRow; slot++) ...[
          if (slot > 0) const SizedBox(width: gap),
          // A short last row keeps the chip width of the rows above.
          Expanded(
            child: start + slot < count
                ? _Chip(opponent: opponents[start + slot], style: style)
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
          if (start > 0) const SizedBox(height: gap),
          row(start),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.opponent, required this.style});

  final ({String name, int score, String? legs}) opponent;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: X01OpponentChipsWidget._horizontalPadding,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        border: Border.all(
          color: cs.outlineVariant.withValues(
            alpha: AppTheme.opacityGhostBorderLight,
          ),
          width: X01OpponentChipsWidget._borderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            opponent.name.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSmall.copyWith(
              color: cs.onSurfaceVariant,
              letterSpacing: 1.2,
              height: 1.2,
            ),
          ),
          Text(
            '${opponent.score}',
            maxLines: 1,
            softWrap: false,
            // Score numerals never scale with the text size (§13).
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            style: style.copyWith(color: cs.onSurfaceVariant, height: 1.0),
          ),
          if (opponent.legs != null)
            Text(
              opponent.legs!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

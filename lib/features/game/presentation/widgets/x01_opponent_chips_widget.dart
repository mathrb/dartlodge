import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import 'score_numeral_fit.dart';

/// One opponent of the active player: display name, remaining score, the live
/// PPR line (`'PPR 58.4'`; null to leave it out) and the legs-won readout
/// (`'Legs 1'`; null in a single-leg game).
typedef X01Opponent = ({String name, int score, String? ppr, String? legs});

/// The non-active players on an X01 board (DESIGN_SYSTEM.md §3.2): one two-line chip per
/// opponent (name, then remaining score; plus the PPR when given and the legs readout in
/// a match),
/// in seat order without the active player, sharing one row.
///
/// The numeral prefers `scoreSmall` (36) with a single opponent and
/// `scoreCompact` (28) otherwise, and steps down to the `scoreChip` (24)
/// floor until it fits; then the chips drop part of their side padding. Past
/// that they wrap onto more rows instead
/// of clipping a digit.
///
/// Game-state-free: the board passes the pre-filtered opponents.
class X01OpponentChipsWidget extends StatelessWidget {
  const X01OpponentChipsWidget({
    required this.opponents,
    this.sampleValues = const [],
    this.compact = false,
    this.roomy = false,
    super.key,
  });

  /// The non-active competitors in seat order.
  final List<X01Opponent> opponents;

  /// Values every chip numeral must fit (the starting score).
  final Iterable<int> sampleValues;

  /// Starts at the smallest numeral, on a short camera-first screen.
  final bool compact;

  /// Larger numerals and more padding: the manual board, without a camera to
  /// make room for.
  final bool roomy;

  static const double gap = 6;
  static const double _roomyGap = 10;
  static const double _roomyHorizontalPadding = 12;

  /// From this many opponents, names and side padding are a step smaller.
  static const int crowded = 5;
  static const double _crowdedNameSize = 14;
  static const double _crowdedHorizontalPadding = 4;
  static const double _horizontalPadding = 6;
  static const double _tightHorizontalPadding = 3;
  static const double _borderWidth = AppTheme.outlineWidth;

  static final TextStyle _roomyScore = AppTextStyles.scoreCompact.copyWith(
    fontSize: 32,
  );

  static final List<TextStyle> _ladder = [
    AppTextStyles.scoreSmall,
    _roomyScore,
    AppTextStyles.scoreCompact,
    AppTextStyles.scoreChip,
  ];

  bool get _spread => roomy && opponents.length < crowded;
  double get _gap => _spread ? _roomyGap : gap;

  double _contentWidth(double rowWidth, int perRow, double padding) =>
      (rowWidth - _gap * (perRow - 1)) / perRow -
      2 * (padding + _borderWidth);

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
    // Five opponents of 1001 at 360 dp only fit one row with less padding.
    final normalPadding = count >= crowded
        ? _crowdedHorizontalPadding
        : _spread
        ? _roomyHorizontalPadding
        : _horizontalPadding;
    final padding =
        rowWidth.isFinite &&
            floorWidth > _contentWidth(rowWidth, count, normalPadding)
        ? _tightHorizontalPadding
        : normalPadding;
    if (rowWidth.isFinite) {
      var rows = 1;
      while (perRow > 1 && 
          floorWidth > _contentWidth(rowWidth, perRow, padding)) {
        rows++;
        perRow = (count / rows).ceil();
      }
    }
    final width = rowWidth.isFinite
        ? _contentWidth(rowWidth, perRow, padding)
        : double.infinity;
    final preferred = compact
        ? AppTextStyles.scoreChip
        : count == 1
        ? AppTextStyles.scoreSmall
        : _spread
        ? _roomyScore
        : AppTextStyles.scoreCompact;
    final style =
        fitScoreStyle(context, _ladder, preferred, sample, width) ?? floor;

    Widget row(int start) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int slot = 0; slot < perRow; slot++) ...[
          if (slot > 0) SizedBox(width: _gap),
          // A short last row keeps the chip width of the rows above.
          Expanded(
            child: start + slot < count
                ? _Chip(
                    opponent: opponents[start + slot],
                    style: style,
                    padding: padding,
                    verticalPadding: roomy ? 5 : 3,
                    nameSize: count >= crowded ? _crowdedNameSize : null,
                  )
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
          if (start > 0) SizedBox(height: _gap),
          row(start),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.opponent,
    required this.style,
    required this.padding,
    required this.verticalPadding,
    this.nameSize,
  });

  final X01Opponent opponent;
  final TextStyle style;
  final double padding;
  final double verticalPadding;
  final double? nameSize;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: padding,
        vertical: verticalPadding,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: AppTheme.lines(cs, Border.all(
          color: cs.outline,
          width: X01OpponentChipsWidget._borderWidth,
        )),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            opponent.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSmall.copyWith(
              fontSize: nameSize,
              color: cs.onSurfaceVariant,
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
          for (final line in [?opponent.ppr, ?opponent.legs])
            Text(
              line,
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

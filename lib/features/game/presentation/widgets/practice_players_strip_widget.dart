import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import 'camera_first_density.dart';
import 'score_numeral_fit.dart';
import 'x01_opponent_chips_widget.dart';

/// The other players on a multi-player practice board (Around the Clock: their
/// target, Shanghai: their score), in the manual and the camera-first layouts.
///
/// One centred chip each, name and value on one line, as long as they all fit
/// the width; a row of equal two-line chips otherwise
/// ([X01OpponentChipsWidget]). The choice is made for the whole roster, so that
/// it does not change from one turn to the next.
///
/// Game-state-free: the board passes plain values.
class PracticePlayersStripWidget extends StatelessWidget {
  const PracticePlayersStripWidget({
    required this.players,
    required this.activeIndex,
    this.sampleValues = const [],
    super.key,
  });

  /// Every player in seat order: display name and progress value.
  final List<({String name, int value})> players;

  /// The player at the oche, shown by the hero and left out here.
  final int activeIndex;

  /// Values every chip must have room for.
  final Iterable<int> sampleValues;

  static const double _gap = 8;
  static const double _margin = 16;

  /// Distance to the screen edges and side padding of a chip; the second pair
  /// serves when the first one does not fit.
  static const List<(double, double)> _oneLineInsets = [(16, 14), (10, 8)];
  static const double _valueGap = 10;

  static final TextStyle _nameStyle = AppTextStyles.labelMedium.copyWith(
    height: 1.2,
  );

  @override
  Widget build(BuildContext context) {
    final others = [
      for (var i = 0; i < players.length; i++)
        if (i != activeIndex) players[i],
    ];
    if (others.isEmpty) return const SizedBox.shrink();
    final compact = CameraFirstDensity.compactOf(context);
    return ListenableBuilder(
      // Texts are measured, so measure again once the bundled font loads.
      listenable: PaintingBinding.instance.systemFonts,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final insets = _oneLineFit(context, constraints.maxWidth);
          if (insets != null) {
            final (margin, padding) = insets;
            return Padding(
              padding: EdgeInsets.fromLTRB(margin, compact ? 8 : 10, margin, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (i, p) in others.indexed) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    // Only a lone opponent with a very long name gives way.
                    Flexible(
                      flex: others.length == 1 ? 1 : 0,
                      child: _OneLineChip(
                        name: p.name,
                        value: p.value,
                        padding: padding,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }
          // Five chips reach further out, so that their names keep some room.
          final side = compact
              ? 8.0
              : others.length < X01OpponentChipsWidget.crowded
              ? _margin
              : 10.0;
          return Padding(
            padding: EdgeInsets.fromLTRB(side, compact ? 8 : 12, side, 0),
            child: X01OpponentChipsWidget(
              compact: compact,
              roomy: !compact,
              sampleValues: sampleValues,
              opponents: [
                for (final p in others)
                  (name: p.name, score: p.value, ppr: null, legs: null),
              ],
            ),
          );
        },
      ),
    );
  }

  /// The insets with which the widest chips this roster can show fit [width]
  /// side by side; null when they do not.
  (double, double)? _oneLineFit(BuildContext context, double width) {
    final count = players.length - 1;
    if (count == 1 || !width.isFinite) return _oneLineInsets.first;
    final digits = [
      for (final p in players) p.value,
      ...sampleValues,
    ].map((v) => '${v.abs()}'.length).reduce((a, b) => a > b ? a : b);
    final value = scoreNumeralWidth(
      context,
      AppTextStyles.scoreCompact,
      widestScoreNumeral(context, const [], minDigits: digits),
    );
    final names = [for (final p in players) _nameWidth(context, p.name)]
      ..sort((a, b) => b.compareTo(a));
    final texts =
        names.take(count).reduce((a, b) => a + b) +
        count * (_valueGap + value + 2 * AppTheme.outlineWidth) +
        (count - 1) * _gap;
    for (final (margin, padding) in _oneLineInsets) {
      if ((texts + count * 2 * padding).ceil() <= width - 2 * margin) {
        return (margin, padding);
      }
    }
    return null;
  }

  double _nameWidth(BuildContext context, String name) {
    final painter = TextPainter(
      text: TextSpan(text: name, style: _nameStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }
}

class _OneLineChip extends StatelessWidget {
  const _OneLineChip({
    required this.name,
    required this.value,
    required this.padding,
  });

  final String name;
  final int value;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: EdgeInsets.symmetric(horizontal: padding),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: AppTheme.lines(cs, Border.fromBorderSide(AppTheme.outline(cs))),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The name gives way, never the value.
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PracticePlayersStripWidget._nameStyle.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: PracticePlayersStripWidget._valueGap),
          Text(
            '$value',
            maxLines: 1,
            softWrap: false,
            // Score numerals never scale with the text size (§13).
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            style: AppTextStyles.scoreCompact.copyWith(
              color: cs.onSurfaceVariant,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

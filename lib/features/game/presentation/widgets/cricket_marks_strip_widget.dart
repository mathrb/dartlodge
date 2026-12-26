import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/utils/app_colors.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/chalk.dart';
import '../../../../core/widgets/chalk_bar_widget.dart';
import 'camera_first_density.dart';
import 'cricket_mark_painter.dart';
import 'cricket_player_colors.dart';
import 'score_numeral_fit.dart';

/// Per-player row data for [CricketMarksStripWidget]. [marks] is aligned to the
/// widget's `targets` list (one mark count per target). [legs] is the
/// legs-won readout (`'LEGS 1'`), null in a single-leg game (hidden).
typedef CricketMarksRow = ({
  String name,
  List<int> marks,
  int score,
  bool isActive,
  String mpr,
  String? legs,
});

/// At-distance marks grid shown in the camera-first Cricket layout (#444,
/// enlarged for the oche in #479): the player reads it from ~2.4 m, so marks
/// are painted glyphs with thick strokes ([CricketMarkPainter]) — at distance
/// it is stroke weight and colour that carry legibility, not font size.
///
/// Layout is flex-derived (no horizontal scroll): the 7 target columns share
/// the width remaining after the fixed name and score columns, so the grid
/// fits any phone width by construction.
///
/// The active row is highlighted (DESIGN_SYSTEM.md §2.4). Marks use the text
/// colour, a number without marks shows a dot. A **dead** target (closed by
/// every player) has its marks faded and a chalk bar drawn over them in the dark
/// theme, its header struck through in the light one: at a glance, nowhere
/// useful to aim.
///
/// Game-state-free: the board resolves `targets` (display order, 25 = Bull)
/// and each player's per-target [marks] / score, so the widget is testable in
/// isolation.
class CricketMarksStripWidget extends StatelessWidget {
  const CricketMarksStripWidget({
    required this.targets,
    required this.rows,
    this.showScore = true,
    super.key,
  });

  /// Targets in display order; 25 renders as the Bull column (`B`).
  final List<int> targets;

  /// One entry per competitor.
  final List<CricketMarksRow> rows;

  /// Whether to render the trailing score column (false for the no-score
  /// variant, which has no score).
  final bool showScore;

  static const double _nameWidth = 64;
  static const double _minScoreWidth = 60;
  static const double _outerPadding = 6;
  static const double _innerPadding = 10;

  int _marksAt(CricketMarksRow r, int i) =>
      i < r.marks.length ? r.marks[i] : 0;

  /// A target is dead when every player has closed it — nothing left to score.
  bool _isDead(int i) => rows.every((r) => _marksAt(r, i) >= 3);

  /// Accessibility / test handle for a mark cell.
  static String semanticsForMarks(int marks) => switch (marks) {
        <= 0 => 'no marks',
        1 => '1 mark',
        2 => '2 marks',
        _ => 'closed',
      };

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final compact = CameraFirstDensity.compactOf(context);
    // Rows and glyphs get smaller as players join, so that the grid keeps
    // fitting above the dart band and the camera.
    final (rowHeight, glyph, scoreSize, nameSize) = switch (rows.length) {
      <= 2 => compact ? (56.0, 28.0, 36.0, 16.0) : (76.0, 32.0, 46.0, 16.0),
      <= 4 => compact ? (40.0, 25.0, 30.0, 15.0) : (56.0, 28.0, 36.0, 16.0),
      _ => compact ? (33.0, 22.0, 30.0, 14.0) : (42.0, 25.0, 30.0, 15.0),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _outerPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final forTargetsAndScore =
              constraints.maxWidth - _innerPadding * 2 - _nameWidth;
          final (scoreStyle, scoreWidth) = _scoreFit(
            context,
            scoreSize,
            forTargetsAndScore,
            glyph,
          );
          final glyphSize = math.min(
            glyph,
            (forTargetsAndScore - scoreWidth) / targets.length,
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _header(context, compact: compact, scoreWidth: scoreWidth),
              Stack(
                children: [
                  Column(
                    children: [
                      for (final (i, r) in rows.indexed)
                        _row(
                          context,
                          r,
                          seat: i,
                          compact: compact,
                          height: rowHeight,
                          glyphSize: glyphSize,
                          nameSize: nameSize,
                          scoreStyle: scoreStyle,
                          scoreWidth: scoreWidth,
                        ),
                    ],
                  ),
                  if (targets.indexed.any((t) => _isDead(t.$1)))
                    Positioned.fill(child: _bars(scoreWidth)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// One score size for every row: the largest, from [preferred] down, whose
  /// widest numeral (at least three digits, §3.2) leaves the target columns
  /// as wide as their glyph.
  (TextStyle, double) _scoreFit(
    BuildContext context,
    double preferred,
    double available,
    double glyph,
  ) {
    if (!showScore) return (AppTextStyles.scoreSmall, 0);
    final sample = widestScoreNumeral(context, [for (final r in rows) r.score]);
    final maxWidth = math.max(_minScoreWidth, available - glyph * targets.length);
    final ladder = [
      for (final s in const [46, 36, 30, 28, 24])
        AppTextStyles.scoreMedium.copyWith(fontSize: s.toDouble()),
    ];
    final style =
        fitScoreStyle(
          context,
          ladder,
          AppTextStyles.scoreMedium.copyWith(fontSize: preferred),
          sample,
          maxWidth,
        ) ??
        ladder.last;
    return (
      style,
      math.max(_minScoreWidth, scoreNumeralWidth(context, style, sample)),
    );
  }

  Widget _header(
    BuildContext context, {
    required bool compact,
    required double scoreWidth,
  }) {
    final cs = Theme.of(context).colorScheme;
    final chalk = cs.brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _innerPadding,
        compact ? 6 : 12,
        _innerPadding,
        compact ? 2 : 6,
      ),
      child: Row(
        children: [
          const SizedBox(width: _nameWidth),
          for (var i = 0; i < targets.length; i++)
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    targets[i] == 25 ? 'B' : '${targets[i]}',
                    maxLines: 1,
                    style: AppTextStyles.segmentButton.copyWith(
                      fontSize: 22,
                      height: 1,
                      color: !_isDead(i)
                          ? cs.onSurface
                          : chalk
                          ? AppColorsDark.closed
                          : cs.outline,
                      decoration: _isDead(i) && !chalk
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          SizedBox(width: scoreWidth),
        ],
      ),
    );
  }

  /// One bar down the marks of each dead target, laid out as the rows are.
  Widget _bars(double scoreWidth) => IgnorePointer(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: _innerPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(width: _nameWidth),
          for (var i = 0; i < targets.length; i++)
            Expanded(
              child: ChalkBarWidget(
                visible: _isDead(i),
                direction: Axis.vertical,
                child: const SizedBox.expand(),
              ),
            ),
          SizedBox(width: scoreWidth),
        ],
      ),
    ),
  );

  Widget _row(
    BuildContext context,
    CricketMarksRow r, {
    required int seat,
    required bool compact,
    required double height,
    required double glyphSize,
    required double nameSize,
    required TextStyle scoreStyle,
    required double scoreWidth,
  }) {
    final colors = CricketPlayerColors.of(context, active: r.isActive);
    Widget secondary(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.labelSmall.copyWith(
        fontSize: 14,
        height: 1.15,
        color: colors.secondary,
      ),
    );
    // A third line needs a taller row; on a short screen the legs, which
    // decide the match, take the place of the MPR.
    final legsOnly = compact && r.legs != null;
    return Container(
      height: r.legs != null && !compact ? math.max(height, 52) : height,
      padding: const EdgeInsets.symmetric(horizontal: _innerPadding),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      ),
      // In front, so that it takes no room: the active row stays aligned with
      // the header and the other rows.
      foregroundDecoration: switch (colors.frame) {
        final color? => BoxDecoration(
          border: ChalkBorder(Border.all(color: color, width: 2)),
        ),
        null => null,
      },
      child: Row(
        children: [
          // The text lines sit in a fixed-height row: at a large system font
          // they scale down rather than overflowing; the width stays pinned
          // so a long name still ellipsizes (#801).
          SizedBox(
            width: _nameWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: _nameWidth - 4,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelMedium.copyWith(
                        fontSize: nameSize,
                        height: 1.15,
                        fontWeight: r.isActive
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: colors.name,
                      ),
                    ),
                    if (!legsOnly) secondary('MPR ${r.mpr}'),
                    if (r.legs != null) secondary(r.legs!),
                  ],
                ),
              ),
            ),
          ),
          for (var i = 0; i < targets.length; i++)
            Expanded(
              child: Center(
                child: Semantics(
                  label: semanticsForMarks(_marksAt(r, i)),
                  child: SizedBox.square(
                    dimension: glyphSize,
                    child: CustomPaint(
                      painter: CricketMarkPainter(
                        marks: _marksAt(r, i),
                        color: colors.forMark(
                          _marksAt(r, i),
                          dead: _isDead(i),
                        ),
                        chalkSeed:
                            Theme.of(context).brightness == Brightness.dark
                            ? targets[i] * 10 + seat
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (showScore)
            SizedBox(
              width: scoreWidth,
              child: Text(
                '${r.score}',
                textAlign: TextAlign.right,
                textScaler: AppTheme.scoreNumeralTextScaler(context),
                maxLines: 1,
                softWrap: false,
                style: scoreStyle.copyWith(color: colors.score),
              ),
            ),
        ],
      ),
    );
  }
}

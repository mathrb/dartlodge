import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_colors.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/chalk.dart';
import '../../../../core/widgets/chalk_bar_widget.dart';
import '../../domain/models/game_state.dart';
import 'cricket_mark_painter.dart';
import 'cricket_player_colors.dart';
import 'dot_row_widget.dart';
import 'game_key_widget.dart';
import 'legs_won_label.dart';
import 'live_average.dart';
import 'score_numeral_fit.dart';

String _cricketKey(int n) => n == 25 ? 'Bull' : '$n';

int _marksForPlayer(CompetitorState c, int n) =>
    c.marksPerNumber[_cricketKey(n)] ?? 0;

bool _isRowClosed(int n, GameState gs) =>
    gs.competitors.every((c) => _marksForPlayer(c, n) >= 3);

/// Manual Cricket board (DESIGN_SYSTEM.md §7.1): one narrow column of marks
/// per player on the left, the keys of each number on the right. The active
/// player's column is highlighted over its whole height (DESIGN_SYSTEM.md §2.4).
class CricketUnifiedTableWidget extends StatelessWidget {
  const CricketUnifiedTableWidget({
    super.key,
    required this.gameState,
    required this.onSegmentTapped,
    required this.onMiss,
    this.allowClosedRows = false,
  });

  final GameState gameState;
  final ValueChanged<String> onSegmentTapped;
  final VoidCallback onMiss;

  /// Correction mode (#590): keep closed-row input cells tappable so a dart
  /// that itself closed the number can be re-targeted. Live input leaves this
  /// false (you cannot score an already-closed number). The keys stay
  /// blocks, since they work, and still look closed.
  final bool allowClosedRows;

  /// Render order: the active 6 numbers descending, then Bull (25) last.
  /// Driven by `state.cricketTargets` so all target modes (fixed, random,
  /// crazy) use the same widget. Bull is implicit and always present.
  List<int> _renderOrder() {
    final sorted = [...gameState.cricketTargets]
      ..sort((a, b) => b.compareTo(a));
    return [...sorted, 25];
  }

  @override
  Widget build(BuildContext context) {
    final players = gameState.competitors;
    final active = CricketPlayerColors.of(context, active: true);
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _TableLayout.of(
          context,
          size: constraints.biggest,
          players: players,
        );
        return Padding(
          // The keys carry their own 2 dp on the right and at the bottom.
          padding: EdgeInsets.fromLTRB(
            layout.margin,
            0,
            layout.margin - _keyInset,
            6,
          ),
          child: Stack(
            // The chalk frame of the first column runs over the margin.
            clipBehavior: Clip.none,
            children: [
              // One fill for the whole column: per-cell fills would leave
              // hairline seams between the rows.
              PositionedDirectional(
                start: layout.columnWidth * gameState.currentTurnIndex,
                top: 0,
                bottom: 0,
                width: layout.columnWidth,
                child: ColoredBox(color: active.fill ?? Colors.transparent),
              ),
              Column(
                children: [
                  _HeaderRow(
                    gameState: gameState,
                    layout: layout,
                    onMiss: onMiss,
                  ),
                  for (final n in _renderOrder())
                    Expanded(
                      child: _NumberRow(
                        target: n,
                        gameState: gameState,
                        layout: layout,
                        allowClosedRows: allowClosedRows,
                        onSegmentTapped: onSegmentTapped,
                      ),
                    ),
                ],
              ),
              if (active.frame case final color?)
                PositionedDirectional(
                  start:
                      layout.columnWidth * gameState.currentTurnIndex -
                      layout.frameOutset,
                  top: _frameTop,
                  bottom: 0,
                  width: layout.columnWidth + layout.frameOutset * 2,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: ChalkBorder(
                          Border.all(color: color, width: layout.frameWidth),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

const double _keyInset = 2;

/// Keeps the chalk frame clear of the divider above the table.
const double _frameTop = 5;

/// Sizes that depend on the number of players and on the width.
class _TableLayout {
  const _TableLayout({
    required this.margin,
    required this.columnWidth,
    required this.keyGap,
    required this.headerHeight,
    required this.verticalNames,
    required this.maxNameExtent,
    required this.scoreStyle,
    required this.nameSize,
    required this.glyphSize,
    required this.frameWidth,
  });

  factory _TableLayout.of(
    BuildContext context, {
    required Size size,
    required List<CompetitorState> players,
  }) {
    final n = players.length;
    final verticalNames = n >= 5;
    final margin = verticalNames ? 8.0 : 16.0;
    final keyGap = verticalNames ? 6.0 : 8.0;
    // Dark theme: columns are a little wider, for the chalk frame that runs
    // between the active column and its neighbours.
    final chalk = Theme.of(context).brightness == Brightness.dark;
    final frameWidth = verticalNames ? 1.7 : 2.5;
    final frameRoom = !chalk ? 0.0 : (verticalNames ? 2.0 : 4.0);
    final ideal =
        frameRoom +
        switch (n) {
          <= 2 => 82.0,
          3 => 64.0,
          4 => 52.0,
          5 => 44.0,
          _ => 38.0,
        };
    // Three keys side by side keep a touch-sized width; six players on a
    // narrow phone go down to 40.
    final minKey = n >= 6 && size.width < 400 ? 40.0 : 48.0;
    final available =
        (size.width - margin * 2 + _keyInset - keyGap - minKey * 3) / n;
    final columnWidth = math.max(24.0, math.min(ideal, available));

    // One size for every player, the largest whose widest numeral fits the
    // column (§3.2). The last steps only serve scores of 1000 and more, or
    // six players on a narrow phone.
    final ladder = [
      for (final s in const [50, 40, 36, 32, 28, 24, 22, 20, 18, 16, 14])
        AppTextStyles.scoreMedium.copyWith(fontSize: s.toDouble()),
    ];
    final scoreStyle =
        fitScoreStyle(
          context,
          ladder,
          ladder.first,
          widestScoreNumeral(context, [for (final c in players) c.score]),
          columnWidth - frameRoom,
        ) ??
        ladder.last;

    return _TableLayout(
      margin: margin,
      columnWidth: columnWidth,
      keyGap: keyGap,
      // Landscape leaves no room to spare: the header takes what it needs.
      headerHeight: size.height < 360 ? 0 : (verticalNames ? 122 : 112),
      verticalNames: verticalNames,
      maxNameExtent: math.min(90, size.height * 0.2),
      scoreStyle: scoreStyle,
      nameSize: n <= 2 ? 17 : (n == 4 ? 14 : 16),
      glyphSize: math.min(columnWidth, n <= 2 ? 34 : (n <= 4 ? 28 : 25)),
      frameWidth: frameWidth,
    );
  }

  final double margin;
  final double columnWidth;

  /// Between the last column and the keys, whose inset comes on top.
  final double keyGap;

  /// Minimum: the header grows with the text size and the legs readout.
  final double headerHeight;
  final bool verticalNames;

  /// Room for a vertical name, which is cut past it: the header must not take
  /// the height of the keys when a name is long.
  final double maxNameExtent;
  final TextStyle scoreStyle;
  final double nameSize;
  final double glyphSize;

  /// Chalk frame of the active column.
  final double frameWidth;

  /// Puts the sides of the frame on the edges of the column.
  double get frameOutset => frameWidth / 2;
}

// ── Header row ────────────────────────────────────────────────────────────────

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.gameState,
    required this.layout,
    required this.onMiss,
  });

  final GameState gameState;
  final _TableLayout layout;
  final VoidCallback onMiss;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final miss = AppLocalizations.of(context).gameSegmentMiss;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: layout.headerHeight),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < gameState.competitors.length; i++)
              SizedBox(
                width: layout.columnWidth,
                child: _PlayerHeaderCell(
                  competitor: gameState.competitors[i],
                  isActive: i == gameState.currentTurnIndex,
                  // The targets of THIS game (Random/Crazy too), plus the
                  // implicit Bull, so the MPR counts the right marks (#320).
                  mpr: cricketLiveMprDisplay(
                    gameState.competitors[i],
                    targets: {...gameState.cricketTargets, 25},
                  ),
                  legsWon: legsWonLabel(
                    context,
                    gameState,
                    gameState.competitors[i],
                  ),
                  layout: layout,
                ),
              ),
            SizedBox(width: layout.keyGap),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: GameKeyWidget(
                  onTap: onMiss,
                  style: GameKeyStyle.outlined,
                  radius: AppTheme.radiusMedium,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      miss,
                      maxLines: 1,
                      style: AppTextStyles.segmentButton.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: cs.error,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerHeaderCell extends StatelessWidget {
  const _PlayerHeaderCell({
    required this.competitor,
    required this.isActive,
    required this.mpr,
    required this.legsWon,
    required this.layout,
  });

  final CompetitorState competitor;
  final bool isActive;
  final String mpr;

  /// Legs-won readout; null in a single-leg game, where it is hidden.
  final String? legsWon;
  final _TableLayout layout;

  @override
  Widget build(BuildContext context) {
    final colors = CricketPlayerColors.of(context, active: isActive);

    final score = Text(
      '${competitor.score}',
      style: layout.scoreStyle.copyWith(color: colors.score),
      // Score numerals never scale with the text size nor wrap
      // (DESIGN_SYSTEM §13).
      textScaler: AppTheme.scoreNumeralTextScaler(context),
      maxLines: 1,
      softWrap: false,
    );
    final name = Text(
      competitor.name,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.labelMedium.copyWith(
        fontSize: layout.nameSize,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: colors.name,
      ),
    );
    Widget secondary(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: AppTextStyles.labelSmall.copyWith(
          fontSize: 14,
          color: colors.secondary,
        ),
      ),
    );

    if (layout.verticalNames) {
      // No room for a name across the column: it reads bottom to top, and
      // the MPR gives way.
      return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: Column(
          children: [
            score,
            if (legsWon != null) secondary(legsWon!),
            const SizedBox(height: 4),
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: layout.maxNameExtent),
                  child: RotatedBox(quarterTurns: 3, child: name),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          score,
          const SizedBox(height: 4),
          // Only the name needs a margin: the score is fitted to the column.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: name,
          ),
          const SizedBox(height: 4),
          for (final text in ['MPR $mpr', ?legsWon])
            Padding(
              // At large text the labels of two players would touch. At normal
              // size a margin would shrink a 4-player MPR under 14 (§3.3).
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.textScalerOf(context).scale(14) > 14
                    ? 2
                    : 0,
              ),
              child: secondary(text),
            ),
        ],
      ),
    );
  }
}

// ── Number row ────────────────────────────────────────────────────────────────

class _NumberRow extends StatelessWidget {
  const _NumberRow({
    required this.target,
    required this.gameState,
    required this.layout,
    required this.allowClosedRows,
    required this.onSegmentTapped,
  });

  final int target;
  final GameState gameState;
  final _TableLayout layout;
  final bool allowClosedRows;
  final ValueChanged<String> onSegmentTapped;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dead = _isRowClosed(target, gameState);

    Widget key(String label, int multiplier, String segment, String semantic) =>
        Expanded(
          child: _InputKey(
            label: label,
            dotCount: multiplier,
            semanticLabel: semantic,
            dead: dead,
            onTap: dead && !allowClosedRows
                ? null
                : () => onSegmentTapped(segment),
          ),
        );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChalkBarWidget(
          visible: dead,
          child: Row(
            children: [
              for (var i = 0; i < gameState.competitors.length; i++)
                SizedBox(
                  width: layout.columnWidth,
                  child: _MarkCell(
                    marks: _marksForPlayer(gameState.competitors[i], target),
                    isActive: i == gameState.currentTurnIndex,
                    dead: dead,
                    size: layout.glyphSize,
                    seed: target * 10 + i,
                  ),
                ),
            ],
          ),
        ),
        SizedBox(width: layout.keyGap),
        if (target == 25) ...[
          key('25', 1, 'SB', l10n.gameSegmentSingleBull),
          key('50', 2, 'DB', l10n.gameSegmentDoubleBull),
        ] else ...[
          key('$target', 1, '$target', l10n.gameSegmentSingle(target)),
          key('$target', 2, 'D$target', l10n.gameSegmentDouble(target)),
          key('$target', 3, 'T$target', l10n.gameSegmentTriple(target)),
        ],
      ],
    );
  }
}

class _MarkCell extends StatelessWidget {
  const _MarkCell({
    required this.marks,
    required this.isActive,
    required this.dead,
    required this.size,
    required this.seed,
  });

  final int marks;
  final bool isActive;
  final bool dead;
  final double size;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final colors = CricketPlayerColors.of(context, active: isActive);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        // Square even in a row shorter than the glyph.
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: size, maxHeight: size),
          child: AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(
              painter: CricketMarkPainter(
                marks: marks,
                color: colors.forMark(marks, dead: dead),
                chalkSeed: Theme.of(context).brightness == Brightness.dark
                    ? seed
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InputKey extends StatelessWidget {
  const _InputKey({
    required this.label,
    required this.dotCount,
    required this.semanticLabel,
    required this.dead,
    required this.onTap,
  });

  final String label;
  final int dotCount;
  final String semanticLabel;

  /// Closed by everybody. Struck through in the light theme; in the dark one
  /// the chalk bar over the marks says it.
  final bool dead;

  /// Null on a dead number, except in a correction.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chalk = cs.brightness == Brightness.dark;
    // In a correction the key can be tapped, so it stays easy to read.
    final dotColor = dead && chalk && onTap == null
        ? AppColorsDark.closed
        : cs.onSurfaceVariant;
    return Semantics(
      label: semanticLabel,
      child: Tooltip(
        message: onTap == null
            ? AppLocalizations.of(context).gameNumberClosed
            : '',
        child: GameKeyWidget(
          onTap: onTap,
          style: onTap == null ? GameKeyStyle.bare : GameKeyStyle.tone,
          inset: _keyInset,
          // At large text the label and its dots scale down together on one
          // line instead of stacking "20" as "2" / "0".
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.segmentButton.copyWith(
                      fontSize: 23,
                      color: dead ? dotColor : cs.onSurface,
                      decoration: dead && !chalk
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                    maxLines: 1,
                    softWrap: false,
                  ),
                  const SizedBox(height: 4),
                  DotRow(count: dotCount, color: dotColor, size: 5, gap: 3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

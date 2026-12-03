import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../domain/models/game_state.dart';
import 'cricket_mark_painter.dart';
import 'legs_won_label.dart';
import 'live_average.dart';
import 'score_numeral_fit.dart';

// ── File-private helpers ──────────────────────────────────────────────────────

String _singleSegment(int n) => n == 25 ? 'SB' : '$n';
String _doubleSegment(int n) => n == 25 ? 'DB' : 'D$n';
String _tripleSegment(int n) => 'T$n';
String _cricketKey(int n) => n == 25 ? 'Bull' : '$n';

bool _isRowClosed(int n, GameState gs) =>
    gs.competitors.every((c) => (c.marksPerNumber[_cricketKey(n)] ?? 0) >= 3);

int _marksForPlayer(CompetitorState c, int n) =>
    c.marksPerNumber[_cricketKey(n)] ?? 0;

// ── Public widget ─────────────────────────────────────────────────────────────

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
  /// false (you cannot score an already-closed number). The closed *styling*
  /// is unaffected; only tappability (and the "closed" tooltip) relax.
  final bool allowClosedRows;

  /// Render order: the active 6 numbers descending, then Bull (25) last.
  /// Driven by `state.cricketTargets` so all target modes (fixed, random,
  /// crazy) use the same widget. Bull is implicit and always present.
  List<int> _renderOrder() {
    final sorted = [...gameState.cricketTargets]..sort((a, b) => b.compareTo(a));
    return [...sorted, 25];
  }

  @override
  Widget build(BuildContext context) {
    final numbers = _renderOrder();
    return Column(
      children: [
        _CricketHeaderRow(
          gameState: gameState,
          onMiss: onMiss,
        ),
        for (final n in numbers)
          Expanded(
            child: _CricketNumberRow(
              target: n,
              competitors: gameState.competitors,
              currentTurnIndex: gameState.currentTurnIndex,
              isRowClosed: _isRowClosed(n, gameState),
              isLocked: n != 25 && gameState.cricketLockedTargets.contains(n),
              allowClosedRows: allowClosedRows,
              onSegmentTapped: onSegmentTapped,
            ),
          ),
      ],
    );
  }
}

// ── Header row ────────────────────────────────────────────────────────────────

class _CricketHeaderRow extends StatelessWidget {
  const _CricketHeaderRow({
    required this.gameState,
    required this.onMiss,
  });

  final GameState gameState;
  final VoidCallback onMiss;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Active cricket targets + implicit Bull 25; passed to each header cell so
    // MPR counts marks on the game's actual target set (Random/Crazy as well
    // as Fixed).
    final activeTargets = {...gameState.cricketTargets, 25};
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.15)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final (scoreStyle, compact) = _scoreFit(
            context,
            constraints.maxWidth,
          );
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < gameState.competitors.length; i++)
                  Expanded(
                    flex: 3,
                    child: _PlayerHeaderCell(
                      competitor: gameState.competitors[i],
                      isActive: i == gameState.currentTurnIndex,
                      currentRoundInLeg: gameState.currentRoundInLeg,
                      activeTargets: activeTargets,
                      scoreStyle: scoreStyle,
                      compact: compact,
                      legsWon: legsWonLabel(
                        context,
                        gameState,
                        gameState.competitors[i],
                      ),
                    ),
                  ),
                Expanded(
                  flex: 3,
                  child: _MissCell(onTap: onMiss),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Header score ladder (DESIGN_SYSTEM.md §3.2, "Cricket table header"):
  /// `scoreMedium` first, stepping down to the `scoreChip` floor.
  static final List<TextStyle> _ladder = [
    AppTextStyles.scoreMedium,
    AppTextStyles.scoreSmall,
    AppTextStyles.scoreCompact,
    AppTextStyles.scoreChip,
  ];

  /// One style for every player's score: the largest ladder token whose
  /// widest numeral (at least `888`, more digits when a score is longer)
  /// fits a player column. The column is measured with the active player's
  /// 4 dp border so the size does not change on a turn switch. The columns
  /// line up with the mark columns below and cannot wrap, so when even the
  /// floor does not fit, the cells drop their horizontal padding
  /// (`compact`) to give the numeral that width instead of scaling it.
  (TextStyle, bool) _scoreFit(BuildContext context, double rowWidth) {
    if (!rowWidth.isFinite) return (_ladder.first, false);
    // Every column (players + MISS) has the same flex.
    final columnWidth = rowWidth / (gameState.competitors.length + 1);
    final contentWidth =
        columnWidth -
        _PlayerHeaderCell.horizontalPadding * 2 -
        _PlayerHeaderCell.activeBorderWidth;
    final sample = widestScoreNumeral(context, [
      for (final c in gameState.competitors) c.score,
    ]);
    final style = fitScoreStyle(
      context,
      _ladder,
      _ladder.first,
      sample,
      contentWidth,
    );
    return style == null ? (_ladder.last, true) : (style, false);
  }
}

class _PlayerHeaderCell extends StatelessWidget {
  const _PlayerHeaderCell({
    required this.competitor,
    required this.isActive,
    required this.currentRoundInLeg,
    required this.activeTargets,
    required this.scoreStyle,
    required this.compact,
    required this.legsWon,
  });

  static const double horizontalPadding = 4;
  static const double activeBorderWidth = 4;

  final CompetitorState competitor;

  /// Score numeral style, fitted by the header row so every column shares
  /// one size.
  final TextStyle scoreStyle;

  /// No horizontal padding: the column is too narrow for the ladder floor
  /// with it.
  final bool compact;
  final bool isActive;
  final int currentRoundInLeg;

  /// Legs-won readout (`'LEGS 1'`); null in a single-leg game, where it is
  /// hidden.
  final String? legsWon;

  /// Cricket targets active for THIS game (Fixed = 15–20+25, Random/Crazy =
  /// the assigned set + Bull 25). Drives `cricketMarksForSegment` so the
  /// MPR calculation matches the game's variant (#320).
  final Set<int> activeTargets;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Live MPR shared with the camera-first layout (#696). `activeTargets` is
    // the game's actual target set (+ Bull 25) so Random/Crazy hits count
    // (#320).
    final mpr = cricketLiveMpr(competitor, targets: activeTargets);

    final cell = Container(
      decoration: BoxDecoration(
        color: isActive ? cs.primaryContainer.withValues(alpha: 0.10) : null,
        border: Border(
          left: BorderSide(
            color: isActive
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.15),
            width: isActive ? activeBorderWidth : 1.0,
          ),
        ),
      ),
      padding: EdgeInsets.symmetric(
        vertical: 12,
        horizontal: compact ? 0 : horizontalPadding,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Score numerals never scale with the text size nor wrap
          // (DESIGN_SYSTEM §13); the header row fits the token.
          Text(
            '${competitor.score}',
            style: scoreStyle.copyWith(
              color: isActive ? cs.primary : cs.onSurfaceVariant,
            ),
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            maxLines: 1,
            softWrap: false,
          ),
          const SizedBox(height: 4),
          Text(
            competitor.name.toUpperCase(),
            style: AppTextStyles.labelSmall.copyWith(
              letterSpacing: 2.0,
              fontWeight: FontWeight.w800,
              color: isActive ? cs.primary : cs.onSurfaceVariant,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'MPR',
                style: AppTextStyles.labelSmall.copyWith(
                  fontSize: 8,
                  color: isActive
                      ? cs.primary.withValues(alpha: 0.60)
                      : cs.onSurfaceVariant.withValues(alpha: 0.60),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                StatFormatter.fmtDouble(mpr),
                style: AppTextStyles.labelMedium.copyWith(
                  color: isActive ? cs.primary : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          // Match score in a multi-leg game, under the MPR.
          if (legsWon != null) ...[
            const SizedBox(height: 2),
            Text(
              legsWon!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall.copyWith(
                color: isActive ? cs.primary : cs.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );

    if (!isActive) return Opacity(opacity: 0.60, child: cell);
    return cell;
  }
}

class _MissCell extends StatelessWidget {
  const _MissCell({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      splashColor: AppTheme.kineticSplashColor,
      highlightColor: AppTheme.kineticSplashColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        // Scales down on one line at large text rather than clipping "MISS".
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.block,
                color: cs.error,
                size: 18,
                semanticLabel: '',
              ),
              const SizedBox(width: 8),
              Text(
                'MISS',
                style: AppTextStyles.labelLarge.copyWith(
                  color: cs.error,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Number row ────────────────────────────────────────────────────────────────

class _CricketNumberRow extends StatelessWidget {
  const _CricketNumberRow({
    required this.target,
    required this.competitors,
    required this.currentTurnIndex,
    required this.isRowClosed,
    required this.onSegmentTapped,
    this.isLocked = false,
    this.allowClosedRows = false,
  });

  final int target;
  final List<CompetitorState> competitors;
  final int currentTurnIndex;
  final bool isRowClosed;
  final ValueChanged<String> onSegmentTapped;
  // Correction mode (#590): closed rows stay tappable so a dart that closed the
  // number can be re-targeted. The "closed" tooltip is also suppressed.
  final bool allowClosedRows;
  // Crazy Cricket only: number is globally locked to the board (closed by
  // at least one player, never re-rolled again). Renders a token-based
  // "locked" affordance and treats the row the same as Standard for input
  // — opponents still need to close it.
  final bool isLocked;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // In correction mode (#590) closed rows stay tappable; the "closed" tooltip
    // is suppressed. The closed background styling below is unaffected.
    final l10n = AppLocalizations.of(context);
    final inputEnabled = allowClosedRows || !isRowClosed;
    final showClosedTooltip = isRowClosed && !allowClosedRows;
    return Container(
      decoration: BoxDecoration(
        color: isRowClosed
            ? cs.surfaceContainerHighest.withValues(alpha: AppTheme.opacityDisabled)
            : isLocked
                ? cs.primaryContainer.withValues(alpha: 0.10)
                : null,
        border: Border(
          bottom: BorderSide(
            color: cs.outlineVariant.withValues(alpha: AppTheme.opacityGhostBorderLight),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Player mark columns
          for (var i = 0; i < competitors.length; i++)
            Expanded(
              flex: 3,
              child: Container(
                decoration: BoxDecoration(
                  color: i == currentTurnIndex
                      ? cs.primaryContainer.withValues(alpha: 0.05)
                      : null,
                  border: Border(
                    right: BorderSide(
                      color: cs.outlineVariant.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                child: _MarkCell(
                  marks: _marksForPlayer(competitors[i], target),
                  isActivePlayer: i == currentTurnIndex,
                ),
              ),
            ),
          // Input cells
          if (target != 25) ...[
            Expanded(
              flex: 1,
              child: _InputCell(
                displayLabel: '$target',
                dotCount: 1,
                semanticLabel: l10n.gameSegmentSingle(target),
                onTap: inputEnabled
                    ? () => onSegmentTapped(_singleSegment(target))
                    : null,
                isRowClosed: showClosedTooltip,
                hasBorderRight: true,
              ),
            ),
            Expanded(
              flex: 1,
              child: _InputCell(
                displayLabel: '$target',
                dotCount: 2,
                semanticLabel: l10n.gameSegmentDouble(target),
                onTap: inputEnabled
                    ? () => onSegmentTapped(_doubleSegment(target))
                    : null,
                isRowClosed: showClosedTooltip,
                hasBorderRight: true,
              ),
            ),
            Expanded(
              flex: 1,
              child: _InputCell(
                displayLabel: '$target',
                dotCount: 3,
                semanticLabel: l10n.gameSegmentTriple(target),
                onTap: inputEnabled
                    ? () => onSegmentTapped(_tripleSegment(target))
                    : null,
                isRowClosed: showClosedTooltip,
                hasBorderRight: false,
              ),
            ),
          ] else ...[
            // Bull row: SB (flex 1) + DB (flex 2)
            Expanded(
              flex: 1,
              child: _InputCell(
                displayLabel: 'SB',
                dotCount: 1,
                semanticLabel: l10n.gameSegmentSingleBull,
                onTap: inputEnabled ? () => onSegmentTapped('SB') : null,
                isRowClosed: showClosedTooltip,
                hasBorderRight: true,
              ),
            ),
            Expanded(
              flex: 2,
              child: _InputCell(
                displayLabel: 'DB',
                dotCount: 2,
                semanticLabel: l10n.gameSegmentDoubleBull,
                onTap: inputEnabled ? () => onSegmentTapped('DB') : null,
                isRowClosed: showClosedTooltip,
                hasBorderRight: false,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Mark cell ─────────────────────────────────────────────────────────────────

class _MarkCell extends StatelessWidget {
  const _MarkCell({required this.marks, required this.isActivePlayer});

  final int marks;
  final bool isActivePlayer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final Color color;
    if (marks == 0) {
      color = cs.onSurfaceVariant.withValues(alpha: 0.20);
    } else if (marks >= 3) {
      color = AppTheme.boardAccent(context);
    } else {
      // 1–2 marks
      color = isActivePlayer
          ? cs.primary
          : cs.onSurface.withValues(alpha: 0.30);
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: SizedBox(
          width: 28,
          height: 28,
          child: CustomPaint(
            // Shared painter (#479). Default 2.5 stroke preserves the table's
            // historical rendering: marks at 2.5, and the zero-dash at
            // 2.5 × 0.8 = 2.0 — the painter's dash factor reproduces the old
            // hardcoded 2.0 exactly.
            painter: CricketMarkPainter(marks: marks, color: color),
          ),
        ),
      ),
    );
  }
}

// ── Input cell ────────────────────────────────────────────────────────────────

class _InputCell extends StatelessWidget {
  const _InputCell({
    required this.displayLabel,
    required this.dotCount,
    required this.semanticLabel,
    required this.onTap,
    required this.isRowClosed,
    required this.hasBorderRight,
  });

  final String displayLabel;
  final int dotCount;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool isRowClosed;
  final bool hasBorderRight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Semantics(
      label: semanticLabel,
      child: Tooltip(
        message: isRowClosed ? AppLocalizations.of(context).gameNumberClosed : '',
        child: InkWell(
          onTap: onTap,
          splashColor: AppTheme.kineticSplashColor,
          highlightColor: AppTheme.kineticSplashColor,
          child: Container(
            decoration: hasBorderRight
                ? BoxDecoration(
                    border: Border(
                      right: BorderSide(
                        color: cs.outlineVariant.withValues(alpha: AppTheme.opacityGhostBorderLight),
                      ),
                    ),
                  )
                : null,
            alignment: Alignment.center,
            // The columns are narrow (~34 dp with 3 players), so at large
            // text the label + dots scale down together on one line instead
            // of stacking "20" as "2" / "0" with the dots over the digits.
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayLabel,
                    style: AppTextStyles.segmentButton.copyWith(
                      color: cs.onSurface,
                    ),
                    maxLines: 1,
                    softWrap: false,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      dotCount,
                      (_) => Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.40),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

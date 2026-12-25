import 'package:flutter/material.dart';
import 'package:dart_lodge/core/glossary/stat_term.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/utils/name_formatter.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/core/widgets/post_game_stats_breakdown_widget.dart';
import 'package:dart_lodge/features/game/domain/entities/competitor.dart';
import 'package:dart_lodge/features/game/domain/entities/game.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/history/domain/turn_breakdown.dart';
import 'package:dart_lodge/features/history/presentation/widgets/turn_breakdown_table_widget.dart';
import 'package:dart_lodge/features/statistics/domain/entities/leg_stats_breakdown.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// The finished legs of a game, one line each (winner and darts thrown); a tap
/// opens the turns of the leg, then its figures. A game of one leg shows its
/// turns directly.
class LegBreakdownTableWidget extends StatefulWidget {
  final List<LegStatsBreakdown> legs;
  final Game game;
  final List<Competitor> competitors;
  final List<GameEvent> events;

  const LegBreakdownTableWidget({
    required this.legs,
    required this.game,
    this.competitors = const [],
    this.events = const [],
    super.key,
  });

  GameType get gameType => game.gameType;

  @override
  State<LegBreakdownTableWidget> createState() =>
      _LegBreakdownTableWidgetState();
}

class _LegBreakdownTableWidgetState extends State<LegBreakdownTableWidget> {
  late Set<int> _expandedLegs;
  late Map<int, LegTurnBreakdown> _turnBreakdownByLeg;

  bool get _isSingleLeg => widget.legs.length == 1;
  bool get _expandable => widget.legs.length > 1;

  @override
  void initState() {
    super.initState();
    _expandedLegs = _isSingleLeg ? {widget.legs.first.legNumber} : <int>{};
    _turnBreakdownByLeg = _buildBreakdown();
  }

  @override
  void didUpdateWidget(covariant LegBreakdownTableWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.events, widget.events) ||
        !identical(oldWidget.game, widget.game) ||
        !identical(oldWidget.competitors, widget.competitors)) {
      _turnBreakdownByLeg = _buildBreakdown();
    }
  }

  Map<int, LegTurnBreakdown> _buildBreakdown() =>
      const TurnBreakdownBuilder().build(
        game: widget.game,
        competitors: widget.competitors,
        events: widget.events,
      );

  /// True when this leg *is* the whole game: a best-of-1 X01 / Cricket match,
  /// or Count-Up (no legs config). Then the leg's stats equal the game-level
  /// Statistics Breakdown shown above, so the leg row and its stats table are
  /// dropped and only the turn-by-turn log is rendered. An abandoned
  /// multi-leg game with one finished leg keeps the leg row: its game totals
  /// also count the unfinished leg, so the per-leg stats still differ.
  bool get _isSingleLegGame =>
      _isSingleLeg &&
      widget.game.config.maybeMap(
        x01: (c) => c.legsToWin == 1,
        cricket: (c) => c.legsToWin == 1,
        countUp: (_) => true,
        orElse: () => false,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final legHeading = PostGameSectionLabel(l10n.historyLegBreakdown);
    if (widget.legs.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          legHeading,
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.historyNoLegs),
            ),
          ),
        ],
      );
    }

    if (_isSingleLegGame) {
      final breakdown = _turnBreakdownByLeg[widget.legs.first.legNumber];
      if (breakdown == null || breakdown.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PostGameSectionLabel(l10n.historyTurnBreakdown),
          const SizedBox(height: AppSpacing.space1),
          _turnTable(breakdown, widget.legs.first),
        ],
      );
    }

    // A Column of per-leg blocks rather than one global Table: the expanded
    // detail (stats breakdown + turn breakdown) renders full-width below its
    // summary row instead of being trapped inside the "winner" column cell of
    // a shared table (Flutter's Table has no colspan), which squeezed it to a
    // fraction of the screen (#693 fixed the top breakdown; this matches it).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        legHeading,
        const SizedBox(height: AppSpacing.space2),
        for (final leg in widget.legs) ...[
          _legRow(leg, l10n),
          if (_expandedLegs.contains(leg.legNumber))
            _expandedSection(leg, l10n),
        ],
      ],
    );
  }

  Widget _turnTable(LegTurnBreakdown breakdown, LegStatsBreakdown leg) =>
      TurnBreakdownTableWidget(
        gameType: widget.gameType,
        breakdown: breakdown,
        singleCompetitor: widget.competitors.length <= 1,
        winnerId: leg.winnerCompetitorId,
      );

  Widget _legRow(LegStatsBreakdown leg, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final isExpanded = _expandedLegs.contains(leg.legNumber);
    // The winner's own darts for the leg ("won in N darts"); a sum over every
    // player did not match any player's count.
    final winnerDarts = leg.byCompetitor
        .where((c) => c.competitorId == leg.winnerCompetitorId)
        .map((c) => c.dartsThrown)
        .firstOrNull;
    final style = AppTextStyles.labelMedium.copyWith(
      color: cs.onSurface,
      height: 1.2,
    );
    final row = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.space3,
        vertical: AppSpacing.space1,
      ),
      child: Row(
        children: [
          // The names line up under each other.
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 56),
            child: Text(
              '${l10n.historyColLeg} ${leg.legNumber}',
              style: style,
            ),
          ),
          const SizedBox(width: AppSpacing.space2),
          Expanded(
            // The darts go under the name when both do not fit on a line.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.space3,
              children: [
                Text(leg.winnerName, style: style),
                Text(
                  winnerDarts != null ? l10n.historyLegDarts(winnerDarts) : '—',
                  style: style.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (_expandable) ...[
            const SizedBox(width: AppSpacing.space3),
            Icon(
              isExpanded ? Icons.expand_less : Icons.expand_more,
              size: 22,
              color: cs.onSurface,
            ),
          ],
        ],
      ),
    );
    return Semantics(
      button: _expandable,
      expanded: _expandable ? isExpanded : null,
      child: Material(
        color: isExpanded ? cs.surfaceContainer : Colors.transparent,
        shape: Border(
          top: BorderSide(color: cs.outline, width: AppTheme.dividerWidth),
        ),
        child: !_expandable
            ? row
            : InkWell(
                onTap: () => setState(() {
                  if (isExpanded) {
                    _expandedLegs.remove(leg.legNumber);
                  } else {
                    _expandedLegs.add(leg.legNumber);
                  }
                }),
                child: row,
              ),
      ),
    );
  }

  Widget _expandedSection(LegStatsBreakdown leg, AppLocalizations l10n) {
    final showStatsTable =
        widget.gameType == GameType.x01 || widget.gameType == GameType.cricket;
    final breakdown = _turnBreakdownByLeg[leg.legNumber];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.space6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (breakdown != null && !breakdown.isEmpty)
            _turnTable(breakdown, leg),
          if (showStatsTable) ...[
            const SizedBox(height: AppSpacing.space3),
            _legStatsBreakdown(leg, l10n),
          ],
        ],
      ),
    );
  }

  /// Renders the per-leg stats like the breakdown of the whole game above,
  /// without its section title.
  Widget _legStatsBreakdown(LegStatsBreakdown leg, AppLocalizations l10n) {
    final competitors = leg.byCompetitor;
    if (competitors.isEmpty) return const SizedBox.shrink();

    final isCricket = widget.gameType == GameType.cricket;
    final columns = competitors.map((c) {
      final isWinner = c.competitorId == leg.winnerCompetitorId;
      return PostGameBreakdownColumn(
        name: NameFormatter.shortName(c.competitorName),
        emphasize: isWinner,
      );
    }).toList();

    final statRows = isCricket
        ? _cricketRows(l10n, competitors)
        : _x01Rows(l10n, competitors);
    final rows = statRows
        .map(
          (r) => PostGameBreakdownRow(
            category: r.category,
            term: r.term,
            values: r.values,
          ),
        )
        .toList();

    return PostGameStatsBreakdown(
      showHeader: false,
      columns: columns,
      rows: rows,
    );
  }

  List<_StatRow> _x01Rows(
    AppLocalizations l10n,
    List<LegCompetitorStats> competitors,
  ) {
    return [
      _StatRow(
        category: l10n.statAvgPpr,
        term: StatTerm.ppr,
        values: competitors
            .map((c) => StatFormatter.fmtDouble(c.threeDartAverage))
            .toList(),
      ),
      _StatRow(
        category: l10n.statCheckout,
        term: StatTerm.checkoutPct,
        values: competitors
            .map(
              (c) => StatFormatter.fmtPct(c.checkoutPercentage, isRatio: false),
            )
            .toList(),
      ),
      _StatRow(
        category: l10n.statBestOut,
        values: competitors
            .map(
              (c) => c.highestCheckout != null ? '${c.highestCheckout}' : '—',
            )
            .toList(),
      ),
      _StatRow(
        category: l10n.stat180s,
        values: competitors.map((c) => c.oneEightyTurns.toString()).toList(),
      ),
      // High-score buckets are mutually exclusive (see
      // `X01HighScoreBucketsProjection`); labels must match the actual
      // range so they don't read as cumulative "100+" / "140+" (#290).
      _StatRow(
        category: l10n.stat6099,
        values: competitors.map((c) => c.sixtyPlusTurns.toString()).toList(),
      ),
      _StatRow(
        category: l10n.stat100139,
        values: competitors
            .map((c) => c.oneHundredPlusTurns.toString())
            .toList(),
      ),
      _StatRow(
        category: l10n.stat140179,
        values: competitors.map((c) => c.oneFortyPlusTurns.toString()).toList(),
      ),
    ];
  }

  List<_StatRow> _cricketRows(
    AppLocalizations l10n,
    List<LegCompetitorStats> competitors,
  ) {
    return [
      _StatRow(
        category: l10n.statAvgMpr,
        term: StatTerm.mpr,
        values: competitors
            .map((c) => StatFormatter.fmtDouble(c.marksPerRound, decimals: 2))
            .toList(),
      ),
      _StatRow(
        category: l10n.statFirst9Mpr,
        values: competitors
            .map(
              (c) => StatFormatter.fmtDouble(
                c.firstNineMarksPerRound,
                decimals: 2,
              ),
            )
            .toList(),
      ),
      _StatRow(
        category: l10n.stat5Marks,
        values: competitors.map((c) => c.fiveMarkTurns.toString()).toList(),
      ),
      _StatRow(
        category: l10n.stat6Marks,
        values: competitors.map((c) => c.sixMarkTurns.toString()).toList(),
      ),
      _StatRow(
        category: l10n.stat7Marks,
        values: competitors.map((c) => c.sevenMarkTurns.toString()).toList(),
      ),
      _StatRow(
        category: l10n.stat8Marks,
        values: competitors.map((c) => c.eightMarkTurns.toString()).toList(),
      ),
      _StatRow(
        category: l10n.stat9Marks,
        values: competitors.map((c) => c.nineMarkTurns.toString()).toList(),
      ),
    ];
  }
}

class _StatRow {
  final String category;
  final List<String> values;
  final StatTerm? term;

  _StatRow({required this.category, required this.values, this.term});
}

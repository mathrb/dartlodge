import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/material.dart';

import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/utils/name_formatter.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/features/history/domain/turn_breakdown.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// Renders the per-leg turn breakdown for a single leg. The column layout
/// switches based on [gameType] following the spec in issue #105.
///
/// Around-the-Clock has no per-turn rows: it shows a per-segment hit-rate
/// table instead. All other game types render one row per turn (or, for
/// Catch 40, one row per target across up to 6 darts).
class TurnBreakdownTableWidget extends StatelessWidget {
  const TurnBreakdownTableWidget({
    required this.gameType,
    required this.breakdown,
    this.singleCompetitor = false,
    this.winnerId,
    super.key,
  });

  final GameType gameType;
  final LegTurnBreakdown breakdown;

  /// True when only one competitor is in the leg — competitor name column is
  /// suppressed because every row would just repeat the same name.
  final bool singleCompetitor;

  /// The winner's lines are in the text colour, the others in secondary text.
  /// Null: nobody steps back.
  final String? winnerId;

  @override
  Widget build(BuildContext context) {
    if (breakdown.isEmpty) {
      return const SizedBox.shrink();
    }
    if (gameType == GameType.aroundTheClock) {
      return _AtcSegmentTable(segments: breakdown.atcSegments);
    }
    if (breakdown.turns.isEmpty) {
      return const SizedBox.shrink();
    }
    return _TurnTable(
      gameType: gameType,
      turns: breakdown.turns,
      singleCompetitor: singleCompetitor,
      winnerId: winnerId,
    );
  }
}

/// Space around a cell of the turn tables, and at both ends of a line.
const double _kCellGap = 4;
const double _kLineEdge = 4;

TextStyle _headingStyle(ColorScheme cs) =>
    AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant);

/// One column of the turn table.
class _Column {
  const _Column(this.heading, this.cell, {this.isDarts = false});

  final String heading;
  final Widget Function(TurnRow row, TextStyle style) cell;

  /// The darts read from the left and take the free width; every other column
  /// is a figure, on the right of a column as wide as its content.
  final bool isDarts;
}

class _TurnTable extends StatelessWidget {
  const _TurnTable({
    required this.gameType,
    required this.turns,
    required this.singleCompetitor,
    this.winnerId,
  });

  final GameType gameType;
  final List<TurnRow> turns;
  final bool singleCompetitor;
  final String? winnerId;

  /// The columns after the round and the player.
  List<_Column> _columns(ColorScheme cs, AppLocalizations l10n) {
    _Column number(String heading, int? Function(TurnRow row) value) => _Column(
      heading,
      (row, style) => _text(StatFormatter.fmtInt(value(row)), style),
    );
    final darts = _Column(
      l10n.historyColDarts,
      (row, style) => Text(
        row.darts.isEmpty
            ? '—'
            : _pairDarts([
                for (final d in row.darts)
                  d == 'MISS' ? l10n.gameSegmentMiss : d,
              ]),
        style: style,
      ),
      isDarts: true,
    );
    // The score of the turn, with BUST on its own line: never by colour only.
    _Column turnScore(String heading) => _Column(heading, (row, style) {
      final score = StatFormatter.fmtInt(row.turnScore);
      if (!row.bust) return _text(score, style);
      final error = style.copyWith(color: cs.error);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _text(score, error),
          _text(
            l10n.gameTurnBust,
            AppTextStyles.labelSmall.copyWith(
              color: cs.error,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    });

    // 'Shanghai' (column header) stays fixed — it is a game-type proper noun.
    return switch (gameType) {
      GameType.x01 => [
        number(l10n.historyColStart, (r) => r.startingScore),
        darts,
        turnScore(l10n.historyColTurn),
        number(l10n.historyColLeft, (r) => r.remainingScore),
      ],
      GameType.cricket => [
        darts,
        number(l10n.historyColMarks, (r) => r.turnScore),
      ],
      GameType.bobs27 => [
        _Column(
          l10n.historyColTarget,
          (r, style) => _text('D${r.targetValue ?? r.round}', style),
        ),
        darts,
        number(l10n.historyColHits, (r) => r.hitsOnTarget),
        _Column(
          l10n.historyColScore,
          (r, style) => _text(
            r.turnScore > 0
                ? '+${r.turnScore}'
                : StatFormatter.fmtScore(r.turnScore),
            style.copyWith(color: r.turnScore < 0 ? cs.error : null),
          ),
        ),
        number(l10n.historyColTotal, (r) => r.runningTotal),
      ],
      GameType.catch40 => [
        number(l10n.historyColTarget, (r) => r.targetValue),
        darts,
        number(l10n.historyColScore, (r) => r.turnScore),
        number(l10n.historyColTotal, (r) => r.runningTotal),
        _Column(l10n.historyColDone, (r, style) {
          final done = r.targetCompleted == true;
          return Icon(
            done ? Icons.check : Icons.close,
            size: 18,
            color: done ? cs.onSurface : cs.onSurfaceVariant,
            semanticLabel: done
                ? l10n.historyCompleted
                : l10n.historyNotCompleted,
          );
        }),
      ],
      GameType.shanghai => [
        darts,
        number(l10n.historyColScore, (r) => r.turnScore),
        _Column(
          'Shanghai',
          (r, style) => _text(r.shanghai == true ? l10n.commonYes : '—', style),
        ),
        number(l10n.historyColTotal, (r) => r.runningTotal),
      ],
      GameType.checkoutPractice => [
        number(l10n.historyColStart, (r) => r.startingScore),
        darts,
        turnScore(l10n.historyColTotal),
        number(l10n.historyColEnd, (r) => r.endingScore),
      ],
      GameType.countUp || GameType.aroundTheClock => [
        darts,
        number(l10n.historyColScore, (r) => r.turnScore),
        number(l10n.historyColTotal, (r) => r.runningTotal),
      ],
    };
  }

  static Widget _text(String text, TextStyle style) =>
      Text(text, maxLines: 1, softWrap: false, style: style);

  /// The darts of a visit on one line, breaking only after every second dart:
  /// a column too narrow for two darts makes the table give way to the stacked
  /// layout instead of piling the darts up.
  static String _pairDarts(List<String> darts) => [
    for (var i = 0; i < darts.length; i += 2)
      darts.skip(i).take(2).join('\u00A0'),
  ].join(' ');

  /// Widest share of the row the player column may take before the name
  /// ellipsizes in the table layout (the stacked layout shows it in full).
  static const double _playerColumnMaxFraction = 0.28;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final columns = _columns(cs, l10n);
    final showCompetitor = !singleCompetitor;
    final roundHeading = gameType == GameType.checkoutPractice
        ? l10n.historyColTurn
        : l10n.historyColRound;
    final headingStyle = _headingStyle(cs);

    TextStyle styleOf(TurnRow row) => AppTextStyles.labelMedium.copyWith(
      height: 1.2,
      color: winnerId == null || row.competitorId == winnerId
          ? cs.onSurface
          : cs.onSurfaceVariant,
    );
    Widget name(TurnRow row, TextStyle style) => Text(
      NameFormatter.shortName(row.competitorName),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    // The players of a round read as one block: its number is on the first
    // line, and the divider above it.
    bool startsRound(int i) => i == 0 || turns[i].round != turns[i - 1].round;
    final divider = BorderSide(color: cs.outline, width: AppTheme.dividerWidth);

    // The darts come after the round, the player and the columns before them.
    final lead = showCompetitor ? 2 : 1;
    final dartsIndex = lead + columns.indexWhere((c) => c.isDarts);
    final count = lead + columns.length;

    Widget cell(int column, Widget child, {double vertical = 5}) => Padding(
      padding: EdgeInsetsDirectional.only(
        start: column == 0 ? _kLineEdge + _kCellGap : _kCellGap,
        end: column == count - 1 ? _kLineEdge + _kCellGap : _kCellGap,
        top: vertical,
        bottom: vertical,
      ),
      child: Align(
        // A cell is as high as its content, whatever the width.
        heightFactor: 1,
        widthFactor: 1,
        alignment: column < lead || column == dartsIndex
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        child: child,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final table = Table(
          columnWidths: {
            for (var i = 0; i < count; i++)
              i: i == dartsIndex
                  // Never narrower than its widest pair of darts.
                  ? const MaxColumnWidth(
                      FlexColumnWidth(),
                      IntrinsicColumnWidth(),
                    )
                  : i == 1 && showCompetitor && constraints.hasBoundedWidth
                  ? MinColumnWidth(
                      const IntrinsicColumnWidth(),
                      FixedColumnWidth(
                        constraints.maxWidth * _playerColumnMaxFraction,
                      ),
                    )
                  : const IntrinsicColumnWidth(),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              children: [
                for (final (i, heading) in [
                  roundHeading,
                  if (showCompetitor) l10n.historyColPlayer,
                  for (final column in columns) column.heading,
                ].indexed)
                  cell(i, _text(heading, headingStyle), vertical: 6),
              ],
            ),
            for (final (i, row) in turns.indexed)
              TableRow(
                decoration: startsRound(i)
                    ? BoxDecoration(border: Border(top: divider))
                    : null,
                children: [
                  cell(
                    0,
                    startsRound(i)
                        ? _text(StatFormatter.fmtInt(row.round), styleOf(row))
                        : const SizedBox.shrink(),
                  ),
                  if (showCompetitor) cell(1, name(row, styleOf(row))),
                  for (final (c, column) in columns.indexed)
                    cell(lead + c, column.cell(row, styleOf(row))),
                ],
              ),
          ],
        );

        // Narrow fallback (large text, long names): one block per turn, each
        // value after its label. The darts have their own line.
        Widget labelled(String heading, Widget value) => Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(heading, style: headingStyle),
            value,
          ],
        );
        final stacked = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, row) in turns.indexed)
              Container(
                decoration: i == 0
                    ? null
                    : BoxDecoration(border: Border(top: divider)),
                padding: const EdgeInsets.symmetric(
                  horizontal: _kLineEdge + _kCellGap,
                  vertical: AppSpacing.space2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showCompetitor) name(row, styleOf(row)),
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        labelled(
                          roundHeading,
                          _text(StatFormatter.fmtInt(row.round), styleOf(row)),
                        ),
                        for (final column in columns)
                          if (!column.isDarts)
                            labelled(
                              column.heading,
                              column.cell(row, styleOf(row)),
                            ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space1),
                    for (final column in columns)
                      if (column.isDarts)
                        labelled(
                          column.heading,
                          column.cell(row, styleOf(row)),
                        ),
                  ],
                ),
              ),
          ],
        );

        return _TableOrStacked(table: table, stacked: stacked);
      },
    );
  }
}

/// Shows [table] when every column fits at its minimum width (the sum of the
/// table's column floors), and [stacked] otherwise. Only the chosen child is
/// laid out, painted, hit-tested and exposed to semantics — and to widget
/// finders, via [_TableOrStackedElement].
class _TableOrStacked extends MultiChildRenderObjectWidget {
  _TableOrStacked({required Widget table, required Widget stacked})
    : super(children: [table, stacked]);

  @override
  MultiChildRenderObjectElement createElement() => _TableOrStackedElement(this);

  @override
  _RenderTableOrStacked createRenderObject(BuildContext context) =>
      _RenderTableOrStacked();
}

class _TableOrStackedElement extends MultiChildRenderObjectElement {
  _TableOrStackedElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final kids = children.toList();
    if (kids.length != 2) return super.debugVisitOnstageChildren(visitor);
    final usesTable = (renderObject as _RenderTableOrStacked).usesTable;
    visitor(kids[usesTable ? 0 : 1]);
  }
}

class _TableOrStackedParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderTableOrStacked extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TableOrStackedParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TableOrStackedParentData> {
  /// Whether the last layout chose the table (true) or the stacked fallback.
  bool usesTable = true;

  RenderBox get _table => firstChild!;
  RenderBox get _stacked => lastChild!;
  RenderBox get _active => usesTable ? _table : _stacked;

  bool _tableFits(double maxWidth) =>
      _table.getMinIntrinsicWidth(double.infinity) <=
      maxWidth + precisionErrorTolerance;

  RenderBox _childFor(double maxWidth) =>
      _tableFits(maxWidth) ? _table : _stacked;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TableOrStackedParentData) {
      child.parentData = _TableOrStackedParentData();
    }
  }

  @override
  void performLayout() {
    usesTable = _tableFits(constraints.maxWidth);
    _active.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(_active.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _childFor(constraints.maxWidth).getDryLayout(constraints),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _stacked.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _table.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _childFor(width).getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _childFor(width).getMaxIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.paintChild(_active, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _active.hitTest(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      visitor(_active);
}

class _AtcSegmentTable extends StatelessWidget {
  const _AtcSegmentTable({required this.segments});

  final List<SegmentHitRate> segments;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    Widget cell(int column, String text, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _kLineEdge + _kCellGap,
        vertical: 6,
      ),
      child: Text(
        text,
        textAlign: column == 0 ? TextAlign.start : TextAlign.end,
        style: style,
      ),
    );
    final headingStyle = _headingStyle(cs);
    final valueStyle = AppTextStyles.labelMedium.copyWith(
      color: cs.onSurface,
      height: 1.2,
    );

    // Four short columns share the width, the segment a little wider.
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.4)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(
          color: cs.outline,
          width: AppTheme.dividerWidth,
        ),
      ),
      children: [
        TableRow(
          children: [
            for (final (i, heading) in [
              l10n.historyColSegment,
              l10n.historyColHits,
              l10n.historyColAttempts,
              l10n.historyColRate,
            ].indexed)
              cell(i, heading, headingStyle),
          ],
        ),
        for (final s in segments)
          TableRow(
            children: [
              for (final (i, value) in [
                s.segmentLabel,
                '${s.hits}',
                '${s.attempts}',
                s.attempts == 0
                    ? '—'
                    : StatFormatter.fmtPct(s.hitRate, isRatio: true),
              ].indexed)
                cell(i, value, valueStyle),
            ],
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../glossary/stat_term.dart';
import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/app_theme.dart';
import 'glossary_term_label.dart';
import 'player_selector_widget.dart';
import 'text_measurer.dart';

/// One player of a [PostGameStatsBreakdown] (or "Result" for a solo game).
class PostGameBreakdownColumn {
  const PostGameBreakdownColumn({
    required this.name,
    this.subtitle,
    this.emphasize = false,
  });

  final String name;

  /// Rank or legs won. Who won is already on the result card.
  final String? subtitle;

  /// The winner, or a player tied for the first place: bold name, figures in
  /// the text colour. The others are then in the secondary colour.
  final bool emphasize;
}

/// One stat of a [PostGameStatsBreakdown]. [values] must have the same length
/// as the table's `columns`.
class PostGameBreakdownRow {
  const PostGameBreakdownRow({
    required this.category,
    required this.values,
    this.term,
  });

  final String category;
  final List<String> values;

  /// When set, [category] renders as a tappable glossary term (info glyph +
  /// definition dialog) instead of plain text (#719).
  final StatTerm? term;
}

/// The figures of a game, one column per player (DESIGN_SYSTEM.md §7.2).
///
/// When the columns do not fit (many players, large system text), the first
/// stats become a table with one line per player, and the others are shown
/// for one player at a time.
class PostGameStatsBreakdown extends StatefulWidget {
  const PostGameStatsBreakdown({
    super.key,
    required this.columns,
    required this.rows,
    this.showHeader = true,
  });

  /// When false, the section title is dropped. Used when the table is under an
  /// existing heading (e.g. one breakdown per leg in the history).
  final bool showHeader;

  final List<PostGameBreakdownColumn> columns;
  final List<PostGameBreakdownRow> rows;

  @override
  State<PostGameStatsBreakdown> createState() => _PostGameStatsBreakdownState();
}

class _PostGameStatsBreakdownState extends State<PostGameStatsBreakdown> {
  /// Null until the user picks a player: the winner is then shown.
  int? _selected;

  int get _selectedIndex {
    final columns = widget.columns;
    final selected = _selected;
    if (selected != null && selected < columns.length) return selected;
    final winner = columns.indexWhere((c) => c.emphasize);
    return winner < 0 ? 0 : winner;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader) ...[
          PostGameSectionLabel(l10n.statisticsBreakdown),
          const SizedBox(height: AppSpacing.space2),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final layout = _BreakdownLayout(
              context,
              columns: widget.columns,
              rows: widget.rows,
              maxWidth: constraints.maxWidth,
            );
            final widths = layout.statsAsRows();
            return widths != null ? _table(layout, widths) : _perPlayer(layout);
          },
        ),
      ],
    );
  }

  Widget _table(_BreakdownLayout layout, List<double> widths) => _RuledTable(
    widths: widths,
    header: [
      const SizedBox.shrink(),
      for (final column in widget.columns)
        _ColumnName(column: column, layout: layout),
    ],
    rows: [
      for (final row in widget.rows)
        [
          _CategoryLabel(row: row, style: layout.category),
          for (final (i, value) in row.values.indexed)
            _Value(value, style: layout.value(widget.columns[i])),
        ],
    ],
  );

  Widget _perPlayer(_BreakdownLayout layout) {
    final columns = widget.columns;
    final rows = widget.rows;
    final (count, widths) = layout.playersAsRows();
    final selected = _selectedIndex;
    final others = rows.skip(count).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (count > 0) ...[
          _RuledTable(
            widths: widths,
            header: [
              const SizedBox.shrink(),
              for (final row in rows.take(count))
                _CategoryLabel(
                  row: row,
                  style: layout.category,
                  alignEnd: true,
                ),
            ],
            rows: [
              for (final (i, column) in columns.indexed)
                [
                  _ColumnName(column: column, layout: layout, alignEnd: false),
                  for (final row in rows.take(count))
                    _Value(row.values[i], style: layout.value(column)),
                ],
            ],
          ),
          if (others.isNotEmpty) const SizedBox(height: AppSpacing.space4),
        ],
        if (others.isNotEmpty) ...[
          if (columns.length > 1) ...[
            PlayerSelectorWidget(
              names: [for (final column in columns) column.name],
              selectedIndex: selected,
              onSelected: (i) => setState(() => _selected = i),
            ),
            const SizedBox(height: AppSpacing.space1),
          ],
          for (final (i, row) in others.indexed)
            _StatLine(
              row: row,
              value: row.values[selected],
              layout: layout,
              divided: i > 0,
            ),
        ],
      ],
    );
  }
}

/// Title of a section of the summary. Shared so the sections that follow the
/// breakdown (e.g. the history detail's leg / turn breakdowns) read as the
/// same page.
class PostGameSectionLabel extends StatelessWidget {
  const PostGameSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    // One line, scaled down when too wide: a long single word
    // ("Statistiekenoverzicht") at large text would otherwise break.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: AppTextStyles.titleMedium.copyWith(
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}

/// Space at both ends of a line of the table.
const double _kEdge = 12;

/// Space between two columns.
const double _kGap = 12;

const double _kRowHeight = 42;

/// A label with a definition is a button: its row is a full touch target.
const double _kGlossaryRowHeight = 48;

/// Gap and size of the info glyph a [GlossaryTermLabel] adds after its text.
const double _kGlossaryGlyphWidth = AppSpacing.space1 + 14;

/// Text styles of the breakdown, and the column widths measured with them, so
/// what is measured is what is rendered.
class _BreakdownLayout {
  _BreakdownLayout(
    BuildContext context, {
    required this.columns,
    required this.rows,
    required this.maxWidth,
  }) : _cs = Theme.of(context).colorScheme,
       _measure = TextMeasurer.of(context),
       _hasLeader = columns.any((c) => c.emphasize);

  final List<PostGameBreakdownColumn> columns;
  final List<PostGameBreakdownRow> rows;
  final double maxWidth;
  final ColorScheme _cs;
  final TextMeasurer _measure;
  final bool _hasLeader;

  /// Width of a player's column when there is room.
  static const double _comfortableColumn = 78;
  static const double _wideColumn = 108;

  TextStyle get category => AppTextStyles.bodyMedium.copyWith(
    color: _cs.onSurfaceVariant,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  /// Without a leader (nobody won), no column steps back.
  Color _colorOf(PostGameBreakdownColumn column) =>
      column.emphasize || !_hasLeader ? _cs.onSurface : _cs.onSurfaceVariant;

  TextStyle name(PostGameBreakdownColumn column) =>
      AppTextStyles.labelMedium.copyWith(
        color: _colorOf(column),
        fontWeight: column.emphasize ? FontWeight.w700 : null,
        height: 1.2,
      );

  TextStyle get subtitle =>
      AppTextStyles.labelSmall.copyWith(color: _cs.onSurfaceVariant);

  TextStyle value(PostGameBreakdownColumn column) =>
      AppTextStyles.titleMedium.copyWith(color: _colorOf(column));

  TextStyle get selectedValue =>
      AppTextStyles.titleMedium.copyWith(color: _cs.onSurface);

  /// Widths of the table with one line per stat (labels first), or null when
  /// it would break a word or a figure.
  List<double>? statsAsRows() {
    final label = _widest(rows.map(_labelWidth)) + _kEdge;
    final needed = [
      for (final (i, column) in columns.indexed)
        _columnWidth([
          _nameWidth(column),
          for (final row in rows) _measure.width(row.values[i], value(column)),
        ], last: i == columns.length - 1),
    ];
    if (label + _sum(needed) > maxWidth) return null;

    final comfortable = columns.length <= 2 ? _wideColumn : _comfortableColumn;
    final wanted = [for (final w in needed) w < comfortable ? comfortable : w];
    final widths = label + _sum(wanted) <= maxWidth ? wanted : needed;
    return [maxWidth - _sum(widths), ...widths];
  }

  /// How many stats fit side by side in a table with one line per player (two
  /// at most), and the widths of that table (names first).
  (int, List<double>) playersAsRows() {
    final names = _widest(columns.map(_nameWidth)) + _kEdge;
    for (var count = rows.length < 2 ? rows.length : 2; count > 0; count--) {
      // Whole labels when there is room, otherwise on several lines.
      for (final labelWidth in [_wholeLabelWidth, _labelWidth]) {
        final widths = [
          for (final (i, row) in rows.take(count).indexed)
            _columnWidth([
              labelWidth(row),
              for (final (c, column) in columns.indexed)
                _measure.width(row.values[c], value(column)),
            ], last: i == count - 1),
        ];
        final total = _sum(widths);
        if (names + total <= maxWidth) {
          return (count, [maxWidth - total, ...widths]);
        }
      }
    }
    return (0, const []);
  }

  double _columnWidth(Iterable<double> contents, {required bool last}) =>
      _widest(contents) + _kGap + (last ? _kEdge : 0);

  double _labelWidth(PostGameBreakdownRow row) =>
      _measure.widestWord(row.category, category) + _glyphWidth(row);

  double _wholeLabelWidth(PostGameBreakdownRow row) =>
      _measure.width(row.category, category) + _glyphWidth(row);

  static double _glyphWidth(PostGameBreakdownRow row) =>
      row.term != null ? _kGlossaryGlyphWidth : 0;

  double _nameWidth(PostGameBreakdownColumn column) {
    final name = _measure.widestWord(column.name, this.name(column));
    final sub = column.subtitle == null
        ? 0.0
        : _measure.widestWord(column.subtitle!, subtitle);
    return name > sub ? name : sub;
  }

  static double _widest(Iterable<double> widths) =>
      widths.fold<double>(0, (a, b) => a > b ? a : b).ceilToDouble();

  static double _sum(Iterable<double> widths) =>
      widths.fold<double>(0, (a, b) => a + b);
}

/// Lines separated by a divider, labels on the left and figures on the right.
class _RuledTable extends StatelessWidget {
  const _RuledTable({
    required this.widths,
    required this.header,
    required this.rows,
  });

  final List<double> widths;
  final List<Widget> header;
  final List<List<Widget>> rows;

  /// A tappable label fills its cell.
  static double _cellGap(Widget cell) =>
      cell is _CategoryLabel && cell.row.term != null ? 0 : AppSpacing.space1;

  @override
  Widget build(BuildContext context) => Table(
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    columnWidths: {
      for (final (i, width) in widths.indexed) i: FixedColumnWidth(width),
    },
    border: TableBorder(
      horizontalInside: BorderSide(
        color: Theme.of(context).colorScheme.outline,
        width: AppTheme.dividerWidth,
      ),
    ),
    children: [
      for (final cells in [header, ...rows])
        TableRow(
          children: [
            for (final (i, cell) in cells.indexed)
              Container(
                constraints: const BoxConstraints(minHeight: _kRowHeight),
                alignment: i == 0
                    ? AlignmentDirectional.centerStart
                    : AlignmentDirectional.centerEnd,
                padding: EdgeInsetsDirectional.only(
                  start: i == 0 ? _kEdge : _kGap,
                  end: i > 0 && i == cells.length - 1 ? _kEdge : 0,
                  top: _cellGap(cell),
                  bottom: _cellGap(cell),
                ),
                child: cell,
              ),
          ],
        ),
    ],
  );
}

/// One stat of the selected player.
class _StatLine extends StatelessWidget {
  const _StatLine({
    required this.row,
    required this.value,
    required this.layout,
    required this.divided,
  });

  final PostGameBreakdownRow row;
  final String value;
  final _BreakdownLayout layout;
  final bool divided;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: _kRowHeight),
    padding: EdgeInsets.symmetric(
      horizontal: _kEdge,
      vertical: row.term != null ? 0 : AppSpacing.space1,
    ),
    decoration: divided
        ? BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outline,
                width: AppTheme.dividerWidth,
              ),
            ),
          )
        : null,
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: _CategoryLabel(row: row, style: layout.category),
          ),
        ),
        const SizedBox(width: _kGap),
        _Value(value, style: layout.selectedValue),
      ],
    ),
  );
}

class _Value extends StatelessWidget {
  const _Value(this.value, {required this.style});

  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) =>
      Text(value, maxLines: 1, softWrap: false, style: style);
}

/// A row's category label: a tappable glossary term when it has one,
/// plain text otherwise. Wraps at word boundaries.
class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel({
    required this.row,
    required this.style,
    this.alignEnd = false,
  });

  final PostGameBreakdownRow row;
  final TextStyle style;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final textAlign = alignEnd ? TextAlign.end : TextAlign.start;
    return row.term != null
        ? GlossaryTermLabel(
            label: row.category,
            term: row.term!,
            style: style,
            textAlign: textAlign,
            minTapHeight: _kGlossaryRowHeight,
          )
        : Text(row.category, style: style, textAlign: textAlign);
  }
}

/// A player's name with the optional subtitle (e.g. `#2`) below it.
class _ColumnName extends StatelessWidget {
  const _ColumnName({
    required this.column,
    required this.layout,
    this.alignEnd = true,
  });

  final PostGameBreakdownColumn column;
  final _BreakdownLayout layout;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final textAlign = alignEnd ? TextAlign.end : TextAlign.start;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(column.name, textAlign: textAlign, style: layout.name(column)),
        if (column.subtitle != null)
          Text(column.subtitle!, textAlign: textAlign, style: layout.subtitle),
      ],
    );
  }
}

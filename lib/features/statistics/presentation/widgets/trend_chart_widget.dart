import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/post_game_stats_breakdown_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// One value of a [TrendChartWidget].
typedef TrendPoint = ({double value, DateTime date});

/// Vertical axis of a [TrendChartWidget]: three grid lines at round values,
/// the outer two enclosing the data.
@immutable
class TrendScale {
  const TrendScale(this.min, this.step);

  /// The smallest round scale whose three lines enclose [values].
  factory TrendScale.fit(Iterable<double> values) {
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = high - low;
    // A flat series still needs some height around it.
    if (span == 0) {
      if (high == 0) return const TrendScale(0, 0.5);
      final margin = high.abs() / 10;
      return TrendScale.fit([low - margin, high + margin]);
    }
    final needed = span / 2;
    var magnitude = math.pow(10, (math.log(needed) / math.ln10).floor());
    while (true) {
      for (final factor in const [1, 2, 3, 4, 5]) {
        final step = (factor * magnitude).toDouble();
        // The tolerance absorbs the rounding of steps such as 0.2.
        final min = (low / step + 1e-9).floorToDouble() * step;
        if (min + 2 * step >= high - step * 1e-6) return TrendScale(min, step);
      }
      magnitude *= 10;
    }
  }

  final double min;
  final double step;

  double get max => min + 2 * step;

  List<double> get lines => [min, min + step, max];

  /// Decimals that tell the three lines apart.
  int get decimals => step >= 1
      ? 0
      : (-(math.log(step) / math.ln10) - 1e-9).ceil();
}

/// How a figure evolves over the last legs or drills: one line, whose last
/// value is written (DESIGN_SYSTEM.md §7.3). Tapping a point gives its value
/// and its date.
class TrendChartWidget extends StatelessWidget {
  const TrendChartWidget({
    super.key,
    required this.title,
    required this.points,
    required this.format,
    required this.firstLabel,
    required this.lastLabel,
    this.scale,
    this.formatAxis,
  });

  final String title;

  /// Oldest first.
  final List<TrendPoint> points;

  /// Writes a value of the line, unit included.
  final String Function(double) format;

  /// Names of the first and the last point, under the chart.
  final String firstLabel;
  final String lastLabel;

  /// Fixed axis, e.g. 0–100 % for a rate. Fitted to the data when null.
  final TrendScale? scale;

  /// Writes a value of the axis. A plain number when null.
  final String Function(double)? formatAxis;

  static const double _plotHeight = 128;

  static const double _pointRadius = 4;

  /// More points than this and only the last one is drawn.
  static const int _maxDots = 20;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final secondary = AppTextStyles.labelSmall.copyWith(
      color: cs.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostGameSectionLabel(title),
        const SizedBox(height: AppSpacing.space2),
        if (points.length < 2)
          // One line instead of an empty chart, so the stats below stay near
          // the top of the page. It says what is missing (#287).
          Text(
            l10n.statsNeedTwoGames,
            style: AppTextStyles.bodyMedium.copyWith(
              color: cs.onSurfaceVariant,
            ),
          )
        else
          _chart(context, cs, secondary),
      ],
    );
  }

  Widget _chart(BuildContext context, ColorScheme cs, TextStyle secondary) {
    final axis = scale ?? TrendScale.fit(points.map((p) => p.value));
    final axisText =
        formatAxis ??
        (double v) => StatFormatter.fmtDouble(v, decimals: axis.decimals);
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    TextPainter paint(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textScaler: textScaler,
      textDirection: direction,
      maxLines: 1,
    )..layout();

    final axisLabels = [
      for (final v in axis.lines) paint(axisText(v), secondary),
    ];
    final axisWidth =
        axisLabels.map((p) => p.width).reduce(math.max).ceilToDouble() +
        AppSpacing.space3;
    for (final label in axisLabels) {
      label.dispose();
    }

    final last = points.last.value;
    final spots = [
      for (final (i, p) in points.indexed) FlSpot(i.toDouble(), p.value),
    ];
    final label = _LastValue(
      text: format(last),
      style: AppTextStyles.titleMedium.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w700,
      ),
      textScaler: textScaler,
      textDirection: direction,
      // Coming down to the last point, the line is above it.
      below: points[points.length - 2].value > last,
    );
    // The value may go past the plot, by an amount that depends on the text
    // size: the title and the labels below make room for it.
    final labelPainter = paint(label.text, label.style);
    final labelReach = _LastPointPainter.reach + labelPainter.height;
    labelPainter.dispose();
    final height = _plotHeight * (last - axis.min) / (axis.max - axis.min);
    final topSpace = label.below
        ? AppSpacing.space3
        : math.max(AppSpacing.space3, labelReach - (_plotHeight - height));
    final bottomSpace = label.below
        ? math.max(AppSpacing.space3, labelReach - height + AppSpacing.space1)
        : AppSpacing.space3;
    final locale = Localizations.localeOf(context).toLanguageTag();

    return Semantics(
      container: true,
      label: '$title, $lastLabel: ${format(last)}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(
                top: topSpace,
                right: AppSpacing.space3,
              ),
              child: SizedBox(
                height: _plotHeight,
                child: LineChart(
                  _data(cs, spots, axis, axisText, axisWidth, secondary,
                      label, locale),
                ),
              ),
            ),
            SizedBox(height: bottomSpace),
            Padding(
              padding: EdgeInsets.only(left: axisWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: Text(firstLabel, style: secondary)),
                  const SizedBox(width: AppSpacing.space2),
                  Flexible(child: Text(lastLabel, style: secondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  LineChartData _data(
    ColorScheme cs,
    List<FlSpot> spots,
    TrendScale axis,
    String Function(double) axisText,
    double axisWidth,
    TextStyle secondary,
    _LastValue label,
    String locale,
  ) {
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return LineChartData(
      minX: 0,
      maxX: spots.last.x,
      minY: axis.min,
      maxY: axis.max,
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipColor: (_) => cs.onSurface,
          getTooltipItems: (touched) => [
            for (final spot in touched)
              LineTooltipItem(
                '${format(spot.y)}\n'
                '${DateFormat.MMMd(locale).format(points[spot.spotIndex].date)}',
                AppTextStyles.labelSmall.copyWith(color: cs.surface),
              ),
          ],
        ),
      ),
      gridData: const FlGridData(show: false),
      // Drawn as extra lines: the chart skips a grid line on its own edges.
      extraLinesData: ExtraLinesData(
        extraLinesOnTop: false,
        horizontalLines: [
          for (final y in axis.lines)
            HorizontalLine(
              y: y,
              color: cs.outlineVariant.withValues(alpha: AppTheme.opacityChartGrid),
              strokeWidth: 1,
            ),
        ],
      ),
      titlesData: FlTitlesData(
        topTitles: hidden,
        rightTitles: hidden,
        bottomTitles: hidden,
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: axis.step,
            reservedSize: axisWidth,
            getTitlesWidget: (value, _) => Align(
              alignment: Alignment.centerLeft,
              child: Text(
                axisText(value),
                style: secondary,
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ),
      ),
      borderData: FlBorderData(show: false),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          // Straight segments: a smoothed line swings past its points, below
          // the lowest one.
          isCurved: false,
          color: cs.onSurface,
          barWidth: 2.5,
          isStrokeJoinRound: true,
          dotData: FlDotData(
            checkToShowDot: (spot, _) =>
                spots.length <= _maxDots || spot.x == spots.last.x,
            getDotPainter: (spot, _, _, index) => index == spots.length - 1
                ? _LastPointPainter(
                    label: label,
                    color: cs.primary,
                    ring: cs.surface,
                  )
                : FlDotCirclePainter(
                    radius: _pointRadius,
                    color: cs.onSurface,
                    strokeColor: cs.surface,
                    strokeWidth: 2,
                  ),
          ),
        ),
      ],
    );
  }
}

/// The value written next to the last point.
@immutable
class _LastValue {
  const _LastValue({
    required this.text,
    required this.style,
    required this.textScaler,
    required this.textDirection,
    required this.below,
  });

  final String text;
  final TextStyle style;
  final TextScaler textScaler;
  final TextDirection textDirection;
  final bool below;

  @override
  bool operator ==(Object other) =>
      other is _LastValue &&
      other.text == text &&
      other.style == style &&
      other.textScaler == textScaler &&
      other.textDirection == textDirection &&
      other.below == below;

  @override
  int get hashCode =>
      Object.hash(text, style, textScaler, textDirection, below);
}

/// The last point, in the accent, with its value above it (below when the
/// line comes down to it).
class _LastPointPainter extends FlDotPainter {
  const _LastPointPainter({
    required this.label,
    required this.color,
    required this.ring,
  });

  final _LastValue label;
  final Color color;
  final Color ring;

  static const double _radius = 6;
  static const double _ringWidth = 2;

  /// How far the value may go past the point, into the margin of the chart.
  static const double _overhang = 12;
  static const double _gap = 3;

  /// From the centre of the point to its value.
  static const double reach = _radius + _ringWidth + _gap;

  @override
  void draw(Canvas canvas, FlSpot spot, Offset offsetInCanvas) {
    canvas
      ..drawCircle(offsetInCanvas, _radius + _ringWidth, Paint()..color = ring)
      ..drawCircle(offsetInCanvas, _radius, Paint()..color = color);
    final painter = TextPainter(
      text: TextSpan(text: label.text, style: label.style),
      textScaler: label.textScaler,
      textDirection: label.textDirection,
      maxLines: 1,
    )..layout();
    painter
      ..paint(
        canvas,
        offsetInCanvas +
            Offset(
              _overhang - painter.width,
              label.below ? reach : -reach - painter.height,
            ),
      )
      ..dispose();
  }

  @override
  Size getSize(FlSpot spot) =>
      const Size.square(2 * (_radius + _ringWidth));

  @override
  Color get mainColor => color;

  @override
  FlDotPainter lerp(FlDotPainter a, FlDotPainter b, double t) => b;

  @override
  List<Object?> get props => [label, color, ring];
}

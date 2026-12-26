import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/text_measurer.dart';

/// One figure of a [StatsFiguresWidget].
typedef StatsFigure = ({String label, String value});

/// The headline of a statistics tab: two or three figures in one outlined
/// block (DESIGN_SYSTEM.md §7.2).
///
/// The figures are side by side, at the largest size that fits, and one above
/// the other when a share of the row is too narrow for a label word or a
/// value (long locales, large system text — DESIGN_SYSTEM §13).
class StatsFiguresWidget extends StatelessWidget {
  const StatsFiguresWidget({required this.figures, super.key});

  final List<StatsFigure> figures;

  static const double _verticalPadding = 12;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final measure = TextMeasurer.of(context);
    final numerals = TextMeasurer(
      measure.defaultStyle,
      AppTheme.scoreNumeralTextScaler(context),
      measure.textDirection,
    );
    final two = figures.length <= 2;
    final padding = two ? 16.0 : 12.0;
    final labelStyle = (two
            ? AppTextStyles.labelMedium
            : AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600))
        .copyWith(color: cs.onSurfaceVariant, height: 1.2);
    final sizes = [
      if (two) AppTextStyles.scoreInactive,
      AppTextStyles.scoreSmall,
      AppTextStyles.scoreCompact.copyWith(fontSize: 32),
    ];
    final line = AppTheme.outline(cs);

    return Container(
      decoration: AppTheme.outlinedCardDecoration(cs),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final share =
              constraints.maxWidth / figures.length -
              2 * padding -
              AppTheme.outlineWidth;
          TextStyle? fitting;
          if (figures.every(
            (f) => measure.widestWord(f.label, labelStyle) <= share,
          )) {
            for (final size in sizes) {
              if (figures.every(
                (f) => numerals.width(f.value, size) <= share,
              )) {
                fitting = size;
                break;
              }
            }
          }

          Widget cell(int i, {required bool stacked}) => Container(
            padding: EdgeInsets.symmetric(
              horizontal: padding,
              vertical: _verticalPadding,
            ),
            decoration: i == 0
                ? null
                : BoxDecoration(
                    border: AppTheme.lines(
                      cs,
                      stacked ? Border(top: line) : Border(left: line),
                    ),
                  ),
            child: _Figure(
              figure: figures[i],
              labelStyle: labelStyle,
              valueStyle: (fitting ?? AppTextStyles.scoreSmall).copyWith(
                color: cs.onSurface,
              ),
            ),
          );

          if (fitting == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < figures.length; i++)
                  cell(i, stacked: true),
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < figures.length; i++)
                  Expanded(child: cell(i, stacked: false)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.figure,
    required this.labelStyle,
    required this.valueStyle,
  });

  final StatsFigure figure;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    // Label at the top, value at the bottom: the values of a row line up even
    // when the labels wrap to different line counts.
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(figure.label, style: labelStyle),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            figure.value,
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            maxLines: 1,
            softWrap: false,
            style: valueStyle,
          ),
        ),
      ],
    ),
  );
}

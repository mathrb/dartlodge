import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/app_theme.dart';
import 'text_measurer.dart';

/// One figure of a [PostGameHeroCard].
class PostGameHeroStat {
  const PostGameHeroStat({required this.label, required this.value});

  final String label;
  final String value;
}

/// The result of a finished game: an outlined card with an optional badge, a
/// headline and a subline on the left, and the main figures on the right
/// (DESIGN_SYSTEM.md §7.2). The figures move below the header, in two
/// columns, when there are more than two or when the text does not fit.
class PostGameHeroCard extends StatelessWidget {
  const PostGameHeroCard({
    super.key,
    required this.headline,
    this.badge,
    this.subline,
    this.stats = const [],
    this.muted = false,
    this.caption,
  });

  /// The winner's name, or a status such as "Not checked out".
  final String headline;

  /// Short state above the headline (e.g. "Winner").
  final String? badge;

  final String? subline;

  /// The first one is the main figure: it is the largest, and it takes the
  /// accent unless [muted].
  final List<PostGameHeroStat> stats;

  /// Nothing to celebrate (a tie, a game ended early, a lost drill): no accent
  /// on the badge or on the main figure.
  final bool muted;

  /// First line of the card, over its whole width (e.g. the game and its date
  /// in the history). The figures then go below the header.
  final Widget? caption;

  static const EdgeInsets _headerPadding = EdgeInsets.symmetric(
    horizontal: 20,
    vertical: 18,
  );
  static const EdgeInsets _badgePadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 4,
  );
  static const double _statsPadding = 12;

  /// Share of the card the figures take beside the header, room permitting.
  static const double _statsShare = 0.47;
  static const double _minHeadlineSize = 20;

  static TextStyle _headlineStyle(ColorScheme cs) =>
      AppTextStyles.headlineLarge.copyWith(color: cs.onSurface);

  static TextStyle _badgeStyle(Color color) => AppTextStyles.labelSmall
      .copyWith(color: color, fontWeight: FontWeight.w700);

  static TextStyle _sublineStyle(ColorScheme cs) => AppTextStyles.labelMedium
      .copyWith(color: cs.onSurfaceVariant, height: 1.2);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final measure = TextMeasurer.of(context);

    return Container(
      width: double.infinity,
      decoration: AppTheme.outlinedCardDecoration(cs),
      child: caption == null
          ? _result(cs, measure)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: caption,
                ),
                _result(cs, measure),
              ],
            ),
    );
  }

  Widget _result(ColorScheme cs, TextMeasurer measure) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (stats.isEmpty) return _header(cs, measure, width);

      final headerNeeds = _headerMinWidth(measure, cs);
      final statsNeed = _statsMinWidth(context, measure, cs);
      // Beside the header only while no word of it has to break.
      if (caption == null &&
          stats.length <= 2 &&
          headerNeeds + statsNeed <= width) {
        final wanted = width * _statsShare;
        final statsWidth = wanted < statsNeed
            ? statsNeed
            : (wanted > width - headerNeeds ? width - headerNeeds : wanted);
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _header(cs, measure, width - statsWidth)),
              _figures(
                cs,
                width: statsWidth,
                border: AppTheme.lines(cs, Border(left: _line(cs))),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (i, stat) in stats.indexed) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.space3),
                      _HeroStat(
                        stat: stat,
                        main: i == 0,
                        large: i == 0,
                        accent: !muted,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(cs, measure, width),
          _figures(
            cs,
            border: AppTheme.lines(cs, Border(top: _line(cs))),
            child: _grid(
              twoColumns:
                  _statWidth(context, measure, cs, largeFirst: false) * 2 +
                      2 * _statsPadding <=
                  width,
            ),
          ),
        ],
      );
    },
  );

  static BorderSide _line(ColorScheme cs) => AppTheme.outline(cs);

  Widget _figures(
    ColorScheme cs, {
    required Border border,
    required Widget child,
    double? width,
  }) => Container(
    width: width,
    padding: const EdgeInsets.symmetric(
      horizontal: _statsPadding,
      vertical: 14,
    ),
    decoration: BoxDecoration(border: border),
    child: child,
  );

  Widget _grid({required bool twoColumns}) {
    final perRow = twoColumns ? 2 : 1;
    return Column(
      children: [
        for (var i = 0; i < stats.length; i += perRow) ...[
          if (i > 0) const SizedBox(height: AppSpacing.space3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var j = i; j < i + perRow && j < stats.length; j++)
                Expanded(
                  child: _HeroStat(
                    stat: stats[j],
                    main: j == 0,
                    large: false,
                    accent: !muted,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _header(ColorScheme cs, TextMeasurer measure, double width) {
    final style = _headlineStyle(cs);
    // A single word wider than the card gets a smaller size: it must not
    // break in the middle.
    final available = width - _headerPadding.horizontal;
    final widest = measure.widestWord(headline, style);
    var size = style.fontSize!;
    if (widest > available && available > 0) {
      size = (size * available / widest).floorToDouble();
      if (size < _minHeadlineSize) size = _minHeadlineSize;
    }

    // Read as a whole, before the figures.
    return MergeSemantics(
      child: Padding(
        padding: _headerPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: badge == null
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            if (badge != null) ...[
              // Not a Container, which would add the outline to its padding.
              DecoratedBox(
                decoration: muted
                    ? AppTheme.blockDecoration(cs, radius: AppTheme.radiusSmall)
                    : BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusSmall,
                        ),
                      ),
                child: Padding(
                  padding: _badgePadding,
                  child: Text(
                    badge!,
                    style: _badgeStyle(muted ? cs.onSurface : cs.onPrimary),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.space4),
            ],
            Text(
              headline,
              style: style.copyWith(fontSize: size),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            if (subline != null) ...[
              const SizedBox(height: AppSpacing.space2),
              Text(subline!, style: _sublineStyle(cs)),
            ],
          ],
        ),
      ),
    );
  }

  /// Narrowest header (padding included) that breaks no word.
  double _headerMinWidth(TextMeasurer measure, ColorScheme cs) {
    final content = [
      measure.widestWord(headline, _headlineStyle(cs)),
      if (subline != null) measure.widestWord(subline!, _sublineStyle(cs)),
      if (badge != null)
        measure.width(badge!, _badgeStyle(cs.onSurface)) +
            _badgePadding.horizontal,
    ].reduce((a, b) => a > b ? a : b);
    return content.ceilToDouble() + _headerPadding.horizontal;
  }

  /// Narrowest column (padding included) beside the header.
  double _statsMinWidth(
    BuildContext context,
    TextMeasurer measure,
    ColorScheme cs,
  ) =>
      _statWidth(context, measure, cs, largeFirst: true) +
      2 * _statsPadding +
      AppTheme.outlineWidth;

  /// Width that keeps every figure and every label on one line.
  double _statWidth(
    BuildContext context,
    TextMeasurer measure,
    ColorScheme cs, {
    required bool largeFirst,
  }) {
    final numerals = TextMeasurer(
      measure.defaultStyle,
      AppTheme.scoreNumeralTextScaler(context),
      measure.textDirection,
    );
    var content = 0.0;
    for (final (i, stat) in stats.indexed) {
      final label = measure.width(stat.label, _HeroStat.labelStyle(cs));
      final value = numerals.width(
        stat.value,
        _HeroStat.valueStyle(large: largeFirst && i == 0),
      );
      if (label > content) content = label;
      if (value > content) content = value;
    }
    return content.ceilToDouble();
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.stat,
    required this.main,
    required this.large,
    required this.accent,
  });

  final PostGameHeroStat stat;
  final bool main;
  final bool large;
  final bool accent;

  static TextStyle labelStyle(ColorScheme cs) =>
      AppTextStyles.bodyMedium.copyWith(
        color: cs.onSurfaceVariant,
        fontWeight: FontWeight.w600,
        height: 1.2,
      );

  static TextStyle valueStyle({required bool large}) =>
      large ? AppTextStyles.scoreMedium : AppTextStyles.scoreSmall;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Column(
        children: [
          Text(stat.label, textAlign: TextAlign.center, style: labelStyle(cs)),
          const SizedBox(height: AppSpacing.space1),
          Text(
            stat.value,
            textScaler: AppTheme.scoreNumeralTextScaler(context),
            maxLines: 1,
            softWrap: false,
            style: valueStyle(large: large).copyWith(
              color: main && accent
                  ? AppTheme.accentForeground(context)
                  : cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/app_header.dart';
import 'dot_row_widget.dart';
import 'game_key_widget.dart';

const _row1 = [20, 19, 18, 17, 16, 15, 14, 13, 12, 11];
const _row2 = [10, 9, 8, 7, 6, 5, 4, 3, 2, 1];

/// The full keypad: singles, doubles and triples (`D` / `T` prefix and dots),
/// then Miss, 25 and 50 (DESIGN_SYSTEM.md §7.1, "Keys").
class DartInputGridWidget extends StatelessWidget {
  const DartInputGridWidget({
    required this.onSegmentTapped,
    this.enabled = true,
    super.key,
  });

  final void Function(String segment) onSegmentTapped;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final compact = AppHeader.compactOf(context);
    final inset = compact ? 1.5 : 2.0;
    // Every key of a block is fitted as if it held its widest label, so at
    // large text D20 and D11 shrink by the same amount.
    final numberStyle = _numberStyle(cs, compact);
    final singleWidth = _textWidth(context, '20', numberStyle);
    final prefixedWidth = _textWidth(context, 'D20', numberStyle);
    final specialStyle = AppTextStyles.segmentButton.copyWith(
      fontWeight: FontWeight.w700,
    );

    Widget special({
      required int flex,
      required String segment,
      required String semanticLabel,
      required Widget child,
      GameKeyStyle style = GameKeyStyle.tone,
    }) => Expanded(
      flex: flex,
      child: Semantics(
        label: semanticLabel,
        child: GameKeyWidget(
          onTap: enabled ? () => onSegmentTapped(segment) : null,
          inset: inset,
          style: style,
          outlineWidth: AppTheme.dividerWidth,
          // Fixed-height row: scale down at large text rather than overflow.
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(4 - inset, 0, 4 - inset, compact ? 2 : 4),
      child: Column(
        children: [
          for (final prefix in const ['', 'D', 'T'])
            for (final numbers in const [_row1, _row2])
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final n in numbers)
                      Expanded(
                        child: _NumberKey(
                          number: n,
                          prefix: prefix,
                          inset: inset,
                          compact: compact,
                          labelWidth: prefix.isEmpty
                              ? singleWidth
                              : prefixedWidth,
                          onTap: enabled
                              ? () => onSegmentTapped('$prefix$n')
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
          SizedBox(
            height: compact ? 48 : 52,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                special(
                  flex: 2,
                  segment: 'MISS',
                  semanticLabel: l10n.gameSegmentMiss,
                  style: GameKeyStyle.outlined,
                  // The key's name is the same word: say it once.
                  child: ExcludeSemantics(
                    child: Text(
                      l10n.gameSegmentMiss,
                      style: specialStyle.copyWith(color: cs.error),
                    ),
                  ),
                ),
                special(
                  flex: 3,
                  segment: 'SB',
                  semanticLabel: l10n.gameSegmentSingleBull,
                  child: Text(
                    '25',
                    style: specialStyle.copyWith(color: cs.onSurface),
                  ),
                ),
                special(
                  flex: 3,
                  segment: 'DB',
                  semanticLabel: l10n.gameSegmentDoubleBull,
                  child: Text(
                    '50',
                    style: specialStyle.copyWith(color: cs.onSurface),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _numberStyle(ColorScheme cs, bool compact) => AppTextStyles
    .segmentButton
    .copyWith(fontSize: compact ? 18 : null, color: cs.onSurface);

/// Width of [text] as a [Text] of [style] lays it out here.
double _textWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

class _NumberKey extends StatelessWidget {
  const _NumberKey({
    required this.number,
    required this.prefix,
    required this.inset,
    required this.compact,
    required this.labelWidth,
    required this.onTap,
  });

  final int number;

  /// '' for singles, 'D' / 'T' for doubles / triples: the same notation
  /// as the checkout route, the dart chips and the history.
  final String prefix;
  final double inset;
  final bool compact;

  /// Least width the label is fitted at: the widest label of its block.
  final double labelWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final (semanticLabel, dots) = switch (prefix) {
      '' => (l10n.gameSegmentSingle(number), 0),
      'D' => (l10n.gameSegmentDouble(number), 2),
      _ => (l10n.gameSegmentTriple(number), 3),
    };
    final style = _numberStyle(cs, compact);
    return Semantics(
      label: semanticLabel,
      child: GameKeyWidget(
        onTap: onTap,
        inset: inset,
        style: dots == 0 ? GameKeyStyle.tone : GameKeyStyle.outlined,
        outlineWidth: AppTheme.dividerWidth,
        // Ten keys per row are narrow, so at large text the label + dots
        // scale down together on one line instead of stacking "19" as
        // "1" / "9".
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: labelWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (prefix.isNotEmpty)
                        // Visual only: the key's Semantics label already
                        // says "Double 12" / "Triple 19", and the e2e suite
                        // selects keys by that name ("Triple 20 20").
                        ExcludeSemantics(
                          child: Text(prefix, maxLines: 1, style: style),
                        ),
                      Text('$number', maxLines: 1, style: style),
                    ],
                  ),
                  if (dots > 0) ...[
                    SizedBox(height: compact ? 1 : 4),
                    DotRow(
                      count: dots,
                      color: cs.onSurfaceVariant,
                      size: 5,
                      gap: 3,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

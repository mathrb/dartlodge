import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/app_header.dart';
import 'dot_row_widget.dart';
import 'game_key_widget.dart';

const _row1 = [20, 19, 18, 17, 16, 15, 14, 13, 12, 11];
const _row2 = [10, 9, 8, 7, 6, 5, 4, 3, 2, 1];

/// The full keypad: singles (filled), doubles and triples (outlined, `D` / `T`
/// prefix and dots), then Miss, 25 and 50 (DESIGN_SYSTEM.md §7.1, "Keys").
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
    final specialStyle = AppTextStyles.segmentButton.copyWith(
      fontWeight: FontWeight.w700,
    );

    Widget special({
      required int flex,
      required String segment,
      required String semanticLabel,
      required Widget child,
      Color? fill,
      double? outlineWidth,
    }) => Expanded(
      flex: flex,
      child: Semantics(
        label: semanticLabel,
        child: GameKeyWidget(
          onTap: enabled ? () => onSegmentTapped(segment) : null,
          inset: inset,
          fill: fill,
          outlineWidth: outlineWidth,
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
                  outlineWidth: AppTheme.dividerWidth,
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
                  fill: cs.surfaceContainer,
                  child: Text(
                    '25',
                    style: specialStyle.copyWith(color: cs.onSurface),
                  ),
                ),
                special(
                  flex: 3,
                  segment: 'DB',
                  semanticLabel: l10n.gameSegmentDoubleBull,
                  fill: cs.surfaceContainer,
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

class _NumberKey extends StatelessWidget {
  const _NumberKey({
    required this.number,
    required this.prefix,
    required this.inset,
    required this.compact,
    required this.onTap,
  });

  final int number;

  /// '' for singles, 'D' / 'T' for doubles / triples: the same notation
  /// as the checkout route, the dart chips and the history.
  final String prefix;
  final double inset;
  final bool compact;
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
    final style = AppTextStyles.segmentButton.copyWith(
      fontSize: compact ? 18 : null,
      color: cs.onSurface,
    );
    return Semantics(
      label: semanticLabel,
      child: GameKeyWidget(
        onTap: onTap,
        inset: inset,
        fill: dots == 0 ? cs.surfaceContainer : null,
        outlineWidth: dots == 0 ? null : AppTheme.dividerWidth,
        // Ten keys per row are narrow, so at large text the label + dots
        // scale down together on one line instead of stacking "19" as
        // "1" / "9".
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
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
    );
  }
}

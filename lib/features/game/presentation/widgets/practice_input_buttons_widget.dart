import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/constants.dart';
import '../../../../core/widgets/app_header.dart';
import 'dot_row_widget.dart';
import 'game_key_widget.dart';
import 'manual_scoring_input.dart';

class PracticeInputButtonsWidget extends StatelessWidget {
  const PracticeInputButtonsWidget({
    required this.gameType,
    required this.currentTarget,
    required this.onDartThrown,
    required this.enabled,
    this.doublesOnly = false,
    this.fullBoard = false,
    super.key,
  });

  final GameType gameType;
  final int? currentTarget;
  final void Function(String segment) onDartThrown;
  final bool enabled;
  final bool doublesOnly;

  /// Offer the full board picker regardless of game type, the live target, or
  /// [doublesOnly]. Camera-first boards set it for BOTH paths of the dart band —
  /// correcting a recorded dart and adding one the camera missed — so the
  /// player gets one picker for what is, to them, the same action (#799):
  ///
  ///  * Correction: a false-positive auto-score may have advanced the target,
  ///    and the player must be able to record the segment actually thrown so
  ///    the engine replay can roll the advance back (#500).
  ///  * Missed-dart entry: a dart the camera missed may have landed on another
  ///    number; the target-scoped bar could only record it as MISS, which is
  ///    wrong for the throw history and mislabels the captured frame (#537).
  ///
  /// This intentionally bypasses the Doubles-Only S/T tap restriction (#322):
  /// the sheet records what was thrown, and the engine still treats a
  /// non-double as a non-advancing hit. Manual (non-camera) entry and
  /// correction keep the game's own picker (default false).
  ///
  /// Every full-board picker here — this one and Catch 40 / Checkout Practice
  /// live entry — follows the Simplified scoring keypad setting via
  /// [ManualScoringInput].
  final bool fullBoard;

  /// Whether the input is the full keypad, which fills the height it gets,
  /// rather than the bar of the current target.
  static bool usesKeypad(GameType gameType, {bool fullBoard = false}) =>
      fullBoard ||
      gameType == GameType.catch40 ||
      gameType == GameType.checkoutPractice;

  @override
  Widget build(BuildContext context) {
    if (usesKeypad(gameType, fullBoard: fullBoard)) {
      return ManualScoringInput(
        onSegmentTapped: onDartThrown,
        enabled: enabled,
      );
    }

    final l10n = AppLocalizations.of(context);
    final n = currentTarget ?? 1;
    final cells = [
      _TargetKey(
        label: l10n.gameSegmentMiss,
        segment: 'MISS',
        semanticLabel: l10n.gameSegmentMiss,
      ),
      if (gameType == GameType.bobs27) ...[
        // Round 21 is the Double Bull finale (#588).
        if (n == 25)
          _TargetKey(
            label: l10n.gameSegmentDoubleBull,
            segment: 'DB',
            semanticLabel: l10n.gameSegmentDoubleBull,
            dots: 2,
          )
        else
          _TargetKey(
            label: l10n.gameSegmentDouble(n),
            segment: 'D$n',
            semanticLabel: l10n.gameSegmentDouble(n),
            dots: 2,
          ),
      ] else ...[
        _TargetKey(
          label: '$n',
          segment: '$n',
          semanticLabel: l10n.gameSegmentSingle(n),
          outOfPlay: doublesOnly,
        ),
        _TargetKey(
          label: 'D$n',
          segment: 'D$n',
          semanticLabel: l10n.gameSegmentDouble(n),
          dots: 2,
        ),
        _TargetKey(
          label: 'T$n',
          segment: 'T$n',
          semanticLabel: l10n.gameSegmentTriple(n),
          dots: 3,
          outOfPlay: doublesOnly,
        ),
      ],
    ];

    return Padding(
      // The keys carry the other 3 dp of each gap and margin.
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      child: SizedBox(
        height: AppHeader.compactOf(context) ? 62 : 78,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final cell in cells)
              Expanded(
                child: _TargetKeyWidget(
                  cell: cell,
                  onTap: enabled && !cell.outOfPlay
                      ? () => onDartThrown(cell.segment)
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One key of the target bar.
class _TargetKey {
  const _TargetKey({
    required this.label,
    required this.segment,
    required this.semanticLabel,
    this.dots = 0,
    this.outOfPlay = false,
  });

  final String label;
  final String segment;
  final String semanticLabel;

  /// Multiplier shown as dots under the label; 0 leaves their place empty.
  final int dots;

  /// Around the Clock's Doubles Only: the single and the triple are dimmed and
  /// reject taps, so that a misclick doesn't silently waste a dart (#322).
  final bool outOfPlay;
}

class _TargetKeyWidget extends StatelessWidget {
  const _TargetKeyWidget({required this.cell, required this.onTap});

  final _TargetKey cell;
  final VoidCallback? onTap;

  static const double _dotSize = 5;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final miss = cell.segment == 'MISS';
    return Semantics(
      label: cell.semanticLabel,
      button: true,
      enabled: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: Opacity(
        opacity: cell.outOfPlay ? 0.38 : 1,
        child: GameKeyWidget(
          onTap: onTap,
          fill: miss ? null : cs.surfaceContainer,
          outlineWidth: miss ? AppTheme.outlineWidth : null,
          inset: 3,
          radius: AppTheme.radiusMedium,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    cell.label,
                    maxLines: 1,
                    style: AppTextStyles.segmentButton.copyWith(
                      fontSize: miss ? 22 : 24,
                      fontWeight: FontWeight.w700,
                      color: miss ? cs.error : cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: _dotSize,
                    child: cell.dots == 0
                        ? null
                        : DotRow(
                            count: cell.dots,
                            color: cs.onSurfaceVariant,
                            size: _dotSize,
                            gap: 3,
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

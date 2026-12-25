import 'package:flutter/material.dart';

import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// One player of the line-up, in throwing order (DESIGN_SYSTEM.md §7.2).
///
/// Its handle works inside a reorderable list, where the card is [index].
class LineupCardWidget extends StatelessWidget {
  const LineupCardWidget({
    required this.index,
    required this.name,
    required this.statLabel,
    required this.onRemove,
    this.handicap = 0,
    this.onHandicapChanged,
    this.handicapValues = const [],
    super.key,
  });

  final int index;
  final String name;
  final String statLabel;
  final VoidCallback onRemove;
  final int handicap;

  /// Null hides the handicap: the game has none.
  final ValueChanged<int>? onHandicapChanged;
  final List<int> handicapValues;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    // A Material, because the card is painted alone while it is dragged.
    return Material(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        side: BorderSide(color: cs.outline, width: AppTheme.outlineWidth),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: SizedBox(
                width: 48,
                height: 60,
                child: Icon(
                  Icons.drag_indicator,
                  color: cs.onSurfaceVariant,
                  semanticLabel: l10n.setupDragToReorder,
                ),
              ),
            ),
            SizedBox(
              width: 28,
              child: Text(
                '${index + 1}',
                textScaler: AppTheme.scoreNumeralTextScaler(context),
                style: AppTextStyles.headlineMedium.copyWith(
                  color: index == 0
                      ? AppTheme.accentForeground(context)
                      : cs.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.titleLarge?.copyWith(
                      color: cs.onSurface,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    statLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (onHandicapChanged != null)
              _HandicapButton(
                handicap: handicap,
                onChanged: onHandicapChanged!,
                values: handicapValues,
              ),
            IconButton(
              onPressed: onRemove,
              icon: Icon(
                Icons.remove_circle_outline,
                color: cs.onSurfaceVariant,
                semanticLabel: l10n.setupRemovePlayer(name),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HandicapButton extends StatelessWidget {
  const _HandicapButton({
    required this.handicap,
    required this.onChanged,
    required this.values,
  });

  final int handicap;
  final ValueChanged<int> onChanged;
  final List<int> values;

  static String _label(int value) {
    if (value == 0) return '0';
    return value > 0 ? '+$value' : '−${value.abs()}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return PopupMenuButton<int>(
      initialValue: handicap,
      onSelected: onChanged,
      tooltip: AppLocalizations.of(context).setupSetHandicap,
      // The block is 40 dp high, its touch area 48.
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: kMinInteractiveDimension,
          minWidth: kMinInteractiveDimension,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.space3,
              vertical: AppSpacing.space1,
            ),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                'HCP ${_label(handicap)}',
                maxLines: 1,
                style: tt.labelSmall?.copyWith(
                  color: handicap == 0
                      ? cs.onSurface
                      : AppTheme.accentForeground(context),
                ),
              ),
            ),
          ),
        ),
      ),
      itemBuilder: (_) => [
        for (final value in values)
          PopupMenuItem<int>(value: value, child: Text(_label(value))),
      ],
    );
  }
}

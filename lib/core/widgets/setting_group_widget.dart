import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';

/// A group of setting rows (DESIGN_SYSTEM.md §7.2): a divider above, an
/// optional small title, then the rows.
///
/// The rows are plain [ListTile]s and [SwitchListTile]s; the group gives them
/// their text styles and spacing.
class SettingGroupWidget extends StatelessWidget {
  const SettingGroupWidget({
    required this.children,
    this.title,
    this.divided = true,
    super.key,
  });

  final String? title;
  final List<Widget> children;

  /// False for the first group of a page.
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (divided)
          const Divider(
            height: AppSpacing.space4,
            indent: AppSpacing.space4,
            endIndent: AppSpacing.space4,
          ),
        if (title != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
            child: Semantics(
              container: true,
              header: true,
              child: Text(
                title!,
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          ),
        ListTileTheme.merge(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.space4,
          ),
          minVerticalPadding: AppSpacing.space2,
          minTileHeight: 48,
          titleAlignment: ListTileTitleAlignment.center,
          iconColor: cs.onSurface,
          titleTextStyle: tt.titleSmall?.copyWith(color: cs.onSurface),
          subtitleTextStyle: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // One node per row: left alone, a row merges with the title or
              // with a neighbour that has no action.
              for (final row in children)
                Semantics(container: true, child: row),
            ],
          ),
        ),
      ],
    );
  }
}

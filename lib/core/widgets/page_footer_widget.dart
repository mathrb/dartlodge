import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_theme.dart';

/// The fixed bottom of a page, holding its actions (DESIGN_SYSTEM.md §7.2).
///
/// The page provides the safe area.
class PageFooterWidget extends StatelessWidget {
  const PageFooterWidget({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: AppTheme.lines(
        Theme.of(context).colorScheme,
        Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outline,
            width: AppTheme.outlineWidth,
          ),
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.space3),
      child: child,
    ),
  );
}

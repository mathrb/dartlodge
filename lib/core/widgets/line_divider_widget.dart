import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_theme.dart';

/// Divider between two groups of a page (DESIGN_SYSTEM.md §2.5).
class LineDividerWidget extends StatelessWidget {
  const LineDividerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: AppSpacing.space4,
      child: Center(
        child: Container(
          height: AppTheme.dividerWidth,
          margin: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
          decoration: BoxDecoration(
            border: AppTheme.lines(cs, Border(top: AppTheme.divider(cs))),
          ),
        ),
      ),
    );
  }
}

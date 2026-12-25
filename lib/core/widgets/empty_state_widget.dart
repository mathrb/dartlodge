import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';

/// A page with nothing to list: an icon, one sentence, and the action that
/// helps when there is one (DESIGN_SYSTEM.md §7.4). Scrolls when a short
/// screen or large text leaves no room.
class EmptyStateWidget extends StatelessWidget {
  const EmptyStateWidget({
    required this.icon,
    required this.title,
    this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;

  /// A detail below [title], in secondary text.
  final String? message;

  /// A themed button. Outlined, or filled when it is the only way forward.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: 36,
          vertical: AppSpacing.space4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: cs.onSurfaceVariant),
            const SizedBox(height: AppSpacing.space3),
            Text(
              title,
              style: tt.titleMedium?.copyWith(color: cs.onSurface),
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.space2),
              Text(
                message!,
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.space5),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

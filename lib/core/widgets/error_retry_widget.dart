import 'package:flutter/material.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../utils/app_spacing.dart';
import 'empty_state_widget.dart';

/// A shared error widget for `AsyncValue.when()` error branches.
///
/// Without [title]: a compact message and a text button, for sections and
/// height-constrained widgets.
///
/// With [title]: the empty state of DESIGN_SYSTEM.md §7.4 with a filled retry
/// button, for a page whose content could not be loaded. [message] then adds a
/// detail, or is left out.
class ErrorRetryWidget extends StatelessWidget {
  final String? message;
  final VoidCallback onRetry;
  final String? title;

  const ErrorRetryWidget({
    super.key,
    this.message,
    required this.onRetry,
    this.title,
  }) : assert(message != null || title != null);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (title == null) {
      final theme = Theme.of(context);
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.space2),
            TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
          ],
        ),
      );
    }

    return EmptyStateWidget(
      icon: Icons.warning_amber_rounded,
      title: title!,
      message: message,
      action: FilledButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: Text(l10n.commonRetry),
      ),
    );
  }
}

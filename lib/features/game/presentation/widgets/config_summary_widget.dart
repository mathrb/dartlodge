import 'package:flutter/material.dart';

import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// Name of the game then its settings, on the way to the configuration sheet
/// (DESIGN_SYSTEM.md §7.2).
class ConfigSummaryWidget extends StatelessWidget {
  const ConfigSummaryWidget({
    required this.name,
    required this.details,
    required this.onEdit,
    super.key,
  });

  final String name;
  final List<String> details;

  /// Null when the game has nothing to configure: no edit icon then.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.space4,
              vertical: AppSpacing.space2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: name,
                          style: AppTextStyles.headlineSmall,
                        ),
                        if (details.isNotEmpty)
                          TextSpan(
                            text: '  ${details.join(', ')}',
                            style: AppTextStyles.labelMedium,
                          ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cs.onSurface),
                  ),
                ),
                if (onEdit != null) ...[
                  const SizedBox(width: AppSpacing.space3),
                  Icon(
                    Icons.edit_outlined,
                    size: 24,
                    color: cs.onSurface,
                    semanticLabel: AppLocalizations.of(context).setupEditConfig,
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

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/features/achievements/domain/achievement.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_status.dart';
import 'package:dart_lodge/features/achievements/presentation/achievement_l10n.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// A single achievement card (#526): a trophy beside the title and the full
/// description, then the unlock date when unlocked, or a `current/target`
/// progress bar for a still-locked counter. Unlocked cards are filled, locked
/// ones outlined.
///
/// The card is a full-width row whose height follows its content, so the
/// description and the date wrap at any text scale instead of being cut.
class AchievementCard extends StatelessWidget {
  const AchievementCard({
    super.key,
    required this.status,
    this.unlockedAt,
  });

  final AchievementStatus status;

  /// When the achievement was unlocked, or null if still locked.
  final DateTime? unlockedAt;

  bool get _unlocked => unlockedAt != null;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final a = status.achievement;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: _unlocked
          ? BoxDecoration(
              color: cs.surfaceContainer,
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            )
          : AppTheme.outlinedCardDecoration(cs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.emoji_events_outlined,
            color: _unlocked ? AppTheme.award(context) : cs.outlineVariant,
            size: 28,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  achievementTitle(l10n, a),
                  style: AppTextStyles.titleMedium.copyWith(
                    color: cs.onSurface,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: AppSpacing.space1),
                Text(
                  achievementDescription(l10n, a),
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (_unlocked) ...[
                  const SizedBox(height: AppSpacing.space2),
                  Text(
                    l10n.achievementUnlockedOn(
                      DateFormat.yMMMd(
                              Localizations.localeOf(context).toLanguageTag())
                          .format(unlockedAt!),
                    ),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ] else if (a.kind == AchievementKind.counter) ...[
                  const SizedBox(height: AppSpacing.space2),
                  _CounterProgress(status: status),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CounterProgress extends StatelessWidget {
  const _CounterProgress({required this.status});

  final AchievementStatus status;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 8,
            decoration: BoxDecoration(
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: LinearProgressIndicator(
              value: status.progress,
              color: cs.onSurface,
              backgroundColor: Colors.transparent,
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.space3),
        Text(
          l10n.achievementProgress(
            StatFormatter.fmtIntGrouped(status.current, locale),
            StatFormatter.fmtIntGrouped(status.target, locale),
          ),
          style: AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

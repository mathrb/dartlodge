import 'package:flutter/material.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/stat_formatter.dart';

/// Overall hit rate in Around the Clock, then the best and weakest numbers.
/// Sits beside the board, in a narrow column.
class AtcSummaryColumnWidget extends StatelessWidget {
  const AtcSummaryColumnWidget({
    super.key,
    required this.hits,
    required this.attempts,
  });

  final Map<int, int> hits;
  final Map<int, int> attempts;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    final totalAttempts = attempts.values.fold(0, (a, b) => a + b);
    final totalHits = hits.values.fold(0, (a, b) => a + b);
    final overall = totalAttempts > 0 ? totalHits / totalAttempts : null;

    // Per-segment rates (only for attempted segments)
    final rates = <int, double>{
      for (final k in attempts.keys)
        if ((attempts[k] ?? 0) > 0) k: (hits[k] ?? 0) / attempts[k]!,
    };

    final sorted = rates.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });

    final best3 = sorted.take(3).toList();
    // Filter out segments already shown in best3 to avoid overlap
    final best3Keys = best3.map((e) => e.key).toSet();
    final worst3 = sorted.reversed
        .where((e) => !best3Keys.contains(e.key))
        .take(3)
        .toList();

    String fmtRate(double v) => StatFormatter.fmtPct(v, decimals: 0);

    // One line, scaled down when the column is too narrow: a long single word
    // ("Meilleurs", "Schwächste") would otherwise break.
    Widget oneLine(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    );
    final secondary = AppTextStyles.labelSmall.copyWith(
      color: cs.onSurfaceVariant,
      height: 1.2,
    );

    List<Widget> section(String title, List<MapEntry<int, double>> entries) => [
      const SizedBox(height: AppSpacing.space3),
      oneLine(title, secondary),
      const SizedBox(height: AppSpacing.space1),
      if (entries.isEmpty)
        Text(l10n.summaryNoData, style: secondary)
      else
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Text(
                  '${e.key}',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: cs.onSurface,
                    height: 1.2,
                  ),
                ),
                const SizedBox(width: AppSpacing.space1),
                Expanded(
                  child: Text(
                    fmtRate(e.value),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.titleSmall.copyWith(
                      color: cs.onSurfaceVariant,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        oneLine(l10n.summaryOverall, secondary),
        oneLine(
          overall != null ? fmtRate(overall) : StatFormatter.fmtInt(null),
          AppTextStyles.headlineMedium.copyWith(
            color: overall != null ? cs.onSurface : cs.onSurfaceVariant,
          ),
        ),
        ...section(l10n.summaryBest, best3),
        ...section(l10n.summaryWeakest, worst3),
      ],
    );
  }
}

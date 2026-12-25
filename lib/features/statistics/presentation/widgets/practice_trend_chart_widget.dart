import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/constants.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../providers/player_stats_page_provider.dart';
import 'trend_chart_widget.dart';

/// Score (or success rate) of the last drills of the selected practice game.
/// Drills without a value are left out.
class PracticeTrendChartWidget extends ConsumerWidget {
  final String playerId;

  const PracticeTrendChartWidget({super.key, required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncHistory = ref.watch(practiceDrillHistoryProvider(playerId));
    final gameType = ref.watch(
      playerStatsPageProvider(playerId).select(
        (s) => s.selectedPracticeGameType,
      ),
    );
    final l10n = AppLocalizations.of(context);

    return asyncHistory.when(
      loading: () => const LoadingSpinnerWidget(height: 200),
      error: (e, _) => ErrorRetryWidget(
        message: l10n.statsChartLoadFailed(e.toString()),
        onRetry: () => ref.invalidate(practiceDrillHistoryProvider(playerId)),
      ),
      data: (history) {
        final points = <TrendPoint>[
          for (final drill in history)
            if (drill.practiceScore case final score?)
              (value: score, date: drill.gameDate),
        ];
        final isRate =
            gameType == GameType.aroundTheClock ||
            gameType == GameType.checkoutPractice;
        return TrendChartWidget(
          title: l10n.statsTrendPerDrill(switch (gameType) {
            GameType.aroundTheClock => l10n.statsHitRate,
            GameType.checkoutPractice => l10n.statsSuccessRate,
            _ => l10n.statsChartScore,
          }),
          points: points,
          format: isRate ? StatFormatter.fmtPct : StatFormatter.fmtDouble,
          // Rates span 0–100 %, so that the floor means 0 %, not the worst
          // drill.
          scale: isRate ? const TrendScale(0, 0.5) : null,
          formatAxis: isRate ? StatFormatter.fmtPct : null,
          firstLabel: l10n.statsTrendDrill(1),
          lastLabel: l10n.statsTrendDrill(points.length),
        );
      },
    );
  }
}

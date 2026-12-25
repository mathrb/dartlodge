import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/constants.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../../../core/widgets/trend_chart_shell_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../domain/entities/player_leg_snapshot.dart';
import '../providers/player_stats_page_provider.dart';

class PracticeTrendChartWidget extends ConsumerWidget {
  final String playerId;

  const PracticeTrendChartWidget({super.key, required this.playerId});

  static String _yLabel(AppLocalizations l10n, GameType type) => switch (type) {
        GameType.aroundTheClock => l10n.statsHitRate,
        GameType.checkoutPractice => l10n.statsSuccessRate,
        _ => l10n.statsChartScore,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncHistory = ref.watch(practiceDrillHistoryProvider(playerId));
    final pageState = ref.watch(playerStatsPageProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return asyncHistory.when(
      loading: () => const LoadingSpinnerWidget(height: 200),
      error: (e, _) => SizedBox(
        height: 200,
        child: ErrorRetryWidget(
          message: l10n.statsChartLoadFailed(e.toString()),
          onRetry: () =>
              ref.invalidate(practiceDrillHistoryProvider(playerId)),
        ),
      ),
      data: (history) {
        final spots = history
            .asMap()
            .entries
            .where((e) => e.value.practiceScore != null)
            .map((e) => FlSpot(e.key.toDouble(), e.value.practiceScore!))
            .toList();

        return TrendChartShellWidget(
          hasEnoughData: spots.length >= 2,
          child: _buildChart(
            context,
            spots,
            history,
            pageState.selectedPracticeGameType,
          ),
        );
      },
    );
  }

  Widget _buildChart(
    BuildContext context,
    List<FlSpot> spots,
    List<PlayerLegSnapshot> history,
    GameType gameType,
  ) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final primary = theme.colorScheme.primary;
    final primaryContainer = theme.colorScheme.primaryContainer;
    final label = _yLabel(l10n, gameType);
    final isPct = gameType == GameType.aroundTheClock ||
        gameType == GameType.checkoutPractice;

    return LineChart(
      LineChartData(
        // Rates span 0-100%: pin the axis so the floor means 0%, not the
        // worst drill (fl_chart otherwise fits the axis to the data range).
        minY: isPct ? 0 : null,
        maxY: isPct ? 1 : null,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => theme.colorScheme.onSurface,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final idx = spot.x.toInt();
                if (idx < 0 || idx >= history.length) {
                  return LineTooltipItem('', const TextStyle());
                }
                final drill = history[idx];
                final dateStr = DateFormat.MMMd().format(drill.gameDate);
                final valStr = isPct
                    ? StatFormatter.fmtPct(spot.y)
                    : StatFormatter.fmtDouble(spot.y);
                return LineTooltipItem(
                  '$valStr $label\n$dateStr',
                  TextStyle(
                    color: theme.colorScheme.surface,
                    fontSize: 12,
                  ),
                );
              }).toList();
            },
          ),
        ),
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            // Straight segments: a smoothed spline swings past its points
            // (below the lowest leg/drill and the chart floor), and
            // fl_chart's preventCurveOverShooting only flattens some of them.
            isCurved: false,
            color: primary,
            barWidth: 2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: primaryContainer.withValues(alpha: AppTheme.opacityChartAreaFill),
            ),
          ),
        ],
      ),
    );
  }
}

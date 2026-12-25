import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../../../core/widgets/trend_chart_shell_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../domain/entities/player_leg_snapshot.dart';
import '../providers/player_stats_page_provider.dart';

class MptTrendChartWidget extends ConsumerWidget {
  final String playerId;

  const MptTrendChartWidget({super.key, required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncHistory = ref.watch(cricketLegHistoryProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return asyncHistory.when(
      loading: () => const LoadingSpinnerWidget(height: 200),
      error: (e, _) => SizedBox(
        height: 200,
        child: ErrorRetryWidget(
          message: l10n.statsChartLoadFailed(e.toString()),
          onRetry: () => ref.invalidate(cricketLegHistoryProvider(playerId)),
        ),
      ),
      data: (history) {
        final mptSpots = _mptSpots(history);
        return TrendChartShellWidget(
          // Legs without an MPR value draw no point, so gate on the spots
          // rather than the leg count.
          hasEnoughData: mptSpots.length >= 2,
          child: _buildChart(context, history, mptSpots),
        );
      },
    );
  }

  static List<FlSpot> _mptSpots(List<PlayerLegSnapshot> history) => history
      .asMap()
      .entries
      .where((e) => e.value.mpt != null)
      .map((e) => FlSpot(e.key.toDouble(), e.value.mpt!))
      .toList();

  Widget _buildChart(
    BuildContext context,
    List<PlayerLegSnapshot> history,
    List<FlSpot> mptSpots,
  ) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final primaryContainer = theme.colorScheme.primaryContainer;

    return LineChart(
      LineChartData(
        // MPT is never negative: the floor means 0, not the worst leg.
        minY: 0,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => theme.colorScheme.onSurface,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final idx = spot.x.toInt();
                if (idx < 0 || idx >= history.length) {
                  return LineTooltipItem('', const TextStyle());
                }
                final leg = history[idx];
                final dateStr = DateFormat.MMMd().format(leg.gameDate);
                final mptStr = StatFormatter.fmtDouble(leg.mpt, decimals: 2);
                return LineTooltipItem(
                  '$mptStr MPT\n$dateStr',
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
            spots: mptSpots,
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

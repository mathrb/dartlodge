import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../providers/player_stats_page_provider.dart';
import 'trend_chart_widget.dart';

/// PPR of the last X01 legs.
class PprTrendChartWidget extends ConsumerWidget {
  final String playerId;

  const PprTrendChartWidget({super.key, required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncHistory = ref.watch(playerLegHistoryProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return asyncHistory.when(
      loading: () => const LoadingSpinnerWidget(height: 200),
      error: (e, _) => ErrorRetryWidget(
        message: l10n.statsChartLoadFailed(e.toString()),
        onRetry: () => ref.invalidate(playerLegHistoryProvider(playerId)),
      ),
      data: (history) => TrendChartWidget(
        title: l10n.statsTrendPerLeg('PPR'),
        points: [for (final leg in history) (value: leg.ppr, date: leg.gameDate)],
        format: StatFormatter.fmtDouble,
        firstLabel: l10n.statsTrendLeg(1),
        lastLabel: l10n.statsTrendLeg(history.length),
      ),
    );
  }
}

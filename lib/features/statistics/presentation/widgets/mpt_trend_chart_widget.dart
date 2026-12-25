import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../providers/player_stats_page_provider.dart';
import 'trend_chart_widget.dart';

/// MPR of the last Cricket legs. Legs without a value are left out.
class MptTrendChartWidget extends ConsumerWidget {
  final String playerId;

  const MptTrendChartWidget({super.key, required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncHistory = ref.watch(cricketLegHistoryProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return asyncHistory.when(
      loading: () => const LoadingSpinnerWidget(height: 200),
      error: (e, _) => ErrorRetryWidget(
        message: l10n.statsChartLoadFailed(e.toString()),
        onRetry: () => ref.invalidate(cricketLegHistoryProvider(playerId)),
      ),
      data: (history) {
        final points = <TrendPoint>[
          for (final leg in history)
            if (leg.mpt case final mpt?) (value: mpt, date: leg.gameDate),
        ];
        return TrendChartWidget(
          title: l10n.statsTrendPerLeg('MPR'),
          points: points,
          format: (v) => StatFormatter.fmtDouble(v, decimals: 2),
          firstLabel: l10n.statsTrendLeg(1),
          lastLabel: l10n.statsTrendLeg(points.length),
        );
      },
    );
  }
}

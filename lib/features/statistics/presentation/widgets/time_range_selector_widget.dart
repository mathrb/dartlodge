import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/widgets/segmented_choice_widget.dart';
import '../providers/player_stats_page_provider.dart';
import '../state/player_stats_page_state.dart';

class TimeRangeSelectorWidget extends ConsumerWidget {
  final String playerId;

  const TimeRangeSelectorWidget({super.key, required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageState = ref.watch(playerStatsPageProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return SegmentedChoiceWidget<StatsTimeRange>(
      values: const [
        StatsTimeRange.last10,
        StatsTimeRange.last100,
        StatsTimeRange.all,
      ],
      labels: [
        l10n.statsRangeLast10,
        l10n.statsRangeLast100,
        l10n.statsRangeAll,
      ],
      selected: pageState.timeRange,
      onSelected: (range) => ref
          .read(playerStatsPageProvider(playerId).notifier)
          .setTimeRange(range),
    );
  }
}

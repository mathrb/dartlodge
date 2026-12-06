import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/constants.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/text_measurer.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/providers/player_achievements_entry_provider.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../domain/entities/player_stats.dart';
import '../providers/player_stats_page_provider.dart';
import '../state/player_stats_page_state.dart';
import '../widgets/atc_annotated_dartboard_widget.dart';
import '../widgets/atc_summary_column_widget.dart';
import '../widgets/cricket_stats_detail_table_widget.dart';
import '../widgets/cricket_target_mode_chip_selector_widget.dart';
import '../widgets/cricket_variant_chip_selector_widget.dart';
import '../widgets/mpt_trend_chart_widget.dart';
import '../widgets/practice_game_type_chip_selector_widget.dart';
import '../widgets/practice_stats_detail_table_widget.dart';
import '../widgets/practice_trend_chart_widget.dart';
import '../widgets/ppr_trend_chart_widget.dart';
import '../widgets/stats_card_row_widget.dart';
import '../widgets/stats_card_widget.dart';
import '../widgets/stats_detail_table_widget.dart';
import '../widgets/stats_heatmap_section_widget.dart';
import '../widgets/summary_cards_row_widget.dart';
import '../widgets/time_range_selector_widget.dart';
import '../widgets/variant_chip_selector_widget.dart';

class PlayerStatsPage extends ConsumerStatefulWidget {
  final String playerId;

  const PlayerStatsPage({super.key, required this.playerId});

  @override
  ConsumerState<PlayerStatsPage> createState() => _PlayerStatsPageState();
}

class _PlayerStatsPageState extends ConsumerState<PlayerStatsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // One tab per StatsTabIndex. X01/Cricket are fixed game-type names;
  // Practice is localized (built in build()).
  static const _tabCount = 3;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabCount, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      ref
          .read(playerStatsPageProvider(widget.playerId).notifier)
          .setTab(StatsTabIndex.values[_tabController.index]);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Opens Edit Player. The edit page pops `true` when the player was
  /// deleted there; this page then closes too instead of showing the
  /// statistics of a player that no longer exists.
  Future<void> _editPlayer(String name) async {
    final deleted = await context.push<bool>(
      GameRoutes.editPlayer(widget.playerId),
      extra: name,
    );
    if (deleted != true || !mounted) return;
    _leave();
  }

  /// Back, or the Player List when this page is the only route (deep link,
  /// web reload, app restoration), where there is nothing to pop.
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(GameRoutes.players);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final player = ref.watch(playerProvider(widget.playerId)).value;
    final playerName = player?.name ?? l10n.statsPlayerFallback;
    final achievementsEntry = ref.watch(playerAchievementsEntryBuilderProvider);
    final tabs = [
      const Tab(text: 'X01'),
      const Tab(text: 'Cricket'),
      Tab(text: l10n.statsPracticeTab),
    ];

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
              child: AppHeader(
                showBack: true,
                onBack: _leave,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      color: cs.onSurface,
                      tooltip: l10n.playersEditPlayer,
                      // Edit needs the current name: disabled until the
                      // player has loaded, and when it no longer exists.
                      onPressed: player == null
                          ? null
                          : () => _editPlayer(player.name),
                    ),
                    IconButton(
                      icon: const Icon(Icons.emoji_events_outlined),
                      color: cs.onSurface,
                      tooltip: l10n.achievementsPageTitle,
                      onPressed: () => context
                          .push(GameRoutes.achievements(widget.playerId)),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.space4,
                AppSpacing.space2,
                AppSpacing.space4,
                AppSpacing.space2,
              ),
              child: Text(
                playerName.toUpperCase(),
                style: tt.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            // Achievements summary row (core seam, wired in main.dart).
            if (achievementsEntry != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.space4,
                  0,
                  AppSpacing.space4,
                  AppSpacing.space2,
                ),
                child: achievementsEntry(context, widget.playerId),
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                // Equal-width tabs while every label fits its share of the
                // row; otherwise (long locales, large system text) the row
                // scrolls so no label is clipped (DESIGN_SYSTEM §13).
                final measure = TextMeasurer.of(context);
                final share = constraints.maxWidth / tabs.length;
                final fits = tabs.every(
                  (t) =>
                      measure.width(t.text!, AppTextStyles.labelLarge) +
                          kTabLabelPadding.horizontal <=
                      share,
                );
                return TabBar(
                  controller: _tabController,
                  tabs: tabs,
                  isScrollable: !fits,
                  tabAlignment: fits ? null : TabAlignment.start,
                  indicatorColor: cs.primaryFixed,
                  indicatorWeight: 2,
                  labelColor: AppTheme.accentForeground(context),
                  unselectedLabelColor: cs.onSurfaceVariant,
                  labelStyle: AppTextStyles.labelLarge,
                  unselectedLabelStyle: AppTextStyles.labelLarge,
                );
              },
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _X01TabContent(playerId: widget.playerId),
                  _CricketTabContent(playerId: widget.playerId),
                  _PracticeTabContent(playerId: widget.playerId),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _X01TabContent extends ConsumerWidget {
  final String playerId;

  const _X01TabContent({required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(filteredPlayerStatsProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.space6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.space4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
            child: asyncStats.when(
              loading: () => const LoadingSpinnerWidget(height: 80),
              error: (e, _) => ErrorRetryWidget(
                message: l10n.statsLoadFailed(e.toString()),
                onRetry: () =>
                    ref.invalidate(filteredPlayerStatsProvider(playerId)),
              ),
              data: (stats) => stats.totalGames == 0
                  ? const SizedBox.shrink()
                  : SummaryCardsRowWidget(stats: stats),
            ),
          ),
          VariantChipSelectorWidget(playerId: playerId),
          TimeRangeSelectorWidget(playerId: playerId),
          const SizedBox(height: AppSpacing.space2),
          asyncStats.when(
            loading: () => const LoadingSpinnerWidget(height: 200),
            error: (e, _) => ErrorRetryWidget(
              message: l10n.statsLoadFailed(e.toString()),
              onRetry: () =>
                  ref.invalidate(filteredPlayerStatsProvider(playerId)),
            ),
            data: (stats) => stats.totalGames == 0
                ? const _NoGamesState(gameType: 'X01')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.space4,
                        ),
                        child: PprTrendChartWidget(playerId: playerId),
                      ),
                      const SizedBox(height: AppSpacing.space4),
                      StatsDetailTableWidget(stats: stats),
                      StatsHeatmapSectionWidget(
                        playerId: playerId,
                        gameType: GameType.x01,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _CricketTabContent extends ConsumerWidget {
  final String playerId;

  const _CricketTabContent({required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(filteredCricketStatsProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.space6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.space4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
            child: asyncStats.when(
              loading: () => const LoadingSpinnerWidget(height: 80),
              error: (e, _) => ErrorRetryWidget(
                message: l10n.statsLoadFailed(e.toString()),
                onRetry: () =>
                    ref.invalidate(filteredCricketStatsProvider(playerId)),
              ),
              data: (stats) => stats.totalGames == 0
                  ? const SizedBox.shrink()
                  : SummaryCardsRowWidget(stats: stats),
            ),
          ),
          CricketTargetModeChipSelectorWidget(playerId: playerId),
          CricketVariantChipSelectorWidget(playerId: playerId),
          TimeRangeSelectorWidget(playerId: playerId),
          const SizedBox(height: AppSpacing.space2),
          asyncStats.when(
            loading: () => const LoadingSpinnerWidget(height: 200),
            error: (e, _) => ErrorRetryWidget(
              message: l10n.statsLoadFailed(e.toString()),
              onRetry: () =>
                  ref.invalidate(filteredCricketStatsProvider(playerId)),
            ),
            data: (stats) => stats.totalGames == 0
                ? const _NoGamesState(gameType: 'Cricket')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.space4,
                        ),
                        child: MptTrendChartWidget(playerId: playerId),
                      ),
                      const SizedBox(height: AppSpacing.space4),
                      CricketStatsDetailTableWidget(stats: stats),
                      StatsHeatmapSectionWidget(
                        playerId: playerId,
                        gameType: GameType.cricket,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _PracticeTabContent extends ConsumerWidget {
  final String playerId;

  const _PracticeTabContent({required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(filteredPracticeStatsProvider(playerId));
    final l10n = AppLocalizations.of(context);
    final pageState = ref.watch(playerStatsPageProvider(playerId));
    final isAtc =
        pageState.selectedPracticeGameType == GameType.aroundTheClock;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.space6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.space4),
          PracticeGameTypeChipSelectorWidget(playerId: playerId),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
            child: asyncStats.when(
              loading: () => const LoadingSpinnerWidget(height: 80),
              error: (e, _) => ErrorRetryWidget(
                message: l10n.statsLoadFailed(e.toString()),
                onRetry: () =>
                    ref.invalidate(filteredPracticeStatsProvider(playerId)),
              ),
              data: (stats) => stats.totalGames == 0
                  ? const SizedBox.shrink()
                  : _PracticeSummaryCards(stats: stats),
            ),
          ),
          TimeRangeSelectorWidget(playerId: playerId),
          const SizedBox(height: AppSpacing.space2),
          asyncStats.when(
            loading: () => const LoadingSpinnerWidget(height: 200),
            error: (e, _) => ErrorRetryWidget(
              message: l10n.statsLoadFailed(e.toString()),
              onRetry: () =>
                  ref.invalidate(filteredPracticeStatsProvider(playerId)),
            ),
            data: (stats) {
              if (stats.totalGames == 0) {
                return _NoGamesState(
                  gameType: PracticeGameTypeChipSelectorWidget.labelFor(
                    pageState.selectedPracticeGameType,
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isAtc)
                    _AtcBoardAndSummary(stats: stats)
                  else ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.space4,
                      ),
                      child: PracticeTrendChartWidget(playerId: playerId),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    PracticeStatsDetailTableWidget(stats: stats),
                  ],
                  StatsHeatmapSectionWidget(
                    playerId: playerId,
                    gameType: pageState.selectedPracticeGameType,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AtcBoardAndSummary extends StatelessWidget {
  final PlayerStats stats;

  const _AtcBoardAndSummary({required this.stats});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: AtcAnnotatedDartboardWidget(
              hits: stats.atcSegmentHits,
              attempts: stats.atcSegmentAttempts,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 1,
            child: AtcSummaryColumnWidget(
              hits: stats.atcSegmentHits,
              attempts: stats.atcSegmentAttempts,
            ),
          ),
        ],
      ),
    );
  }
}

class _PracticeSummaryCards extends StatelessWidget {
  final PlayerStats stats;

  const _PracticeSummaryCards({required this.stats});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (label1, val1, label2, val2, label3, val3) = switch (stats.gameType) {
      GameType.aroundTheClock => (
          l10n.statsDrillsPlayed,
          stats.totalGames.toString(),
          l10n.statsCompletions,
          stats.atcCompletions.toString(),
          l10n.statsHitRate,
          StatFormatter.fmtPct(stats.atcHitRate),
        ),
      GameType.bobs27 => (
          l10n.statsDrillsPlayed,
          stats.totalGames.toString(),
          l10n.statsBestScore,
          StatFormatter.fmtInt(stats.bobs27BestScore),
          l10n.statsAvgScore,
          StatFormatter.fmtDouble(stats.bobs27AvgScore),
        ),
      GameType.shanghai => (
          l10n.statsDrillsPlayed,
          stats.totalGames.toString(),
          l10n.statsBestScore,
          StatFormatter.fmtInt(stats.shanghaiBestScore),
          l10n.statsShanghais,
          stats.shanghaiCount.toString(),
        ),
      GameType.catch40 => (
          l10n.statsDrillsPlayed,
          stats.totalGames.toString(),
          l10n.statsBestScore,
          StatFormatter.fmtInt(stats.catch40BestScore),
          l10n.statsAvgScore,
          StatFormatter.fmtDouble(stats.catch40AvgScore),
        ),
      GameType.checkoutPractice => (
          l10n.statsAttempts,
          stats.checkoutAttempts.toString(),
          l10n.statsSuccesses,
          stats.checkoutSuccesses.toString(),
          l10n.statsSuccessRate,
          StatFormatter.fmtPct(stats.checkoutSuccessRate),
        ),
      _ => (
          l10n.statsGamesPlayed,
          stats.totalGames.toString(),
          '—',
          '—',
          '—',
          '—',
        ),
    };

    return StatsCardRowWidget(
      cards: [
        StatsCardWidget(label: label1, value: val1),
        StatsCardWidget(label: label2, value: val2),
        StatsCardWidget(label: label3, value: val3),
      ],
    );
  }
}

/// A stats tab with no games for the selected game type and filters: one
/// line instead of a table of dashes (the filters above stay usable).
class _NoGamesState extends StatelessWidget {
  final String gameType;

  const _NoGamesState({required this.gameType});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.space4,
        vertical: AppSpacing.space8,
      ),
      child: Column(
        children: [
          Icon(Icons.bar_chart_outlined, size: 48, color: cs.onSurfaceVariant),
          const SizedBox(height: AppSpacing.space4),
          Text(
            AppLocalizations.of(context).statsNoGamesToShow(gameType),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

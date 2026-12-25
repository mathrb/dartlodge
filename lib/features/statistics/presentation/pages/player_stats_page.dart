import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/app_spacing.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_retry_widget.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/constants.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/post_game_stats_breakdown_widget.dart';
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
import '../widgets/stats_detail_table_widget.dart';
import '../widgets/stats_figures_widget.dart';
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

  /// Back, or the Player List when this page is the only route.
  void _leave() => popOrGo(context, GameRoutes.players);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final player = ref.watch(playerProvider(widget.playerId)).value;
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
                title: player?.name ?? l10n.statsPlayerFallback,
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
            LayoutBuilder(
              builder: (context, constraints) {
                // Equal-width tabs while every label fits its share of the
                // row; otherwise (long locales, large system text) the row
                // scrolls so no label is clipped (DESIGN_SYSTEM §13).
                final measure = TextMeasurer.of(context);
                final selectedLabel = AppTextStyles.labelMedium.copyWith(
                  fontWeight: FontWeight.w700,
                );
                final share = constraints.maxWidth / tabs.length;
                final fits = tabs.every(
                  (t) =>
                      measure.width(t.text!, selectedLabel) +
                          kTabLabelPadding.horizontal <=
                      share,
                );
                return TabBar(
                  controller: _tabController,
                  tabs: tabs,
                  isScrollable: !fits,
                  tabAlignment: fits ? null : TabAlignment.start,
                  indicatorWeight: 3,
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

/// The scrolling body of a tab: [children] on the page margins.
class _TabBody extends StatelessWidget {
  const _TabBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.space4,
      AppSpacing.space3,
      AppSpacing.space4,
      AppSpacing.space6,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

const _gap = SizedBox(height: AppSpacing.space3);
const _sectionGap = SizedBox(height: AppSpacing.space6);

/// The main figures of a tab. Nothing without games, or when the stats cannot
/// be read: [_Details] then says so.
class _Headline extends StatelessWidget {
  const _Headline({required this.stats, required this.builder});

  final AsyncValue<PlayerStats> stats;
  final Widget Function(PlayerStats) builder;

  /// Height of the block with labels on one line, kept while it loads.
  static const double _loadingHeight = 124;

  @override
  Widget build(BuildContext context) => stats.when(
    loading: () => const SizedBox(height: _loadingHeight),
    error: (_, _) => const SizedBox.shrink(),
    data: (stats) => stats.totalGames == 0
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.space3),
            child: builder(stats),
          ),
  );
}

/// What follows the filters: the chart, the table and the heatmap, or one
/// sentence when there is no game to show.
class _Details extends StatelessWidget {
  const _Details({
    required this.stats,
    required this.gameName,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<PlayerStats> stats;
  final String gameName;
  final VoidCallback onRetry;
  final List<Widget> Function(PlayerStats) builder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return stats.when(
      loading: () => const LoadingSpinnerWidget(height: 200),
      error: (e, _) => ErrorRetryWidget(
        message: l10n.statsLoadFailed(e.toString()),
        onRetry: onRetry,
      ),
      data: (stats) => stats.totalGames == 0
          ? Padding(
              padding: const EdgeInsets.only(top: AppSpacing.space12),
              child: EmptyStateWidget(
                icon: Icons.bar_chart_outlined,
                title: l10n.statsNoGamesToShow(gameName),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: builder(stats),
            ),
    );
  }
}

class _DetailTable extends StatelessWidget {
  const _DetailTable(this.table);

  final Widget table;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PostGameSectionLabel(AppLocalizations.of(context).statisticsBreakdown),
      const SizedBox(height: AppSpacing.space1),
      table,
    ],
  );
}

class _X01TabContent extends ConsumerWidget {
  final String playerId;

  const _X01TabContent({required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(filteredPlayerStatsProvider(playerId));
    // Achievements row (core seam, wired in main.dart).
    final achievementsEntry = ref.watch(playerAchievementsEntryBuilderProvider);

    return _TabBody(
      children: [
        if (achievementsEntry != null) ...[
          achievementsEntry(context, playerId),
          _gap,
        ],
        VariantChipSelectorWidget(playerId: playerId),
        TimeRangeSelectorWidget(playerId: playerId),
        _gap,
        _Headline(
          stats: asyncStats,
          builder: (stats) => SummaryCardsRowWidget(stats: stats),
        ),
        _Details(
          stats: asyncStats,
          gameName: 'X01',
          onRetry: () => ref.invalidate(filteredPlayerStatsProvider(playerId)),
          builder: (stats) => [
            PprTrendChartWidget(playerId: playerId),
            _sectionGap,
            _DetailTable(StatsDetailTableWidget(stats: stats)),
            StatsHeatmapSectionWidget(
              playerId: playerId,
              gameType: GameType.x01,
            ),
          ],
        ),
      ],
    );
  }
}

class _CricketTabContent extends ConsumerWidget {
  final String playerId;

  const _CricketTabContent({required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(filteredCricketStatsProvider(playerId));

    return _TabBody(
      children: [
        _Headline(
          stats: asyncStats,
          builder: (stats) => SummaryCardsRowWidget(stats: stats),
        ),
        // The variants below only exist for the fixed targets: in this order,
        // choosing a mode never moves the chip under the finger.
        CricketTargetModeChipSelectorWidget(playerId: playerId),
        CricketVariantChipSelectorWidget(playerId: playerId),
        TimeRangeSelectorWidget(playerId: playerId),
        _sectionGap,
        _Details(
          stats: asyncStats,
          gameName: 'Cricket',
          onRetry: () =>
              ref.invalidate(filteredCricketStatsProvider(playerId)),
          builder: (stats) => [
            MptTrendChartWidget(playerId: playerId),
            _sectionGap,
            _DetailTable(CricketStatsDetailTableWidget(stats: stats)),
            StatsHeatmapSectionWidget(
              playerId: playerId,
              gameType: GameType.cricket,
            ),
          ],
        ),
      ],
    );
  }
}

class _PracticeTabContent extends ConsumerWidget {
  final String playerId;

  const _PracticeTabContent({required this.playerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(filteredPracticeStatsProvider(playerId));
    final gameType = ref.watch(
      playerStatsPageProvider(playerId).select(
        (s) => s.selectedPracticeGameType,
      ),
    );

    return _TabBody(
      children: [
        PracticeGameTypeChipSelectorWidget(playerId: playerId),
        const SizedBox(height: AppSpacing.space1),
        _Headline(
          stats: asyncStats,
          builder: (stats) => _PracticeFigures(stats: stats),
        ),
        TimeRangeSelectorWidget(playerId: playerId),
        _sectionGap,
        _Details(
          stats: asyncStats,
          gameName: PracticeGameTypeChipSelectorWidget.labelFor(gameType),
          onRetry: () =>
              ref.invalidate(filteredPracticeStatsProvider(playerId)),
          builder: (stats) => [
            if (gameType == GameType.aroundTheClock)
              _AtcBoardAndSummary(stats: stats)
            else ...[
              PracticeTrendChartWidget(playerId: playerId),
              _sectionGap,
              _DetailTable(PracticeStatsDetailTableWidget(stats: stats)),
            ],
            StatsHeatmapSectionWidget(playerId: playerId, gameType: gameType),
          ],
        ),
      ],
    );
  }
}

class _AtcBoardAndSummary extends StatelessWidget {
  final PlayerStats stats;

  const _AtcBoardAndSummary({required this.stats});

  /// Narrowest summary column, at the default text size.
  static const double _summaryWidth = 98;
  static const double _minBoardWidth = 200;

  @override
  Widget build(BuildContext context) {
    final board = AtcAnnotatedDartboardWidget(
      hits: stats.atcSegmentHits,
      attempts: stats.atcSegmentAttempts,
    );
    final summary = AtcSummaryColumnWidget(
      hits: stats.atcSegmentHits,
      attempts: stats.atcSegmentAttempts,
    );
    final summaryWidth = MediaQuery.textScalerOf(context).scale(_summaryWidth);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostGameSectionLabel(
          AppLocalizations.of(context).statsHitRateByNumber,
        ),
        const SizedBox(height: AppSpacing.space2),
        LayoutBuilder(
          builder: (context, constraints) {
            final boardWidth =
                constraints.maxWidth - summaryWidth - AppSpacing.space3;
            // The summary goes under the board when it leaves it too little.
            if (boardWidth < _minBoardWidth) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [board, _gap, summary],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: board),
                const SizedBox(width: AppSpacing.space3),
                SizedBox(width: summaryWidth, child: summary),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PracticeFigures extends StatelessWidget {
  final PlayerStats stats;

  const _PracticeFigures({required this.stats});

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

    return StatsFiguresWidget(
      figures: [
        (label: label1, value: val1),
        (label: label2, value: val2),
        (label: label3, value: val3),
      ],
    );
  }
}

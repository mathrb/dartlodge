import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_history_provider.dart';
import 'package:dart_lodge/features/history/presentation/state/game_history_state.dart';
import 'package:dart_lodge/features/history/presentation/widgets/game_summary_card_widget.dart';
import 'package:dart_lodge/features/history/presentation/widgets/history_filter_bar_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(gameHistoryProvider.notifier).loadNextPage();
    }
  }

  /// An empty list under an active filter means "no match", not "no games
  /// yet" — the two get distinct copy so the player knows to clear filters.
  static bool _hasActiveFilter(GameHistoryState state) =>
      state.filterGameType != null ||
      state.filterDateFrom != null ||
      state.filterDateTo != null;

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameHistoryProvider);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(GameRoutes.home);
            }
          },
        ),
        title: Text(l10n.historyTitle),
      ),
      body: asyncState.when(
        loading: () => const LoadingSpinnerWidget(),
        error: (e, _) => ErrorRetryWidget(
          message: l10n.historyLoadFailed,
          onRetry: () => ref.invalidate(gameHistoryProvider),
        ),
        data: (historyState) => Column(
          children: [
            HistoryFilterBarWidget(
              selectedGameType: historyState.filterGameType,
              selectedDateFrom: historyState.filterDateFrom,
              selectedDateTo: historyState.filterDateTo,
              onGameTypeChanged: (type) => ref
                  .read(gameHistoryProvider.notifier)
                  .setGameTypeFilter(type),
              onDateRangeChanged: (from, to) => ref
                  .read(gameHistoryProvider.notifier)
                  .setDateRange(from, to),
              onClearFilters: () =>
                  ref.read(gameHistoryProvider.notifier).clearFilters(),
            ),
            Expanded(
              child: historyState.games.isEmpty
                  // Scrollable so the empty state never overflows a short
                  // (landscape) viewport at large text scales.
                  ? LayoutBuilder(
                      builder: (context, constraints) =>
                          SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.history,
                                  size: 64,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _hasActiveFilter(historyState)
                                      ? l10n.historyNoMatches
                                      : l10n.historyEmpty,
                                  textAlign: TextAlign.center,
                                ),
                                if (_hasActiveFilter(historyState)) ...[
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    icon: const Icon(Icons.clear),
                                    label: Text(l10n.historyFilterClear),
                                    onPressed: () => ref
                                        .read(gameHistoryProvider.notifier)
                                        .clearFilters(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () =>
                          ref.read(gameHistoryProvider.notifier).refresh(),
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(8),
                        itemCount: historyState.games.length +
                            (historyState.isLoadingMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == historyState.games.length) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          final game = historyState.games[index];
                          final competitors =
                              historyState.competitorsByGameId[game.gameId] ??
                                  [];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GameSummaryCardWidget(
                              game: game,
                              competitors: competitors,
                              onTap: () => context
                                  .push('/game/history/${game.gameId}'),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

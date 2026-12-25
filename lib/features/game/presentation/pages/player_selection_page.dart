import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/utils/stat_formatter.dart';
import 'package:dart_lodge/core/widgets/app_header.dart';
import 'package:dart_lodge/core/widgets/dashed_outline_widget.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/core/widgets/page_footer_widget.dart';
import 'package:dart_lodge/features/game/domain/models/cricket_variant_label.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/domain/models/match_format.dart';
import 'package:dart_lodge/features/game/presentation/pages/game_config_page.dart';
import 'package:dart_lodge/features/game/presentation/providers/game_setup_provider.dart';
import 'package:dart_lodge/features/game/presentation/state/game_setup_state.dart';
import 'package:dart_lodge/features/game/presentation/utils/config_labels.dart';
import 'package:dart_lodge/features/game/presentation/widgets/config_summary_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/create_player_sheet_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/lineup_card_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/roster_button_widget.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/providers/statistics_providers.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';

// ── Top-level pure helpers ────────────────────────────────────────────────────

String _roundsLabel(AppLocalizations l10n, int? rounds) =>
    rounds == null ? l10n.setupRoundsInfinite : l10n.setupRoundsCount(rounds);

/// A multi-leg match reads as its best-of count, never as legs-to-win: the
/// most legs the lineup can play (`maxLegsInMatch`), so it matches the board's
/// "LEG n / m" header. Two players, first to 2 = "Best of 3"; three players,
/// first to 2 = "Best of 4". With no lineup yet it assumes head-to-head. A
/// single-leg match reads "1 leg", and a solo lineup, which plays exactly
/// legs-to-win legs, reads "3 legs".
String _legsLabel(AppLocalizations l10n, int legsToWin, int playerCount) {
  if (legsToWin == 1 || playerCount == 1) {
    return l10n.setupLegsCount(legsToWin);
  }
  final competitors = playerCount < 2 ? 2 : playerCount;
  return l10n.setupBestOfLegs(maxLegsInMatch(legsToWin, competitors));
}

/// The name of the game, then its settings.
(String, List<String>) _configSummaryFor(
  AppLocalizations l10n,
  GameConfig config,
  int playerCount,
) {
  return config.maybeMap(
    // The in-strategy shows when it is not the straight default: Double-In and
    // Master-In materially change the leg's opening (#329).
    x01: (c) => (
      '${c.startingScore}',
      [
        if (c.inStrategy != 'straight')
          l10n.setupStrategyIn(x01StrategyLabel(l10n, c.inStrategy)),
        l10n.setupStrategyOut(x01StrategyLabel(l10n, c.outStrategy)),
        _roundsLabel(l10n, c.totalRounds),
        _legsLabel(l10n, c.legsToWin, playerCount),
      ],
    ),
    // Same scoring × target mode label as the variant picker and the
    // board header, so a Random or Crazy pick is visible here.
    cricket: (c) => (
      cricketVariantLabel(scoring: c.scoring, targetMode: c.targetMode),
      [
        _roundsLabel(l10n, c.totalRounds),
        _legsLabel(l10n, c.legsToWin, playerCount),
      ],
    ),
    aroundTheClock: (c) => (
      'Around the Clock',
      [atcVariantLabel(l10n, c.variant)],
    ),
    catch40: (_) => ('Catch 40', const []),
    bobs27: (_) => ("Bob's 27", const []),
    shanghai: (c) => ('Shanghai', [_roundsLabel(l10n, c.totalRounds)]),
    countUp: (c) => ('Count-Up', [_roundsLabel(l10n, c.totalRounds)]),
    checkoutPractice: (c) => (
      'Checkout',
      [
        c.targetMode == 'fixed'
            ? '${c.fixedTarget}'
            : '${checkoutModeLabel(l10n, c.targetMode)} '
                '${c.minTarget}–${c.maxTarget}',
        if (c.targetSuccesses case final n?) l10n.setupSuccessesCount(n),
      ],
    ),
    orElse: () => ('Game', const []),
  );
}

/// True when [config]'s game type has user-editable fields in
/// `GameConfigPanel`. Catch 40 and Bob's 27 currently expose nothing
/// configurable, so their summary cannot be tapped: it would open a
/// bottom sheet that's empty save for a disabled APPLY (#261). Keep
/// this in sync with the `_buildConfigFields` switch in
/// `lib/features/game/presentation/pages/game_config_page.dart`.
bool _configHasEditableFields(GameConfig config) {
  return config.maybeMap(
    catch40: (_) => false,
    bobs27: (_) => false,
    orElse: () => true,
  );
}

/// Stats bucket behind the lineup figure: Cricket shows the player's MPR
/// (fixed-target cohort, the stats page default); every other setup keeps
/// the X01 three-dart average as the general skill figure.
GameType _lineupStatType(GameType gameType) =>
    gameType == GameType.cricket ? GameType.cricket : GameType.x01;

/// Lineup figure for a player: "MPR 2.75" in a Cricket setup, "Avg 51.2"
/// elsewhere. A player with no game of that type ([totalGames] 0, or stats
/// still loading = null) reads "—", never a placeholder 0.
String _lineupStatLabel(
  AppLocalizations l10n,
  GameType gameType, {
  required int? totalGames,
  required double? threeDartAverage,
  required double? marksPerTurn,
}) {
  final hasData = (totalGames ?? 0) > 0;
  if (_lineupStatType(gameType) == GameType.cricket) {
    return 'MPR ${StatFormatter.fmtDouble(hasData ? marksPerTurn : null, decimals: 2)}';
  }
  return l10n.setupLineupAverage(
    StatFormatter.fmtDouble(hasData ? threeDartAverage : null),
  );
}

// ── Main page ─────────────────────────────────────────────────────────────────

class PlayerSelectionPage extends ConsumerStatefulWidget {
  const PlayerSelectionPage({super.key});

  @override
  ConsumerState<PlayerSelectionPage> createState() =>
      _PlayerSelectionPageState();
}

class _PlayerSelectionPageState extends ConsumerState<PlayerSelectionPage> {
  bool _isStarting = false;

  @override
  Widget build(BuildContext context) {
    // Guard: if state reverts to selectingType (e.g. reset()), go home.
    ref.listen(gameSetupProvider, (_, next) {
      next.maybeMap(
        selectingType: (_) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) context.go(GameRoutes.home);
          });
        },
        orElse: () {},
      );
    });

    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final setupState = ref.watch(gameSetupProvider);

    final selectedIds = setupState.maybeMap(
      selectingPlayers: (s) => s.selectedPlayerIds,
      orElse: () => const <String>[],
    );

    final config = setupState.maybeMap(
      selectingPlayers: (s) => s.config,
      orElse: () => null,
    );

    final gameType = setupState.maybeMap(
      selectingPlayers: (s) => s.gameType,
      orElse: () => null,
    );

    final playerHandicaps = setupState.maybeMap(
      selectingPlayers: (s) => s.playerHandicaps,
      orElse: () => const <String, int>{},
    );
    final isX01 = config is X01GameConfig;
    final isCountUp = config is CountUpGameConfig;
    // Per-game-type handicap value lists. X01 stores negatives (handicap
    // SUBTRACTS from the starting score, and is limited so the start stays
    // finishable); count-up stores positives (handicap ADDS to the initial
    // 0). The chip renders the sign automatically.
    final countUpHandicapValues =
        GameConfigurationConstants.countUpAllowedHandicaps;
    final handicapValues = isX01
        ? GameConfigurationConstants.x01HandicapsFor(config.startingScore)
        : isCountUp
            ? countUpHandicapValues
            : const <int>[];
    final showHandicap = isX01 || isCountUp;

    // Same rule as GameSetupNotifier.canStart, derived from the watched state.
    final canStart = selectedIds.isNotEmpty;
    final maxPlayers = gameType != null ? gameType.maxPlayers : null;

    final playersAsync = ref.watch(allPlayersProvider);
    final names = {
      for (final player in playersAsync.value ?? const <Player>[])
        player.playerId: player.name,
    };

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The icons, inside their 48 dp buttons, line up with the cards.
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.space1,
              ),
              child: AppHeader(
                showBack: true,
                // Reachable via go() from the "Play Again" flow, which wipes
                // the stack — so fall back to home rather than leaving a dead
                // back button (guard also absorbs a rapid multi-tap:
                // MY-DARTS-J).
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(GameRoutes.home);
                  }
                },
                trailing: IconButton(
                  icon: Icon(
                    Icons.tune,
                    color: cs.onSurface,
                    semanticLabel: l10n.settingsTitle,
                  ),
                  tooltip: l10n.settingsTitle,
                  onPressed: () => context.push(GameRoutes.settings),
                ),
              ),
            ),

            // One scrollable, so that a full line-up on a short phone does not
            // squeeze the roster, and dragging a player near an edge scrolls.
            Expanded(
              child: CustomScrollView(
                slivers: [
                  if (config != null)
                    _box(_configSummary(l10n, config, selectedIds.length)),
                  _box(
                    _SectionHeader(
                      title: l10n.setupActiveLineup,
                      trailing: Text(
                        maxPlayers != null
                            ? l10n.setupLineupCountMax(
                                selectedIds.length,
                                maxPlayers,
                              )
                            : l10n.setupLineupCount(selectedIds.length),
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  if (selectedIds.isEmpty)
                    _box(const _EmptyLineup())
                  else
                    SliverPadding(
                      padding: _pageMargin,
                      sliver: SliverReorderableList(
                        itemCount: selectedIds.length,
                        onReorder: (oldIndex, newIndex) => ref
                            .read(gameSetupProvider.notifier)
                            .reorderPlayers(oldIndex, newIndex),
                        itemBuilder: (context, index) {
                          final id = selectedIds[index];
                          return Padding(
                            key: ValueKey(id),
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.space2,
                            ),
                            child: _LineupEntry(
                              index: index,
                              playerId: id,
                              name: names[id] ?? id,
                              gameType: gameType ?? GameType.x01,
                              onRemove: () => ref
                                  .read(gameSetupProvider.notifier)
                                  .togglePlayer(id),
                              handicap: playerHandicaps[id] ?? 0,
                              onHandicapChanged: showHandicap
                                  ? (h) => ref
                                      .read(gameSetupProvider.notifier)
                                      .setPlayerHandicap(id, h)
                                  : null,
                              handicapValues: handicapValues,
                            ),
                          );
                        },
                      ),
                    ),
                  _box(
                    _SectionHeader(
                      title: l10n.setupRoster,
                      trailing: TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.only(
                            left: AppSpacing.space2,
                          ),
                        ),
                        onPressed: () => _openCreatePlayerSheet(context),
                        icon: const Icon(Icons.add, size: 22),
                        label: Text(l10n.playersNewPlayer),
                      ),
                    ),
                  ),
                  playersAsync.when(
                    data: (roster) => roster.isEmpty
                        ? _box(
                            _EmptyRoster(
                              onAddPlayer: () =>
                                  _openCreatePlayerSheet(context),
                            ),
                          )
                        : SliverPadding(
                            padding: _pageMargin,
                            sliver: _roster(l10n, roster, selectedIds, maxPlayers),
                          ),
                    loading: () => _box(const LoadingSpinnerWidget()),
                    error: (e, _) => _box(
                      ErrorRetryWidget(
                        message: l10n.statsPlayersLoadFailed(e.toString()),
                        onRetry: () => ref.invalidate(allPlayersProvider),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.space4),
                  ),
                ],
              ),
            ),

            PageFooterWidget(
              child: Tooltip(
                message: canStart ? '' : l10n.setupSelectAtLeastOne,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: (canStart && !_isStarting)
                      ? () => _onStartGame(
                            context,
                            ref.read(gameSetupProvider.notifier),
                            gameType,
                          )
                      : null,
                  child: _isStarting
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.setupStartGame),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const EdgeInsets _pageMargin = EdgeInsets.symmetric(
    horizontal: AppSpacing.space4,
  );

  static Widget _box(Widget child) => SliverPadding(
        padding: _pageMargin,
        sliver: SliverToBoxAdapter(child: child),
      );

  Widget _configSummary(
    AppLocalizations l10n,
    GameConfig config,
    int playerCount,
  ) {
    final (name, details) = _configSummaryFor(l10n, config, playerCount);
    return ConfigSummaryWidget(
      name: name,
      details: details,
      onEdit: _configHasEditableFields(config)
          ? () => _openConfigSheet(context, config)
          : null,
    );
  }

  Widget _roster(
    AppLocalizations l10n,
    List<Player> roster,
    List<String> selectedIds,
    int? maxPlayers,
  ) {
    final full = maxPlayers != null && selectedIds.length >= maxPlayers;
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: AppSpacing.space2,
        crossAxisSpacing: AppSpacing.space2,
        mainAxisExtent: RosterButtonWidget.heightOf(context),
      ),
      itemCount: roster.length,
      itemBuilder: (context, index) {
        final player = roster[index];
        final selected = selectedIds.contains(player.playerId);
        return RosterButtonWidget(
          name: player.name,
          selected: selected,
          disabledReason: full && !selected
              ? l10n.setupMaxPlayersReached(maxPlayers)
              : null,
          onTap: () => ref
              .read(gameSetupProvider.notifier)
              .togglePlayer(player.playerId),
        );
      },
    );
  }

  // ── Modal openers ────────────────────────────────────────────────────────────

  Future<void> _openConfigSheet(
    BuildContext context,
    GameConfig config,
  ) async {
    final result = await showModalBottomSheet<GameConfig>(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      builder: (ctx) => GameConfigPanel(
        initialConfig: config,
      ),
    );

    if (result != null && mounted) {
      ref.read(gameSetupProvider.notifier).updateConfig(result);
    }
  }

  void _openCreatePlayerSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreatePlayerSheetWidget(
        onPlayerCreated: (id) {
          final state = ref.read(gameSetupProvider);
          final gameType = state.maybeMap(
            selectingPlayers: (s) => s.gameType,
            orElse: () => null,
          );
          final maxPlayers = gameType != null ? gameType.maxPlayers : null;
          final selectedCount = state.maybeMap(
            selectingPlayers: (s) => s.selectedPlayerIds.length,
            orElse: () => 0,
          );
          final atMax = maxPlayers != null && selectedCount >= maxPlayers;
          if (!atMax) {
            ref.read(gameSetupProvider.notifier).togglePlayer(id);
          }
        },
      ),
    );
  }

  Future<void> _onStartGame(
    BuildContext context,
    GameSetupNotifier notifier,
    GameType? gameType,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final router = GoRouter.of(context);
    setState(() => _isStarting = true);
    try {
      final gameId = await notifier.startGame();
      if (!mounted) return;
      if (gameId == null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.setupCouldNotStartSelection),
          ),
        );
      } else {
        final routeBase = switch (gameType) {
          GameType.x01 => GameRoutes.activeX01,
          GameType.cricket => GameRoutes.activeCricket,
          GameType.countUp => GameRoutes.activeCountUp,
          _ => GameRoutes.activePractice,
        };
        router.go('$routeBase/$gameId');
      }
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.setupCouldNotStartRetry),
        ),
      );
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.trailing});

  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.space1),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: tt.titleMedium?.copyWith(color: cs.onSurface),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.space2),
            trailing,
          ],
        ),
      ),
    );
  }
}

// ── Line-up ───────────────────────────────────────────────────────────────────

class _EmptyLineup extends StatelessWidget {
  const _EmptyLineup();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return DashedOutlineWidget(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppHeader.compactOf(context) ? 96 : 140,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.space3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                l10n.setupNoPlayersSelected,
                textAlign: TextAlign.center,
                style: tt.titleMedium?.copyWith(color: cs.onSurface),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.setupTapToAdd,
                textAlign: TextAlign.center,
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LineupEntry extends ConsumerWidget {
  const _LineupEntry({
    required this.index,
    required this.playerId,
    required this.name,
    required this.gameType,
    required this.onRemove,
    required this.handicap,
    required this.onHandicapChanged,
    required this.handicapValues,
  });

  final int index;
  final String playerId;
  final String name;
  final GameType gameType;
  final VoidCallback onRemove;
  final int handicap;
  final ValueChanged<int>? onHandicapChanged;
  final List<int> handicapValues;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref
        .watch(playerStatsProvider(playerId, _lineupStatType(gameType)))
        .value;
    return LineupCardWidget(
      index: index,
      name: name,
      statLabel: _lineupStatLabel(
        AppLocalizations.of(context),
        gameType,
        totalGames: stats?.totalGames,
        threeDartAverage: stats?.threeDartAverage,
        marksPerTurn: stats?.marksPerTurn,
      ),
      onRemove: onRemove,
      handicap: handicap,
      onHandicapChanged: onHandicapChanged,
      handicapValues: handicapValues,
    );
  }
}

// ── Roster ────────────────────────────────────────────────────────────────────

/// Shown when no player exists yet (first launch), so the way to add one is in
/// the roster itself and not only in the small link above it.
class _EmptyRoster extends StatelessWidget {
  const _EmptyRoster({required this.onAddPlayer});

  final VoidCallback onAddPlayer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.space4),
      child: Column(
        children: [
          Text(
            l10n.playersNoPlayersYet,
            style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.space3),
          OutlinedButton.icon(
            onPressed: onAddPlayer,
            icon: const Icon(Icons.person_add_outlined),
            label: Text(l10n.setupAddNewPlayer),
          ),
        ],
      ),
    );
  }
}

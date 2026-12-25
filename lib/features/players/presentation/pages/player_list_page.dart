import 'package:flutter/material.dart';
import 'package:dart_lodge/core/widgets/empty_state_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/players/presentation/widgets/delete_player_flow_widget.dart';
import 'package:dart_lodge/features/players/presentation/widgets/player_card_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

class PlayerListPage extends ConsumerWidget {
  const PlayerListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, GameRoutes.home),
        ),
        title: Text(l10n.playersTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: l10n.playersAddPlayerTooltip,
            onPressed: () => context.push(GameRoutes.addPlayer),
          ),
        ],
      ),
      body: SafeArea(
        child: ref.watch(allPlayersProvider).when(
          data: (players) => players.isEmpty
              ? const _EmptyState()
              : _PlayerList(players: players),
          loading: () => const LoadingSpinnerWidget(),
          error: (error, _) => ErrorRetryWidget(
            title: l10n.playersLoadListFailed,
            message: error.toString(),
            onRetry: () => ref.invalidate(allPlayersProvider),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyStateWidget(
      icon: Icons.person_outline,
      title: l10n.playersNoPlayersYet,
      action: FilledButton.icon(
        onPressed: () => context.push(GameRoutes.addPlayer),
        icon: const Icon(Icons.add),
        label: Text(l10n.playersAddFirstPlayer),
      ),
    );
  }
}

class _PlayerList extends ConsumerWidget {
  final List<Player> players;

  const _PlayerList({required this.players});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space4,
        0,
        AppSpacing.space4,
        AppSpacing.space4,
      ),
      itemCount: players.length,
      itemBuilder: (context, index) {
        final p = players[index];
        return PlayerCardWidget(
          player: p,
          onTap: () => context.push(GameRoutes.playerStats(p.playerId)),
          trailing: PopupMenuButton<String>(
            tooltip: l10n.playersOptionsTooltip(p.name),
            iconColor: cs.onSurfaceVariant,
            onSelected: (value) {
              if (value == 'edit') {
                context.push(
                  GameRoutes.editPlayer(p.playerId),
                  extra: p.name,
                );
              }
              if (value == 'delete') {
                // List rebuilds via the invalidated `allPlayersProvider`
                // on success; no page-level navigation needed here.
                showDeletePlayerFlow(
                  context,
                  ref,
                  playerId: p.playerId,
                  playerName: p.name,
                );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'edit',
                child: _MenuRow(
                  icon: Icons.edit_outlined,
                  label: l10n.commonEdit,
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: _MenuRow(
                  icon: Icons.delete_outline,
                  label: l10n.commonDelete,
                  color: cs.error,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;

  /// The menu's text colour when null.
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: color),
      const SizedBox(width: 14),
      Flexible(
        child: Text(label, style: color == null ? null : TextStyle(color: color)),
      ),
    ],
  );
}

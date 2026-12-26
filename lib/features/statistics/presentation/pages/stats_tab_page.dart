import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/app_header.dart';
import 'package:dart_lodge/core/widgets/empty_state_widget.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';

class StatsTabPage extends ConsumerWidget {
  const StatsTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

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
                title: l10n.statsTitle,
                onBack: () => context.go(GameRoutes.home),
              ),
            ),
            Expanded(
              child: ref.watch(allPlayersProvider).when(
                data: (players) => players.isEmpty
                    ? const _EmptyState()
                    : _PlayerPickerList(players: players),
                loading: () => const LoadingSpinnerWidget(),
                error: (e, _) => ErrorRetryWidget(
                  message: l10n.statsPlayersLoadFailed(e.toString()),
                  onRetry: () => ref.invalidate(allPlayersProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerPickerList extends StatelessWidget {
  final List<Player> players;

  const _PlayerPickerList({required this.players});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space4,
        AppSpacing.space1,
        AppSpacing.space4,
        AppSpacing.space4,
      ),
      itemCount: players.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.space1),
            child: Text(
              AppLocalizations.of(context).statsSelectPlayer,
              style: AppTextStyles.labelMedium.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          );
        }
        final player = players[i - 1];
        return _PlayerRow(
          name: player.name,
          onTap: () => context.push(GameRoutes.playerStats(player.playerId)),
        );
      },
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.space2),
          decoration: BoxDecoration(
            border: AppTheme.lines(cs, Border(
              bottom: BorderSide(
                color: cs.outline,
                width: AppTheme.dividerWidth,
              ),
            )),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: AppTextStyles.titleLarge.copyWith(
                    color: cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.space2),
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            ],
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
      icon: Icons.bar_chart_outlined,
      title: l10n.playersNoPlayersYet,
      message: l10n.statsAddPlayersHint,
      action: FilledButton(
        // push, not go: Back from player creation returns here, and the
        // roster (allPlayersProvider) refreshes with the new player.
        onPressed: () => context.push(GameRoutes.addPlayer),
        child: Text(l10n.playersAddFirstPlayer),
      ),
    );
  }
}

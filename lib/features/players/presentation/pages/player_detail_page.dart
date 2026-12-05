import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../app/app_router.dart';
import '../../../../core/providers/players_providers.dart';
import '../../../../core/widgets/loading_spinner_widget.dart';
import '../widgets/delete_player_flow_widget.dart';
import '../widgets/player_avatar_widget.dart';

class PlayerDetailPage extends ConsumerWidget {
  final String playerId;

  const PlayerDetailPage({super.key, required this.playerId});

  /// Back navigation that survives a non-poppable stack: this page can be the
  /// only route after a deep link / app restoration, where `context.pop()`
  /// throws "There is nothing to pop". Falls back to the players list, the same
  /// guard the delete flow uses after a successful delete.
  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(GameRoutes.players);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPlayer = ref.watch(playerProvider(playerId));
    final l10n = AppLocalizations.of(context);

    return asyncPlayer.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const LoadingSpinnerWidget(),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.commonError)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.playersLoadFailed(e.toString())),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _back(context),
                child: Text(l10n.commonBack),
              ),
            ],
          ),
        ),
      ),
      data: (player) {
        if (player == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.playersNotFound)),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.playersNotFound),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => _back(context),
                    child: Text(l10n.commonBack),
                  ),
                ],
              ),
            ),
          );
        }

        final theme = Theme.of(context);
        final dateLocale = Localizations.localeOf(context).toLanguageTag();
        return Scaffold(
          appBar: AppBar(
            title: Text(player.name),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => context.push(
                  '/players/$playerId/edit',
                  extra: player.name,
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  color: theme.colorScheme.error,
                ),
                onPressed: () => showDeletePlayerFlow(
                  context,
                  ref,
                  playerId: playerId,
                  playerName: player.name,
                  onDeleted: () => _back(context),
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 24),
                Center(
                  child: PlayerAvatarWidget(player: player, size: 96),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    player.name,
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    l10n.playersMemberSince(
                      DateFormat.yMMMd(dateLocale)
                          .format(player.createdAt.toLocal()),
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Center(
                  child: Text(
                    l10n.playersLastActiveDate(
                      DateFormat.yMMMd(dateLocale)
                          .format(player.lastActive.toLocal()),
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: ListTile(
                      title: Text(l10n.playersCareerStatistics),
                      trailing: FilledButton(
                        onPressed: () =>
                            context.push('/stats/player/$playerId'),
                        child: Text(l10n.playersViewStatistics),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

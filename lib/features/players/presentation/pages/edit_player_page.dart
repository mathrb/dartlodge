import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../app/app_router.dart';
import '../providers/players_provider.dart';
import '../state/player_form_state.dart';
import '../widgets/delete_player_flow_widget.dart';
import '../widgets/player_form_field_widget.dart';

class EditPlayerPage extends ConsumerStatefulWidget {
  final String playerId;
  final String currentName;

  const EditPlayerPage({
    super.key,
    required this.playerId,
    required this.currentName,
  });

  @override
  ConsumerState<EditPlayerPage> createState() => _EditPlayerPageState();
}

class _EditPlayerPageState extends ConsumerState<EditPlayerPage> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentName);
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(editPlayerProvider.notifier)
          .setName(widget.currentName);
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    // Do NOT touch `ref` here: `ref.invalidate` reaches through the
    // already-disposing ConsumerStatefulElement and throws while the
    // widget tree is finalized (Sentry MY-DARTS-G). `editPlayerProvider`
    // is autoDispose, so it resets to PlayerFormState.initial() on its own
    // once this page unmounts.
    super.dispose();
  }

  void _save() {
    ref.read(editPlayerProvider.notifier).submit(widget.playerId);
  }

  void _delete() {
    showDeletePlayerFlow(
      context,
      ref,
      playerId: widget.playerId,
      playerName: widget.currentName,
      onEditPage: true,
      onDeleted: () {
        // Pops `true` so a caller that shows this player (the Player
        // Statistics page) knows the player is gone and closes too.
        if (context.canPop()) {
          context.pop(true);
        } else {
          context.go(GameRoutes.players);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PlayerFormState>(editPlayerProvider, (prev, next) {
      final wasSubmitting = prev?.isSubmitting ?? false;
      if (wasSubmitting && !next.isSubmitting && next.nameError == null) {
        context.pop();
      }
    });

    final state = ref.watch(editPlayerProvider);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // A player with games can never be deleted: keep the button visible (so
    // the rule can be found) but disabled, with the reason under it. While
    // the check loads the button is disabled too; if the check fails it
    // stays enabled and the delete flow handles the outcome. Error is checked
    // first: Riverpod retries a failed provider, and the retry is a loading
    // state that still carries the error.
    final hasHistory = ref.watch(playerHasGameHistoryProvider(widget.playerId));
    final deleteBlocked = switch (hasHistory) {
      AsyncValue(hasError: true) => false,
      AsyncValue(:final value?) => value,
      _ => true,
    };
    final showHistoryHint = hasHistory.value ?? false;
    final deleteEnabled = !state.isSubmitting && !deleteBlocked;
    final errorColor =
        deleteEnabled ? theme.colorScheme.error : theme.disabledColor;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, GameRoutes.players),
        ),
        title: Text(l10n.playersEditPlayer),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlayerFormFieldWidget(
              controller: _controller,
              focusNode: _focusNode,
              error: state.nameError,
              onChanged: (v) =>
                  ref.read(editPlayerProvider.notifier).setName(v),
              onSubmitted: _save,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: state.isSubmitting ? null : _save,
              child: Text(l10n.commonSave),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: deleteEnabled ? _delete : null,
              icon: Icon(Icons.delete_outline, color: errorColor),
              label: Text(
                l10n.playersDeleteButton,
                style: TextStyle(color: errorColor),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: errorColor),
              ),
            ),
            if (showHistoryHint) ...[
              const SizedBox(height: 8),
              Text(
                l10n.playersCannotDeleteHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

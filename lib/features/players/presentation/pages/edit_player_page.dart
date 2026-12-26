import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../app/app_router.dart';
import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../providers/players_provider.dart';
import '../state/player_form_state.dart';
import '../widgets/delete_player_flow_widget.dart';
import '../widgets/player_form_field_widget.dart';
import '../widgets/player_form_layout_widget.dart';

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
        // Not a plain pop: Back may already have closed the page while the
        // write was running.
        popOrGo(context, GameRoutes.players);
      }
    });

    final state = ref.watch(editPlayerProvider);
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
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

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, GameRoutes.players),
        ),
        title: Text(l10n.playersEditPlayer),
      ),
      body: PlayerFormLayoutWidget(
        submitLabel: l10n.commonSave,
        onSubmit: state.isSubmitting ? null : _save,
        children: [
          PlayerFormFieldWidget(
            controller: _controller,
            focusNode: _focusNode,
            error: state.nameError,
            onChanged: (v) => ref.read(editPlayerProvider.notifier).setName(v),
            onSubmitted: _save,
          ),
          const SizedBox(height: 28),
          OutlinedButton.icon(
            onPressed: deleteEnabled ? _delete : null,
            icon: const Icon(Icons.delete_outline),
            label: Text(l10n.playersDeleteButton),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: cs.error,
              disabledForegroundColor: cs.onSurfaceVariant,
              side: BorderSide(
                color: deleteEnabled ? cs.error : cs.outlineVariant,
                width: AppTheme.outlineWidth,
              ),
            ),
          ),
          if (showHistoryHint) ...[
            const SizedBox(height: AppSpacing.space3),
            Text(
              l10n.playersCannotDeleteHint,
              style: AppTextStyles.bodyMedium.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

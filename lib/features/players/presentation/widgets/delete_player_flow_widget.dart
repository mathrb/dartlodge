import 'package:flutter/material.dart';
import 'package:dart_lodge/core/widgets/app_dialog_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../providers/players_provider.dart';

/// The one delete-player flow shared by the player list menu and the edit
/// page, so the two entry points cannot drift apart.
///
/// A player who belongs to any game can never be deleted (the repository
/// refuses it so past games and stats stay intact). The flow checks that
/// first and, for such a player, shows an explanation with a Rename action
/// instead of a destructive confirmation that would only fail afterwards.
///
/// - no game history: the usual "Delete {name}?" confirmation, then
///   [EditPlayerNotifier.deletePlayer]; [onDeleted] runs on success.
/// - game history: an info dialog. "Rename" pushes the edit page, unless
///   [onEditPage] is true (the caller already is the edit page), in which
///   case it just closes the dialog. Nothing is deleted.
/// - the check itself fails: fall back to the confirmation, so a failed
///   query never blocks a legitimate delete.
///
/// The "has game history" snackbar after a confirmed delete stays as the
/// fallback for the race where a game starts between the check and the
/// delete.
Future<void> showDeletePlayerFlow(
  BuildContext context,
  WidgetRef ref, {
  required String playerId,
  required String playerName,
  VoidCallback? onDeleted,
  bool onEditPage = false,
}) async {
  bool hasHistory;
  try {
    hasHistory =
        await ref.read(playerHasGameHistoryProvider(playerId).future);
  } on Exception {
    hasHistory = false;
  }
  if (!context.mounted) return;

  if (hasHistory) {
    await _showCannotDeleteDialog(
      context,
      playerId: playerId,
      playerName: playerName,
      onEditPage: onEditPage,
    );
    return;
  }

  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AppDialogWidget(
        title: l10n.playersDeleteTitle,
        content: l10n.playersDeleteConfirm(playerName),
        actions: [
          DialogAction(
            label: l10n.commonCancel,
            onPressed: () => Navigator.of(ctx).pop(false),
            autoClose: false,
          ),
          DialogAction(
            label: l10n.commonDelete,
            onPressed: () => Navigator.of(ctx).pop(true),
            isDestructive: true,
            autoClose: false,
          ),
        ],
      ),
  );

  if (confirmed != true) return;
  if (!context.mounted) return;

  final result =
      await ref.read(editPlayerProvider.notifier).deletePlayer(playerId);

  if (!context.mounted) return;
  switch (result) {
    case DeletePlayerSuccess():
      onDeleted?.call();
    case DeletePlayerHasGameHistory():
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.playersCannotDeleteWithHistory)),
      );
    case DeletePlayerUnexpectedError():
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.playersDeleteFailed)),
      );
  }
}

Future<void> _showCannotDeleteDialog(
  BuildContext context, {
  required String playerId,
  required String playerName,
  required bool onEditPage,
}) async {
  final l10n = AppLocalizations.of(context);
  final rename = await showDialog<bool>(
    context: context,
    builder: (ctx) => AppDialogWidget(
        title: l10n.playersCannotDeleteTitle(playerName),
        content: l10n.playersCannotDeleteBody(playerName),
        actions: [
          DialogAction(
            label: l10n.playersRenameAction,
            onPressed: () => Navigator.of(ctx).pop(true),
            autoClose: false,
          ),
          DialogAction(
            label: l10n.commonOk,
            onPressed: () => Navigator.of(ctx).pop(false),
            autoClose: false,
          ),
        ],
      ),
  );

  if (rename != true || onEditPage) return;
  if (!context.mounted) return;
  context.push(GameRoutes.editPlayer(playerId), extra: playerName);
}

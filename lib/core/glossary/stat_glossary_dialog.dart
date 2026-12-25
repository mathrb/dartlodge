import 'package:flutter/material.dart';
import 'package:dart_lodge/core/widgets/app_dialog_widget.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'stat_term.dart';

/// Shows a plain-language definition of a statistics [term] in a simple
/// [AppDialogWidget], mirroring the confirm-dialog pattern used elsewhere
/// (e.g. `settings_page.dart`). UI-only helper for #719.
Future<void> showStatGlossaryDialog(BuildContext context, StatTerm term) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AppDialogWidget(
      title: term.title(l10n),
      content: term.body(l10n),
      actions: [
        DialogAction(
          label: l10n.commonDone,
          onPressed: () => Navigator.of(ctx).pop(),
          isSecondary: true,
          autoClose: false,
        ),
      ],
    ),
  );
}

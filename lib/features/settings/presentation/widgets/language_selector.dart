import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../l10n/supported_locales.dart';

/// Sentinel for the "follow the system" choice inside the picker dialog —
/// distinct from any real language code, and from a dismissed dialog (`null`).
const _kSystemSentinel = '__system__';

/// Settings control for choosing the app language.
///
/// [value] is the explicit override (`null` = follow the device locale). The
/// row label is localized; the options list "System default" plus the language
/// autonyms ([kLanguageAutonyms]). Picking an option calls [onChanged] with the
/// chosen [Locale] (or `null` for system); dismissing the dialog is a no-op.
class LanguageSelector extends StatelessWidget {
  final Locale? value;
  final ValueChanged<Locale?> onChanged;

  const LanguageSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  String _currentLabel(AppLocalizations l10n) => value == null
      ? l10n.languageSystemDefault
      : (kLanguageAutonyms[value!.languageCode] ?? value!.languageCode);

  Future<void> _pick(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final selected = value == null ? _kSystemSentinel : value!.languageCode;

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final tt = Theme.of(ctx).textTheme;
        // toggleable: tapping the already-selected row still fires onChanged
        // (with null) and pops, so the dialog can always be closed by tapping
        // any row — without it, tapping the current option is a no-op and the
        // dialog (which has no Cancel button) traps the user.
        Widget option(String code, String label) => RadioListTile<String>(
          value: code,
          groupValue: selected,
          toggleable: true,
          title: Text(
            label,
            style: tt.labelMedium?.copyWith(
              fontWeight: code == selected ? FontWeight.w700 : null,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          horizontalTitleGap: AppSpacing.space2,
          minTileHeight: 48,
          onChanged: (v) => Navigator.pop(ctx, v ?? code),
        );
        return SimpleDialog(
          insetPadding: const EdgeInsets.all(24),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          title: Text(l10n.settingsLanguageLabel),
          children: [
            // As wide as the other dialogs, whatever the names are.
            const SizedBox(width: 400),
            option(_kSystemSentinel, l10n.languageSystemDefault),
            for (final locale in kSupportedLocales)
              option(
                locale.languageCode,
                kLanguageAutonyms[locale.languageCode] ?? locale.languageCode,
              ),
          ],
        );
      },
    );

    if (result == null) return; // dismissed — no change
    onChanged(result == _kSystemSentinel ? null : Locale(result));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      title: Text(l10n.settingsLanguageLabel),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.space2,
        children: [
          // A long value at large text shrinks: it neither pushes out the name
          // nor breaks inside a word.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.42,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _currentLabel(l10n),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () => _pick(context),
    );
  }
}

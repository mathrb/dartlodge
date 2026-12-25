import 'package:flutter/material.dart';
import 'package:dart_lodge/core/widgets/app_dialog_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/feedback/contact_email.dart';
import 'package:dart_lodge/core/feedback/contact_us.dart';
import 'package:dart_lodge/core/feedback/report_bug.dart';
import 'package:dart_lodge/core/persistence/local_data_erasers_provider.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/settings/simplified_input_provider.dart';
import 'package:dart_lodge/core/sound/sound_settings_provider.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/widgets/segmented_choice_widget.dart';
import 'package:dart_lodge/core/widgets/setting_group_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../providers/crash_reporting_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/language_selector.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _erasing = false;

  Future<void> _setCrashReporting(bool enabled) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(crashReportingEnabledProvider.notifier).setEnabled(enabled);
    if (mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.settingsCrashReportingRestartNote)),
      );
    }
  }

  Future<void> _confirmAndErase(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialogWidget(
        title: l10n.settingsEraseAllDataTitle,
        content: l10n.settingsEraseAllDataConfirm,
        actions: [
          DialogAction(
            label: l10n.commonCancel,
            onPressed: () => Navigator.of(ctx).pop(false),
            autoClose: false,
          ),
          DialogAction(
            label: l10n.settingsEraseAllDataAction,
            onPressed: () => Navigator.of(ctx).pop(true),
            isDestructive: true,
            autoClose: false,
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _erasing = true);
    try {
      // The database, then every extra on-device store wired into the core
      // erase seam (the auto-scorer's camera recordings). Settings are kept.
      await ref.read(eraseAllDataProvider)();
      ref.invalidate(allPlayersProvider);
      if (mounted) context.go(GameRoutes.home);
    } finally {
      if (mounted) setState(() => _erasing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final themeMode =
        ref.watch(settingsProvider).value ?? ThemeMode.system;
    final locale = ref.watch(localeSettingProvider).value; // Locale? — null = system
    final soundEnabled = ref.watch(soundEnabledProvider).value ?? true;
    final simplifiedInput =
        ref.watch(simplifiedInputEnabledProvider).value ?? false;
    // Toggle reflects the persisted preference; sentryActive reflects whether
    // Sentry was actually initialized this session (opt-out takes effect on the
    // next launch). Report-a-Bug gates on the latter so feedback is never lost.
    final crashReportingEnabled =
        ref.watch(crashReportingEnabledProvider).value ?? true;
    final sentryActive = isBugReportingAvailable();
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final secondary = TextStyle(color: cs.onSurfaceVariant);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, GameRoutes.home),
        ),
        title: Text(l10n.settingsTitle),
      ),
      // Rows, sliders and choices share one left edge in landscape.
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          children: [
            SettingGroupWidget(
              title: l10n.settingsThemeSection,
              divided: false,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.space4,
                    vertical: AppSpacing.space2,
                  ),
                  child: SegmentedChoiceWidget<ThemeMode>(
                    values: const [
                      ThemeMode.light,
                      ThemeMode.system,
                      ThemeMode.dark,
                    ],
                    labels: [
                      l10n.settingsThemeLight,
                      l10n.settingsThemeSystem,
                      l10n.settingsThemeDark,
                    ],
                    selected: themeMode,
                    onSelected: (mode) =>
                        ref.read(settingsProvider.notifier).setThemeMode(mode),
                  ),
                ),
              ],
            ),
            SettingGroupWidget(
              title: l10n.settingsLanguageLabel,
              children: [
                LanguageSelector(
                  value: locale,
                  onChanged: (locale) =>
                      ref.read(localeSettingProvider.notifier).setLocale(locale),
                ),
              ],
            ),
            SettingGroupWidget(
              title: l10n.settingsSoundSection,
              children: [
                SwitchListTile(
                  title: Text(l10n.settingsSoundEffectsTitle),
                  subtitle: Text(l10n.settingsSoundEffectsSubtitle),
                  value: soundEnabled,
                  onChanged: (v) =>
                      ref.read(soundEnabledProvider.notifier).setEnabled(v),
                ),
              ],
            ),
            SettingGroupWidget(
              title: l10n.settingsScoringSection,
              children: [
                SwitchListTile(
                  title: Text(l10n.settingsSimplifiedInputTitle),
                  subtitle: Text(l10n.settingsSimplifiedInputSubtitle),
                  value: simplifiedInput,
                  onChanged: (v) => ref
                      .read(simplifiedInputEnabledProvider.notifier)
                      .setEnabled(v),
                ),
              ],
            ),
            SettingGroupWidget(
              title: l10n.settingsAutoScoringSection,
              children: [
                ListTile(
                  title: Text(l10n.settingsAutoScoringTitle),
                  subtitle: Text(l10n.settingsAutoScoringSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(GameRoutes.autoScorerSettings),
                ),
              ],
            ),
            SettingGroupWidget(
              title: l10n.settingsAboutSection,
              children: [
                ListTile(
                  title: Text(l10n.settingsVersion),
                  trailing: Text(
                    ref.watch(appVersionProvider).value ?? '…',
                    style: tt.labelMedium?.merge(secondary),
                  ),
                ),
              ],
            ),
            SettingGroupWidget(
              title: l10n.settingsFeedbackSection,
              children: [
                SwitchListTile(
                  title: Text(l10n.settingsCrashReportingTitle),
                  subtitle: Text(l10n.settingsCrashReportingSubtitle),
                  value: crashReportingEnabled,
                  onChanged: _setCrashReporting,
                ),
                // Always enabled: unlike Report a Bug it does not need Sentry,
                // so it is the way to reach the project with crash reporting off.
                ListTile(
                  title: Text(l10n.settingsContact),
                  subtitle: const Text(kDartLodgeContactEmail),
                  trailing: const Icon(Icons.mail_outline),
                  onTap: () => openContactEmail(
                    context,
                    version: ref.read(appVersionProvider).value,
                  ),
                ),
                ListTile(
                  title: Text(l10n.settingsReportBug),
                  subtitle: Text(
                    sentryActive
                        ? l10n.settingsReportBugSubtitle
                        : l10n.settingsReportBugDisabled,
                    // Not dimmed with the row: it says how to enable it.
                    style: secondary,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: sentryActive,
                  onTap: sentryActive ? () => showReportBugDialog(context) : null,
                ),
              ],
            ),
            SettingGroupWidget(
              title: l10n.settingsDangerZoneSection,
              children: [
                ListTile(
                  title: Text(
                    l10n.settingsEraseAllData,
                    style: TextStyle(color: cs.error),
                  ),
                  subtitle: Text(l10n.settingsEraseAllDataSubtitle),
                  trailing: _erasing
                      ? SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.error,
                          ),
                        )
                      : Icon(Icons.delete_outline, color: cs.error),
                  enabled: !_erasing,
                  onTap: () => _confirmAndErase(context),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.space4),
          ],
        ),
      ),
    );
  }
}

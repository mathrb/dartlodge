// Main Application Widget
// Handles app theme, routing, and global configuration

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../core/persistence/database_provider.dart';
import '../core/utils/app_theme.dart';
import '../core/widgets/error_retry_widget.dart';
import '../features/achievements/presentation/widgets/achievement_notification_host.dart';
import '../features/auto_scorer/presentation/widgets/auto_scorer_model_update_host.dart';
import '../features/settings/presentation/providers/locale_provider.dart';
import '../features/settings/presentation/providers/settings_provider.dart';
import '../l10n/locale_resolution.dart';
import '../l10n/supported_locales.dart';
import 'app_router.dart';

/// App-level messenger for the achievement-unlock toasts (#527) — stable across
/// rebuilds, so the notification host can show snackbars regardless of route.
final _achievementMessengerKey = GlobalKey<ScaffoldMessengerState>();

class DartsApp extends ConsumerWidget {
  const DartsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Gate the router on database readiness. Sync repository providers call
    // .requireValue on databaseProvider; they must never be evaluated while
    // the database future is still pending.
    final dbState = ref.watch(databaseProvider);
    // Watched up front so the stored theme and language load while the
    // database opens, not after it.
    final themeSetting = ref.watch(settingsProvider);
    final localeSetting = ref.watch(localeSettingProvider);

    const spinner = _BootstrapApp(
      child: Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
    );

    return dbState.when(
      loading: () => spinner,
      error: (e, _) => _BootstrapApp(
        // Styled, localized error surface (#616). The raw exception [e] is not
        // surfaced to the user (it would leak internals) — a friendly message
        // is shown instead. Note: a consumed FutureProvider error is NOT routed
        // to Sentry's zone handler, so this startup failure is currently
        // unreported; wiring `Sentry.captureException(e)` once (not per rebuild)
        // would be a separate observability follow-up.
        child: _DbErrorScreen(
          onRetry: () => ref.invalidate(databaseProvider),
        ),
      ),
      data: (_) {
        // Keep the spinner until the stored theme and language are known, so
        // no frame renders the app with a guessed preference (a dark-mode
        // device flashing light, or a language override showing one frame in
        // the device language). A load error falls through to the defaults.
        // Riverpod retries a failed SharedPreferences load and the settings
        // providers stay loading meanwhile, so its error releases the wait.
        final prefsFailed = ref.watch(sharedPreferencesProvider).hasError;
        if (!prefsFailed &&
            (_isFirstLoad(themeSetting) || _isFirstLoad(localeSetting))) {
          return spinner;
        }
        final router = ref.watch(routerProvider);
        final themeMode = themeSetting.value ?? ThemeMode.system;
        // Locale? — null means "follow system" (also the fallback on error).
        final locale = localeSetting.value;
        return MaterialApp.router(
          title: 'DartLodge',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _achievementMessengerKey,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeMode,
          locale: locale,
          supportedLocales: kSupportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          localeListResolutionCallback: resolveAppLocale,
          routerConfig: router,
          // The host (below MaterialApp → has Localizations + ScaffoldMessenger)
          // listens to the achievement watcher, which also activates the
          // keepAlive watcher for the app lifetime (#525/#527).
          builder: (context, child) {
            // StatFormatter writes its decimals in the default locale of intl.
            // Set here, above every page, so a language change reaches it
            // before they rebuild.
            Intl.defaultLocale = Localizations.localeOf(context).toLanguageTag();
            return AchievementNotificationHost(
              messengerKey: _achievementMessengerKey,
              // The toast's "View" action. The host sits above the router's
              // navigator, so it navigates through the router itself.
              onViewAchievements: (playerId) =>
                  router.push(GameRoutes.achievements(playerId)),
              // Nested host (#715): kicks off the one-time launch check for an OTA
              // auto-scorer model update (gated on the master switch + unmetered).
              child: AutoScorerModelUpdateHost(
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
        );
      },
    );
  }

  /// True only before the first value or error: a reload keeps the previous
  /// value, so changing a setting never drops the app back to the spinner.
  static bool _isFirstLoad(AsyncValue<Object?> value) =>
      !value.hasValue && !value.hasError;
}

/// Minimal MaterialApp wrapper used before the database is ready. Provides the
/// theme, Localizations delegates and Directionality so the loading spinner and
/// the DB-error surface render themed and translated (#616). The locale follows
/// the device here — the stored preferences may still be loading — through the
/// same [resolveAppLocale] as the main app, so both agree.
class _BootstrapApp extends StatelessWidget {
  final Widget child;
  const _BootstrapApp({required this.child});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      supportedLocales: kSupportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      localeListResolutionCallback: resolveAppLocale,
      home: child,
    );
  }
}

/// Styled startup error shown when the local database fails to open (#616).
/// Built below [_BootstrapApp]'s MaterialApp so [AppLocalizations] resolves.
class _DbErrorScreen extends StatelessWidget {
  const _DbErrorScreen({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorRetryWidget(
          title: l10n.commonError,
          message: l10n.dbErrorMessage,
          onRetry: onRetry,
        ),
      ),
    );
  }
}
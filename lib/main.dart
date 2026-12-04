// Main entry point for the Darts App
// This file initializes the application and sets up the provider scope.
//
// Crash-reporting handlers (FlutterError.onError + PlatformDispatcher.instance.
// onError) are auto-installed by SentryFlutter.init via FlutterErrorIntegration
// and OnErrorIntegration respectively (sentry_flutter >= ~7.x; current pin is
// ^10.6.0). Do NOT add manual handlers here — they would override Sentry's and
// silence the crash pipeline.
//
// Crash reporting is OPT-OUT: enabled by default, disableable in Settings. The
// preference (kCrashReportingPrefKey) is read here BEFORE SentryFlutter.init —
// when off we skip init entirely (no native crash handler, nothing sent). A
// clean runtime re-init isn't supported, so the toggle takes effect on the next
// launch; the settings UI surfaces that. See crash_reporting_provider.dart.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/app.dart';
import 'core/debug/auto_scorer_sim_bridge.dart';
import 'core/persistence/local_data_erasers_provider.dart';
import 'core/providers/board_camera_preview_provider.dart';
import 'core/providers/player_achievements_entry_provider.dart';
import 'core/sound/sound_port_provider.dart';
import 'features/achievements/presentation/widgets/achievements_entry_widget.dart';
import 'features/auto_scorer/presentation/providers/clear_recordings_provider.dart';
import 'features/auto_scorer/presentation/widgets/auto_scorer_board_overlay.dart';
import 'features/settings/presentation/providers/crash_reporting_provider.dart';
import 'features/sound/data/audioplayers_sound_player.dart';
import 'features/sound/presentation/providers/sound_service.dart';

/// Opt-in (web E2E only) Playwright sim bridge — `--dart-define=AUTOSCORER_SIM=true`.
/// Off in the public build, so `window.dartlodgeSim` never ships to prod.
const _kAutoScorerSim = bool.fromEnvironment('AUTOSCORER_SIM');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Space Grotesk / Inter ship as assets (assets/fonts/google_fonts/), so
  // google_fonts must never reach fonts.gstatic.com: a failed fetch rethrows
  // out of an unawaited future and lands as a fatal crash (Sentry MY-DARTS-N),
  // and a local-first app has no business needing the network to draw text.
  // Adding a new AppTextStyles weight requires bundling its .ttf too — the
  // app_text_styles_assets_test guards that.
  GoogleFonts.config.allowRuntimeFetching = false;
  final prefs = await SharedPreferences.getInstance();
  final crashReportingEnabled = prefs.getBool(kCrashReportingPrefKey) ?? true;

  final app = ProviderScope(
    overrides: [
      // Composition root wires the auto-scorer's camera region into the core
      // seam, so the game feature renders it without importing auto_scorer
      // (CLAUDE.md cross-feature rule). Boards render it in an Expanded and it
      // fills what they give it (#760).
      boardCameraPreviewBuilderProvider.overrideWithValue(
        (context, gameId) => AutoScorerBoardOverlay(gameId: gameId),
      ),
      // Composition root wires the auto-scorer's saved recordings into the
      // core erase seam, so "Erase All Data" on the settings page clears them
      // without importing auto_scorer (CLAUDE.md cross-feature rule).
      localDataErasersProvider.overrideWith(
        (ref) => [ref.watch(clearRecordingsProvider)],
      ),
      // Composition root wires the achievements summary row into the core
      // seam, so the statistics page shows it without importing achievements.
      playerAchievementsEntryBuilderProvider.overrideWithValue(
        (context, playerId) => AchievementsEntryWidget(playerId: playerId),
      ),
      // Composition root wires the real audio impl into the core sound
      // seam, so the game feature plays sounds without importing the sound
      // feature. Prod-only: `flutter test` keeps the default no-op port.
      soundPortProvider.overrideWith((ref) {
        final player = AudioPlayersSoundPlayer()
          ..preload(SoundService.allAssets);
        ref.onDispose(player.dispose);
        return SoundService(ref, player);
      }),
    ],
    child: _kAutoScorerSim
        ? const AutoScorerSimBridge(child: DartsApp())
        : const DartsApp(),
  );

  // Opt-out: only initialize Sentry when crash reporting is enabled. When off,
  // run the app directly so no crash handler is installed and nothing is sent.
  if (crashReportingEnabled) {
    await SentryFlutter.init(
      (options) {
        options.dsn = const String.fromEnvironment('SENTRY_DSN');
        options.tracesSampleRate = 1.0;
        options.environment = const String.fromEnvironment(
          'SENTRY_ENVIRONMENT',
          defaultValue: 'development',
        );
      },
      appRunner: () => runApp(app),
    );
  } else {
    runApp(app);
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/core/sound/sound_cue.dart';
import 'package:dart_lodge/core/sound/sound_port.dart';
import 'package:dart_lodge/core/sound/sound_port_provider.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/achievements/domain/achievements_registry.dart';
import 'package:dart_lodge/features/achievements/domain/unlocked_achievement.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/achievement_watcher_provider.dart';
import 'package:dart_lodge/features/achievements/presentation/widgets/achievement_notification_host.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

class _SpySoundPort implements SoundPort {
  final List<SoundCue> cues = [];
  @override
  void play(SoundCue cue) => cues.add(cue);
  @override
  void dartThrown(String segment) {}
}

class _FakeWatcher extends AchievementWatcher {
  _FakeWatcher(this._stream);
  final Stream<List<UnlockedAchievement>> _stream;
  @override
  Stream<List<UnlockedAchievement>> build() => _stream;
}

UnlockedAchievement _unlock(String id,
        {String playerId = 'p1', String playerName = 'Sam'}) =>
    UnlockedAchievement(
      achievement: kAchievements.firstWhere((a) => a.id == id),
      playerId: playerId,
      playerName: playerName,
    );

void main() {
  late StreamController<List<UnlockedAchievement>> controller;
  late _SpySoundPort sound;
  final messengerKey = GlobalKey<ScaffoldMessengerState>();

  late List<String> viewed;

  setUp(() {
    controller = StreamController<List<UnlockedAchievement>>.broadcast();
    sound = _SpySoundPort();
    viewed = [];
  });
  tearDown(() => controller.close());

  Future<void> pump(WidgetTester tester,
          {bool withViewAction = true, Locale locale = const Locale('en')}) =>
      tester.pumpWidget(ProviderScope(
        overrides: [
          achievementWatcherProvider.overrideWith(() => _FakeWatcher(controller.stream)),
          soundPortProvider.overrideWith((ref) => sound),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          locale: locale,
          theme: AppTheme.light(),
          scaffoldMessengerKey: messengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
          builder: (context, child) => AchievementNotificationHost(
            messengerKey: messengerKey,
            onViewAchievements: withViewAction ? viewed.add : null,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ));

  testWidgets('a single unlock shows a toast and plays the sound once',
      (tester) async {
    await pump(tester);
    controller.add([_unlock('first_180')]);
    await tester.pump(); // process the listener
    await tester.pump(); // let the SnackBar animate in

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('First 180'), findsOneWidget);
    expect(sound.cues, [SoundCue.achievementUnlock]);
  });

  testWidgets('a single unlock names the player and the achievement',
      (tester) async {
    await pump(tester);
    controller.add([_unlock('first_180')]);
    await tester.pump();
    await tester.pump();

    expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
    expect(find.text('Sam unlocked First 180'), findsOneWidget);
  });

  testWidgets('several unlocks for one player share one toast',
      (tester) async {
    await pump(tester);
    controller.add([
      _unlock('first_180'),
      _unlock('first_win'),
      _unlock('nine_darter'),
    ]);
    await tester.pump();
    await tester.pump();

    expect(
      find.text('Sam unlocked 3 achievements: '
          'First 180, First Win, Nine-Darter'),
      findsOneWidget,
    );
    // Nothing else queued behind it.
    messengerKey.currentState!.hideCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(sound.cues, [SoundCue.achievementUnlock]);
  });

  testWidgets('unlocks for two players queue one toast each, sound once',
      (tester) async {
    await pump(tester);
    controller.add([
      _unlock('first_180'),
      _unlock('big_fish', playerId: 'p2', playerName: 'Alex'),
      _unlock('first_win'),
    ]);
    await tester.pump();
    await tester.pump();

    // ScaffoldMessenger shows one at a time; the first player's is visible.
    expect(find.text('Sam unlocked 2 achievements: First 180, First Win'),
        findsOneWidget);
    expect(find.textContaining('Alex'), findsNothing);
    expect(sound.cues, [SoundCue.achievementUnlock]);

    // Dismiss the first → the queued second animates in (deterministic).
    messengerKey.currentState!.hideCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.text('Alex unlocked Big Fish'), findsOneWidget);
    expect(sound.cues, [SoundCue.achievementUnlock]); // still once

    // Clear the second before the test ends (drain its auto-dismiss timer).
    messengerKey.currentState!.hideCurrentSnackBar();
    await tester.pumpAndSettle();
  });

  testWidgets('View opens the achievements of the player the toast names',
      (tester) async {
    await pump(tester);
    controller.add([_unlock('big_fish', playerId: 'p2', playerName: 'Alex')]);
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(SnackBarAction, 'View'));
    await tester.pumpAndSettle();
    expect(viewed, ['p2']);
    expect(find.byType(SnackBar), findsNothing); // the action dismisses it
  });

  testWidgets('a toast with the View action still dismisses itself',
      (tester) async {
    await pump(tester);
    controller.add([_unlock('first_180')]);
    await tester.pump();
    await tester.pump();
    expect(find.byType(SnackBarAction), findsOneWidget);
    await tester.pumpAndSettle(); // entrance done; the dismiss timer starts

    await tester.pump(AchievementNotificationHost.toastDuration);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('without a View callback the toast has no action',
      (tester) async {
    await pump(tester, withViewAction: false);
    controller.add([_unlock('first_180')]);
    await tester.pump();
    await tester.pump();

    expect(find.text('Sam unlocked First 180'), findsOneWidget);
    expect(find.byType(SnackBarAction), findsNothing);
    messengerKey.currentState!.hideCurrentSnackBar();
    await tester.pumpAndSettle();
  });

  testWidgets('the toast reads in the app locale (de)', (tester) async {
    await pump(tester, locale: const Locale('de'));
    controller.add([_unlock('first_180'), _unlock('first_win')]);
    await tester.pump();
    await tester.pump();

    expect(find.text('Sam hat 2 Erfolge freigeschaltet: '
        'Erste 180, Erster Sieg'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'Ansehen'), findsOneWidget);
    messengerKey.currentState!.hideCurrentSnackBar();
    await tester.pumpAndSettle();
  });

  testWidgets('an empty emission shows nothing and plays nothing',
      (tester) async {
    await pump(tester);
    controller.add(const []);
    await tester.pump();
    await tester.pump();

    expect(find.byType(SnackBar), findsNothing);
    expect(sound.cues, isEmpty);
  });
}

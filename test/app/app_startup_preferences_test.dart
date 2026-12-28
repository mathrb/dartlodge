import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dart_lodge/app/app.dart';
import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/persistence/drift/database.dart';

/// Startup must never render the app with a guessed theme or locale: until the
/// stored preferences load, the bootstrap spinner stays up, so a dark-mode
/// device on "System" never flashes one light frame and an explicit language
/// override never shows one frame in the device language.
void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    Intl.defaultLocale = null;
    await db.close();
  });

  /// The router-backed MaterialApp is the real app; the bootstrap one (spinner)
  /// has no routerConfig.
  Iterable<MaterialApp> routerApps(WidgetTester tester) => tester
      .widgetList<MaterialApp>(find.byType(MaterialApp))
      .where((app) => app.routerConfig != null);

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets(
      'dark device, theme on System: no frame renders the app in the light theme',
      (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    SharedPreferences.setMockInitialValues({'theme_mode': 'system'});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWith((ref) async => db)],
        child: const DartsApp(),
      ),
    );

    final modes = <ThemeMode?>[];
    for (var i = 0; i < 6; i++) {
      await tester.pump();
      modes.addAll(routerApps(tester).map((app) => app.themeMode));
    }

    expect(modes, isNotEmpty, reason: 'the app should leave the spinner');
    expect(modes, everyElement(ThemeMode.system));

    await unmount(tester);
  });

  testWidgets(
      'the app waits on the spinner while preferences load, then applies them',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'theme_mode': 'dark', 'app_locale': 'de'});
    final prefs = Completer<SharedPreferences>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          sharedPreferencesProvider.overrideWith((ref) => prefs.future),
        ],
        child: const DartsApp(),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }

    // Database is open, preferences are not: still the spinner, no app frame.
    expect(routerApps(tester), isEmpty);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    prefs.complete(await SharedPreferences.getInstance());
    final seen = <(ThemeMode?, Locale?)>[];
    for (var i = 0; i < 6; i++) {
      await tester.pump();
      seen.addAll(routerApps(tester).map((app) => (app.themeMode, app.locale)));
    }

    expect(seen, isNotEmpty);
    expect(seen, everyElement((ThemeMode.dark, const Locale('de'))));
    // The decimals of StatFormatter follow it.
    expect(Intl.defaultLocale, 'de');

    await unmount(tester);
  });

  testWidgets(
      'a preferences load failure shows the app with defaults instead of '
      'holding the spinner, and a successful retry then applies the stored ones',
      (tester) async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
    var loads = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          // Fails once; Riverpod's automatic retry then succeeds. While the
          // retry is pending the settings providers are still loading.
          sharedPreferencesProvider.overrideWith((ref) {
            loads++;
            return loads == 1
                ? Future<SharedPreferences>.error(Exception('prefs'))
                : SharedPreferences.getInstance();
          }),
        ],
        child: const DartsApp(),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }

    var apps = routerApps(tester).toList();
    expect(apps, hasLength(1));
    expect(apps.single.themeMode, ThemeMode.system);
    expect(apps.single.locale, isNull);

    // Through the retry the app must never fall back to the spinner (that
    // would tear down the router and lose the current route).
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(routerApps(tester), hasLength(1), reason: 'frame $i');
    }
    expect(loads, greaterThan(1));
    apps = routerApps(tester).toList();
    expect(apps.single.themeMode, ThemeMode.dark);

    await unmount(tester);
  });
}

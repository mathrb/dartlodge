import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_metrics.dart';
import 'package:dart_lodge/features/achievements/domain/achievements_registry.dart';
import 'package:dart_lodge/features/achievements/presentation/pages/achievements_page.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/achievement_metrics_provider.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/unlocked_achievements_provider.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

void main() {
  MaterialApp page({Locale locale = const Locale('en')}) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        locale: locale,
        theme: AppTheme.light(),
        home: const AchievementsPage(playerId: 'p1'),
      );

  testWidgets('renders unlocked card (with date) + locked counter progress',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        achievementMetricsProvider('p1').overrideWith((ref) async =>
            const AchievementMetrics(total180s: 1, totalDartsThrown: 6320)),
        unlockedAchievementsProvider('p1').overrideWith(
            (ref) => Stream.value({'first_180': DateTime(2026, 1, 2)})),
      ],
      child: page(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('First 180'), findsOneWidget);
    expect(find.textContaining('Unlocked on'), findsOneWidget);
    expect(find.text('10,000 Darts'), findsOneWidget);
    expect(find.text('6,320 / 10,000'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsWidgets);
  });

  testWidgets('cards do not overflow on a narrow phone surface',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        achievementMetricsProvider('p1').overrideWith((ref) async =>
            const AchievementMetrics(total180s: 1, totalDartsThrown: 6320)),
        unlockedAchievementsProvider('p1').overrideWith(
            (ref) => Stream.value({'first_180': DateTime(2026, 1, 2)})),
      ],
      child: page(),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull); // no RenderFlex overflow
  });

  testWidgets('metrics loading → spinner', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        achievementMetricsProvider('p1')
            .overrideWith((ref) => Completer<AchievementMetrics>().future),
        unlockedAchievementsProvider('p1')
            .overrideWith((ref) => const Stream.empty()),
      ],
      child: page(),
    ));
    await tester.pump();
    expect(find.byType(LoadingSpinnerWidget), findsOneWidget);
  });

  testWidgets('metrics error → ErrorRetryWidget', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        achievementMetricsProvider('p1')
            .overrideWith((ref) async => throw Exception('boom')),
        unlockedAchievementsProvider('p1')
            .overrideWith((ref) => const Stream.empty()),
      ],
      child: page(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorRetryWidget), findsOneWidget);
  });

  group('header', () {
    final total = kAchievements.length;
    final sam = Player(
      playerId: 'p1',
      name: 'Sam',
      createdAt: DateTime(2026),
      lastActive: DateTime(2026),
    );

    Future<void> pumpHeader(
      WidgetTester tester, {
      Player? player,
      Map<String, DateTime> unlocked = const {},
      Locale locale = const Locale('en'),
    }) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          playerProvider('p1').overrideWith((ref) async => player),
          achievementMetricsProvider('p1').overrideWith(
              (ref) async => const AchievementMetrics(total180s: 1)),
          unlockedAchievementsProvider('p1')
              .overrideWith((ref) => Stream.value(unlocked)),
        ],
        child: page(locale: locale),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('names the player and counts the unlocked achievements',
        (tester) async {
      await pumpHeader(tester, player: sam, unlocked: {
        'first_180': DateTime(2026, 1, 2),
        'first_win': DateTime(2026, 1, 3),
      });
      expect(find.text('Achievements'), findsOneWidget);
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('2 / $total unlocked'), findsOneWidget);
    });

    testWidgets('an unknown player leaves the count alone',
        (tester) async {
      await pumpHeader(tester);
      expect(find.text('Achievements'), findsOneWidget);
      expect(find.text('0 / $total unlocked'), findsOneWidget);
    });

    testWidgets('reads in the app locale (fr)', (tester) async {
      await pumpHeader(tester,
          player: sam,
          unlocked: {'first_180': DateTime(2026, 1, 2)},
          locale: const Locale('fr'));
      expect(find.text('Succès'), findsOneWidget);
      expect(find.text('1 / $total débloqués'), findsOneWidget);
    });
  });
}

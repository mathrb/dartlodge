import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/achievements/domain/achievements_registry.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/unlocked_achievements_provider.dart';
import 'package:dart_lodge/features/achievements/presentation/widgets/achievements_entry_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

void main() {
  final total = kAchievements.length;

  Future<GoRouter> pump(
    WidgetTester tester,
    Stream<Map<String, DateTime>> unlocked, {
    Locale locale = const Locale('en'),
  }) async {
    final router = GoRouter(
      initialLocation: '/stats',
      routes: [
        GoRoute(
          path: '/stats',
          builder: (_, _) => const Scaffold(
            body: AchievementsEntryWidget(playerId: 'p1'),
          ),
        ),
        GoRoute(
          path: '/achievements/:playerId',
          builder: (_, s) =>
              Text('achievements of ${s.pathParameters['playerId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        unlockedAchievementsProvider('p1').overrideWith((ref) => unlocked),
      ],
      child: MaterialApp.router(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('shows the unlocked count and the latest unlock', (tester) async {
    await pump(
      tester,
      Stream.value({
        'first_180': DateTime(2026, 1, 1),
        'first_win': DateTime(2026, 2, 1),
        'nine_darter': DateTime(2026, 1, 15),
      }),
    );
    expect(find.text('Achievements'), findsOneWidget);
    expect(find.text('3 / $total unlocked · Latest: First Win'),
        findsOneWidget);
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
  });

  testWidgets('with nothing unlocked it still shows the row, at 0',
      (tester) async {
    await pump(tester, Stream.value(const {}));
    expect(find.text('0 / $total unlocked'), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
  });

  testWidgets('while the unlocked map loads, the row reads 0', (tester) async {
    await pump(tester, const Stream.empty());
    expect(find.text('0 / $total unlocked'), findsOneWidget);
  });

  testWidgets('reads in the app locale (fr)', (tester) async {
    await pump(
      tester,
      Stream.value({'first_180': DateTime(2026, 1, 1)}),
      locale: const Locale('fr'),
    );
    expect(find.text('Succès'), findsOneWidget);
    expect(find.text('1 / $total débloqués · Dernier : Premier 180'),
        findsOneWidget);
  });

  testWidgets('is announced as one button', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, Stream.value({'first_180': DateTime(2026, 1, 1)}));
    expect(
      tester.getSemantics(find.byType(AchievementsEntryWidget)),
      containsSemantics(
        isButton: true,
        hasTapAction: true,
        label: 'Achievements\n1 / $total unlocked · Latest: First 180',
      ),
    );
    handle.dispose();
  });

  testWidgets('tapping it pushes the player achievements page (back-poppable)',
      (tester) async {
    final router = await pump(tester, Stream.value(const {}));
    await tester.tap(find.byType(AchievementsEntryWidget));
    await tester.pumpAndSettle();
    expect(find.text('achievements of p1'), findsOneWidget);
    expect(router.state.uri.toString(), GameRoutes.achievements('p1'));
    expect(router.canPop(), isTrue);
  });
}

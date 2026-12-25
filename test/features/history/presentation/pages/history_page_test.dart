import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/history/presentation/pages/history_page.dart';
import 'package:dart_lodge/features/history/presentation/providers/game_history_provider.dart';
import 'package:dart_lodge/features/history/presentation/state/game_history_state.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

class _FakeGameHistoryNotifier extends GameHistoryNotifier {
  _FakeGameHistoryNotifier(this._initial);

  final GameHistoryState _initial;
  int clearCalls = 0;

  @override
  Future<GameHistoryState> build() async => _initial;

  @override
  void clearFilters() {
    clearCalls++;
    state = const AsyncData(GameHistoryState());
  }
}

Future<_FakeGameHistoryNotifier> _pump(
  WidgetTester tester,
  GameHistoryState initial, {
  Locale locale = const Locale('en'),
}) async {
  final fake = _FakeGameHistoryNotifier(initial);
  await tester.pumpWidget(ProviderScope(
    overrides: [gameHistoryProvider.overrideWith(() => fake)],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: const HistoryPage(),
    ),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('no games and no filter: "No completed games yet"',
      (tester) async {
    await _pump(tester, const GameHistoryState(hasMore: false));

    expect(find.text('No completed games yet'), findsOneWidget);
    expect(find.text('No games match these filters'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Clear filters'), findsNothing);
  });

  testWidgets(
      'a filter that matches nothing says so and offers Clear filters',
      (tester) async {
    final fake = await _pump(
      tester,
      const GameHistoryState(hasMore: false, filterGameType: GameType.bobs27),
    );

    expect(find.text('No games match these filters'), findsOneWidget);
    expect(find.text('No completed games yet'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Clear filters'));
    await tester.pumpAndSettle();

    expect(fake.clearCalls, 1);
    expect(find.text('No completed games yet'), findsOneWidget);
  });

  testWidgets('a date-only filter also gets the no-match copy (fr)',
      (tester) async {
    await _pump(
      tester,
      GameHistoryState(
        hasMore: false,
        filterDateFrom: DateTime(2026, 12, 14),
        filterDateTo: DateTime(2026, 12, 16),
      ),
      locale: const Locale('fr'),
    );

    expect(find.text('Aucune partie ne correspond à ces filtres'),
        findsOneWidget);
    expect(find.text('Aucune partie terminée'), findsNothing);
  });

  testWidgets(
      'the no-match empty state does not overflow in landscape at 3.0x '
      'with a range chip', (tester) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = _FakeGameHistoryNotifier(GameHistoryState(
      hasMore: false,
      filterDateFrom: DateTime(2026, 12, 14),
      filterDateTo: DateTime(2026, 12, 16),
    ));
    await tester.pumpWidget(ProviderScope(
      overrides: [gameHistoryProvider.overrideWith(() => fake)],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(3.0)),
          child: child!,
        ),
        home: const HistoryPage(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Aucune partie ne correspond à ces filtres'),
        findsOneWidget);
  });
}


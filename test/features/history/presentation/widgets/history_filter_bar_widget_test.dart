import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/history/presentation/widgets/history_filter_bar_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

import '../../../../helpers/app_font.dart';

Widget _bar({
  GameType? type,
  DateTime? from,
  DateTime? to,
  ValueChanged<GameType?>? onType,
  void Function(DateTime?, DateTime?)? onRange,
}) => HistoryFilterBarWidget(
  selectedGameType: type,
  selectedDateFrom: from,
  selectedDateTo: to,
  onGameTypeChanged: onType ?? (_) {},
  onDateRangeChanged: onRange ?? (_, _) {},
);

Widget _wrap(Widget child, {Locale? locale, double scale = 1}) => MaterialApp(
  locale: locale,
  theme: AppTheme.dark(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: kSupportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: Scaffold(body: child),
);

void main() {
  testWidgets('without a filter the fields read "All" and "Any"', (tester) async {
    await tester.pumpWidget(_wrap(_bar()));

    expect(find.text('Game type'), findsOneWidget);
    expect(find.text('Date range'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Any'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('the menu picks a game type, and "All" removes the filter', (
    tester,
  ) async {
    final picked = <GameType?>[];
    await tester.pumpWidget(_wrap(_bar(onType: picked.add)));
    await tester.tap(find.text('Game type'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Shanghai'));
    await tester.pumpAndSettle();
    expect(picked, [GameType.shanghai]);

    await tester.pumpWidget(
      _wrap(_bar(type: GameType.shanghai, onType: picked.add)),
    );
    expect(find.text('Shanghai'), findsOneWidget);
    await tester.tap(find.text('Game type'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'All'));
    await tester.pumpAndSettle();
    expect(picked, [GameType.shanghai, null]);
  });

  final thisYear = DateTime.now().year;
  for (final (locale, from, to, expected) in [
    (
      const Locale('en'),
      DateTime(thisYear, 11, 3),
      DateTime(thisYear, 11, 10),
      '3–10 Nov',
    ),
    (
      const Locale('fr'),
      DateTime(thisYear, 11, 3),
      DateTime(thisYear, 11, 10),
      '3–10 nov.',
    ),
    (
      const Locale('fr'),
      DateTime(thisYear, 11, 28),
      DateTime(thisYear, 12, 3),
      '28 nov. – 3 déc.',
    ),
    (
      const Locale('fr'),
      DateTime(thisYear, 12, 3),
      DateTime(thisYear, 12, 3),
      '3 déc.',
    ),
    (
      const Locale('en'),
      DateTime(2024, 12, 28),
      DateTime(2025, 1, 5),
      'Dec 28, 2024 – Jan 5, 2025',
    ),
    (
      const Locale('fr'),
      DateTime(2024, 12, 3),
      DateTime(2024, 12, 3),
      '3 déc. 2024',
    ),
  ]) {
    testWidgets('a range reads $expected (${locale.languageCode})', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(_bar(from: from, to: to), locale: locale));
      expect(find.text(expected), findsOneWidget);
    });
  }

  testWidgets('the cross clears the date range only', (tester) async {
    final ranges = <(DateTime?, DateTime?)>[];
    await tester.pumpWidget(
      _wrap(
        _bar(
          type: GameType.cricket,
          from: DateTime(2026, 11, 3),
          to: DateTime(2026, 11, 10),
          onType: (_) => fail('the game type must stay'),
          onRange: (from, to) => ranges.add((from, to)),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(IconButton)).shortestSide,
      greaterThanOrEqualTo(48),
    );

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(ranges, [(null, null)]);
    expect(find.byType(DateRangePickerDialog), findsNothing);
  });

  group('with the font of the app at 360 dp', () {
    setUpAll(loadAppFont);

    Future<(Rect, Rect)> pump(
      WidgetTester tester, {
      required DateTime from,
      GameType type = GameType.cricket,
      double scale = 1,
    }) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          _bar(
            type: type,
            from: from,
            to: DateTime(DateTime.now().year, 12, 16),
          ),
          locale: const Locale('fr'),
          scale: scale,
        ),
      );
      expect(tester.takeException(), isNull);
      return (
        tester.getRect(find.text('Type de jeu')),
        tester.getRect(find.text('Période')),
      );
    }

    testWidgets('the fields share a row', (tester) async {
      final (type, period) = await pump(tester, from: DateTime(2026, 12, 14));
      expect(period.top, type.top);
      expect(find.text('14–16 déc.'), findsOneWidget);
    });

    testWidgets('a value that does not fit stacks them', (tester) async {
      final (type, period) = await pump(
        tester,
        from: DateTime(2026, 11, 28),
        type: GameType.checkoutPractice,
        scale: 2,
      );
      expect(period.top, greaterThan(type.bottom));
      expect(find.text('28 nov. – 16 déc.'), findsOneWidget);
    });
  });
}

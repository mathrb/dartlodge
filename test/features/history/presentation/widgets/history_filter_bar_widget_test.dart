import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/history/presentation/widgets/history_filter_bar_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

Widget _wrap(Widget child, {Locale? locale}) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: Scaffold(
        body: child,
      ),
    );

void main() {
  testWidgets('renders the dropdown with the "All" sentinel selected',
      (tester) async {
    await tester.pumpWidget(_wrap(HistoryFilterBarWidget(
      selectedGameType: null,
      selectedDateFrom: null,
      selectedDateTo: null,
      onGameTypeChanged: (_) {},
      onDateRangeChanged: (_, __) {},
      onClearFilters: () {},
    )));

    // The dropdown is built with DropdownMenuItem<GameType?> — assert that
    // the field is present and that "All" appears in the visible label.
    expect(find.byType(DropdownButtonFormField<GameType?>), findsOneWidget);
    expect(find.text('All'), findsWidgets);
  });

  testWidgets('preselected game type reflects in the field label',
      (tester) async {
    await tester.pumpWidget(_wrap(HistoryFilterBarWidget(
      selectedGameType: GameType.bobs27,
      selectedDateFrom: null,
      selectedDateTo: null,
      onGameTypeChanged: (_) {},
      onDateRangeChanged: (_, __) {},
      onClearFilters: () {},
    )));

    expect(find.text("Bob's 27"), findsOneWidget);
  });

  testWidgets('Clear button shows only when a filter is active',
      (tester) async {
    // Inactive: no clear icon.
    await tester.pumpWidget(_wrap(HistoryFilterBarWidget(
      selectedGameType: null,
      selectedDateFrom: null,
      selectedDateTo: null,
      onGameTypeChanged: (_) {},
      onDateRangeChanged: (_, __) {},
      onClearFilters: () {},
    )));
    expect(find.byIcon(Icons.clear), findsNothing);

    // Active: clear icon shown.
    await tester.pumpWidget(_wrap(HistoryFilterBarWidget(
      selectedGameType: GameType.cricket,
      selectedDateFrom: null,
      selectedDateTo: null,
      onGameTypeChanged: (_) {},
      onDateRangeChanged: (_, __) {},
      onClearFilters: () {},
    )));
    expect(find.byIcon(Icons.clear), findsOneWidget);
  });

  for (final (locale, expected) in const [
    (Locale('en'), '3 Nov – 10 Nov'),
    (Locale('fr'), '3 nov. – 10 nov.'),
  ]) {
    testWidgets('date-range chip formats months in ${locale.languageCode}',
        (tester) async {
      await tester.pumpWidget(_wrap(
        HistoryFilterBarWidget(
          selectedGameType: null,
          selectedDateFrom: DateTime(2026, 11, 3),
          selectedDateTo: DateTime(2026, 11, 10),
          onGameTypeChanged: (_) {},
          onDateRangeChanged: (_, __) {},
          onClearFilters: () {},
        ),
        locale: locale,
      ));
      await tester.pumpAndSettle();

      expect(find.text(expected), findsOneWidget);
    });
  }

  testWidgets(
      'an active range shows both ends in a chip; the button keeps its '
      'short label (fr)', (tester) async {
    await tester.pumpWidget(_wrap(
      HistoryFilterBarWidget(
        selectedGameType: null,
        selectedDateFrom: DateTime(2026, 12, 14),
        selectedDateTo: DateTime(2026, 12, 16),
        onGameTypeChanged: (_) {},
        onDateRangeChanged: (_, _) {},
        onClearFilters: () {},
      ),
      locale: const Locale('fr'),
    ));
    await tester.pumpAndSettle();

    final chipText = find.descendant(
      of: find.byType(InputChip),
      matching: find.text('14 déc. – 16 déc.'),
    );
    expect(chipText, findsOneWidget);
    // Not ellipsized.
    final paragraph = tester.renderObject<RenderParagraph>(chipText);
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(
      find.descendant(
        of: find.byType(OutlinedButton),
        matching: find.text('Période'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('no range chip without a range', (tester) async {
    await tester.pumpWidget(_wrap(HistoryFilterBarWidget(
      selectedGameType: GameType.cricket,
      selectedDateFrom: null,
      selectedDateTo: null,
      onGameTypeChanged: (_) {},
      onDateRangeChanged: (_, _) {},
      onClearFilters: () {},
    )));

    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('deleting the range chip clears only the date range',
      (tester) async {
    DateTime? from = DateTime(2000);
    DateTime? to = DateTime(2000);
    var cleared = false;
    await tester.pumpWidget(_wrap(HistoryFilterBarWidget(
      selectedGameType: GameType.cricket,
      selectedDateFrom: DateTime(2026, 11, 3),
      selectedDateTo: DateTime(2026, 11, 10),
      onGameTypeChanged: (_) {},
      onDateRangeChanged: (f, t) {
        from = f;
        to = t;
      },
      onClearFilters: () => cleared = true,
    )));

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    expect(from, isNull);
    expect(to, isNull);
    expect(cleared, isFalse);
  });

  testWidgets('fr at 2.0x with a range set does not overflow',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: Scaffold(
            body: HistoryFilterBarWidget(
              selectedGameType: GameType.checkoutPractice,
              selectedDateFrom: DateTime(2026, 12, 14),
              selectedDateTo: DateTime(2026, 12, 16),
              onGameTypeChanged: (_) {},
              onDateRangeChanged: (_, _) {},
              onClearFilters: () {},
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // The test font's square glyphs are far wider than a real font, so
    // only the absence of a RenderFlex overflow is asserted at this scale.
    expect(tester.takeException(), isNull);
    expect(find.text('14 déc. – 16 déc.'), findsOneWidget);
  });
}

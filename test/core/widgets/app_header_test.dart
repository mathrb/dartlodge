import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/widgets/app_header.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

/// #599: AppHeader shows the app name by default, but a page title when
/// [title] is provided (so Statistics reads as a titled destination).
void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('shows the app name when no title is given', (tester) async {
    await tester.pumpWidget(wrap(const AppHeader()));
    expect(find.text('DartLodge'), findsOneWidget);
  });

  testWidgets('shows the page title instead of the app name when title is given',
      (tester) async {
    await tester.pumpWidget(wrap(const AppHeader(title: 'Statistics')));
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('DartLodge'), findsNothing);
  });

  testWidgets('is 62 dp high, 48 dp on a short screen, with or without a back '
      'button', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (screen, height) in [
      (const Size(412, 892), 62.0),
      (const Size(360, 640), 48.0),
    ]) {
      tester.view.physicalSize = screen;
      for (final showBack in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: kSupportedLocales,
            home: Scaffold(
              body: Column(children: [AppHeader(showBack: showBack)]),
            ),
          ),
        );
        expect(tester.getSize(find.byType(AppHeader)).height, height);
      }
    }
  });
}

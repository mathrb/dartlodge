import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/players/domain/validators.dart';
import 'package:dart_lodge/features/players/presentation/widgets/player_form_field_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

void main() {
  Future<void> pump(WidgetTester tester, {PlayerNameError? error}) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        home: Scaffold(
          body: PlayerFormFieldWidget(
            controller: controller,
            focusNode: focusNode,
            error: error,
            onChanged: (_) {},
            onSubmitted: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the counter shows only close to the limit', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'a' * 23);
    await tester.pump();
    expect(find.text('23/30'), findsNothing);

    await tester.enterText(find.byType(TextField), 'a' * 24);
    await tester.pump();
    expect(find.text('24/30'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'a' * 40);
    await tester.pump();
    expect(find.text('30/30'), findsOneWidget);
  });

  testWidgets('an error is written below the field, with an icon', (
    tester,
  ) async {
    await pump(tester, error: PlayerNameError.duplicate);
    expect(
      find.text('A player with this name already exists'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
  });

  testWidgets('the field is named for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'a' * 25);
    await tester.pump();
    final data = tester
        .getSemantics(find.byType(TextField))
        .getSemanticsData();
    expect(data.flagsCollection.isTextField, isTrue);
    // The counter is not part of the name.
    expect(data.label, 'Player name');
    handle.dispose();
  });
}

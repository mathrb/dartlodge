import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/aim_controls_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> fired;

  setUp(() => fired = []);

  Future<void> pump(
    WidgetTester tester, {
    bool calibrated = false,
    bool capturing = false,
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: AimControlsWidget(
              zoom: 1.4,
              zoomMin: 1,
              zoomMax: 5,
              onZoomChanged: (_) {},
              onZoomChangeEnd: (_) {},
              capturing: capturing,
              onCapture: () => fired.add('capture'),
              onCancel: () => fired.add('cancel'),
              calibrated: calibrated,
              onDone: () => fired.add('done'),
              onContinueWithout: () => fired.add('without'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('without the four markers the player can still go on', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Done aiming'), findsNothing);
    await tester.tap(find.text('Continue without auto-scoring'));
    await tester.tap(find.text('Cancel'));
    await tester.tap(find.byTooltip('Capture photo'));
    expect(fired, ['without', 'cancel', 'capture']);
  });

  testWidgets('with the four markers the primary action confirms the aim', (
    tester,
  ) async {
    await pump(tester, calibrated: true);
    expect(find.text('Continue without auto-scoring'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Done aiming'));
    expect(fired, ['done']);
  });

  testWidgets('a photo in progress ignores a second tap', (tester) async {
    await pump(tester, capturing: true);
    await tester.tap(find.byTooltip('Focusing…'), warnIfMissed: false);
    expect(fired, isEmpty);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('every language fits a 360 dp screen at 1.4x text', (
    tester,
  ) async {
    for (final locale in kSupportedLocales) {
      for (final calibrated in [false, true]) {
        await pump(
          tester,
          locale: locale,
          calibrated: calibrated,
          textScale: 1.4,
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$locale $calibrated');
      }
    }
  });
}

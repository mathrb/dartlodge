import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/camera_idle_view_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    double height = 320,
    String? error,
    bool busy = false,
    VoidCallback? onStart,
  }) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.dark(),
      home: Center(
        child: SizedBox(
          width: 336,
          height: height,
          child: Material(
            child: CameraIdleView(
              error: error,
              busy: busy,
              onStart: onStart ?? () {},
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('starts the camera, and is labelled beta', (tester) async {
    var started = 0;
    await pump(tester, onStart: () => started++);
    expect(find.text('Auto-scoring ready'), findsOneWidget);
    expect(find.text('beta'), findsOneWidget);
    await tester.tap(find.text('Start camera'));
    expect(started, 1);
  });

  testWidgets('a failed start says why and offers to try again', (
    tester,
  ) async {
    await pump(tester, error: 'Camera permission denied');
    expect(find.text('Camera permission denied'), findsOneWidget);
    expect(find.text('Auto-scoring ready'), findsNothing);
    expect(find.text('Start camera'), findsOneWidget);
  });

  testWidgets('while starting there is no button to tap twice', (tester) async {
    await pump(tester, busy: true);
    expect(find.text('Start camera'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('fits the least a board can leave to the camera', (tester) async {
    await pump(tester, height: 126, error: 'A long reason. ' * 8);
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byType(OutlinedButton)).height,
      greaterThanOrEqualTo(48),
    );
  });
}

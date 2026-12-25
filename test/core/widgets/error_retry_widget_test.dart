import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/core/widgets/error_retry_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: Scaffold(body: child),
    );

/// The filled Retry button (`FilledButton.icon` builds a private subclass).
final _retryButton = find.byWidgetPredicate((w) => w is FilledButton);

void main() {
  group('ErrorRetryWidget — compact (no title)', () {
    testWidgets('renders message and Retry TextButton', (tester) async {
      await tester.pumpWidget(_wrap(
        ErrorRetryWidget(message: 'Something went wrong', onRetry: () {}),
      ));
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
      expect(_retryButton, findsNothing);
    });

    testWidgets('onRetry fires when Retry is tapped', (tester) async {
      var called = false;
      await tester.pumpWidget(_wrap(
        ErrorRetryWidget(
          message: 'Load failed',
          onRetry: () => called = true,
        ),
      ));
      await tester.tap(find.text('Retry'));
      expect(called, isTrue);
    });

    testWidgets('does not render icon or filled button', (tester) async {
      await tester.pumpWidget(_wrap(
        ErrorRetryWidget(message: 'err', onRetry: () {}),
      ));
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
      expect(_retryButton, findsNothing);
    });
  });

  group('ErrorRetryWidget — prominent (with title)', () {
    testWidgets('renders icon, title, message and filled button', (tester) async {
      await tester.pumpWidget(_wrap(
        ErrorRetryWidget(
          title: 'Failed to load',
          message: 'Network error',
          onRetry: () {},
        ),
      ));
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.text('Failed to load'), findsOneWidget);
      expect(find.text('Network error'), findsOneWidget);
      expect(_retryButton, findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
    });

    testWidgets('onRetry fires when Retry filled button is tapped', (tester) async {
      var called = false;
      await tester.pumpWidget(_wrap(
        ErrorRetryWidget(
          title: 'Error',
          message: 'detail',
          onRetry: () => called = true,
        ),
      ));
      await tester.tap(find.text('Retry'));
      expect(called, isTrue);
    });
  });
}

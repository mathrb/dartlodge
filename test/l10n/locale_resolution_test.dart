import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/locale_resolution.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

void main() {
  group('resolveAppLocale', () {
    test('falls back to English for an unsupported device locale', () {
      expect(
        resolveAppLocale(const [Locale('ja')], kSupportedLocales),
        const Locale('en'),
      );
    });

    test('returns a supported locale that matches by language code', () {
      expect(
        resolveAppLocale(const [Locale('fr')], kSupportedLocales),
        const Locale('fr'),
      );
    });

    test('falls back to English when no locale is preferred', () {
      expect(resolveAppLocale(null, kSupportedLocales), const Locale('en'));
      expect(resolveAppLocale(const [], kSupportedLocales), const Locale('en'));
    });

    test('matches by language code, ignoring the country subtag', () {
      expect(
        resolveAppLocale(const [Locale('fr', 'CA')], kSupportedLocales),
        const Locale('fr'),
      );
    });

    test('skips unsupported languages and uses the next supported one', () {
      expect(
        resolveAppLocale(
          const [Locale('ja'), Locale('fr')],
          kSupportedLocales,
        ),
        const Locale('fr'),
      );
    });

    test('keeps the device order among supported languages', () {
      expect(
        resolveAppLocale(
          const [Locale('de', 'CH'), Locale('fr')],
          kSupportedLocales,
        ),
        const Locale('de'),
      );
    });

    test('falls back to English when no listed language is supported', () {
      expect(
        resolveAppLocale(
          const [Locale('ja'), Locale('zh'), Locale('ko')],
          kSupportedLocales,
        ),
        const Locale('en'),
      );
    });
  });

  group('MaterialApp wired with resolveAppLocale', () {
    Future<Locale> pumpAndResolve(WidgetTester tester, {Locale? locale}) async {
      late Locale resolved;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: kSupportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          localeListResolutionCallback: resolveAppLocale,
          home: Builder(
            builder: (context) {
              resolved = Localizations.localeOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return resolved;
    }

    testWidgets('device languages [ja, fr] resolve to French', (tester) async {
      tester.platformDispatcher.localesTestValue = const [
        Locale('ja'),
        Locale('fr'),
      ];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      expect(await pumpAndResolve(tester), const Locale('fr'));
    });

    testWidgets('an explicit language setting wins over the device list',
        (tester) async {
      tester.platformDispatcher.localesTestValue = const [
        Locale('ja'),
        Locale('fr'),
      ];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      expect(
        await pumpAndResolve(tester, locale: const Locale('de')),
        const Locale('de'),
      );
    });
  });
}

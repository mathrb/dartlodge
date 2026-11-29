// The achievements page used a fixed-ratio grid (cells ~184 x 236 px on a
// phone) with a one-line, ellipsized description: de/fr lost the condition
// ("Réussir un checkout de …" hid the 170) and at 2.0x text the unlock date
// was cut by the cell's bottom edge. The unlock date was drawn in `award`
// (#B58A00), 2.79:1 on the light card, below WCAG 1.4.3 for 11 px text. The
// counter footer printed "1078 / 10000" without thousands separators.
//
// Cards are now full-width rows sized to their content, the date uses
// `awardForeground`, and progress numbers are grouped per locale.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_metrics.dart';
import 'package:dart_lodge/features/achievements/domain/achievement_status.dart';
import 'package:dart_lodge/features/achievements/domain/achievements_registry.dart';
import 'package:dart_lodge/features/achievements/presentation/pages/achievements_page.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/achievement_metrics_provider.dart';
import 'package:dart_lodge/features/achievements/presentation/providers/unlocked_achievements_provider.dart';
import 'package:dart_lodge/features/achievements/presentation/widgets/achievement_card.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

/// WCAG 2.x contrast ratio of the opaque [fg] on the opaque [bg].
double _contrast(Color fg, Color bg) {
  final a = fg.computeLuminance();
  final b = bg.computeLuminance();
  final hi = a > b ? a : b;
  final lo = a > b ? b : a;
  return (hi + 0.05) / (lo + 0.05);
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required Locale locale,
  required double scale,
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      achievementMetricsProvider('p1').overrideWith((ref) async =>
          const AchievementMetrics(
              total180s: 1, totalWins: 1, totalDartsThrown: 1078)),
      unlockedAchievementsProvider('p1').overrideWith((ref) => Stream.value({
            'first_180': DateTime(2026, 11, 29),
            'first_win': DateTime(2026, 11, 29),
            'nine_darter': DateTime(2026, 11, 29),
          })),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: c!,
      ),
      home: const AchievementsPage(playerId: 'p1'),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Every text paragraph inside the achievement cards built so far.
Iterable<RenderParagraph> _cardParagraphs(WidgetTester tester) => tester
    .renderObjectList<RenderParagraph>(find.descendant(
        of: find.byType(AchievementCard), matching: find.byType(RichText)));

void main() {
  for (final locale in const [Locale('en'), Locale('de'), Locale('fr')]) {
    for (final scale in const [1.0, 1.4, 2.0]) {
      testWidgets(
          '${locale.languageCode} ${scale}x: no card text is cut or '
          'overflows', (tester) async {
        await _pumpPage(tester, locale: locale, scale: scale);

        expect(tester.takeException(), isNull);
        final paragraphs = _cardParagraphs(tester).toList();
        expect(paragraphs, isNotEmpty);
        for (final p in paragraphs) {
          expect(p.didExceedMaxLines, isFalse,
              reason: '"${p.text.toPlainText()}" is truncated');
        }

        // Scroll the list to its end: the last cards lay out without errors.
        await tester.drag(find.byType(ListView), const Offset(0, -5000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final p in _cardParagraphs(tester)) {
          expect(p.didExceedMaxLines, isFalse,
              reason: '"${p.text.toPlainText()}" is truncated');
        }
      });
    }
  }

  testWidgets('fr: the Big Fish description keeps its 170', (tester) async {
    await _pumpPage(tester, locale: const Locale('fr'), scale: 1.0);
    await tester.scrollUntilVisible(
        find.textContaining('170'), 200,
        scrollable: find.byType(Scrollable).first);
    final p = tester.renderObject<RenderParagraph>(
        find.textContaining('170').first);
    expect(p.didExceedMaxLines, isFalse);
  });

  testWidgets('a card is as tall as its content, not a fixed cell',
      (tester) async {
    await _pumpPage(tester, locale: const Locale('en'), scale: 1.0);
    final cardHeight = tester.getSize(find.byType(AchievementCard).first).height;
    // Title + one-line description + date + 12 px padding twice, well below
    // the old 236 px cell.
    expect(cardHeight, lessThan(150));
  });

  group('unlock date colour', () {
    final firstWin = kAchievements.firstWhere((a) => a.id == 'first_win');

    Future<Color?> dateColor(WidgetTester tester, {required bool dark}) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        locale: const Locale('en'),
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(
          body: AchievementCard(
            status: AchievementStatus(
                achievement: firstWin, current: 1, target: 1, unlocked: true),
            unlockedAt: DateTime(2026, 11, 29),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return tester
          .widget<Text>(find.textContaining('Unlocked on'))
          .style
          ?.color;
    }

    testWidgets('light: awardForeground, AA on the card surface',
        (tester) async {
      final c = await dateColor(tester, dark: false);
      expect(c, AppColors.awardForeground);
      expect(_contrast(c!, AppColors.surfaceContainer),
          greaterThanOrEqualTo(4.5));
    });

    testWidgets('dark: the gold award colour, AA on the card surface',
        (tester) async {
      final c = await dateColor(tester, dark: true);
      expect(c, AppColorsDark.awardForeground);
      expect(_contrast(c!, AppColorsDark.surfaceContainer),
          greaterThanOrEqualTo(4.5));
    });
  });

  test('awardForeground is AA (4.5:1) on every plain surface', () {
    const light = [
      AppColors.surface,
      AppColors.surfaceContainerLowest,
      AppColors.surfaceContainerLow,
      AppColors.surfaceContainer,
      AppColors.surfaceContainerHigh,
      AppColors.surfaceContainerHighest,
    ];
    const dark = [
      AppColorsDark.surface,
      AppColorsDark.surfaceContainerLow,
      AppColorsDark.surfaceContainer,
      AppColorsDark.surfaceContainerHigh,
      AppColorsDark.surfaceContainerHighest,
    ];
    for (final bg in light) {
      expect(_contrast(AppColors.awardForeground, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'light on $bg');
    }
    for (final bg in dark) {
      expect(_contrast(AppColorsDark.awardForeground, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'dark on $bg');
    }
  });

  testWidgets('de: counter progress uses the locale thousands separator',
      (tester) async {
    await _pumpPage(tester, locale: const Locale('de'), scale: 1.0);
    await tester.scrollUntilVisible(find.text('1.078 / 10.000'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('1.078 / 10.000'), findsOneWidget);
  });
}

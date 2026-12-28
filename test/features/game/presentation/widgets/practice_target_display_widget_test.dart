// Regression tests for #324: Catch 40 must surface which of the 2 visits
// the player is on, so they know whether they still have a 2nd visit
// available or are on their final 3 darts.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/presentation/widgets/hero_metric_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/practice_target_display_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('a long Shanghai score line shrinks instead of losing its end',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('pt'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: AppTheme.light(),
      home: const Scaffold(
        body: PracticeTargetDisplayWidget(
          gameType: GameType.shanghai,
          currentTarget: 20,
          practiceRound: 20,
          totalRounds: 20,
          score: 1120,
          practiceAttempts: 0,
          practiceSuccesses: 0,
        ),
      ),
    ));

    final line = find.textContaining('1120');
    expect(tester.renderObject<RenderParagraph>(line).didExceedMaxLines, isFalse);
    final rect = tester.getRect(line);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });

  group('PracticeTargetDisplayWidget — Catch 40 visit indicator (#324)', () {
    Widget makeWidget({
      required int dartsOnTarget,
      int round = 1,
      int score = 0,
      int? remaining,
    }) {
      return _wrap(PracticeTargetDisplayWidget(
        gameType: GameType.catch40,
        currentTarget: 60 + round,
        practiceRound: round,
        totalRounds: 40,
        score: score,
        practiceAttempts: 0,
        practiceSuccesses: 0,
        catch40DartsOnTarget: dartsOnTarget,
        catch40TargetRemaining: remaining ?? (60 + round),
      ));
    }

    testWidgets('shows "Visit 1/2" at start of round (0 darts)',
        (tester) async {
      await tester.pumpWidget(makeWidget(dartsOnTarget: 0));
      expect(find.text('Target 61, visit 1/2, score 0'), findsOneWidget);
    });

    testWidgets('shows "Visit 1/2" mid-visit-1 (2 darts)', (tester) async {
      await tester.pumpWidget(makeWidget(dartsOnTarget: 2));
      expect(find.text('Target 61, visit 1/2, score 0'), findsOneWidget);
    });

    testWidgets('shows "Visit 2/2" at start of visit 2 (3 darts after auto-advance)',
        (tester) async {
      await tester.pumpWidget(makeWidget(dartsOnTarget: 3));
      expect(find.text('Target 61, visit 2/2, score 0'), findsOneWidget);
    });

    testWidgets('shows "Visit 2/2" mid-visit-2 (5 darts)', (tester) async {
      await tester.pumpWidget(makeWidget(dartsOnTarget: 5));
      expect(find.text('Target 61, visit 2/2, score 0'), findsOneWidget);
    });

    testWidgets('central display shows current remaining, not original target',
        (tester) async {
      // Round 1 (target 61), player has thrown enough to bring remaining to 16.
      await tester.pumpWidget(makeWidget(
        dartsOnTarget: 1,
        round: 1,
        remaining: 16,
      ));
      // The big central text reflects what's LEFT, not the static target.
      expect(find.text('16'), findsOneWidget);
      expect(find.text('61'), findsNothing,
          reason: 'big number should NOT show the original target (#326)');
      // The secondary line still surfaces the round's target for context.
      expect(find.text('Target 61, visit 1/2, score 0'), findsOneWidget);
    });

    testWidgets('central display shows reset value after bust', (tester) async {
      // After a bust the engine resets remaining to currentTarget.
      await tester.pumpWidget(makeWidget(
        dartsOnTarget: 1,
        round: 1,
        remaining: 61,
      ));
      expect(find.text('61'), findsOneWidget);
    });

    for (final (darts, round, expected) in const [
      (2, 1, 'Checked out! +3, score 13'),
      (3, 1, 'Checked out! +2, score 12'),
      (3, 39, 'Checked out! +3, score 13'),
      (6, 1, 'Checked out! +1, score 11'),
    ]) {
      testWidgets('target ${60 + round} out in $darts darts: "$expected"',
          (tester) async {
        await tester.pumpWidget(makeWidget(
          dartsOnTarget: darts,
          round: round,
          score: 10,
          remaining: 0,
        ));
        expect(find.text(expected), findsOneWidget);
        expect(find.textContaining('visit'), findsNothing);
      });
    }

    testWidgets('Checkout Practice says when the target is checked out',
        (tester) async {
      await tester.pumpWidget(_wrap(const PracticeTargetDisplayWidget(
        gameType: GameType.checkoutPractice,
        currentTarget: 0,
        practiceRound: 1,
        totalRounds: null,
        score: 0,
        practiceAttempts: 3,
        practiceSuccesses: 1,
      )));
      expect(find.text('Checked out! 1 checkout'), findsOneWidget);
    });

    testWidgets('non-Catch-40 game types do not show a visit indicator',
        (tester) async {
      await tester.pumpWidget(_wrap(const PracticeTargetDisplayWidget(
        gameType: GameType.bobs27,
        currentTarget: 1,
        practiceRound: 1,
        totalRounds: 20,
        score: 27,
        practiceAttempts: 0,
        practiceSuccesses: 0,
      )));
      expect(find.textContaining('Visit'), findsNothing);
    });
  });

  group('PracticeTargetDisplayWidget — hero (#445)', () {
    testWidgets('the target is shown via HeroMetricWidget',
        (tester) async {
      await tester.pumpWidget(_wrap(const PracticeTargetDisplayWidget(
        gameType: GameType.aroundTheClock,
        currentTarget: 14,
        practiceRound: 1,
        totalRounds: null,
        score: 0,
        practiceAttempts: 0,
        practiceSuccesses: 0,
      )));

      expect(find.byType(HeroMetricWidget), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
    });
  });

  group('PracticeTargetDisplayWidget — score line weight', () {
    Future<Text> secondary(
      WidgetTester tester,
      GameType type,
      String text, {
      int score = 0,
    }) async {
      await tester.pumpWidget(_wrap(PracticeTargetDisplayWidget(
        gameType: type,
        currentTarget: 3,
        practiceRound: 3,
        totalRounds: 7,
        score: score,
        practiceAttempts: 0,
        practiceSuccesses: 0,
      )));
      return tester.widget<Text>(find.text(text));
    }

    testWidgets('Shanghai score is a full-contrast headline', (tester) async {
      final t = await secondary(
        tester,
        GameType.shanghai,
        'Score: 12, round 3/7',
        score: 12,
      );
      final cs = Theme.of(tester.element(find.byWidget(t))).colorScheme;
      expect(t.style?.fontSize, 26);
      expect(t.style?.color, cs.onSurface);
    });

    testWidgets('negative Bob\'s 27 score keeps the error colour',
        (tester) async {
      final t = await secondary(
        tester,
        GameType.bobs27,
        'Score: -5',
        score: -5,
      );
      final cs = Theme.of(tester.element(find.byWidget(t))).colorScheme;
      expect(t.style?.fontSize, 26);
      expect(t.style?.color, cs.error);
    });

    testWidgets('ATC round counter stays a caption', (tester) async {
      final t = await secondary(tester, GameType.aroundTheClock, 'Round 3');
      final cs = Theme.of(tester.element(find.byWidget(t))).colorScheme;
      expect(t.style?.fontSize, 18);
      expect(t.style?.color, cs.onSurfaceVariant);
    });
  });
}

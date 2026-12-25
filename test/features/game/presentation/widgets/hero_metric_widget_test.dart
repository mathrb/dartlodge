// #442 — the hero metric widget renders the primary game-state value (X01
// remaining score / practice target) large and at-distance-readable for
// auto-scoring mode. Presentational and game-agnostic: value is a pre-formatted
// String, with an optional uppercase caption and an optional value tint.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/presentation/widgets/hero_metric_widget.dart';

Widget _wrap(Widget child, {bool dark = false}) {
  return MaterialApp(
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('renders the value', (tester) async {
    await tester.pumpWidget(_wrap(const HeroMetricWidget(value: '341')));

    expect(find.text('341'), findsOneWidget);
  });

  testWidgets('renders the label above the value', (tester) async {
    await tester.pumpWidget(_wrap(const HeroMetricWidget(
      value: '14',
      label: 'Target',
    )));

    expect(find.text('Target'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
  });

  testWidgets('without a label, only the value is rendered', (tester) async {
    await tester.pumpWidget(_wrap(const HeroMetricWidget(value: '341')));

    // The value is the sole Text in the widget.
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('applies valueColor to the value text', (tester) async {
    const color = Color(0xFF00FFAB);
    await tester.pumpWidget(_wrap(const HeroMetricWidget(
      value: '170',
      valueColor: color,
    )));

    final text = tester.widget<Text>(find.text('170'));
    expect(text.style?.color, color);
  });

  testWidgets('renders the value on a single line (numerals never wrap)',
      (tester) async {
    await tester.pumpWidget(_wrap(const HeroMetricWidget(value: '1001')));

    expect(find.text('1001'), findsOneWidget);
    final text = tester.widget<Text>(find.text('1001'));
    expect(text.maxLines, 1);
  });
  testWidgets('the player name is accent text on dark, white on a badge on light',
      (tester) async {
    const hero = HeroMetricWidget(value: '84', playerName: 'Luke');
    Color? color() => tester.widget<Text>(find.text('Luke')).style?.color;

    await tester.pumpWidget(_wrap(hero));
    expect(color(), AppColors.onPrimary);
    await tester.pumpWidget(_wrap(hero, dark: true));
    await tester.pumpAndSettle();
    expect(color(), AppColorsDark.primary);
  });

  testWidgets('the over-line is secondary text in both themes',
      (tester) async {
    Color? overline() =>
        tester.widget<Text>(find.text('Target')).style?.color;

    await tester.pumpWidget(
        _wrap(const HeroMetricWidget(value: '14', label: 'Target')));
    expect(overline(), AppColors.onSurfaceVariant);

    await tester.pumpWidget(_wrap(
        const HeroMetricWidget(value: '14', label: 'Target'),
        dark: true));
    await tester.pumpAndSettle();
    expect(overline(), AppColorsDark.onSurfaceVariant);
  });

  group('trailing slot (camera-first X01 visit total)', () {
    testWidgets('renders the over-line and the trailing value', (tester) async {
      await tester.pumpWidget(_wrap(const HeroMetricWidget(
        value: '467',
        trailingLabel: 'Turn',
        trailingValue: '34',
      )));
      expect(find.text('467'), findsOneWidget);
      expect(find.text('Turn'), findsOneWidget);
      expect(find.text('34'), findsOneWidget);
    });

    testWidgets('keeps the block height of the plain hero', (tester) async {
      await tester.pumpWidget(_wrap(const Center(
        child: HeroMetricWidget(
          key: ValueKey('plain'),
          value: '467',
          label: 'Alice',
          secondary: 'PPR 60',
        ),
      )));
      final plain = tester.getSize(find.byKey(const ValueKey('plain'))).height;
      await tester.pumpWidget(_wrap(const Center(
        child: HeroMetricWidget(
          key: ValueKey('slot'),
          value: '467',
          label: 'Alice',
          secondary: 'PPR 60',
          trailingLabel: 'Turn',
          trailingValue: '180',
        ),
      )));
      final withSlot =
          tester.getSize(find.byKey(const ValueKey('slot'))).height;
      expect(withSlot, plain);
    });

    testWidgets('"501 | TURN 180" fits 328 dp without overflow',
        (tester) async {
      await tester.pumpWidget(_wrap(const Center(
        child: SizedBox(
          width: 328,
          child: HeroMetricWidget(
            value: '501',
            trailingLabel: 'Turn',
            trailingValue: '180',
          ),
        ),
      )));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the trailing value takes trailingValueColor', (tester) async {
      await tester.pumpWidget(_wrap(const HeroMetricWidget(
        value: '133',
        trailingLabel: 'Turn',
        trailingValue: 'BUST',
        trailingValueColor: AppColors.error,
      )));
      final t = tester.widget<Text>(find.text('BUST'));
      expect(t.style?.color, AppColors.error);
    });
  });
}

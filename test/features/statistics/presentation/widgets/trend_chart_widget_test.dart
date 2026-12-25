import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/features/statistics/presentation/widgets/trend_chart_widget.dart';

void main() {
  group('TrendScale.fit', () {
    for (final (values, lines, decimals) in const [
      ([55.4, 71.6], [40.0, 60.0, 80.0], 0),
      ([1.6, 2.5], [1.5, 2.0, 2.5], 1),
      ([-27.0, 120.0], [-200.0, 0.0, 200.0], 0),
    ]) {
      test('$values', () {
        final scale = TrendScale.fit(values);
        expect(scale.lines, lines);
        expect(scale.decimals, decimals);
      });
    }

    test('a flat series is on the middle line', () {
      expect(TrendScale.fit([50, 50]).lines, [45, 50, 55]);
      expect(TrendScale.fit([0, 0]).lines, [0, 0.5, 1]);
    });

    test('encloses any data with three distinct labels', () {
      for (final low in [-40.0, 0.0, 0.31, 1.6, 55.4, 179.9]) {
        for (final span in [0.0, 0.04, 0.9, 1.0, 16.2, 147.0, 400.0]) {
          final scale = TrendScale.fit([low, low + span, low + span / 3]);
          final reason = '$low + $span: ${scale.lines}';
          expect(scale.min, lessThanOrEqualTo(low + 1e-6), reason: reason);
          expect(scale.max, greaterThanOrEqualTo(low + span - 1e-6),
              reason: reason);
          final labels = [
            for (final v in scale.lines) v.toStringAsFixed(scale.decimals),
          ];
          expect(labels.toSet(), hasLength(3), reason: reason);
        }
      }
    });
  });

  group('the last value has room of its own', () {
    /// Gaps from the plot to the title and to the labels below.
    Future<(double, double)> gaps(
      WidgetTester tester,
      List<double> values,
      double textScale,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: child!,
          ),
          home: Scaffold(
            body: TrendChartWidget(
              title: 'Title',
              points: [
                for (final v in values) (value: v, date: DateTime(2026)),
              ],
              format: (v) => '$v',
              firstLabel: 'First',
              lastLabel: 'Last',
              scale: const TrendScale(0, 0.5),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final plot = tester.getRect(find.byType(LineChart));
      return (
        plot.top - tester.getRect(find.text('Title')).bottom,
        tester.getRect(find.text('Last')).top - plot.bottom,
      );
    }

    // The value is 20 dp high at 1.0, and starts 11 dp from the point.
    for (final scale in [1.0, 1.4, 2.0]) {
      testWidgets('at the top, x$scale', (tester) async {
        final (above, _) = await gaps(tester, [0.5, 1], scale);
        expect(above, greaterThanOrEqualTo(11 + 20 * scale));
      });

      testWidgets('coming down to the bottom, x$scale', (tester) async {
        final (_, below) = await gaps(tester, [0.5, 0], scale);
        expect(below, greaterThanOrEqualTo(11 + 20 * scale));
      });
    }
  });
}

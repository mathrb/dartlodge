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
}

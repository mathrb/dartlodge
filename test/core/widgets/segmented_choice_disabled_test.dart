import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/segmented_choice_widget.dart';

void main() {
  testWidgets('a disabled choice shows no selection and ignores taps', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SegmentedChoiceWidget<int>(
            values: const [1, 2],
            labels: const ['One', 'Two'],
            selected: null,
            onSelected: null,
          ),
        ),
      ),
    );
    await tester.tap(find.text('One'));
    for (final label in ['One', 'Two']) {
      expect(
        tester.getSemantics(find.text(label)),
        matchesSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasSelectedState: true,
          isSelected: false,
        ),
      );
    }
    handle.dispose();
  });
}

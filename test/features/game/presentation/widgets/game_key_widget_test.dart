// A keypad key takes the taps of its whole box, visible gap included, so a tap
// that lands between two keys is never lost (DESIGN_SYSTEM.md §7.1).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/chalk.dart';
import 'package:dart_lodge/features/game/presentation/widgets/game_key_widget.dart';

void main() {
  Widget twoKeys(List<String> taps, {bool enabled = true}) => MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 100,
            height: 50,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final k in ['a', 'b'])
                  Expanded(
                    child: GameKeyWidget(
                      onTap: enabled ? () => taps.add(k) : null,
                      child: Text(k),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

  testWidgets('a tap in the gap goes to the nearest key', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(twoKeys(taps));

    // The keys are drawn 2..48 and 52..98: 49 and 51 are in the gap.
    await tester.tapAt(const Offset(49, 25));
    await tester.tapAt(const Offset(51, 25));
    await tester.tapAt(const Offset(75, 0.5));
    expect(taps, ['a', 'b', 'b']);

    final drawn = tester.getRect(find.byType(Ink).first);
    expect(drawn, const Rect.fromLTRB(2, 2, 48, 48));
  });

  testWidgets('a disabled key ignores taps', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(twoKeys(taps, enabled: false));
    await tester.tapAt(const Offset(25, 25));
    expect(taps, isEmpty);
  });

  Future<BoxDecoration> drawn(
    WidgetTester tester,
    ThemeData theme,
    GameKeyStyle style,
  ) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: GameKeyWidget(onTap: () {}, style: style, child: const Text('20')),
    ));
    await tester.pumpAndSettle();
    return tester.widget<Ink>(find.byType(Ink)).decoration! as BoxDecoration;
  }

  testWidgets('on slate, tone and outlined keys are the same chalk frame',
      (tester) async {
    final tone = await drawn(tester, AppTheme.dark(), GameKeyStyle.tone);
    final outlined =
        await drawn(tester, AppTheme.dark(), GameKeyStyle.outlined);
    expect(tone.border, isA<ChalkBorder>());
    expect(tone.border!.top, outlined.border!.top);
    expect(tone.color ?? Colors.transparent, Colors.transparent);

    final bare = await drawn(tester, AppTheme.dark(), GameKeyStyle.bare);
    expect(bare.border, isNull);
  });

  testWidgets('on paper, a tone key is filled and has no outline',
      (tester) async {
    final tone = await drawn(tester, AppTheme.light(), GameKeyStyle.tone);
    expect(tone.color, AppColors.surfaceContainer);
    expect(tone.border, isNull);
  });
}

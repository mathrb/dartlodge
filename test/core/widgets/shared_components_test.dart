// The shared components of DESIGN_SYSTEM.md §7.2 and §7.4, in both themes.
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/app_dialog_widget.dart';
import 'package:dart_lodge/core/widgets/bottom_sheet_frame_widget.dart';
import 'package:dart_lodge/core/widgets/dropdown_field_widget.dart';
import 'package:dart_lodge/core/widgets/empty_state_widget.dart';
import 'package:dart_lodge/core/widgets/filter_chip_row_widget.dart';
import 'package:dart_lodge/core/widgets/labeled_field_widget.dart';
import 'package:dart_lodge/core/widgets/loading_spinner_widget.dart';
import 'package:dart_lodge/core/widgets/segmented_choice_widget.dart';
import 'package:dart_lodge/core/widgets/stats_table_widget.dart';
import 'package:dart_lodge/features/game/presentation/widgets/config_stepper_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester,
  ThemeData theme,
  Widget child, {
  double width = 412,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

/// Background of the Material that paints [label]'s button or option.
Color? _fillBehind(WidgetTester tester, String label) => tester
    .widget<Material>(
      find.ancestor(of: find.text(label), matching: find.byType(Material)).first,
    )
    .color;

Color? _textColor(WidgetTester tester, String label) {
  final element = tester.element(find.text(label));
  final text = element.widget as Text;
  return DefaultTextStyle.of(element).style.merge(text.style).color;
}

AppDialogWidget _dialog({
  String secondary = 'Cancel',
  String main = 'Erase',
  bool destructive = false,
  VoidCallback? onMain,
}) => AppDialogWidget(
  title: 'Erase all data?',
  content: 'This cannot be undone.',
  actions: [
    DialogAction(label: secondary, onPressed: () {}, autoClose: false),
    DialogAction(
      label: main,
      onPressed: onMain,
      isDestructive: destructive,
      autoClose: false,
    ),
  ],
);

void main() {
  for (final (name, theme) in [
    ('Encre', AppTheme.light()),
    ('Ardoise', AppTheme.dark()),
  ]) {
    final cs = theme.colorScheme;

    group(name, () {
      testWidgets('dialog: the secondary action keeps its own width, the main '
          'one takes the rest', (tester) async {
        await _pump(tester, theme, _dialog(onMain: () {}));
        final cancel = tester.getRect(find.byType(OutlinedButton));
        final erase = tester.getRect(find.byType(FilledButton));
        expect(cancel.top, erase.top);
        expect(cancel.right, lessThan(erase.left));
        expect(erase.width, greaterThan(cancel.width));
        expect(cancel.height, 52);
        expect(erase.height, 52);
        // 24 dp margins, 22 dp padding.
        expect(cancel.left, 46);
        expect(erase.right, 412 - 46);
        expect(_fillBehind(tester, 'Erase'), cs.primary);
      });

      testWidgets('dialog: a destructive main action takes the error colour', (
        tester,
      ) async {
        await _pump(tester, theme, _dialog(destructive: true, onMain: () {}));
        expect(_fillBehind(tester, 'Erase'), cs.error);
        expect(_textColor(tester, 'Erase'), cs.onError);
      });

      testWidgets('dialog: labels that do not fit side by side are stacked, '
          'the main one on top', (tester) async {
        await _pump(
          tester,
          theme,
          _dialog(
            secondary: 'Annuler la dernière fléchette',
            main: 'Leg suivant',
            onMain: () {},
          ),
        );
        final undo = tester.getRect(find.byType(OutlinedButton));
        final next = tester.getRect(find.byType(FilledButton));
        expect(next.bottom, lessThan(undo.top));
        expect(next.width, undo.width);
      });

      for (final scale in [1.0, 2.0]) {
        testWidgets('dialog: a title wider than the dialog wraps and stays '
            'aligned with the buttons (text x$scale)', (tester) async {
          const title = 'Impossible to delete Christopher-Alexander right now';
          await _pump(
            tester,
            theme,
            AppDialogWidget(
              title: title,
              content: 'Text',
              actions: [
                DialogAction(label: 'No', onPressed: () {}, autoClose: false),
                DialogAction(label: 'Yes', onPressed: () {}, autoClose: false),
              ],
            ),
            width: 915,
            textScale: scale,
          );
          final left = tester.getRect(find.byType(OutlinedButton)).left;
          final right = tester.getRect(find.byType(FilledButton)).right;
          expect(right - left, 400 - 2 * 22);
          expect(tester.getRect(find.text(title)).left, left);
          expect(tester.getRect(find.text('Text')).left, left);
        });
      }

      testWidgets('dialog: a null action is disabled', (tester) async {
        await _pump(tester, theme, _dialog());
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
          isFalse,
        );
      });

      testWidgets('dialog: an only, secondary action is outlined and full '
          'width', (tester) async {
        await _pump(
          tester,
          theme,
          AppDialogWidget(
            title: 'MPR',
            actions: [
              DialogAction(label: 'Done', onPressed: () {}, isSecondary: true),
            ],
          ),
        );
        expect(find.byType(FilledButton), findsNothing);
        expect(
          tester.getSize(find.byType(OutlinedButton)).width,
          412 - 2 * 46,
        );
      });

      testWidgets('dialog: fits a 320 dp phone at 2x text', (tester) async {
        await _pump(
          tester,
          theme,
          _dialog(onMain: () {}),
          width: 320,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('segmented choice: the selected option takes the text '
          'colour, not the accent', (tester) async {
        int? tapped;
        await _pump(
          tester,
          theme,
          SegmentedChoiceWidget<int>(
            values: const [1, 2, 3],
            labels: const ['One', 'Two', 'Three'],
            selected: 2,
            onSelected: (v) => tapped = v,
          ),
        );
        expect(_fillBehind(tester, 'Two'), cs.onSurface);
        expect(_textColor(tester, 'Two'), cs.surface);
        expect(_fillBehind(tester, 'One'), Colors.transparent);
        expect(_textColor(tester, 'One'), cs.onSurface);
        expect(
          tester.getSize(find.byType(SegmentedChoiceWidget<int>)).height,
          52,
        );
        await tester.tap(find.text('Three'));
        expect(tapped, 3);
      });

      testWidgets('segmented choice: says which option is selected', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(
          tester,
          theme,
          SegmentedChoiceWidget<int>(
            values: const [1, 2],
            labels: const ['One', 'Two'],
            selected: 2,
            onSelected: (_) {},
          ),
        );
        for (final (label, selected) in [('One', false), ('Two', true)]) {
          expect(
            tester.getSemantics(find.text(label)),
            isSemantics(
              label: label,
              isButton: true,
              isSelected: selected,
              hasTapAction: true,
            ),
          );
        }
        handle.dispose();
      });

      testWidgets('stepper: 52 dp keys at both ends, value in the centre', (
        tester,
      ) async {
        await _pump(
          tester,
          theme,
          SizedBox(
            width: 200,
            child: ConfigStepperWidget(
              value: 1,
              min: 1,
              max: 9,
              onDecrement: () {},
              onIncrement: () {},
            ),
          ),
        );
        final box = tester.getRect(find.byType(ConfigStepperWidget));
        final buttons = find.byType(IconButton);
        expect(box.size, const Size(200, 52));
        expect(tester.getRect(buttons.first).left, box.left);
        expect(tester.getRect(buttons.last).right, box.right);
        expect(tester.getSize(buttons.first), const Size(52, 52));
        expect(tester.getCenter(find.text('1')).dx, closeTo(box.center.dx, 1));
        expect(tester.widget<IconButton>(buttons.first).onPressed, isNull);
        expect(tester.widget<IconButton>(buttons.last).onPressed, isNotNull);
      });

      testWidgets('labelled dropdown: opens on the tone and returns the item', (
        tester,
      ) async {
        int? picked;
        await _pump(
          tester,
          theme,
          SizedBox(
            width: 200,
            child: LabeledFieldWidget(
              label: 'Rounds',
              child: DropdownFieldWidget<int?>(
                value: null,
                items: const [null, 10, 20],
                labelOf: (v) => v == null ? '∞' : '$v',
                expandSemanticLabel: 'Expand rounds',
                onChanged: (v) => picked = v,
              ),
            ),
          ),
          textScale: 2,
        );
        expect(_textColor(tester, 'Rounds'), cs.onSurfaceVariant);
        expect(
          tester.getSize(find.byType(DropdownFieldWidget<int?>)).height,
          52,
        );
        await tester.tap(find.byType(DropdownFieldWidget<int?>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('20').last);
        await tester.pumpAndSettle();
        expect(picked, 20);
        expect(tester.takeException(), isNull);
      });

      testWidgets('empty state: icon, sentence and action, scrolls when '
          'short', (tester) async {
        await _pump(
          tester,
          theme,
          SizedBox(
            height: 120,
            child: EmptyStateWidget(
              icon: Icons.history,
              title: 'No game matches these filters',
              action: OutlinedButton(
                onPressed: () {},
                child: const Text('Clear filters'),
              ),
            ),
          ),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.widget<Icon>(find.byIcon(Icons.history)).color,
          cs.onSurfaceVariant,
        );
        expect(find.text('Clear filters'), findsOneWidget);
      });

      testWidgets('sheet frame: the footer stays visible under a long body', (
        tester,
      ) async {
        await _pump(
          tester,
          theme,
          SizedBox(
            height: 300,
            child: BottomSheetFrameWidget(
              title: 'Configuration',
              footer: FilledButton(
                onPressed: () {},
                child: const Text('Apply'),
              ),
              child: const SingleChildScrollView(child: SizedBox(height: 900)),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final sheet = tester.getRect(find.byType(BottomSheetFrameWidget));
        expect(
          tester.getRect(find.byType(FilledButton)).bottom,
          sheet.bottom - 20,
        );
      });

      testWidgets('filter chips: selecting one moves none', (tester) async {
        Future<List<Rect>> rects(int selected) async {
          await _pump(
            tester,
            theme,
            FilterChipRowWidget<int>(
              items: const [1, 2],
              selected: selected,
              labelBuilder: (v) => 'Chip $v',
              onSelected: (_) {},
            ),
          );
          await tester.pumpAndSettle();
          return [
            for (final e in find.byType(FilterChip).evaluate())
              tester.getRect(find.byWidget(e.widget)),
          ];
        }

        final first = await rects(1);
        final second = await rects(2);
        for (var i = 0; i < 2; i++) {
          expect(second[i].left, closeTo(first[i].left, 2));
        }
        expect(_textColor(tester, 'Chip 2'), cs.surface);
        expect(_textColor(tester, 'Chip 1'), cs.onSurface);
      });

      testWidgets('stats table: main column in the text colour, the rest '
          'secondary', (tester) async {
        await _pump(
          tester,
          theme,
          StatsTableWidget(
            rows: [
              StatsTableHeader('Average', col2: 'Best'),
              StatsTableDataRow('PPR', '53.9', '75.2'),
            ],
          ),
        );
        expect(_textColor(tester, '53.9'), cs.onSurface);
        for (final text in ['PPR', '75.2', 'Average', 'Best']) {
          expect(_textColor(tester, text), cs.onSurfaceVariant);
        }
      });

      testWidgets('spinner: text colour on a tone track', (tester) async {
        await _pump(tester, theme, const LoadingSpinnerWidget());
        final indicator = find.byType(CircularProgressIndicator);
        expect(tester.getSize(indicator), const Size(44, 44));
        final progress = Theme.of(
          tester.element(indicator),
        ).progressIndicatorTheme;
        expect(progress.color, cs.onSurface);
        expect(progress.circularTrackColor, cs.surfaceContainer);
      });
    });
  }

  testWidgets('bottom sheet: a screen reader can close it from the handle', (
    tester,
  ) async {
    await _pump(
      tester,
      AppTheme.light(),
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => const BottomSheetFrameWidget(
              title: 'Rules',
              child: Text('Body'),
            ),
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final handle = find.descendant(
      of: find.byType(BottomSheetFrameWidget),
      matching: find.bySemanticsLabel('Dismiss'),
    );
    tester.widget<Semantics>(handle).properties.onTap!();
    await tester.pumpAndSettle();
    expect(find.text('Body'), findsNothing);
  });
}

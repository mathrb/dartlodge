import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/domain/framing/recognition_state.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/aim_status_banner_widget.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/calibration_marker_diagram_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

RecognitionState _state(RecognitionGrade grade,
        {List<MarkerRecognition>? markers}) =>
    (
      markers: markers ??
          List.filled(4, grade == RecognitionGrade.none
              ? MarkerRecognition.missing
              : MarkerRecognition.found),
      grade: grade,
      foundCount: markers?.where((m) => m == MarkerRecognition.found).length ??
          (grade == RecognitionGrade.none ? 0 : 4),
    );

Future<BoxDecoration> _pump(
  WidgetTester tester,
  RecognitionState state, {
  String message = 'Ready to score.',
  ThemeData? theme,
}) async {
  await tester.pumpWidget(MaterialApp(
    // No animated change between two themes or two grades.
    key: UniqueKey(),
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: kSupportedLocales,
    home: Scaffold(
      body: AimStatusBanner(
        recognition: state,
        message: message,
        diagramSemanticsLabel: '2 of 4 board markers recognised',
      ),
    ),
  ));
  return tester
      .widget<Container>(find.byType(Container).first)
      .decoration! as BoxDecoration;
}

void main() {
  testWidgets('the block is opaque, whatever is behind the camera',
      (tester) async {
    // The whole point of the banner: the old white-on-camera text was legible
    // or not depending on the player's wall.
    for (final grade in RecognitionGrade.values) {
      final decoration = await _pump(tester, _state(grade));
      expect(decoration.color!.a, 1.0, reason: '$grade must be opaque');
    }
  });

  for (final (name, theme) in [
    ('Encre', AppTheme.light()),
    ('Ardoise', AppTheme.dark()),
  ]) {
    testWidgets('$name: the frame carries the state, the text stays on the '
        'plain background', (tester) async {
      final cs = theme.colorScheme;
      final frames = <Color>[];
      for (final grade in RecognitionGrade.values) {
        final decoration = await _pump(tester, _state(grade), theme: theme);
        expect(decoration.color, cs.surface);
        frames.add((decoration.border! as Border).top.color);
      }
      // Neutral until the board is recognised: a board that is not framed yet
      // is not a fault.
      for (final grade in RecognitionGrade.values) {
        expect(
          frames[grade.index] == cs.outline,
          grade != RecognitionGrade.ready,
        );
      }
      // The accent says whose turn it is, never what the camera sees.
      expect(frames, isNot(contains(cs.primary)));
    });
  }

  testWidgets('it shows the message and the board diagram together',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: Scaffold(
        body: AimStatusBanner(
          recognition: _state(RecognitionGrade.partial, markers: const [
            MarkerRecognition.found,
            MarkerRecognition.weak,
            MarkerRecognition.missing,
            MarkerRecognition.found,
          ]),
          message: 'Reframe so all four markers show.',
          diagramSemanticsLabel: '2 of 4 board markers recognised',
        ),
      ),
    ));

    expect(find.text('Reframe so all four markers show.'), findsOneWidget);
    // The diagram is the live one and it is handed the per-marker states: a
    // static drawing could not say which of the four is missing.
    final diagram =
        tester.widget<CalibrationMarkerDiagram>(find.byType(CalibrationMarkerDiagram));
    expect(diagram.markers, const [
      MarkerRecognition.found,
      MarkerRecognition.weak,
      MarkerRecognition.missing,
      MarkerRecognition.found,
    ]);
    expect(find.text('2 / 4 markers'), findsOneWidget);
    expect(find.bySemanticsLabel('2 of 4 board markers recognised'),
        findsOneWidget);
  });

  testWidgets('a long message wraps instead of overflowing', (tester) async {
    await _pump(tester, _state(RecognitionGrade.partial),
        message: 'Reframe so all four markers show. '
            'Any board rotation is fine, and the camera can sit anywhere.');
    expect(tester.takeException(), isNull);
  });

  test('the theme tokens behind the grades stay distinct', () {
    expect(AppTheme.award, isNot(AppTheme.success));
  });

  testWidgets('without a message it is the board and the count (#743 coexistence)',
      (tester) async {
    // While the escalation panel carries the words, the banner keeps showing
    // the live board above it: that is exactly when the player is nudging the
    // camera and wants to watch the markers arrive one by one.
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: Scaffold(
        body: AimStatusBanner(
          recognition: _state(RecognitionGrade.partial),
          message: null,
          diagramSemanticsLabel: '2 of 4 board markers recognised',
        ),
      ),
    ));

    expect(find.byType(CalibrationMarkerDiagram), findsOneWidget);
    expect(find.text('Reframe so all four markers show.'), findsNothing);
    expect(find.textContaining('/ 4 markers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/domain/framing/recognition_state.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/aim_blocks_layout_widget.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/aim_controls_widget.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/aim_explanation_panel.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/aim_status_banner_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const missing = MarkerRecognition.missing;
  const found = MarkerRecognition.found;

  for (final (size, textScale) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 1.4),
    (const Size(360, 800), 1.0),
    (const Size(360, 800), 1.4),
    (const Size(412, 915), 1.4),
  ]) {
    testWidgets('$size at ${textScale}x, with system bars: the ways out of the '
        'explanation stay clear of the controls', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
      addTearDown(tester.view.reset);

      for (final locale in kSupportedLocales) {
        final fired = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(locale),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: kSupportedLocales,
            theme: AppTheme.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  final l10n = AppLocalizations.of(context);
                  return AimBlocksLayout(
                    banner: AimStatusBanner(
                      recognition: (
                        markers: const [found, found, missing, missing],
                        grade: RecognitionGrade.partial,
                        foundCount: 2,
                      ),
                      message: size.height < 700
                          ? null
                          : l10n.autoScorerMarkersReframe,
                      diagramSemanticsLabel: '',
                    ),
                    panel: AimExplanationPanel(
                      recordingOn: false,
                      onPlayAnyway: () => fired.add('play'),
                      onKeepAiming: () => fired.add('keep'),
                      onEnableRecording: () {},
                      onOpenCommunity: () {},
                    ),
                    controls: AimControlsWidget(
                      zoom: 1,
                      zoomMin: 1,
                      zoomMax: 5,
                      onZoomChanged: (_) {},
                      onZoomChangeEnd: (_) {},
                      capturing: false,
                      onCapture: () {},
                      onCancel: () {},
                      calibrated: false,
                      onDone: () {},
                      onContinueWithout: () {},
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$locale');
        final panel = tester.getRect(find.byType(AimExplanationPanel));
        final controls = tester.getRect(find.byType(AimControlsWidget));
        expect(
          panel.bottom,
          lessThanOrEqualTo(controls.top),
          reason: '$locale',
        );
        expect(controls.bottom, lessThanOrEqualTo(size.height - 48));

        final l10n = await AppLocalizations.delegate.load(locale);
        await tester.tap(find.text(l10n.autoScorerExplainPlayAnyway));
        await tester.tap(find.text(l10n.autoScorerExplainKeepAiming));
        expect(fired, ['play', 'keep'], reason: '$locale');
      }
    });
  }
}

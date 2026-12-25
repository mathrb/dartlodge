import 'package:dart_lodge/features/auto_scorer/presentation/widgets/camera_preview_frame_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the preview fills the frame and always carries the beta tag',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      home: Center(
        child: SizedBox(
          width: 336,
          height: 70,
          child: CameraPreviewFrame(
            child: SizedBox.expand(key: ValueKey('preview')),
          ),
        ),
      ),
    ));
    expect(tester.getSize(find.byKey(const ValueKey('preview'))),
        const Size(336, 70));
    expect(find.text('beta'), findsOneWidget);
  });
}

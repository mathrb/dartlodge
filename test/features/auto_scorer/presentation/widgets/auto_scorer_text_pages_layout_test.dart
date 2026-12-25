import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/auto_scorer_pre_send_view.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/auto_scorer_setup_tips_view.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/app_font.dart';

const _preSend = AutoScorerPreSendView(
  photoCount: 12,
  sessionCount: 2,
  sizeLabel: '34.5 MB',
);

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Locale locale = const Locale('en'),
  double scale = 1,
  Size size = const Size(360, 640),
  EdgeInsets insets = EdgeInsets.zero,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: kSupportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        padding: insets,
        viewPadding: insets,
      ),
      child: child!,
    ),
    home: page,
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFont);

  testWidgets('both pages hold on small phones in every language',
      (tester) async {
    for (final locale in kSupportedLocales) {
      for (final width in [320.0, 360.0]) {
        for (final scale in [1.0, 1.4]) {
          for (final page in [_preSend, const AutoScorerSetupTipsView()]) {
            await _pump(tester, page,
                locale: locale, scale: scale, size: Size(width, 640));
            expect(tester.takeException(), isNull,
                reason: '$locale $width x$scale ${page.runtimeType}');
          }
        }
      }
    }
  });

  testWidgets('the pre-send buttons stack when their labels do not fit',
      (tester) async {
    await _pump(tester, _preSend);
    final sideBySide = tester.getTopLeft(find.text('Not now')).dy -
        tester.getTopLeft(find.byIcon(Icons.ios_share)).dy;
    expect(sideBySide.abs(), lessThan(20));

    await _pump(tester, _preSend,
        locale: const Locale('pt'), scale: 1.4, size: const Size(320, 640));
    final l10n = lookupAppLocalizations(const Locale('pt'));
    expect(tester.getTopLeft(find.text(l10n.autoScorerPreSendNotNow)).dy,
        greaterThan(tester.getBottomLeft(find.byType(FilledButton)).dy));
  });

  testWidgets('section titles are headings of their own', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _preSend);
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(tester.getSemantics(find.text(l10n.autoScorerPreSendPhotosTitle)),
        isSemantics(label: l10n.autoScorerPreSendPhotosTitle, isHeader: true));

    await _pump(tester, const AutoScorerSetupTipsView());
    expect(tester.getSemantics(find.text(l10n.autoScorerMarkersTitle)),
        isSemantics(label: l10n.autoScorerMarkersTitle, isHeader: true));
    handle.dispose();
  });

  testWidgets('the text stays inside the side insets in landscape',
      (tester) async {
    await _pump(tester, _preSend,
        size: const Size(640, 360),
        insets: const EdgeInsets.only(left: 40, right: 48));
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(tester.getTopLeft(find.text(l10n.autoScorerPreSendContentsTitle)).dx,
        greaterThanOrEqualTo(40));
  });
}

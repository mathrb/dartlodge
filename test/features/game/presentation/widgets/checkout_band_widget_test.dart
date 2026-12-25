import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/presentation/widgets/camera_first_density.dart';
import 'package:dart_lodge/features/game/presentation/widgets/checkout_band_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester, {
  String? route,
  bool dark = false,
  bool compact = false,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Scaffold(
        body: CameraFirstDensity(
          compact: compact,
          child: Column(children: [CheckoutBandWidget(route: route)]),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

BoxDecoration _behind(WidgetTester tester, String text) => tester
    .widget<Container>(
      find.ancestor(of: find.text(text), matching: find.byType(Container)).first,
    )
    .decoration! as BoxDecoration;

void main() {
  testWidgets('the route is on yellow in the light theme, underlined in the '
      'accent in the dark one', (tester) async {
    await _pump(tester, route: 'T20 · D12');
    expect(_behind(tester, 'T20 D12').color, AppColors.checkoutHighlight);

    await _pump(tester, route: 'T20 · D12', dark: true);
    final dark = _behind(tester, 'T20 D12');
    expect(dark.color, isNull);
    expect((dark.border! as Border).bottom.color, AppColorsDark.primary);
  });

  testWidgets('without a route the label stays alone, at the same height', (
    tester,
  ) async {
    for (final compact in [false, true]) {
      await _pump(tester, route: 'T20 · T20 · DB', compact: compact);
      final full = tester.getSize(find.byType(CheckoutBandWidget)).height;
      await _pump(tester, compact: compact);
      expect(find.byType(Text), findsOneWidget);
      expect(tester.getSize(find.byType(CheckoutBandWidget)).height, full);
    }
  });

  testWidgets('the longest route fits a 360 dp screen at 1.5x text', (
    tester,
  ) async {
    await _pump(tester, route: 'T20 · T20 · D20', textScale: 1.5);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('T20 T20 D20')).right, lessThan(344));
  });
}

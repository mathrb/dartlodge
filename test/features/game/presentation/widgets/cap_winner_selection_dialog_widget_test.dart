import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/game/domain/models/game_state.dart';
import 'package:dart_lodge/features/game/presentation/widgets/cap_winner_selection_dialog_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('names two per row; the chosen one is solid and enables the '
      'button', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => CapWinnerSelectionDialogWidget(
                competitors: [
                  for (final name in ['Ann', 'Bob', 'Maximilian-Alexander'])
                    CompetitorState(
                      competitorId: name,
                      name: name,
                      score: 0,
                      playerIds: const [],
                      startingScore: 501,
                    ),
                ],
                onSelect: (id) => picked = id,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    Rect button(String name) =>
        tester.getRect(find.widgetWithText(OutlinedButton, name));
    expect(button('Ann').top, button('Bob').top);
    expect(button('Ann').width, button('Bob').width);
    expect(button('Maximilian-Alexander').top, greaterThan(button('Ann').top));
    expect(button('Maximilian-Alexander').width, button('Ann').width);

    await tester.tap(find.text('Set winner'));
    expect(picked, isNull, reason: 'nobody is chosen yet');

    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();
    final style = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Bob'))
        .style!;
    expect(style.backgroundColor!.resolve({}), AppColors.onSurface);
    expect(
      tester.getSemantics(find.widgetWithText(OutlinedButton, 'Bob')),
      isSemantics(label: 'Bob', isButton: true, isSelected: true),
    );
    await tester.tap(find.text('Set winner'));
    expect(picked, 'Bob');
  });
}

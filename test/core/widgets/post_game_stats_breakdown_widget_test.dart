import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/post_game_stats_breakdown_widget.dart';
import 'package:dart_lodge/core/widgets/segmented_choice_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// One column per player while the columns fit; otherwise the first two stats
// with one line per player, and the others for one player at a time.
void main() {
  const names = ['Luke', 'Fallon', 'Charlotte', 'Dimitri', 'Nora', 'Hugo'];

  Future<void> pump(
    WidgetTester tester, {
    required int players,
    int? winner,
    double width = 380,
    double textScale = 1,
    int stats = 4,
    List<String> playerNames = names,
  }) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: PostGameStatsBreakdown(
                columns: [
                  for (var i = 0; i < players; i++)
                    PostGameBreakdownColumn(
                      name: playerNames[i],
                      emphasize: i == winner,
                    ),
                ],
                rows: [
                  // Player 2, stat 3 reads "23".
                  for (var s = 0; s < stats; s++)
                    PostGameBreakdownRow(
                      category: 'Stat $s',
                      values: [for (var i = 0; i < players; i++) '${i + 1}$s'],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  testWidgets('three players on a phone: one column each, figures aligned '
      'on the right', (tester) async {
    await pump(tester, players: 3, winner: 0);

    expect(find.byType(Table), findsOneWidget);
    expect(tester.getSize(find.byType(Table)).width, 380);
    for (final (i, name) in names.take(3).indexed) {
      final right = tester.getTopRight(find.text(name)).dx;
      for (var s = 0; s < 4; s++) {
        expect(tester.getTopRight(find.text('${i + 1}$s')).dx, right);
      }
    }
  });

  testWidgets('the winner stands out by weight and colour', (tester) async {
    await pump(tester, players: 2, winner: 1);

    expect(colorOf(tester, 'Fallon'), AppColors.onSurface);
    expect(colorOf(tester, '20'), AppColors.onSurface);
    expect(colorOf(tester, 'Luke'), AppColors.onSurfaceVariant);
    expect(colorOf(tester, '10'), AppColors.onSurfaceVariant);
    expect(
      tester.widget<Text>(find.text('Fallon')).style?.fontWeight,
      FontWeight.w700,
    );
  });

  testWidgets('without a winner nobody steps back', (tester) async {
    await pump(tester, players: 2);

    expect(colorOf(tester, '10'), AppColors.onSurface);
    expect(colorOf(tester, '20'), AppColors.onSurface);
  });

  testWidgets('six players on a phone: every player on a line, then one '
      'player at a time', (tester) async {
    await pump(tester, players: 6, winner: 1, width: 328);

    // The first two stats are visible for everybody.
    for (var i = 1; i <= 6; i++) {
      expect(find.text('${i}0'), findsOneWidget);
      expect(find.text('${i}1'), findsOneWidget);
    }
    expect(
      tester.getTopLeft(find.text('60')).dy,
      greaterThan(tester.getTopLeft(find.text('50')).dy),
    );
    // The others are the winner's until another player is picked.
    expect(find.text('22'), findsOneWidget);
    expect(find.text('23'), findsOneWidget);
    expect(find.text('62'), findsNothing);

    await tester.tap(find.text('Hugo').last);
    await tester.pumpAndSettle();

    expect(find.text('62'), findsOneWidget);
    expect(find.text('63'), findsOneWidget);
    expect(find.text('22'), findsNothing);
  });

  testWidgets('the selected player falls back to the first when the winner '
      'is unknown', (tester) async {
    await pump(tester, players: 6, width: 328);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('no player selector when the lines hold every stat', (
    tester,
  ) async {
    await pump(tester, players: 6, stats: 2, width: 328);
    expect(find.text('Luke'), findsOneWidget);
  });

  testWidgets('six players on a wide window keep one column each', (
    tester,
  ) async {
    await pump(tester, players: 6, width: 800);
    expect(find.text('Luke'), findsOneWidget);
    expect(find.text('63'), findsOneWidget);
  });

  testWidgets('a selector that cannot hold the names uses chips', (
    tester,
  ) async {
    await pump(tester, players: 6, width: 328);
    expect(find.byType(ChoiceChip), findsNWidgets(6));
    expect(find.byType(SegmentedChoiceWidget<int>), findsNothing);
  });

  testWidgets('large text on a small phone: nothing overflows', (
    tester,
  ) async {
    for (final scale in [1.4, 2.0, 3.0]) {
      await pump(tester, players: 6, width: 328, textScale: scale);
    }
  });
}

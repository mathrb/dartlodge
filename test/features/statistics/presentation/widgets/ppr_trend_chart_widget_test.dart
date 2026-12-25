import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

import 'package:dart_lodge/features/statistics/domain/entities/player_leg_snapshot.dart';
import 'package:dart_lodge/features/statistics/presentation/providers/player_stats_page_provider.dart';
import 'package:dart_lodge/features/statistics/presentation/widgets/ppr_trend_chart_widget.dart';

PlayerLegSnapshot _snap({
  required int legIndex,
  required double ppr,
  int? checkoutScore,
}) =>
    PlayerLegSnapshot(
      gameId: 'g$legIndex',
      legIndex: legIndex,
      gameDate: DateTime(2026, 1, legIndex),
      ppr: ppr,
      checkoutScore: checkoutScore,
    );

Widget _wrap(List<PlayerLegSnapshot> history) => ProviderScope(
      overrides: [
        playerLegHistoryProvider('p1').overrideWith((_) async => history),
      ],
      child: const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: kSupportedLocales,
        home: Scaffold(body: PprTrendChartWidget(playerId: 'p1')),
      ),
    );

void main() {
  testWidgets('draws the PPR alone, between three round values',
      (tester) async {
    await tester.pumpWidget(_wrap([
      _snap(legIndex: 1, ppr: 60.5, checkoutScore: 121),
      _snap(legIndex: 2, ppr: 75.0, checkoutScore: 80),
      _snap(legIndex: 3, ppr: 90.0, checkoutScore: 32),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('PPR per leg'), findsOneWidget);
    for (final text in ['60', '80', '100', 'Leg 1', 'Leg 3']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect((data.minY, data.maxY), (60, 100));
    expect(data.lineBarsData.single.spots.map((s) => s.y), [60.5, 75, 90]);
  });

  testWidgets('a screen reader gets the last value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_wrap([
      _snap(legIndex: 1, ppr: 60),
      _snap(legIndex: 2, ppr: 71.6),
    ]));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('PPR per leg, Leg 2: 71.6'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('one line when there is not enough data',
      (tester) async {
    await tester.pumpWidget(_wrap([
      _snap(legIndex: 1, ppr: 60.0, checkoutScore: 100),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('Need ≥2 games for a trend'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
    expect(find.text('Leg 1'), findsNothing);
  });

  testWidgets('the PPR line is drawn straight so it cannot overshoot its legs',
      (tester) async {
    await tester.pumpWidget(_wrap([
      _snap(legIndex: 1, ppr: 60),
      _snap(legIndex: 2, ppr: 50),
      _snap(legIndex: 3, ppr: 100),
    ]));
    await tester.pumpAndSettle();

    final ppr =
        tester.widget<LineChart>(find.byType(LineChart)).data.lineBarsData[0];
    expect(ppr.isCurved, isFalse);
  });
}

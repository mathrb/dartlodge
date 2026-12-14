import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

import 'package:dart_lodge/features/statistics/domain/entities/player_leg_snapshot.dart';
import 'package:dart_lodge/features/statistics/presentation/providers/player_stats_page_provider.dart';
import 'package:dart_lodge/features/statistics/presentation/widgets/mpt_trend_chart_widget.dart';

PlayerLegSnapshot _leg(int index, double? mpt) => PlayerLegSnapshot(
  gameId: 'g$index',
  legIndex: index,
  gameDate: DateTime(2026, 1, index),
  ppr: 0,
  mpt: mpt,
);

Widget _wrap(List<PlayerLegSnapshot> history) => ProviderScope(
  overrides: [
    cricketLegHistoryProvider('p1').overrideWith((_) async => history),
  ],
  child: const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: kSupportedLocales,
    home: Scaffold(body: MptTrendChartWidget(playerId: 'p1')),
  ),
);

void main() {
  testWidgets('the MPT curve is guarded against overshooting its legs', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap([_leg(1, 2.4), _leg(2, 2.0), _leg(3, 4.0)]));
    await tester.pumpAndSettle();

    final bar = tester
        .widget<LineChart>(find.byType(LineChart))
        .data
        .lineBarsData
        .single;
    expect(bar.spots.map((s) => s.y), [2.4, 2.0, 4.0]);
    expect(bar.isCurved, isTrue);
    expect(bar.preventCurveOverShooting, isTrue);
  });
}

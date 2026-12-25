// The post-game and stats surfaces draw their accent TEXT (the hero's main
// figure, the impact-heatmap title) through `AppTheme.accentForeground`, which must stay readable in both
// themes (WCAG 1.4.3, 4.5:1).
// The breakdown's winner column and the stats table's BEST column stay out of
// the accent.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/widgets/post_game_hero_card_widget.dart';
import 'package:dart_lodge/core/widgets/post_game_stats_breakdown_widget.dart';
import 'package:dart_lodge/core/widgets/stats_table_widget.dart';
import 'package:dart_lodge/features/statistics/domain/entities/dart_position.dart';
import 'package:dart_lodge/features/statistics/domain/entities/player_leg_snapshot.dart';
import 'package:dart_lodge/features/statistics/domain/entities/player_stats.dart';
import 'package:dart_lodge/features/statistics/presentation/pages/player_stats_page.dart';
import 'package:dart_lodge/features/statistics/presentation/providers/dart_heatmap_provider.dart';
import 'package:dart_lodge/features/statistics/presentation/providers/player_stats_page_provider.dart'
    show
        filteredPlayerStatsProvider,
        playerLegHistoryProvider,
        playerX01StartingScoresProvider;
import 'package:dart_lodge/features/statistics/presentation/widgets/stats_heatmap_section_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

Widget _wrap(Widget child, {required bool dark}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

/// WCAG 2.x contrast ratio of [fg] composited over the opaque [bg].
double _contrast(Color fg, Color bg) {
  final over = Color.alphaBlend(fg, bg);
  final a = over.computeLuminance();
  final b = bg.computeLuminance();
  final hi = a > b ? a : b;
  final lo = a > b ? b : a;
  return (hi + 0.05) / (lo + 0.05);
}

// The light surfaces these foregrounds sit on.
const _lightSurfaces = [
  AppColors.surface,
  AppColors.surfaceContainerLow,
  AppColors.surfaceContainer,
  AppColors.surfaceContainerHighest,
];

Color? _textColor(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

void _expectReadable(Color? fg) {
  expect(fg, isNotNull);
  for (final bg in _lightSurfaces) {
    expect(
      _contrast(fg!, bg),
      greaterThanOrEqualTo(4.5),
      reason: 'contrast of $fg on $bg',
    );
  }
}

const _hero = PostGameHeroCard(
  headline: 'Alexandra',
  badge: 'Winner',
  stats: [
    PostGameHeroStat(label: 'Avg PPR', value: '150.5'),
    PostGameHeroStat(label: 'Darts', value: '6'),
  ],
);

const _breakdown = PostGameStatsBreakdown(
  columns: [
    PostGameBreakdownColumn(
      name: 'Alexandra',
      emphasize: true,
    ),
    PostGameBreakdownColumn(name: 'Bob', subtitle: '#2'),
  ],
  rows: [
    PostGameBreakdownRow(
      category: 'Avg PPR',
      values: ['150.5', '40.0'],
    ),
  ],
);

final _table = StatsTableWidget(
  rows: [
    StatsTableHeader('AVERAGE', col2: 'BEST'),
    StatsTableDataRow('PPR', '53.9', '75.2'),
  ],
);

void main() {
  group('AppTheme.accentForeground', () {
    testWidgets('is the accent of each theme, on boards too', (tester) async {
      for (final dark in [false, true]) {
        late Color accent;
        late Color board;
        await tester.pumpWidget(
          _wrap(
            Builder(
              builder: (context) {
                accent = AppTheme.accentForeground(context);
                board = AppTheme.boardAccent(context);
                return const SizedBox();
              },
            ),
            dark: dark,
          ),
        );
        // Let the light → dark theme animation finish.
        await tester.pumpAndSettle();
        expect(accent, dark ? AppColorsDark.primary : AppColors.primary);
        expect(board, accent);
      }
    });
  });

  group('post-game hero card', () {
    testWidgets('light: the main figure is readable; the badge keeps '
        'the accent fill', (tester) async {
      await tester.pumpWidget(_wrap(_hero, dark: false));

      expect(_textColor(tester, '150.5'), AppColors.primary);
      _expectReadable(_textColor(tester, '150.5'));
      final pill = tester.widget<Container>(
        find
            .ancestor(of: find.text('Winner'), matching: find.byType(Container))
            .first,
      );
      expect((pill.decoration! as BoxDecoration).color, AppColors.primary);
    });

    testWidgets('dark: the main figure keeps the accent', (tester) async {
      await tester.pumpWidget(_wrap(_hero, dark: true));
      expect(_textColor(tester, '150.5'), AppColorsDark.primary);
      expect(_textColor(tester, '6'), AppColorsDark.onSurface);
    });

    testWidgets('muted: no accent on the badge or on the figure', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const PostGameHeroCard(
            headline: 'No winner',
            badge: 'Tie',
            muted: true,
            stats: [PostGameHeroStat(label: 'Score', value: '412')],
          ),
          dark: false,
        ),
      );
      expect(_textColor(tester, '412'), AppColors.onSurface);
      expect(_textColor(tester, 'Tie'), AppColors.onSurface);
      final pill = tester.widget<Container>(
        find
            .ancestor(of: find.text('Tie'), matching: find.byType(Container))
            .first,
      );
      expect(
        (pill.decoration! as BoxDecoration).color,
        AppColors.surfaceContainer,
      );
    });
  });

  group('post-game stats breakdown', () {
    testWidgets('the winner column takes the text colour, not the accent', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        await tester.pumpWidget(_wrap(_breakdown, dark: dark));
        // Let the light → dark theme animation finish.
        await tester.pumpAndSettle();
        final text = dark ? AppColorsDark.onSurface : AppColors.onSurface;
        final secondary = dark
            ? AppColorsDark.onSurfaceVariant
            : AppColors.onSurfaceVariant;
        expect(_textColor(tester, 'Alexandra'), text);
        expect(_textColor(tester, '150.5'), text);
        expect(_textColor(tester, 'Bob'), secondary);
        expect(_textColor(tester, '40.0'), secondary);
      }
    });
  });

  group('stats table BEST column', () {
    testWidgets('light: onSurfaceVariant, readable on the page surface', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(_table, dark: false));
      final fg = _textColor(tester, '75.2');
      expect(fg, AppColors.onSurfaceVariant);
      // The stats tables sit directly on the page `surface`.
      expect(_contrast(fg!, AppColors.surface), greaterThanOrEqualTo(4.5));
    });

    testWidgets('dark: onSurfaceVariant too', (tester) async {
      await tester.pumpWidget(_wrap(_table, dark: true));
      expect(_textColor(tester, '75.2'), AppColorsDark.onSurfaceVariant);
    });
  });

  group('stats heatmap title', () {
    Widget host({required bool dark}) => ProviderScope(
      overrides: [
        dartHeatmapProvider.overrideWith(
          (ref, filter) => const [
            DartPosition(x: 0.1, y: -0.2, segment: 'T20'),
          ],
        ),
      ],
      child: _wrap(
        const StatsHeatmapSectionWidget(playerId: 'p1', gameType: GameType.x01),
        dark: dark,
      ),
    );

    testWidgets('light → primary; dark → its accent', (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final title = l10n.statsHeatmapTitle.toUpperCase();

      await tester.pumpWidget(host(dark: false));
      await tester.pumpAndSettle();
      expect(_textColor(tester, title), AppColors.primary);

      await tester.pumpWidget(host(dark: true));
      await tester.pumpAndSettle();
      expect(_textColor(tester, title), AppColorsDark.primary);
    });
  });

  group('player stats tab bar', () {
    Widget host({required bool dark}) => ProviderScope(
      overrides: [
        playerProvider('p1').overrideWith((ref) async => null),
        // Keep the X01 tab body loading or empty: only the TabBar is
        // under test.
        filteredPlayerStatsProvider(
          'p1',
        ).overrideWith((ref) => Completer<PlayerStats>().future),
        playerX01StartingScoresProvider(
          'p1',
        ).overrideWith((ref) async => const <int>[]),
        playerLegHistoryProvider(
          'p1',
        ).overrideWith((ref) async => const <PlayerLegSnapshot>[]),
        dartHeatmapProvider.overrideWith(
          (ref, filter) => const <DartPosition>[],
        ),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const PlayerStatsPage(playerId: 'p1'),
      ),
    );

    testWidgets('label and bar take the text colour, not the accent', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        await tester.pumpWidget(host(dark: dark));
        // One frame to start the theme animation, one past its end.
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final tabs = Theme.of(tester.element(find.byType(TabBar))).tabBarTheme;
        final text = dark ? AppColorsDark.onSurface : AppColors.onSurface;
        expect(tabs.labelColor, text);
        expect(tabs.indicatorColor, text);
        // The page must not override the theme.
        final bar = tester.widget<TabBar>(find.byType(TabBar));
        expect(bar.labelColor, isNull);
        expect(bar.indicatorColor, isNull);
      }
    });
  });
}

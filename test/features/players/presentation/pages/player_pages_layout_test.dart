import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/providers/players_providers.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/features/players/domain/entities/player.dart';
import 'package:dart_lodge/features/players/presentation/pages/create_player_page.dart';
import 'package:dart_lodge/features/players/presentation/pages/player_list_page.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';

class _TwentyPlayers extends AllPlayers {
  @override
  Stream<List<Player>> build() => Stream.value([
    for (var i = 0; i < 20; i++)
      Player(
        playerId: 'p$i',
        name: 'Player $i',
        createdAt: DateTime(2026),
        lastActive: DateTime(2026),
      ),
  ]);
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    required Size size,
    FakeViewPadding padding = FakeViewPadding.zero,
    FakeViewPadding viewInsets = FakeViewPadding.zero,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = padding
      ..viewPadding = padding
      ..viewInsets = viewInsets;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allPlayersProvider.overrideWith(_TwentyPlayers.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: kSupportedLocales,
          home: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the last player row stays above the navigation bar', (
    tester,
  ) async {
    await pump(
      tester,
      const PlayerListPage(),
      size: const Size(360, 640),
      padding: const FakeViewPadding(bottom: 48),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final menu = tester.getRect(find.byType(PopupMenuButton<String>).last);
    expect(menu.bottom, lessThanOrEqualTo(640 - 48));
  });

  testWidgets('player rows stay clear of the side insets', (tester) async {
    await pump(
      tester,
      const PlayerListPage(),
      size: const Size(800, 360),
      padding: const FakeViewPadding(left: 32, right: 48),
    );
    final menu = tester.getRect(find.byType(PopupMenuButton<String>).first);
    expect(menu.right, lessThanOrEqualTo(800 - 48));
    expect(tester.getRect(find.text('Player 0')).left, greaterThan(32));
  });

  testWidgets('the name field stays visible in landscape with the keyboard', (
    tester,
  ) async {
    await pump(
      tester,
      const CreatePlayerPage(),
      size: const Size(740, 360),
      padding: const FakeViewPadding(top: 24),
      viewInsets: const FakeViewPadding(bottom: 215),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    // The button is still there, below the field.
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
  });
}

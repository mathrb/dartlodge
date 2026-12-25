import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/post_game_hero_card_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_font.dart';

void main() {
  setUpAll(loadAppFont);

  testWidgets('figures that move below the header share a row at 360 dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: PostGameHeroCard(
              headline: 'Mathias',
              subline: 'Catch 40',
              stats: [
                PostGameHeroStat(label: 'Score', value: '87 / 120'),
                PostGameHeroStat(label: 'Targets', value: '30 / 40'),
              ],
            ),
          ),
        ),
      ),
    );

    final score = tester.getRect(find.text('87 / 120'));
    final targets = tester.getRect(find.text('30 / 40'));
    expect(score.top, greaterThan(tester.getRect(find.text('Catch 40')).bottom));
    expect(targets.top, score.top);
    expect(targets.left, greaterThan(score.right));
  });
}

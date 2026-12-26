// Pins the colour roles and contrasts of DESIGN_SYSTEM.md §2.
import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/chalk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

void main() {
  for (final (name, theme, success, cameraArea) in [
    ('Encre', AppTheme.light(), AppColors.success, AppColors.cameraArea),
    (
      'Ardoise',
      AppTheme.dark(),
      AppColorsDark.success,
      AppColorsDark.cameraArea,
    ),
  ]) {
    final cs = theme.colorScheme;

    group(name, () {
      test('text reaches 4.5:1 on the background and on the tone', () {
        for (final bg in [cs.surface, cs.surfaceContainer]) {
          for (final fg in [
            cs.onSurface,
            cs.onSurfaceVariant,
            cs.primary,
            cs.error,
            success,
          ]) {
            expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5));
          }
        }
      });

      test('text reaches 4.5:1 on every fill', () {
        for (final (fg, bg) in [
          (cs.onPrimary, cs.primary),
          (cs.onPrimaryContainer, cs.primaryContainer),
          (cs.onPrimaryFixed, cs.primaryFixed),
          (cs.onSecondary, cs.secondary),
          (cs.onSecondaryContainer, cs.secondaryContainer),
          (cs.onTertiary, cs.tertiary),
          (cs.onTertiaryContainer, cs.tertiaryContainer),
          (cs.onError, cs.error),
          (cs.onErrorContainer, cs.errorContainer),
          (cs.onInverseSurface, cs.inverseSurface),
          // Badge of a muted end-of-game card.
          (cs.surface, cs.onSurfaceVariant),
        ]) {
          expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5));
        }
      });

      testWidgets('menu items read the body style, not the button one', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Material(
              child: PopupMenuButton<int>(
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 1, child: Text('Edit')),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.byType(PopupMenuButton<int>));
        await tester.pumpAndSettle();
        final style = DefaultTextStyle.of(tester.element(find.text('Edit')))
            .style;
        expect(style.fontSize, theme.textTheme.bodyLarge!.fontSize);
        expect(style.color, cs.onSurface);
      });

      test('outlines and state marks reach 3:1', () {
        expect(_contrast(cs.outline, cs.surface), greaterThanOrEqualTo(3));
        expect(
          _contrast(cs.onSurfaceVariant, cameraArea),
          greaterThanOrEqualTo(3),
        );
        expect(_contrast(success, cameraArea), greaterThanOrEqualTo(3));
      });

      test('there are two surface levels, and no third one', () {
        expect({
          cs.surfaceContainerLowest,
          cs.surfaceContainerLow,
          cs.surfaceContainer,
          cs.surfaceContainerHigh,
          cs.surfaceContainerHighest,
        }, hasLength(1));
        expect(cs.surfaceBright, cs.surface);
        expect(cs.surfaceDim, cs.surface);
        expect(theme.scaffoldBackgroundColor, cs.surface);
      });

      test('every text role uses the app font, at 14 or more', () {
        final tt = theme.textTheme;
        for (final style in [
          tt.displayLarge,
          tt.displayMedium,
          tt.displaySmall,
          tt.headlineLarge,
          tt.headlineMedium,
          tt.headlineSmall,
          tt.titleLarge,
          tt.titleMedium,
          tt.titleSmall,
          tt.bodyLarge,
          tt.bodyMedium,
          tt.bodySmall,
          tt.labelLarge,
          tt.labelMedium,
          tt.labelSmall,
        ]) {
          expect(style!.fontFamily, AppTextStyles.fontFamily);
          expect(style.fontSize, greaterThanOrEqualTo(14));
        }
      });

      testWidgets('a borderless field stays borderless', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Material(
              child: Column(
                children: [
                  TextField(
                    decoration: InputDecoration(border: InputBorder.none),
                  ),
                  TextField(),
                ],
              ),
            ),
          ),
        );
        InputBorder? borderOf(int i) => tester
            .widgetList<InputDecorator>(find.byType(InputDecorator))
            .elementAt(i)
            .decoration
            .border;
        expect(borderOf(0), InputBorder.none);
        expect(borderOf(1), isA<WidgetStateInputBorder>());
      });
    });
  }

  // DESIGN_SYSTEM.md §2.5: a block is a chalk frame on slate, a tone on paper.
  test('a block has a frame or a fill, never both', () {
    final dark = AppTheme.dark();
    expect(AppTheme.blockDecoration(dark.colorScheme).color, isNull);
    expect(AppTheme.blockDecoration(dark.colorScheme).border,
        isA<ChalkBorder>());
    expect(AppTheme.blockColor(dark.colorScheme), Colors.transparent);
    expect(dark.chipTheme.shape, isA<ChalkOutlinedBorder>());

    final light = AppTheme.light();
    expect(AppTheme.blockDecoration(light.colorScheme).color,
        light.colorScheme.surfaceContainer);
    expect(AppTheme.blockDecoration(light.colorScheme).border, isNull);
    expect(AppTheme.blockShape(light.colorScheme).side, BorderSide.none);
    expect(light.chipTheme.side, BorderSide.none);
  });
}

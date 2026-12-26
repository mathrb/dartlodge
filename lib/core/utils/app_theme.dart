import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';
import 'chalk.dart';

/// App theme factories (DESIGN_SYSTEM.md §6, §14).
/// Build exact-token ColorSchemes — never use ColorScheme.fromSeed.
abstract final class AppTheme {
  // Shape tokens (DESIGN_SYSTEM.md §6). No other value.
  static const double radiusSmall = 4; // keys, badges, small tags
  static const double radiusMedium = 6; // buttons, cards, fields, chips
  static const double radiusLarge = 10; // dialog, menu
  static const double radiusXLarge = 12; // bottom sheet, top corners only
  static const double radiusFull = 9999; // switch, slider thumb, sheet handle

  // Outline widths (DESIGN_SYSTEM.md §2.5).
  static const double outlineWidth = 1.5; // structural
  static const double outlineWidthStrong = 2; // active player, focus
  static const double dividerWidth = 1;

  // Opacity tokens — use with .withValues(alpha: AppTheme.opacityXxx).
  // Opacity is not a way to make a new colour (DESIGN_SYSTEM.md §5).

  /// Ripple of every tappable surface, in the text colour (§10.1).
  static const double opacityRipple = 0.08;

  /// Text and icons of a disabled control (§10.3).
  static const double opacityDisabled = 0.38;

  /// Grid lines of the trend chart (§7.3).
  static const double opacityChartGrid = 0.45;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark()  => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final cs = brightness == Brightness.dark ? _darkScheme() : _lightScheme();
    final tt = _textTheme();
    final ripple = cs.onSurface.withValues(alpha: opacityRipple);
    final disabled = cs.onSurface.withValues(alpha: opacityDisabled);
    final outline = AppTheme.outline(cs);
    const controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(radiusMedium)),
    );
    final outlinedShape = outlinedShapeOf(cs, side: BorderSide.none);
    final floatingShape = outlinedShapeOf(cs, radius: radiusLarge);

    // Selected option: solid text colour, never the accent (§1, P4).
    final selectedFill = WidgetStateProperty.resolveWith<Color?>(
      (states) => !states.contains(WidgetState.selected)
          ? null
          : states.contains(WidgetState.disabled)
          ? disabled
          : cs.onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: cs,
      fontFamily: AppTextStyles.fontFamily,
      textTheme: tt,
      scaffoldBackgroundColor: cs.surface,
      canvasColor: cs.surface,
      splashFactory: InkRipple.splashFactory,
      splashColor: ripple,
      highlightColor: ripple,
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        // The title follows the back arrow, as in AppHeader.
        titleSpacing: 0,
        titleTextStyle: tt.headlineMedium?.copyWith(color: cs.onSurface),
      ),
      cardTheme: CardThemeData(
        color: blockColor(cs),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: blockShape(cs),
      ),
      dividerTheme: DividerThemeData(
        color: cs.outline,
        thickness: dividerWidth,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(tt.labelLarge),
          shape: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? blockShape(cs, color: cs.outlineVariant)
                : controlShape,
          ),
          minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? blockColor(cs)
                : cs.primary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? cs.onSurfaceVariant
                : cs.onPrimary,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(tt.labelLarge),
          shape: const WidgetStatePropertyAll(controlShape),
          minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(tt.labelMedium),
          shape: WidgetStatePropertyAll(outlinedShape),
          side: WidgetStatePropertyAll(outline),
          minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? disabled
                : cs.onSurface,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(tt.labelMedium),
          shape: const WidgetStatePropertyAll(controlShape),
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? disabled
                : cs.onSurface,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(tt.labelMedium),
          shape: const WidgetStatePropertyAll(controlShape),
          side: WidgetStatePropertyAll(outline),
          backgroundColor: selectedFill,
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? cs.surface
                : states.contains(WidgetState.disabled)
                ? disabled
                : cs.onSurface,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? cs.onSurface
              : blockColor(cs),
        ),
        checkmarkColor: cs.surface,
        labelStyle: tt.labelMedium?.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? cs.surface
                : cs.onSurface,
          ),
        ),
        side: blockShape(cs).side,
        shape: blockShape(cs),
        elevation: 0,
        pressElevation: 0,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        labelStyle: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
        // A single state-aware border, so that a field asking for
        // `InputBorder.none` still gets none.
        border: WidgetStateInputBorder.resolveWith((states) {
          final focused = states.contains(WidgetState.focused);
          final color = states.contains(WidgetState.error)
              ? cs.error
              : states.contains(WidgetState.disabled)
              ? disabled
              : focused
              ? cs.onSurface
              : cs.outline;
          final side = BorderSide(
            color: color,
            width: focused ? outlineWidthStrong : outlineWidth,
          );
          return brightness == Brightness.dark
              ? ChalkInputBorder(borderSide: side)
              : OutlineInputBorder(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(radiusMedium),
                  ),
                  borderSide: side,
                );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: floatingShape,
        barrierColor: cs.scrim,
        titleTextStyle: tt.headlineMedium?.copyWith(color: cs.onSurface),
        contentTextStyle: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surface,
        modalBackgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        modalBarrierColor: cs.scrim,
        dragHandleColor: cs.outlineVariant,
        dragHandleSize: const Size(48, 5),
        shape: brightness == Brightness.dark
            ? ChalkOutlinedBorder(side: outline, topOnly: true)
            : RoundedRectangleBorder(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(radiusXLarge),
                ),
                side: outline,
              ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: floatingShape,
        // Material 3 menus read `labelTextStyle` only, not `textStyle`.
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => tt.bodyLarge?.copyWith(
            color: states.contains(WidgetState.disabled)
                ? disabled
                : cs.onSurface,
          ),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(cs.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(floatingShape),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: cs.onSurface,
        contentTextStyle: tt.bodyLarge?.copyWith(color: cs.surface),
        actionTextColor: cs.surface,
        closeIconColor: cs.surface,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: controlShape,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? cs.surface
              : states.contains(WidgetState.disabled)
              ? disabled
              : cs.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => !states.contains(WidgetState.selected)
              ? Colors.transparent
              : states.contains(WidgetState.disabled)
              ? disabled
              : cs.onSurface,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : cs.outlineVariant,
        ),
        trackOutlineWidth: const WidgetStatePropertyAll(outlineWidth),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: cs.onSurface,
        thumbColor: cs.onSurface,
        tickMarkShape: SliderTickMarkShape.noTickMark,
        inactiveTrackColor: cs.outlineVariant,
        overlayColor: ripple,
        valueIndicatorColor: cs.onSurface,
        valueIndicatorTextStyle: tt.labelMedium?.copyWith(color: cs.surface),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: selectedFill,
        checkColor: WidgetStatePropertyAll(cs.surface),
        side: BorderSide(color: cs.onSurfaceVariant, width: outlineWidth),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? disabled
              : states.contains(WidgetState.selected)
              ? cs.onSurface
              : cs.onSurfaceVariant,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: cs.onSurface,
        unselectedLabelColor: cs.onSurfaceVariant,
        indicatorColor: cs.onSurface,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: cs.outlineVariant,
        labelStyle: tt.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle: tt.labelMedium,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: cs.onSurface,
        linearTrackColor: cs.surfaceContainer,
        circularTrackColor: cs.surfaceContainer,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: cs.onSurface,
          borderRadius: const BorderRadius.all(Radius.circular(radiusSmall)),
        ),
        textStyle: tt.bodySmall?.copyWith(color: cs.surface),
      ),
    );
  }

  static ColorScheme _lightScheme() => const ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,
    primaryFixed: AppColors.primaryFixed,
    primaryFixedDim: AppColors.primaryFixedDim,
    onPrimaryFixed: AppColors.onPrimaryFixed,
    secondary: AppColors.secondary,
    onSecondary: AppColors.onSecondary,
    secondaryContainer: AppColors.secondaryContainer,
    onSecondaryContainer: AppColors.onSecondaryContainer,
    onPrimaryFixedVariant: AppColors.onPrimary,
    tertiary: AppColors.secondary,
    onTertiary: AppColors.onSecondary,
    tertiaryContainer: AppColors.secondaryContainer,
    onTertiaryContainer: AppColors.onSecondaryContainer,
    error: AppColors.error,
    onError: AppColors.onError,
    errorContainer: AppColors.errorContainer,
    onErrorContainer: AppColors.onErrorContainer,
    surface: AppColors.surface,
    onSurface: AppColors.onSurface,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    surfaceContainerLowest: AppColors.surfaceContainerLowest,
    surfaceContainerLow: AppColors.surfaceContainerLow,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerHigh: AppColors.surfaceContainerHigh,
    surfaceContainerHighest: AppColors.surfaceContainerHighest,
    surfaceBright: AppColors.surface,
    surfaceDim: AppColors.surface,
    surfaceTint: Colors.transparent,
    inverseSurface: AppColors.onSurface,
    onInverseSurface: AppColors.surface,
    inversePrimary: AppColors.surface,
    outline: AppColors.outline,
    outlineVariant: AppColors.outlineVariant,
    scrim: AppColors.scrim,
    shadow: Colors.transparent,
  );

  static ColorScheme _darkScheme() => const ColorScheme(
    brightness: Brightness.dark,
    primary: AppColorsDark.primary,
    onPrimary: AppColorsDark.onPrimary,
    primaryContainer: AppColorsDark.primaryContainer,
    onPrimaryContainer: AppColorsDark.onPrimaryContainer,
    primaryFixed: AppColorsDark.primaryFixed,
    primaryFixedDim: AppColorsDark.primaryFixedDim,
    onPrimaryFixed: AppColorsDark.onPrimaryFixed,
    secondary: AppColorsDark.secondary,
    onSecondary: AppColorsDark.onSecondary,
    secondaryContainer: AppColorsDark.secondaryContainer,
    onSecondaryContainer: AppColorsDark.onSecondaryContainer,
    onPrimaryFixedVariant: AppColorsDark.onPrimary,
    tertiary: AppColorsDark.secondary,
    onTertiary: AppColorsDark.onSecondary,
    tertiaryContainer: AppColorsDark.secondaryContainer,
    onTertiaryContainer: AppColorsDark.onSecondaryContainer,
    error: AppColorsDark.error,
    onError: AppColorsDark.onError,
    errorContainer: AppColorsDark.errorContainer,
    onErrorContainer: AppColorsDark.onErrorContainer,
    surface: AppColorsDark.surface,
    onSurface: AppColorsDark.onSurface,
    onSurfaceVariant: AppColorsDark.onSurfaceVariant,
    surfaceContainerLowest: AppColorsDark.surfaceContainerLowest,
    surfaceContainerLow: AppColorsDark.surfaceContainerLow,
    surfaceContainer: AppColorsDark.surfaceContainer,
    surfaceContainerHigh: AppColorsDark.surfaceContainerHigh,
    surfaceContainerHighest: AppColorsDark.surfaceContainerHighest,
    surfaceBright: AppColorsDark.surface,
    surfaceDim: AppColorsDark.surface,
    surfaceTint: Colors.transparent,
    inverseSurface: AppColorsDark.onSurface,
    onInverseSurface: AppColorsDark.surface,
    inversePrimary: AppColorsDark.surface,
    outline: AppColorsDark.outline,
    outlineVariant: AppColorsDark.outlineVariant,
    scrim: AppColorsDark.scrim,
    shadow: Colors.transparent,
  );

  /// `award`: winner badge, trophies (§2.6).
  static Color award(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColorsDark.award
          : AppColors.award;

  /// `onAward`: text and icons on an `award` fill.
  static Color onAward(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColorsDark.onAward
          : AppColors.onAward;

  /// `success`: detection OK, camera frame when the board is recognised.
  static Color success(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColorsDark.success
          : AppColors.success;

  /// `onSuccess`: text and icons on a `success` fill.
  static Color onSuccess(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColorsDark.onSuccess
          : AppColors.onSuccess;

  /// `cameraArea`: background behind the camera preview.
  static Color cameraArea(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColorsDark.cameraArea
          : AppColors.cameraArea;

  /// `checkoutHighlight`: what marks the checkout route (§2.4), the underline
  /// in the dark theme and the background in the light one.
  static Color checkoutHighlight(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColorsDark.checkoutHighlight
          : AppColors.checkoutHighlight;

  /// `accentForeground`: accent text and icons. The accent is readable on the
  /// background and on the tone in both themes (§2.1, §2.2).
  static Color accentForeground(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  /// `boardAccent`: [accentForeground] on game-board surfaces.
  static Color boardAccent(BuildContext context) => accentForeground(context);

  /// `scoreNumeralTextScaler` — text scaler for game-board score numerals
  /// (`scoreActive` … `scoreSmall`, DESIGN_SYSTEM.md §13). They are already
  /// large text (24–96 px) and sized to their column, so they ignore the
  /// user's text scale instead of growing until they wrap ("376" → "37/6").
  /// Pair with `maxLines: 1, softWrap: false` so a numeral never breaks.
  static TextScaler scoreNumeralTextScaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.0);

  /// Structural outline (DESIGN_SYSTEM.md §2.5).
  static BorderSide outline(ColorScheme cs) =>
      BorderSide(color: cs.outline, width: outlineWidth);

  /// Divider between rows (DESIGN_SYSTEM.md §2.5).
  static BorderSide divider(ColorScheme cs) =>
      BorderSide(color: cs.outline, width: dividerWidth);

  /// The lines of a box, in the hand of the theme: chalk on slate, straight on
  /// paper (DESIGN_SYSTEM.md §2.5). Every [Border] goes through here.
  static Border lines(ColorScheme cs, Border border) =>
      cs.brightness == Brightness.dark ? ChalkBorder(border) : border;

  /// Same as [lines] for a [Material]. [side] defaults to [outline].
  static OutlinedBorder outlinedShapeOf(
    ColorScheme cs, {
    BorderSide? side,
    double radius = radiusMedium,
  }) => cs.brightness == Brightness.dark
      ? ChalkOutlinedBorder(side: side ?? outline(cs))
      : RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: side ?? outline(cs),
        );

  /// Clip of a [Material] with an outline. It would cut the outer half of a
  /// chalk line, whose corners are nearly square: ink needs no clip there.
  static Clip outlineClip(ColorScheme cs) =>
      cs.brightness == Brightness.dark ? Clip.none : Clip.antiAlias;

  /// Same as [lines] for the dividers between the rows of a [Table].
  static TableBorder tableLines(ColorScheme cs) =>
      cs.brightness == Brightness.dark
      ? ChalkTableBorder(between: divider(cs))
      : TableBorder(horizontalInside: divider(cs));

  /// Paint for the lines of a drawing (dartboard, game icon). On paper,
  /// [paperWidth] replaces [width]; 0 is a hairline.
  static Paint drawingStroke(
    ColorScheme cs,
    Color color,
    double width, {
    double? paperWidth,
  }) =>
      cs.brightness == Brightness.dark
      ? Chalk.stroke(color, width)
      : (Paint()
          ..color = color
          ..strokeWidth = paperWidth ?? width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke);

  /// Outlined card: a 1.5 dp outline, no fill (DESIGN_SYSTEM.md §2.5).
  static BoxDecoration outlinedCardDecoration(
    ColorScheme cs, {
    Color? color,
  }) => BoxDecoration(
    borderRadius: BorderRadius.circular(radiusMedium),
    border: lines(
      cs,
      Border.fromBorderSide(outline(cs).copyWith(color: color)),
    ),
  );

  /// A block (card, key, chip, badge) is a chalk frame on slate and a tone fill
  /// on paper (DESIGN_SYSTEM.md §2.5). This is its fill; the frame comes from
  /// [blockShape] or [blockDecoration].
  static Color blockColor(ColorScheme cs) => cs.brightness == Brightness.dark
      ? Colors.transparent
      : cs.surfaceContainer;

  /// Shape of a block for a [Material], to use with [blockColor]. [color] is
  /// the chalk, [ColorScheme.outline] by default.
  static OutlinedBorder blockShape(
    ColorScheme cs, {
    Color? color,
    double radius = radiusMedium,
  }) => outlinedShapeOf(
    cs,
    radius: radius,
    side: cs.brightness == Brightness.dark
        ? BorderSide(color: color ?? cs.outline, width: outlineWidth)
        : BorderSide.none,
  );

  /// Same as [blockColor] and [blockShape] for a [Container].
  static BoxDecoration blockDecoration(
    ColorScheme cs, {
    double radius = radiusMedium,
  }) => cs.brightness == Brightness.dark
      ? outlinedCardDecoration(cs)
      : BoxDecoration(
          color: cs.surfaceContainer,
          borderRadius: BorderRadius.circular(radius),
        );

  /// Filled button that confirms a deletion. Only in a confirmation dialog
  /// (DESIGN_SYSTEM.md §7.2).
  static ButtonStyle dangerButtonStyle(ColorScheme cs) =>
      FilledButton.styleFrom(
        backgroundColor: cs.error,
        foregroundColor: cs.onError,
      );

  // Every role is set, so that a Material default never brings another font.
  static TextTheme _textTheme() => TextTheme(
    displayLarge: AppTextStyles.scoreInactive,
    displayMedium: AppTextStyles.scoreMedium,
    displaySmall: AppTextStyles.scoreSmall,
    headlineLarge: AppTextStyles.headlineLarge,
    headlineMedium: AppTextStyles.headlineMedium,
    headlineSmall: AppTextStyles.headlineSmall,
    titleLarge: AppTextStyles.titleLarge,
    titleMedium: AppTextStyles.titleMedium,
    titleSmall: AppTextStyles.titleSmall,
    bodyLarge: AppTextStyles.bodyLarge,
    bodyMedium: AppTextStyles.bodyMedium,
    bodySmall: AppTextStyles.bodySmall,
    labelLarge: AppTextStyles.labelLarge,
    labelMedium: AppTextStyles.labelMedium,
    labelSmall: AppTextStyles.labelSmall,
  );
}

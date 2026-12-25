import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

/// App theme factories (DESIGN_SYSTEM.md §6, §14).
/// Build exact-token ColorSchemes — never use ColorScheme.fromSeed.
abstract final class AppTheme {
  // Shape tokens (DESIGN_SYSTEM.md §6). No other value.
  static const double radiusNone = 0; // full-width bars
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
  // Opacity is not a way to make a new colour (DESIGN_SYSTEM.md §5). Apart
  // from the disabled state and the ripple, these tokens belong to layouts
  // that have not moved to the new design yet, and go away with them.

  /// Ripple of every tappable surface, in the text colour (§10.1).
  static const double opacityRipple = 0.08;

  // Disabled state — WCAG AA / Material Design default (DESIGN_SYSTEM §10.3).
  // `opacityDisabled` (0.38) is the foreground/text alpha; the matching
  // container alpha (Material 3 disabled state layer) is 0.12 — used on
  // disabled FilledButton backgrounds where a faded primary tint would
  // otherwise still read as a "GO" affordance (#261).
  static const double opacityDisabled = 0.38;
  static const double opacityDisabledContainer = 0.12;

  // Ghost borders — "No-Line Rule" boundary markers (DESIGN_SYSTEM §2.4–2.5)
  static const double opacityGhostBorderLight  = 0.10; // subtle card/panel boundary
  static const double opacityGhostBorderStrong = 0.20; // standard boundary, dart badge border

  // Game status bar (DESIGN_SYSTEM §7.1)
  static const double opacityStatusBarBackground = 0.50; // surfaceContainerLow fill
  static const double opacityStatusBarSeparator  = 0.30; // separator dots between labels

  // Bottom action bar (DESIGN_SYSTEM §7.1)
  static const double opacityBottomBarBackground = 0.60; // surfaceContainerHighest fill
  static const double opacityBottomBarTopEdge    = 0.30; // surfaceContainer top edge divider

  // Kinetic card icon accents (DESIGN_SYSTEM §7.2)
  static const double opacityKineticIconBackground = 0.12; // icon container fill
  static const double opacityKineticIconBorder     = 0.25; // icon container border

  // Active player card depth (DESIGN_SYSTEM §5)
  static const double opacityActiveCardShadow   = 0.50; // Colors.black drop shadow
  static const double opacityScoreNumeralShadow = 0.30; // score numeral text shadow blur (DESIGN_SYSTEM §7.1)

  // Chart area fill (data visualisation)
  static const double opacityChartAreaFill = 0.30; // trend chart background area

  // Elevation shadow alpha tokens (centralized; see DESIGN_SYSTEM §5).
  // `opacityActiveCardShadow` (0.50) above is the spec'd active-player shadow.
  static const double shadowAlphaCard   = 0.40; // elevated Match Mode card stack

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark()  => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final cs = brightness == Brightness.dark ? _darkScheme() : _lightScheme();
    final tt = _textTheme();
    final ripple = cs.onSurface.withValues(alpha: opacityRipple);
    final disabled = cs.onSurface.withValues(alpha: opacityDisabled);
    final outline = BorderSide(color: cs.outline, width: outlineWidth);
    const controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(radiusMedium)),
    );
    final floatingShape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(Radius.circular(radiusLarge)),
      side: outline,
    );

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
        titleTextStyle: tt.headlineMedium?.copyWith(color: cs.onSurface),
      ),
      cardTheme: CardThemeData(
        color: cs.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: controlShape,
      ),
      dividerTheme: DividerThemeData(
        color: cs.outline,
        thickness: dividerWidth,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(tt.labelLarge),
          shape: const WidgetStatePropertyAll(controlShape),
          minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? cs.surfaceContainer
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
          shape: const WidgetStatePropertyAll(controlShape),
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
              : cs.surfaceContainer,
        ),
        checkmarkColor: cs.surface,
        labelStyle: tt.labelMedium?.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? cs.surface
                : cs.onSurface,
          ),
        ),
        side: BorderSide.none,
        shape: controlShape,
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
          return OutlineInputBorder(
            borderRadius: const BorderRadius.all(
              Radius.circular(radiusMedium),
            ),
            borderSide: BorderSide(
              color: color,
              width: focused ? outlineWidthStrong : outlineWidth,
            ),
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
        dragHandleColor: cs.outline,
        dragHandleSize: const Size(48, 5),
        shape: RoundedRectangleBorder(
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
              : cs.outline,
        ),
        trackOutlineWidth: const WidgetStatePropertyAll(outlineWidth),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: cs.onSurface,
        thumbColor: cs.onSurface,
        inactiveTrackColor: cs.outline,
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
        dividerColor: cs.outline,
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

  /// `awardForeground`: award text on plain surfaces (achievement date).
  static Color awardForeground(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColorsDark.awardForeground
          : AppColors.awardForeground;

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

  /// Outlined card: a 1.5 dp outline, no fill (DESIGN_SYSTEM.md §2.5).
  static BoxDecoration outlinedCardDecoration(ColorScheme cs) => BoxDecoration(
    borderRadius: BorderRadius.circular(radiusMedium),
    border: Border.all(color: cs.outline, width: outlineWidth),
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

import 'package:flutter/material.dart';

/// Identity palette — formalized exception to the no-hardcoded-colors rule.
///
/// Stable, distinguishable hues used to color-code player identity (avatar
/// rings/fills, lineup chips). Indexed by `playerId.hashCode % length`, so
/// the same player always receives the same color across sessions.
///
/// Not part of the semantic color system — these colors carry no state or
/// action meaning. Foreground text on any of these MUST use a fixed dark or
/// light "on" color (e.g. `Colors.white` for the avatar initial) because the
/// hue palette is theme-independent.
///
/// See DESIGN_SYSTEM.md §2.7 "Identity palette".
const List<Color> kAvatarPalette = [
  Color(0xFF1976D2), // blue
  Color(0xFF388E3C), // green
  Color(0xFFF57C00), // orange
  Color(0xFF7B1FA2), // purple
  Color(0xFFC62828), // red
  Color(0xFF00838F), // cyan
  Color(0xFF558B2F), // light green
  Color(0xFF6D4C41), // brown
];

/// Colour constants of the light theme, Encre (DESIGN_SYSTEM.md §2.2).
abstract final class AppColors {
  // Two surface levels, and only two (DESIGN_SYSTEM.md §2.3): background
  // and tone. Every `surfaceContainer*` role is the tone, so that a Material
  // default never introduces a third one.
  static const surface = Color(0xFFF6F9F8);
  static const tone = Color(0xFFDFE9E5);
  static const surfaceContainerLowest = tone;
  static const surfaceContainerLow = tone;
  static const surfaceContainer = tone;
  static const surfaceContainerHigh = tone;
  static const surfaceContainerHighest = tone;

  // Text
  static const onSurface = Color(0xFF17302B);
  static const onSurfaceVariant = Color(0xFF4A625B);

  // Outlines and dividers. Drawn at full opacity (§2.5).
  static const outline = Color(0xFF7A938B);
  static const outlineVariant = outline;

  // Dialog and sheet barrier (§2.3).
  static const scrim = Color(0x990A1210);

  // Accent (§1, P4)
  static const primary = Color(0xFF1F4A41);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = primary;
  static const onPrimaryContainer = onPrimary;
  static const primaryFixed = primary;
  static const primaryFixedDim = primary;
  static const onPrimaryFixed = onPrimary;

  // Other Material roles: no colour of their own (§2.3).
  static const secondary = onSurface;
  static const onSecondary = surface;
  static const secondaryContainer = tone;
  static const onSecondaryContainer = onSurface;

  // Error, danger, Miss
  static const error = Color(0xFFB3261E);
  static const onError = surface;
  static const errorContainer = tone;
  static const onErrorContainer = error;

  // Game-specific semantic tokens (§2.6)
  static const cameraArea = Color(0xFFDFE9E5);
  // On the solid accent fill of the active Cricket row or column (§2.4).
  static const activeRowName = Color(0xFFFFDD6E);
  static const activeRowSecondary = Color(0xFFBAD0C8);
  static const activeRowFaint = Color(0xFF7FA196);
  static const checkoutHighlight = Color(0xFFFFE27A);
  static const success = Color(0xFF1F6B4F);
  static const onSuccess = surface;
  static const award = primary;
  static const awardForeground = primary;
  static const onAward = onPrimary;

  // Identity palette, until the last avatar goes away (§2.7).
  static const List<Color> avatarPalette = kAvatarPalette;
  static const Color onAvatar = Color(0xFFFFFFFF);
}

/// Colour constants of the dark theme, Ardoise (DESIGN_SYSTEM.md §2.1).
abstract final class AppColorsDark {
  // Two surface levels, and only two (DESIGN_SYSTEM.md §2.3): background
  // and tone. Every `surfaceContainer*` role is the tone, so that a Material
  // default never introduces a third one.
  static const surface = Color(0xFF22302E);
  static const tone = Color(0xFF2D3D3A);
  static const surfaceContainerLowest = tone;
  static const surfaceContainerLow = tone;
  static const surfaceContainer = tone;
  static const surfaceContainerHigh = tone;
  static const surfaceContainerHighest = tone;

  // Text
  static const onSurface = Color(0xFFF4F3EC);
  static const onSurfaceVariant = Color(0xFFB6C2BE);

  // Outlines and dividers. Drawn at full opacity (§2.5).
  static const outline = Color(0xFF6F827E);
  static const outlineVariant = outline;

  // Dialog and sheet barrier (§2.3).
  static const scrim = Color(0x990A1210);

  // Accent (§1, P4)
  static const primary = Color(0xFFFFDD6E);
  static const onPrimary = surface;
  static const primaryContainer = primary;
  static const onPrimaryContainer = onPrimary;
  static const primaryFixed = primary;
  static const primaryFixedDim = primary;
  static const onPrimaryFixed = onPrimary;

  // Other Material roles: no colour of their own (§2.3).
  static const secondary = onSurface;
  static const onSecondary = surface;
  static const secondaryContainer = tone;
  static const onSecondaryContainer = onSurface;

  // Error, danger, Miss
  static const error = Color(0xFFFFB0A3);
  static const onError = surface;
  static const errorContainer = tone;
  static const onErrorContainer = error;

  // Game-specific semantic tokens (§2.6)
  static const cameraArea = Color(0xFF1B2725);
  static const checkoutHighlight = primary;
  static const success = Color(0xFF8FD6B4);
  static const onSuccess = surface;
  static const award = primary;
  static const awardForeground = primary;
  static const onAward = onPrimary;

  // Identity palette, until the last avatar goes away (§2.7).
  static const List<Color> avatarPalette = kAvatarPalette;
  static const Color onAvatar = Color(0xFFFFFFFF);
}

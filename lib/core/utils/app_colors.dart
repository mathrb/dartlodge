import 'package:flutter/material.dart';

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
  static const onAward = onPrimary;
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
  static const onSurface = Color(0xFFFFFFFF);
  static const onSurfaceVariant = Color(0xFFCBD5D1);

  // Outlines and dividers. Drawn at full opacity (§2.5).
  // `outlineVariant` is what must stay faint: dots, faded marks, idle tracks.
  static const outline = onSurface;
  static const outlineVariant = Color(0xFF6F827E);

  // Dialog and sheet barrier (§2.3).
  static const scrim = Color(0x990A1210);

  // Accent (§1, P4)
  static const primary = Color(0xFFFFD94F);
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
  // Keys of a Cricket number closed by everybody (§2.4).
  static const closed = Color(0xFF8FA09B);
  static const checkoutHighlight = primary;
  static const success = Color(0xFF8FD6B4);
  static const onSuccess = surface;
  static const award = primary;
  static const onAward = onPrimary;
}

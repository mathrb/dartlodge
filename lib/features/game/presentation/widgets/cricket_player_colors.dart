import 'package:flutter/material.dart';

import '../../../../core/utils/app_colors.dart';

/// Colours of one player's row (camera-first) or column (manual board) in
/// Cricket (DESIGN_SYSTEM.md §2.4): the active player sits on an accent tint
/// in the dark theme and on a solid accent fill in the light one.
class CricketPlayerColors {
  const CricketPlayerColors({
    required this.name,
    required this.score,
    required this.secondary,
    required this.mark,
    required this.faint,
    this.fill,
  });

  factory CricketPlayerColors.of(BuildContext context, {required bool active}) {
    final cs = Theme.of(context).colorScheme;
    if (!active) {
      return CricketPlayerColors(
        name: cs.onSurfaceVariant,
        score: cs.onSurfaceVariant,
        secondary: cs.onSurfaceVariant,
        mark: cs.onSurface,
        faint: cs.outline,
      );
    }
    if (cs.brightness == Brightness.dark) {
      return CricketPlayerColors(
        fill: cs.primary.withValues(alpha: 0.12),
        name: cs.primary,
        score: cs.onSurface,
        secondary: cs.onSurfaceVariant,
        mark: cs.onSurface,
        faint: cs.outline,
      );
    }
    return CricketPlayerColors(
      fill: cs.primary,
      name: AppColors.activeRowName,
      score: cs.onPrimary,
      secondary: AppColors.activeRowSecondary,
      mark: cs.onPrimary,
      faint: AppColors.activeRowFaint,
    );
  }

  /// Null when the player is waiting.
  final Color? fill;
  final Color name;
  final Color score;

  /// MPR and legs.
  final Color secondary;

  /// Marks of a number still in play.
  final Color mark;

  /// Dot of an unmarked number, and marks of a number closed by everybody.
  final Color faint;

  Color forMark(int marks, {required bool dead}) =>
      dead || marks <= 0 ? faint : mark;
}

import 'package:flutter/material.dart';

import '../../../../core/utils/app_colors.dart';

/// Colours of one player's row (camera-first) or column (manual board) in
/// Cricket (DESIGN_SYSTEM.md §2.4): the active player is framed in yellow chalk
/// in the dark theme and sits on a solid accent fill in the light one.
class CricketPlayerColors {
  const CricketPlayerColors({
    required this.name,
    required this.score,
    required this.secondary,
    required this.mark,
    required this.faint,
    this.fill,
    this.frame,
  });

  factory CricketPlayerColors.of(BuildContext context, {required bool active}) {
    final cs = Theme.of(context).colorScheme;
    if (!active) {
      return CricketPlayerColors(
        name: cs.onSurfaceVariant,
        score: cs.onSurfaceVariant,
        secondary: cs.onSurfaceVariant,
        mark: cs.onSurface,
        faint: cs.outlineVariant,
      );
    }
    if (cs.brightness == Brightness.dark) {
      return CricketPlayerColors(
        frame: cs.primary,
        name: cs.primary,
        score: cs.onSurface,
        secondary: cs.onSurfaceVariant,
        mark: cs.onSurface,
        faint: cs.outlineVariant,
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

  /// Null when the player is waiting, and in the dark theme.
  final Color? fill;

  /// Null when the player is waiting, and in the light theme.
  final Color? frame;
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

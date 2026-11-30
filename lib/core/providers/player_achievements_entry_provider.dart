import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_achievements_entry_provider.g.dart';

/// Builds the achievements entry shown on a player's Statistics page, given the
/// player id. It sizes itself to its content; the page places it under the
/// player name.
typedef PlayerAchievementsEntryBuilder = Widget Function(
    BuildContext context, String playerId);

/// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
/// so the statistics feature can show the achievements summary row without
/// importing the achievements feature. Defaults to null (no row); the
/// composition root (`main.dart`) overrides it with the achievements entry
/// widget. Mirrors the `boardCameraPreviewBuilder` seam.
@riverpod
PlayerAchievementsEntryBuilder? playerAchievementsEntryBuilder(Ref ref) => null;

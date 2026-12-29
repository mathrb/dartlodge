import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'drill_rounds_provider.g.dart';

/// Builds the per-target table of a finished drill, given the game id. It
/// includes its own section label and sizes itself to its content.
typedef DrillRoundsBuilder = Widget Function(
    BuildContext context, String gameId);

/// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
/// so the post-game summary, in the statistics feature, can show the table of
/// the History game detail without importing the history feature. Defaults to
/// null (no table); the composition root (`main.dart`) overrides it. Mirrors
/// the `boardCameraPreviewBuilder` seam.
@riverpod
DrillRoundsBuilder? drillRoundsBuilder(Ref ref) => null;

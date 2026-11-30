// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'player_achievements_entry_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
/// so the statistics feature can show the achievements summary row without
/// importing the achievements feature. Defaults to null (no row); the
/// composition root (`main.dart`) overrides it with the achievements entry
/// widget. Mirrors the `boardCameraPreviewBuilder` seam.

@ProviderFor(playerAchievementsEntryBuilder)
final playerAchievementsEntryBuilderProvider =
    PlayerAchievementsEntryBuilderProvider._();

/// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
/// so the statistics feature can show the achievements summary row without
/// importing the achievements feature. Defaults to null (no row); the
/// composition root (`main.dart`) overrides it with the achievements entry
/// widget. Mirrors the `boardCameraPreviewBuilder` seam.

final class PlayerAchievementsEntryBuilderProvider
    extends
        $FunctionalProvider<
          PlayerAchievementsEntryBuilder?,
          PlayerAchievementsEntryBuilder?,
          PlayerAchievementsEntryBuilder?
        >
    with $Provider<PlayerAchievementsEntryBuilder?> {
  /// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
  /// so the statistics feature can show the achievements summary row without
  /// importing the achievements feature. Defaults to null (no row); the
  /// composition root (`main.dart`) overrides it with the achievements entry
  /// widget. Mirrors the `boardCameraPreviewBuilder` seam.
  PlayerAchievementsEntryBuilderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerAchievementsEntryBuilderProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerAchievementsEntryBuilderHash();

  @$internal
  @override
  $ProviderElement<PlayerAchievementsEntryBuilder?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PlayerAchievementsEntryBuilder? create(Ref ref) {
    return playerAchievementsEntryBuilder(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlayerAchievementsEntryBuilder? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlayerAchievementsEntryBuilder?>(
        value,
      ),
    );
  }
}

String _$playerAchievementsEntryBuilderHash() =>
    r'eb39241baa89a3846d1dc0c86f81a308424997da';

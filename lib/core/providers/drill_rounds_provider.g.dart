// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'drill_rounds_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
/// so the post-game summary, in the statistics feature, can show the table of
/// the History game detail without importing the history feature. Defaults to
/// null (no table); the composition root (`main.dart`) overrides it. Mirrors
/// the `boardCameraPreviewBuilder` seam.

@ProviderFor(drillRoundsBuilder)
final drillRoundsBuilderProvider = DrillRoundsBuilderProvider._();

/// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
/// so the post-game summary, in the statistics feature, can show the table of
/// the History game detail without importing the history feature. Defaults to
/// null (no table); the composition root (`main.dart`) overrides it. Mirrors
/// the `boardCameraPreviewBuilder` seam.

final class DrillRoundsBuilderProvider
    extends
        $FunctionalProvider<
          DrillRoundsBuilder?,
          DrillRoundsBuilder?,
          DrillRoundsBuilder?
        >
    with $Provider<DrillRoundsBuilder?> {
  /// Cross-feature seam (CLAUDE.md: communicate via `core/`, not direct imports)
  /// so the post-game summary, in the statistics feature, can show the table of
  /// the History game detail without importing the history feature. Defaults to
  /// null (no table); the composition root (`main.dart`) overrides it. Mirrors
  /// the `boardCameraPreviewBuilder` seam.
  DrillRoundsBuilderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'drillRoundsBuilderProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$drillRoundsBuilderHash();

  @$internal
  @override
  $ProviderElement<DrillRoundsBuilder?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DrillRoundsBuilder? create(Ref ref) {
    return drillRoundsBuilder(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DrillRoundsBuilder? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DrillRoundsBuilder?>(value),
    );
  }
}

String _$drillRoundsBuilderHash() =>
    r'dfa982bf4c8bdb07c616f27760116a3a81439d4b';

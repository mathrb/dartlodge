// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_data_erasers_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Extra on-device stores that "Erase All Data" must clear besides the
/// database. Default: none. The composition root (`main.dart`) overrides this
/// with the feature erasers, so the settings feature erases them without
/// importing those features (CLAUDE.md cross-feature rule). Mirrors the
/// `boardCameraPreviewBuilder` / `soundPort` seams.

@ProviderFor(localDataErasers)
final localDataErasersProvider = LocalDataErasersProvider._();

/// Extra on-device stores that "Erase All Data" must clear besides the
/// database. Default: none. The composition root (`main.dart`) overrides this
/// with the feature erasers, so the settings feature erases them without
/// importing those features (CLAUDE.md cross-feature rule). Mirrors the
/// `boardCameraPreviewBuilder` / `soundPort` seams.

final class LocalDataErasersProvider
    extends
        $FunctionalProvider<
          List<LocalDataEraser>,
          List<LocalDataEraser>,
          List<LocalDataEraser>
        >
    with $Provider<List<LocalDataEraser>> {
  /// Extra on-device stores that "Erase All Data" must clear besides the
  /// database. Default: none. The composition root (`main.dart`) overrides this
  /// with the feature erasers, so the settings feature erases them without
  /// importing those features (CLAUDE.md cross-feature rule). Mirrors the
  /// `boardCameraPreviewBuilder` / `soundPort` seams.
  LocalDataErasersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localDataErasersProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localDataErasersHash();

  @$internal
  @override
  $ProviderElement<List<LocalDataEraser>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<LocalDataEraser> create(Ref ref) {
    return localDataErasers(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LocalDataEraser> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LocalDataEraser>>(value),
    );
  }
}

String _$localDataErasersHash() => r'60a970f3f8941d3c753bd4a3a0a774801a428630';

/// "Erase All Data": clears the database first, then every
/// [localDataErasersProvider] entry in order.
///
/// - A database clear that throws propagates and runs no eraser, so nothing
///   else is deleted when the main promise failed and a retry is still a full
///   retry.
/// - Each eraser runs in its own try/catch: one failed file delete neither
///   skips the others nor leaves the caller waiting on an error. The store
///   clears are best-effort already, so the failure is only logged.

@ProviderFor(eraseAllData)
final eraseAllDataProvider = EraseAllDataProvider._();

/// "Erase All Data": clears the database first, then every
/// [localDataErasersProvider] entry in order.
///
/// - A database clear that throws propagates and runs no eraser, so nothing
///   else is deleted when the main promise failed and a retry is still a full
///   retry.
/// - Each eraser runs in its own try/catch: one failed file delete neither
///   skips the others nor leaves the caller waiting on an error. The store
///   clears are best-effort already, so the failure is only logged.

final class EraseAllDataProvider
    extends
        $FunctionalProvider<
          Future<void> Function(),
          Future<void> Function(),
          Future<void> Function()
        >
    with $Provider<Future<void> Function()> {
  /// "Erase All Data": clears the database first, then every
  /// [localDataErasersProvider] entry in order.
  ///
  /// - A database clear that throws propagates and runs no eraser, so nothing
  ///   else is deleted when the main promise failed and a retry is still a full
  ///   retry.
  /// - Each eraser runs in its own try/catch: one failed file delete neither
  ///   skips the others nor leaves the caller waiting on an error. The store
  ///   clears are best-effort already, so the failure is only logged.
  EraseAllDataProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eraseAllDataProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eraseAllDataHash();

  @$internal
  @override
  $ProviderElement<Future<void> Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Future<void> Function() create(Ref ref) {
    return eraseAllData(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<void> Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<void> Function()>(value),
    );
  }
}

String _$eraseAllDataHash() => r'd5b66e29f68668705003634b511b10f40d90661d';

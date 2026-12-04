// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clear_recordings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Deletes every saved camera recording on this device: the training frames,
/// the recorded sessions, and any export zip left in the temp dir (an export
/// that was not sent keeps a full copy of the frames there). Then re-reads the
/// contribution counter.
///
/// Used by "Delete recordings" on the camera page, and wired into "Erase All
/// Data" by the composition root through `localDataErasersProvider`.
///
/// `keepAlive`: the returned function awaits the stores and then touches
/// `ref`; a caller that only `ref.read`s it must not see the provider disposed
/// mid-run. The stores it reads are keepAlive too.

@ProviderFor(clearRecordings)
final clearRecordingsProvider = ClearRecordingsProvider._();

/// Deletes every saved camera recording on this device: the training frames,
/// the recorded sessions, and any export zip left in the temp dir (an export
/// that was not sent keeps a full copy of the frames there). Then re-reads the
/// contribution counter.
///
/// Used by "Delete recordings" on the camera page, and wired into "Erase All
/// Data" by the composition root through `localDataErasersProvider`.
///
/// `keepAlive`: the returned function awaits the stores and then touches
/// `ref`; a caller that only `ref.read`s it must not see the provider disposed
/// mid-run. The stores it reads are keepAlive too.

final class ClearRecordingsProvider
    extends
        $FunctionalProvider<
          Future<void> Function(),
          Future<void> Function(),
          Future<void> Function()
        >
    with $Provider<Future<void> Function()> {
  /// Deletes every saved camera recording on this device: the training frames,
  /// the recorded sessions, and any export zip left in the temp dir (an export
  /// that was not sent keeps a full copy of the frames there). Then re-reads the
  /// contribution counter.
  ///
  /// Used by "Delete recordings" on the camera page, and wired into "Erase All
  /// Data" by the composition root through `localDataErasersProvider`.
  ///
  /// `keepAlive`: the returned function awaits the stores and then touches
  /// `ref`; a caller that only `ref.read`s it must not see the provider disposed
  /// mid-run. The stores it reads are keepAlive too.
  ClearRecordingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clearRecordingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clearRecordingsHash();

  @$internal
  @override
  $ProviderElement<Future<void> Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Future<void> Function() create(Ref ref) {
    return clearRecordings(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<void> Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<void> Function()>(value),
    );
  }
}

String _$clearRecordingsHash() => r'8478839e3d053427e0e1748e57c21dec829c8951';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'database_provider.dart';

part 'local_data_erasers_provider.g.dart';

/// Deletes one kind of on-device user data that lives outside the database
/// (e.g. the auto-scorer's saved camera recordings).
typedef LocalDataEraser = Future<void> Function();

/// Extra on-device stores that "Erase All Data" must clear besides the
/// database. Default: none. The composition root (`main.dart`) overrides this
/// with the feature erasers, so the settings feature erases them without
/// importing those features (CLAUDE.md cross-feature rule). Mirrors the
/// `boardCameraPreviewBuilder` / `soundPort` seams.
@riverpod
List<LocalDataEraser> localDataErasers(Ref ref) => const [];

/// "Erase All Data": clears the database first, then every
/// [localDataErasersProvider] entry in order.
///
/// - A database clear that throws propagates and runs no eraser, so nothing
///   else is deleted when the main promise failed and a retry is still a full
///   retry.
/// - Each eraser runs in its own try/catch: one failed file delete neither
///   skips the others nor leaves the caller waiting on an error. The store
///   clears are best-effort already, so the failure is only logged.
@riverpod
Future<void> Function() eraseAllData(Ref ref) {
  return () async {
    // Read both before the first await: callers `ref.read` this provider
    // without listening, so it may be disposed while the DB clear runs.
    final clearDb = ref.read(clearAllDataProvider);
    final erasers = ref.read(localDataErasersProvider);
    await clearDb();
    for (final erase in erasers) {
      try {
        await erase();
      } catch (e) {
        debugPrint('Erase All Data: an extra store could not be cleared: $e');
      }
    }
  };
}

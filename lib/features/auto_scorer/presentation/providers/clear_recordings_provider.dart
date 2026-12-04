import 'package:dart_lodge/features/auto_scorer/domain/usecases/clear_recordings_use_case.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/capture_count_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/data_collection_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/session_recording_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

// Web-guarded: the temp-dir zip cleanup is a no-op stub on web.
import 'package:dart_lodge/features/auto_scorer/data/capture/capture_stub.dart'
    if (dart.library.io) 'package:dart_lodge/features/auto_scorer/data/capture/capture_io.dart';

part 'clear_recordings_provider.g.dart';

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
@Riverpod(keepAlive: true)
Future<void> Function() clearRecordings(Ref ref) {
  return () async {
    final captures = await ref.read(captureStoreProvider.future);
    final sessions = await ref.read(sessionTraceStoreProvider.future);
    try {
      await ClearRecordingsUseCase(captures, sessions)();
    } finally {
      // The zips hold a full copy of the frames: delete them even when a store
      // clear failed, and re-read the counter either way.
      await deleteExportZips();
      ref.invalidate(captureCountProvider);
    }
  };
}

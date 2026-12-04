import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_trace_store.dart';

/// Deletes every saved camera recording on this device: the training frames
/// ([CaptureStore]) and the recorded detection sessions ([SessionTraceStore]).
/// A store whose `isSupported` is false (the web stubs) is skipped.
///
/// Used by "Delete recordings" on the camera page and by "Erase All Data".
class ClearRecordingsUseCase {
  const ClearRecordingsUseCase(this._captures, this._sessions);

  final CaptureStore _captures;
  final SessionTraceStore _sessions;

  /// Tries every store even when one fails, then rethrows the first failure
  /// so the caller can still report it.
  Future<void> call() async {
    Object? firstError;
    StackTrace? firstStack;
    for (final clear in [
      if (_captures.isSupported) _captures.clear,
      if (_sessions.isSupported) _sessions.clear,
    ]) {
      try {
        await clear();
      } catch (e, st) {
        firstError ??= e;
        firstStack ??= st;
      }
    }
    if (firstError != null) Error.throwWithStackTrace(firstError, firstStack!);
  }
}

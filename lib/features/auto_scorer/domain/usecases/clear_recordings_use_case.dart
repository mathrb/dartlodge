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

  Future<void> call() async {
    if (_captures.isSupported) await _captures.clear();
    if (_sessions.isSupported) await _sessions.clear();
  }
}

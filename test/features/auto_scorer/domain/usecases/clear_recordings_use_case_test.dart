import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_trace_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/usecases/clear_recordings_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

class _CaptureStore implements CaptureStore {
  _CaptureStore({required this.isSupported, this.fails = false});
  @override
  final bool isSupported;
  final bool fails;
  int clears = 0;
  @override
  Future<void> clear() async {
    if (fails) throw StateError('locked');
    clears++;
  }
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _TraceStore implements SessionTraceStore {
  _TraceStore({required this.isSupported});
  @override
  final bool isSupported;
  int clears = 0;
  @override
  Future<void> clear() async => clears++;
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  test('clears both stores when both are supported', () async {
    final captures = _CaptureStore(isSupported: true);
    final sessions = _TraceStore(isSupported: true);

    await ClearRecordingsUseCase(captures, sessions)();

    expect(captures.clears, 1);
    expect(sessions.clears, 1);
  });

  test('skips a store that is not supported (the web stubs)', () async {
    final captures = _CaptureStore(isSupported: false);
    final sessions = _TraceStore(isSupported: true);

    await ClearRecordingsUseCase(captures, sessions)();

    expect(captures.clears, 0);
    expect(sessions.clears, 1);
  });

  test('a failing store does not stop the other, and the failure is rethrown',
      () async {
    final captures = _CaptureStore(isSupported: true, fails: true);
    final sessions = _TraceStore(isSupported: true);

    await expectLater(ClearRecordingsUseCase(captures, sessions)(),
        throwsA(isA<StateError>()));

    expect(sessions.clears, 1);
  });
}

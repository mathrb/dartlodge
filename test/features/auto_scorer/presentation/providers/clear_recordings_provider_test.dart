import 'dart:io';

import 'package:dart_lodge/features/auto_scorer/domain/capture/capture_store.dart';
import 'package:dart_lodge/features/auto_scorer/domain/recording/session_trace_store.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/capture_count_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/clear_recordings_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/data_collection_provider.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/providers/session_recording_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _CaptureStore implements CaptureStore {
  _CaptureStore({this.fails = false});
  final bool fails;
  int clears = 0;
  @override
  bool get isSupported => true;
  @override
  Future<void> clear() async {
    if (fails) throw StateError('locked');
    clears++;
  }
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _TraceStore implements SessionTraceStore {
  int clears = 0;
  @override
  bool get isSupported => true;
  @override
  Future<void> clear() async => clears++;
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  const channel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('clear_recordings_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getTemporaryDirectory') return tmp.path;
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  test(
      'clears both stores, deletes leftover export zips only, '
      'and re-reads the counter', () async {
    // An export that was not sent ("Not now") leaves a full copy of the
    // frames in the temp dir.
    final zip1 = File(p.join(tmp.path, 'dartlodge-export-20261204-010203Z.zip'))
      ..writeAsStringSync('zip');
    final zip2 = File(p.join(tmp.path, 'dartlodge-export-20261203-235959Z.zip'))
      ..writeAsStringSync('zip');
    final other = File(p.join(tmp.path, 'unrelated.zip'))
      ..writeAsStringSync('keep');
    final captures = _CaptureStore();
    final sessions = _TraceStore();
    var countReads = 0;
    final c = ProviderContainer(overrides: [
      captureStoreProvider.overrideWith((ref) async => captures),
      sessionTraceStoreProvider.overrideWith((ref) async => sessions),
      captureCountProvider.overrideWith((ref) async => ++countReads),
    ]);
    addTearDown(c.dispose);
    final sub = c.listen(captureCountProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(captureCountProvider.future);
    expect(countReads, 1);

    await c.read(clearRecordingsProvider)();

    expect(captures.clears, 1);
    expect(sessions.clears, 1);
    expect(zip1.existsSync(), isFalse);
    expect(zip2.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
    await c.read(captureCountProvider.future);
    expect(countReads, 2, reason: 'the contribution counter is re-read');
  });

  test('a failed store clear still deletes the zips, then reports the failure',
      () async {
    final zip = File(p.join(tmp.path, 'dartlodge-export-20261204-010203Z.zip'))
      ..writeAsStringSync('zip');
    final sessions = _TraceStore();
    final c = ProviderContainer(overrides: [
      captureStoreProvider.overrideWith((ref) async => _CaptureStore(fails: true)),
      sessionTraceStoreProvider.overrideWith((ref) async => sessions),
      captureCountProvider.overrideWith((ref) async => 0),
    ]);
    addTearDown(c.dispose);

    await expectLater(
        c.read(clearRecordingsProvider)(), throwsA(isA<StateError>()));

    expect(sessions.clears, 1);
    expect(zip.existsSync(), isFalse);
  });
}

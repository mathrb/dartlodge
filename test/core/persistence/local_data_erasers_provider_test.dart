import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:dart_lodge/core/persistence/local_data_erasers_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// "Erase All Data" runs the database clear, then every extra on-device store
// the composition root wired in (the auto-scorer's camera recordings).
void main() {
  late List<String> calls;

  ProviderContainer container({
    required Future<void> Function() clearDb,
    required List<LocalDataEraser> erasers,
  }) {
    final c = ProviderContainer(overrides: [
      clearAllDataProvider.overrideWithValue(clearDb),
      localDataErasersProvider.overrideWithValue(erasers),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => calls = []);

  test('clears the database first, then every eraser in order', () async {
    final c = container(
      clearDb: () async => calls.add('db'),
      erasers: [
        () async => calls.add('a'),
        () async => calls.add('b'),
      ],
    );

    await c.read(eraseAllDataProvider)();

    expect(calls, ['db', 'a', 'b']);
  });

  test('a failing eraser does not stop the next one, and the erase completes',
      () async {
    final c = container(
      clearDb: () async => calls.add('db'),
      erasers: [
        () async => throw Exception('file locked'),
        () async => calls.add('b'),
      ],
    );

    await expectLater(c.read(eraseAllDataProvider)(), completes);

    expect(calls, ['db', 'b']);
  });

  test('a failing database clear propagates and deletes nothing else',
      () async {
    final c = container(
      clearDb: () async => throw StateError('db erase failed'),
      erasers: [() async => calls.add('a')],
    );

    await expectLater(
        c.read(eraseAllDataProvider)(), throwsA(isA<StateError>()));

    // The recordings stay, so a retry is still a full retry.
    expect(calls, isEmpty);
  });

  test('with no erasers wired in, it is the database clear alone', () async {
    final c = ProviderContainer(overrides: [
      clearAllDataProvider.overrideWithValue(() async => calls.add('db')),
    ]);
    addTearDown(c.dispose);

    await c.read(eraseAllDataProvider)();

    expect(calls, ['db']);
  });
}

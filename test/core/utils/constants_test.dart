import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/core/utils/constants.dart';

void main() {
  group('GameType.maxPlayers', () {
    // Locking down the per-game value so a future GameType addition has to
    // make an explicit choice (the switch is exhaustive now — see #169).
    const expected = <GameType, int?>{
      GameType.x01: 6,
      GameType.cricket: 6,
      GameType.aroundTheClock: null,
      GameType.shanghai: null,
      GameType.catch40: 1,
      GameType.bobs27: 1,
      GameType.checkoutPractice: 1,
      GameType.countUp: 6,
    };

    test('covers every GameType value', () {
      expect(expected.keys.toSet(), GameType.values.toSet());
    });

    for (final entry in expected.entries) {
      test('${entry.key.name} -> ${entry.value}', () {
        expect(entry.key.maxPlayers, entry.value);
      });
    }
  });

  group('X01 starting scores', () {
    test('allowed list is exactly 201..1501 in steps of 100', () {
      expect(GameConfigurationConstants.x01AllowedStartingScores, [
        201, 301, 401, 501, 601, 701, 801, 901, 1001, 1101, 1201, 1301, //
        1401, 1501,
      ]);
    });

    test('every preset is an allowed starting score', () {
      for (final preset in GameConfigurationConstants.x01StartingScores) {
        expect(
          GameConfigurationConstants.x01AllowedStartingScores,
          contains(preset),
        );
      }
    });

    test('isValidX01StartingScore matches the allowed list', () {
      for (var s = -400; s <= 2000; s++) {
        expect(
          GameConfigurationConstants.isValidX01StartingScore(s),
          GameConfigurationConstants.x01AllowedStartingScores.contains(s),
          reason: '$s',
        );
      }
    });
  });

  group('X01 handicaps and stored scores', () {
    test('x01HandicapsFor keeps every start at 101 or more', () {
      expect(GameConfigurationConstants.x01HandicapsFor(201), [0, -50, -100]);
      expect(
        GameConfigurationConstants.x01HandicapsFor(301),
        GameConfigurationConstants.x01HandicapValues,
      );
      expect(
        GameConfigurationConstants.x01HandicapsFor(1501),
        GameConfigurationConstants.x01HandicapValues,
      );
    });

    test('nearestX01StartingScore snaps onto the 201..1501 grid', () {
      const cases = {
        -5: 201, 101: 201, 201: 201, 501: 501, 1450: 1401, 1460: 1501, //
        1550: 1501, 9999: 1501,
      };
      for (final e in cases.entries) {
        expect(
          GameConfigurationConstants.nearestX01StartingScore(e.key),
          e.value,
          reason: '${e.key}',
        );
      }
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// Solo drills cap the lineup at one player, so the "n / max" counter and the
/// max-players tooltip must use the singular noun when max is 1.
void main() {
  const cases = <String, ({String countOne, String countSix, String maxOne, String maxSix})>{
    'en': (
      countOne: '1 / 1 player',
      countSix: '2 / 6 players',
      maxOne: 'Maximum 1 player reached',
      maxSix: 'Maximum 6 players reached',
    ),
    'fr': (
      countOne: '1 / 1 joueur',
      countSix: '2 / 6 joueurs',
      maxOne: 'Maximum de 1 joueur atteint',
      maxSix: 'Maximum de 6 joueurs atteint',
    ),
    'de': (
      countOne: '1 / 1 Spieler',
      countSix: '2 / 6 Spieler',
      maxOne: 'Maximum von 1 Spieler erreicht',
      maxSix: 'Maximum von 6 Spielern erreicht',
    ),
    'es': (
      countOne: '1 / 1 jugador',
      countSix: '2 / 6 jugadores',
      maxOne: 'Máximo de 1 jugador alcanzado',
      maxSix: 'Máximo de 6 jugadores alcanzado',
    ),
    'it': (
      countOne: '1 / 1 giocatore',
      countSix: '2 / 6 giocatori',
      maxOne: 'Raggiunto il massimo di 1 giocatore',
      maxSix: 'Raggiunto il massimo di 6 giocatori',
    ),
    'pt': (
      countOne: '1 / 1 jogador',
      countSix: '2 / 6 jogadores',
      maxOne: 'Máximo de 1 jogador atingido',
      maxSix: 'Máximo de 6 jogadores atingido',
    ),
    'nl': (
      countOne: '1 / 1 speler',
      countSix: '2 / 6 spelers',
      maxOne: 'Maximum van 1 speler bereikt',
      maxSix: 'Maximum van 6 spelers bereikt',
    ),
  };

  for (final MapEntry(key: code, value: expected) in cases.entries) {
    group('$code player-count plurals', () {
      final l10n = lookupAppLocalizations(Locale(code));

      test('lineup counter is singular when max is 1', () {
        expect(l10n.setupLineupCountMax(1, 1), expected.countOne);
        expect(
          l10n.setupLineupCountMax(0, 1),
          expected.countOne.replaceFirst('1', '0'),
        );
        expect(l10n.setupLineupCountMax(2, 6), expected.countSix);
      });

      test('max-players tooltip is singular when max is 1', () {
        expect(l10n.setupMaxPlayersReached(1), expected.maxOne);
        expect(l10n.setupMaxPlayersReached(6), expected.maxSix);
      });
    });
  }
}

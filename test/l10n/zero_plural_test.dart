import 'dart:convert';
import 'dart:io';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// French and Portuguese use the "one" plural form for 0 as well: a "1" written
// out in that form read "1 fléchette lancée" before the first dart.
void main() {
  test('0 is never announced as 1', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    final pt = lookupAppLocalizations(const Locale('pt'));
    expect(fr.gameDartsThrown(0), '0 fléchette lancée');
    expect(fr.gameDartsThrown(1), '1 fléchette lancée');
    expect(pt.gameDartsThrown(0), '0 dardo lançado');
  });

  test('no "one" form of these languages spells the number out', () {
    for (final code in ['fr', 'pt']) {
      final arb =
          jsonDecode(File('lib/l10n/arb/app_$code.arb').readAsStringSync())
              as Map<String, dynamic>;
      final spelled = [
        for (final MapEntry(:key, :value) in arb.entries)
          if (value is String && value.contains(RegExp(r'one\{1\b'))) key,
      ];
      expect(spelled, isEmpty, reason: code);
    }
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// The Checkout Practice summary headline in ∞ mode counts checkouts, so one
/// checkout must use each locale's singular.
void main() {
  const cases = <String, ({String one, String three})>{
    'en': (one: '1 checkout', three: '3 checkouts'),
    'fr': (one: '1 checkout', three: '3 checkouts'),
    'de': (one: '1 Checkout', three: '3 Checkouts'),
    'es': (one: '1 checkout', three: '3 checkouts'),
    'it': (one: '1 checkout', three: '3 checkout'),
    'nl': (one: '1 checkout', three: '3 checkouts'),
    'pt': (one: '1 checkout', three: '3 checkouts'),
  };

  for (final MapEntry(key: code, value: expected) in cases.entries) {
    test('$code summaryCheckoutCount is singular for 1', () {
      final l10n = lookupAppLocalizations(Locale(code));
      expect(l10n.summaryCheckoutCount(1), expected.one);
      expect(l10n.summaryCheckoutCount(3), expected.three);
    });
  }
}

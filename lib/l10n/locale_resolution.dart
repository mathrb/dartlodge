import 'package:flutter/widgets.dart';

/// Resolves the effective app locale for
/// `MaterialApp.localeListResolutionCallback`.
///
/// [preferred] is the list Flutter hands the callback: `[MaterialApp.locale]`
/// when an explicit language is set, otherwise the device's full ordered
/// language list. The first entry whose language code matches one of
/// [supported] wins, so a device listing `[ja, fr]` gets French rather than
/// stopping at the unsupported first entry. When no entry matches (or the list
/// is empty) it falls back to English.
Locale resolveAppLocale(List<Locale>? preferred, Iterable<Locale> supported) {
  for (final wanted in preferred ?? const <Locale>[]) {
    for (final locale in supported) {
      if (locale.languageCode == wanted.languageCode) return locale;
    }
  }
  return const Locale('en');
}

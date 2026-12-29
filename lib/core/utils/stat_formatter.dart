import 'package:intl/intl.dart';
import 'package:intl/number_symbols.dart';

/// Formats every number shown in the app.
///
/// Decimals and percentages follow the app language (`78,2` and `50 %` in fr):
/// `DartsApp` keeps `Intl.defaultLocale` on it. English is the default.
class StatFormatter {
  static NumberSymbols get _symbols => NumberFormat.decimalPattern().symbols;

  /// [v] with at most [decimals] decimals, without trailing zeros.
  static String _decimal(double v, int decimals) {
    var s = v.toStringAsFixed(decimals);
    if (!s.contains('.')) return s;
    s = s.replaceAll(RegExp(r'0+$'), '');
    s = s.replaceAll(RegExp(r'\.$'), '');
    return s.replaceFirst('.', _symbols.DECIMAL_SEP);
  }

  /// `%`, after a no-break space in the languages that write one (fr, de, es).
  static String get _percent =>
      _symbols.PERCENT_PATTERN.contains(RegExp(r'\s')) ? '\u00A0%' : '%';

  static String fmtDouble(double? v, {int decimals = 1}) =>
      v != null ? _decimal(v, decimals) : '—';

  /// [isRatio] = true means v is 0.0–1.0 and needs ×100.
  /// false means v is already 0–100.
  /// [decimals] controls the precision of the rendered number; trailing zeros
  /// are always stripped, so `fmtPct(0.5, decimals: 0)` → `'50%'`.
  static String fmtPct(double? v, {bool isRatio = true, int decimals = 1}) =>
      v != null
          ? '${_decimal(isRatio ? v * 100 : v, decimals)}$_percent'
          : '—';

  static String fmtInt(int? v) => v != null ? v.toString() : '—';

  /// [fmtInt] for a score that can be negative, with a true minus sign.
  static String fmtScore(int v) => v < 0 ? '−${v.abs()}' : v.toString();

  /// [fmtInt] with the [locale]'s thousands separator (`10,000` in en,
  /// `10.000` in de), for counts that can reach five digits.
  static String fmtIntGrouped(int? v, String locale) =>
      v != null ? NumberFormat.decimalPattern(locale).format(v) : '—';

  static String fmtPerLeg(int total, int legsPlayed) => legsPlayed == 0
      ? '—'
      : _decimal(total / legsPlayed, 1);
}

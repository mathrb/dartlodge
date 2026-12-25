import 'package:flutter/widgets.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';

// Measure-then-step-down sizing for game-board score numerals
// (DESIGN_SYSTEM.md §3.2). Numerals never shrink to fit: a numeral gets the
// largest score token, at most the preferred one, whose widest possible value
// fits its slot. Shared by the X01 and Count-Up spotlight card, the
// opponent chips and the Cricket boards so every board measures the same way.

/// Width of [sample] rendered in [style], with the score-numeral text scaler
/// (numerals ignore the system text size, DESIGN_SYSTEM §13).
double scoreNumeralWidth(BuildContext context, TextStyle style, String sample) {
  final painter = TextPainter(
    text: TextSpan(text: sample, style: style),
    textDirection: Directionality.of(context),
    textScaler: AppTheme.scoreNumeralTextScaler(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The widest numeral a board can show: its widest digit, repeated
/// [minDigits] times or more when one of [values] is longer (1001, Count-Up
/// past 999). Every slot measures the same sample, so slots of the same kind
/// keep the same size, and the size does not jump as a score drops below 100.
String widestScoreNumeral(
  BuildContext context,
  Iterable<int> values, {
  int minDigits = 3,
}) {
  var digits = minDigits;
  for (final v in values) {
    final len = '${v.abs()}'.length;
    if (len > digits) digits = len;
  }
  var widest = '0';
  var widestWidth = 0.0;
  for (var d = 0; d <= 9; d++) {
    // Measured repeated: kerning makes a pair wider or narrower than twice
    // the digit alone.
    final w = scoreNumeralWidth(context, AppTextStyles.scoreMedium, '$d$d$d');
    if (w > widestWidth) {
      widest = '$d';
      widestWidth = w;
    }
  }
  return widest * digits;
}

/// The largest style of [ladder] (ordered largest first), starting at the one
/// whose font size equals [preferred]'s, whose [sample] fits [width]; null when
/// even the ladder's last style does not fit.
TextStyle? fitScoreStyle(
  BuildContext context,
  List<TextStyle> ladder,
  TextStyle preferred,
  String sample,
  double width,
) {
  final start = ladder.indexWhere((s) => s.fontSize == preferred.fontSize);
  for (final style in ladder.skip(start < 0 ? 0 : start)) {
    if (scoreNumeralWidth(context, style, sample) <= width) return style;
  }
  return null;
}

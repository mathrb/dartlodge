import 'dart:io';

import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:flutter/services.dart';

/// Loads the bundled typeface in every weight, so that a test measures text
/// with the metrics a phone gets instead of those of the test font.
Future<void> loadAppFont() async {
  final loader = FontLoader(AppTextStyles.fontFamily);
  for (final weight in ['Medium', 'SemiBold', 'Bold']) {
    final bytes = File(
      'assets/fonts/barlow_semi_condensed/BarlowSemiCondensed-$weight.ttf',
    ).readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

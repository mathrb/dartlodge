// Every weight AppTextStyles asks for must be declared in pubspec.yaml, with
// its file in the repository. A missing one is not an error at run time: the
// engine silently draws the nearest weight.
import 'dart:io';

import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every AppTextStyles weight is bundled', () {
    final source = File('lib/core/utils/app_text_styles.dart')
        .readAsStringSync();
    final used = RegExp(r'FontWeight\.w(\d00)')
        .allMatches(source)
        .map((m) => m.group(1)!)
        .toSet();
    expect(used, isNotEmpty, reason: 'no FontWeight found: did the file move?');

    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- family: ${AppTextStyles.fontFamily}\n'));
    final declared = {
      for (final m in RegExp(
        r'- asset: (assets/fonts/\S+\.ttf)\s+weight: (\d00)',
      ).allMatches(pubspec))
        m.group(2)!: m.group(1)!,
    };

    expect(used.difference(declared.keys.toSet()), isEmpty);
    for (final path in declared.values) {
      expect(File(path).existsSync(), isTrue, reason: '$path is missing');
    }
  });
}

import 'dart:io';

import 'package:dart_lodge/core/feedback/community_link.dart';
import 'package:dart_lodge/core/feedback/contact_us.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/l10n/supported_locales.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the community URL is the frozen page', () {
    // Pinned: this string is baked into every shipped APK, and the page's own
    // header comment forbids moving it. Changing it here strands old installs.
    expect(kDartLodgeCommunityUrl,
        'https://mathrb.github.io/dartlodge/community.html');
  });

  test('lib/ carries no community platform invite', () {
    // The app links only to the project's own page; an invite constant would
    // die with the invite and could never be corrected in a shipped APK.
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      if (text.contains('discord.gg') || text.contains('discord.com/invite')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty);
  });

  group('openCommunityPage', () {
    String? clipboard;

    setUp(() {
      clipboard = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<void> tapWith(WidgetTester tester, UriLauncher launcher) async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: kSupportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => openCommunityPage(context, launcher: launcher),
              child: const Text('go'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    testWidgets('opens the page and copies nothing on success',
        (tester) async {
      Uri? launched;
      await tapWith(tester, (uri) async {
        launched = uri;
        return true;
      });
      expect(launched, Uri.parse(kDartLodgeCommunityUrl));
      expect(clipboard, isNull);
      expect(find.text("Couldn't open a browser. Link copied."), findsNothing);
    });

    testWidgets('copies the link when no browser opens', (tester) async {
      await tapWith(tester, (_) async => false);
      expect(clipboard, kDartLodgeCommunityUrl);
      expect(
          find.text("Couldn't open a browser. Link copied."), findsOneWidget);
    });

    testWidgets('copies the link when launching throws', (tester) async {
      await tapWith(tester, (_) async => throw PlatformException(code: 'x'));
      expect(clipboard, kDartLodgeCommunityUrl);
      expect(
          find.text("Couldn't open a browser. Link copied."), findsOneWidget);
    });
  });
}

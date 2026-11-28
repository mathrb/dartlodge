import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'contact_us.dart';

/// The project's community page.
///
/// FROZEN: this exact URL is baked into every shipped APK, and a shipped APK
/// cannot be corrected, so it must never change. The page is served from
/// `web_extra/landing/community.html`, whose header comment forbids renaming or
/// moving it. Any community platform (Discord or otherwise) is linked from that
/// page, never from the app: a platform invite constant in `lib/` would die
/// with the invite and lock the platform choice into old installs.
const String kDartLodgeCommunityUrl =
    'https://mathrb.github.io/dartlodge/community.html';

Future<bool> _defaultLauncher(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Open [kDartLodgeCommunityUrl] in the browser.
///
/// When nothing can open the URL, it is copied to the clipboard and a snackbar
/// says so, so the tap is never a silent no-op (same shape as
/// [openContactEmail]).
Future<void> openCommunityPage(
  BuildContext context, {
  UriLauncher launcher = _defaultLauncher,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  var launched = false;
  try {
    launched = await launcher(Uri.parse(kDartLodgeCommunityUrl));
  } catch (_) {
    launched = false;
  }
  if (launched) return;
  await Clipboard.setData(const ClipboardData(text: kDartLodgeCommunityUrl));
  messenger.showSnackBar(
    SnackBar(content: Text(l10n.communityLinkCopied)),
  );
}

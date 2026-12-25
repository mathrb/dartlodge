import 'package:dart_lodge/core/feedback/community_link.dart';
import 'package:dart_lodge/core/feedback/contact_email.dart';
import 'package:dart_lodge/core/feedback/contact_us.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/widgets/text_measurer.dart';
import 'package:dart_lodge/features/auto_scorer/presentation/widgets/skippable_footer_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// What the player chose on the pre-send screen.
///
/// [send] false means the share sheet is never opened — the zip stays on the
/// device and nothing leaves it. [dontShowAgain] is the repeat sender saying
/// they know the drill; the caller persists it.
typedef PreSendChoice = ({bool send, bool dontShowAgain});

/// The screen shown before the export is handed to the OS share sheet (#744,
/// design S3).
///
/// Export used to hand a zip straight to the share sheet: no statement of what
/// was inside, no reminder that it holds photographs of the player's board and
/// room, and no destination — so in practice it led nowhere. This says all
/// three, and gives the two-step route to the maintainer.
///
/// **Transport is unchanged**: the share sheet is still what sends the file.
/// This screen only makes the hand-off understandable.
///
/// Riverpod-free like the setup tips (the caller owns the "skip next time"
/// pref); pops a [PreSendChoice], or null when dismissed with the back button
/// — which the caller must read as "do not send".
class AutoScorerPreSendView extends StatefulWidget {
  const AutoScorerPreSendView({
    super.key,
    required this.photoCount,
    required this.sessionCount,
    required this.sizeLabel,
    @visibleForTesting this.communityLauncher,
  });

  /// Training photos in the zip.
  final int photoCount;

  /// Recorded sessions bundled under `sessions/`.
  final int sessionCount;

  /// Pre-formatted size of the zip (the caller formats it, so this stays a
  /// pure widget).
  final String sizeLabel;

  /// Opens the community page; null uses the platform browser. Tests inject a
  /// fake so they never reach the platform channel.
  final UriLauncher? communityLauncher;

  @override
  State<AutoScorerPreSendView> createState() => _AutoScorerPreSendViewState();
}

class _AutoScorerPreSendViewState extends State<AutoScorerPreSendView> {
  bool _dontShowAgain = false;

  Future<void> _copyAddress() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(
        const ClipboardData(text: kDartLodgeContactEmail));
    messenger.showSnackBar(
        SnackBar(content: Text(l10n.autoScorerPreSendAddressCopied)));
  }

  Future<void> _openCommunity() {
    final launcher = widget.communityLauncher;
    return launcher == null
        ? openCommunityPage(context)
        : openCommunityPage(context, launcher: launcher);
  }

  Widget _section(BuildContext context, String title, List<Widget> children) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space4,
        AppSpacing.space3,
        AppSpacing.space4,
        AppSpacing.space2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Its own node: merged with the text below, the whole section would
          // be read as a heading.
          Semantics(
            container: true,
            header: true,
            child: Text(title, style: tt.titleMedium),
          ),
          const SizedBox(height: AppSpacing.space1),
          DefaultTextStyle.merge(
            style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.autoScorerPreSendTitle)),
      // Rows, sliders and choices share one left edge in landscape.
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          children: [
            _section(context, l10n.autoScorerPreSendContentsTitle, [
              Text(l10n.autoScorerPreSendPhotos(widget.photoCount)),
              Text(l10n.autoScorerPreSendSessions(widget.sessionCount)),
              Text(l10n.autoScorerPreSendSize(widget.sizeLabel)),
            ]),
            // The photos are of the player's room, not just their board. Saying
            // so before the share sheet is the whole point of this screen.
            _section(context, l10n.autoScorerPreSendPhotosTitle, [
              Text(l10n.autoScorerPreSendPhotosBody),
            ]),
            // Sessions were counted above but never explained, while the photos
            // beside them were (#763). And what a session does NOT contain is
            // the reassuring half: no images at all, only numbers.
            //
            // Only when there is one to describe: recording sessions is its own
            // opt-in, so for most senders this section would explain a file that
            // is not in their zip.
            if (widget.sessionCount > 0)
              _section(context, l10n.autoScorerPreSendSessionsTitle, [
                Text(l10n.autoScorerPreSendSessionsBody),
              ]),
            _section(context, l10n.autoScorerPreSendWhereTitle, [
              Text(l10n.autoScorerPreSendStep1),
              // The address is interpolated from one constant, and the reason
              // for the Drive detour is stated: without it, players try to
              // e-mail the zip, fail on the attachment limit, and give up.
              Text(l10n.autoScorerPreSendStep2(kDartLodgeContactEmail)),
              _TextLink(
                icon: Icons.copy,
                label: l10n.autoScorerPreSendCopyAddress,
                onPressed: _copyAddress,
              ),
            ]),
            _section(context, l10n.autoScorerPreSendNextTitle, [
              Text(l10n.autoScorerPreSendNextBody),
              // "It reaches the app" leaves the sender with no way to hear when
              // it does: the community page is where that is announced.
              _TextLink(
                icon: Icons.open_in_new,
                label: l10n.autoScorerCommunityTitle,
                onPressed: _openCommunity,
              ),
            ]),
            const SizedBox(height: AppSpacing.space2),
          ],
        ),
      ),
      bottomNavigationBar: SkippableFooterWidget(
        dontShowAgain: _dontShowAgain,
        onChanged: (v) => setState(() => _dontShowAgain = v),
        actions: _PreSendActions(
          onNotNow: () => Navigator.of(
            context,
          ).pop((send: false, dontShowAgain: _dontShowAgain)),
          onShare: () => Navigator.of(
            context,
          ).pop((send: true, dontShowAgain: _dontShowAgain)),
        ),
      ),
    );
  }
}

/// "Not now" beside the main action, or below it when the labels do not fit on
/// one line each.
class _PreSendActions extends StatelessWidget {
  const _PreSendActions({required this.onNotNow, required this.onShare});

  final VoidCallback onNotNow;
  final VoidCallback onShare;

  static const _height = 56.0;
  static const _padding = AppSpacing.space4;
  static const _iconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tt = Theme.of(context).textTheme;
    const padding = EdgeInsets.symmetric(horizontal: _padding);
    final notNow = OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, _height),
        padding: padding,
      ),
      onPressed: onNotNow,
      child: Text(l10n.autoScorerPreSendNotNow, textAlign: TextAlign.center),
    );
    final share = FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, _height),
        padding: padding,
      ),
      onPressed: onShare,
      icon: const Icon(Icons.ios_share, size: _iconSize),
      label: Text(l10n.autoScorerPreSendShare, textAlign: TextAlign.center),
    );
    final measure = TextMeasurer.of(context);
    final needed =
        measure.width(l10n.autoScorerPreSendNotNow, tt.labelLarge) +
        measure.width(l10n.autoScorerPreSendShare, tt.labelLarge) +
        4 * _padding +
        _iconSize +
        2 * AppSpacing.space2;
    return LayoutBuilder(
      builder: (context, constraints) => needed <= constraints.maxWidth
          ? Row(
              spacing: AppSpacing.space2,
              children: [
                notNow,
                Expanded(child: share),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.space2,
              children: [share, notNow],
            ),
    );
  }
}

/// An underlined link on its own line, aligned with the text above it.
class _TextLink extends StatelessWidget {
  const _TextLink({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(padding: EdgeInsets.zero),
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    label: Text(
      label,
      style: const TextStyle(decoration: TextDecoration.underline),
    ),
  );
}

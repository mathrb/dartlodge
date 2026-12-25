import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/widgets/page_footer_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

/// Footer of a page the player can choose not to see again: the "Don't show
/// this again" box above the page's actions.
class SkippableFooterWidget extends StatelessWidget {
  const SkippableFooterWidget({
    super.key,
    required this.dontShowAgain,
    required this.onChanged,
    required this.actions,
  });

  final bool dontShowAgain;
  final ValueChanged<bool> onChanged;
  final Widget actions;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: PageFooterWidget(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckboxListTile(
            value: dontShowAgain,
            onChanged: (v) => onChanged(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            horizontalTitleGap: AppSpacing.space2,
            minTileHeight: 48,
            title: Text(
              AppLocalizations.of(context).autoScorerDontShowAgain,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.space1),
          actions,
        ],
      ),
    ),
  );
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../glossary/stat_glossary_dialog.dart';
import '../glossary/stat_term.dart';
import '../utils/app_spacing.dart';
import '../utils/app_theme.dart';

/// A stat label that advertises a tappable definition: the [label] text
/// followed by a small info glyph. Tapping it opens
/// [showStatGlossaryDialog] for [term] (#719).
///
/// The caller passes the already-cased display string ([label]) so the widget
/// stays casing-agnostic.
class GlossaryTermLabel extends StatelessWidget {
  const GlossaryTermLabel({
    required this.label,
    required this.term,
    this.style,
    this.textAlign,
    this.minTapHeight = 0,
    super.key,
  });

  final String label;
  final StatTerm term;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// Height of the touch area when it must be taller than the text.
  final double minTapHeight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Semantics(
      button: true,
      label: term.title(l10n),
      child: InkWell(
        onTap: () => showStatGlossaryDialog(context, term),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minTapHeight),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Wraps at word boundaries like a plain label, instead of
              // ellipsizing "Checkout-Pu…" at large system text.
              Flexible(
                child: Text(label, style: style, textAlign: textAlign),
              ),
              const SizedBox(width: AppSpacing.space1),
              Icon(Icons.info_outline, size: 14, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// App-wide top header row, 62 dp: the app name (or a page [title]), optional
/// back button, and trailing action slot (DESIGN_SYSTEM.md §7.1).
///
/// Rendered inline as the first child of a page body (Scaffold → SafeArea →
/// scrollable/Column → AppHeader). Not a Scaffold.appBar — pages add SafeArea
/// at the body level so the header inherits the scaffold background and
/// horizontal padding from the parent scrollable.
///
/// [title] — when non-null, the header shows this page title
/// instead of the app name, so sub-pages like Statistics read as titled
/// destinations consistent with Players/History (#599).
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    this.showBack = false,
    this.onBack,
    this.trailing,
    this.title,
  });

  final bool showBack;
  final VoidCallback? onBack;
  final Widget? trailing;
  final String? title;

  static const double _height = 62;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final style = AppTextStyles.headlineMedium.copyWith(color: cs.onSurface);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _height),
      child: Row(
        children: [
          if (showBack)
            IconButton(
              icon: Icon(
                Icons.arrow_back,
                semanticLabel: AppLocalizations.of(context).commonBack,
              ),
              color: cs.onSurface,
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            ),
          Expanded(
            child: Semantics(
              header: true,
              child: title != null
                  ? Text(title!, style: style)
                  // One line, scaled down when the slot is too narrow: at
                  // large system text the word otherwise broke
                  // ("DartLodg" / "e").
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        'DartLodge',
                        maxLines: 1,
                        softWrap: false,
                        style: style,
                      ),
                    ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

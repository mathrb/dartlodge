import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_text_styles.dart';
import '../utils/app_theme.dart';

/// The inside of a modal bottom sheet (DESIGN_SYSTEM.md §7.4): handle, title,
/// content, and an optional action that stays in place below the content.
///
/// The background, the outline and the corners come from the theme. [child]
/// takes the height that is left: give it something that scrolls when it can
/// be taller than the sheet.
class BottomSheetFrameWidget extends StatelessWidget {
  const BottomSheetFrameWidget({
    required this.title,
    required this.child,
    this.titleStyle,
    this.titleTrailing,
    this.childPadding = const EdgeInsets.symmetric(horizontal: _side),
    this.footer,
    super.key,
  });

  final String title;

  /// Defaults to `headlineMedium`.
  final TextStyle? titleStyle;

  /// Short text at the end of the title line, in secondary text: the value the
  /// sheet is about to change.
  final String? titleTrailing;
  final Widget child;
  final EdgeInsetsGeometry childPadding;
  final Widget? footer;

  static const double _side = AppSpacing.space5;
  static const double _handleGap = 15;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Screen readers cannot drag the sheet: for them the handle closes it.
          Semantics(
            container: true,
            button: true,
            label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
            onTap: () => Navigator.maybePop(context),
            child: Center(
              child: Container(
                width: 48,
                height: 5,
                margin: const EdgeInsets.only(top: _handleGap),
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _side,
              18,
              _side,
              AppSpacing.space3,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    // One line, scaled down rather than broken mid-word at
                    // large text sizes (DESIGN_SYSTEM.md §13).
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        title,
                        maxLines: 1,
                        softWrap: false,
                        style: (titleStyle ?? tt.headlineMedium)?.copyWith(
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                if (titleTrailing != null) ...[
                  const SizedBox(width: AppSpacing.space3),
                  Text(
                    titleTrailing!,
                    maxLines: 1,
                    textScaler: AppTheme.scoreNumeralTextScaler(context),
                    style: AppTextStyles.scoreCompact.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Flexible(child: Padding(padding: childPadding, child: child)),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                _side,
                AppSpacing.space4,
                _side,
                _side,
              ),
              child: footer,
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/widgets/page_footer_widget.dart';

/// Body of the pages that create and edit a player: the form, and the button
/// that saves it in the footer.
class PlayerFormLayoutWidget extends StatelessWidget {
  const PlayerFormLayoutWidget({
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    super.key,
  });

  final List<Widget> children;
  final String submitLabel;

  /// Null disables the button.
  final VoidCallback? onSubmit;

  /// Below this height (a phone on its side with the keyboard open) a fixed
  /// footer would hide the field, so the button scrolls with the form.
  static const double _minHeightForFooter = 240;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      onPressed: onSubmit,
      child: Text(submitLabel, textAlign: TextAlign.center),
    );
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final hasFooter = constraints.maxHeight >= _minHeightForFooter;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.space4,
                    vertical: AppSpacing.space3,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...children,
                      if (!hasFooter) ...[
                        const SizedBox(height: AppSpacing.space4),
                        button,
                      ],
                    ],
                  ),
                ),
              ),
              if (hasFooter) PageFooterWidget(child: button),
            ],
          );
        },
      ),
    );
  }
}

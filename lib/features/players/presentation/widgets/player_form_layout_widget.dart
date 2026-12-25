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

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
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
              children: children,
            ),
          ),
        ),
        PageFooterWidget(
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: onSubmit,
            child: Text(submitLabel, textAlign: TextAlign.center),
          ),
        ),
      ],
    ),
  );
}

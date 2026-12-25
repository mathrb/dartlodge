import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';

/// A form control with its label above (DESIGN_SYSTEM.md §7.2).
class LabeledFieldWidget extends StatelessWidget {
  const LabeledFieldWidget({
    required this.label,
    required this.child,
    super.key,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.space2),
        child,
      ],
    );
  }
}

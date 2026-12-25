import 'package:flutter/material.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';

/// Name of the player whose turn it is, on a board (DESIGN_SYSTEM.md §2.4):
/// accent text in the dark theme, white on an accent badge in the light one,
/// where the accent is too close to the text colour to stand out.
class ActivePlayerNameWidget extends StatelessWidget {
  const ActivePlayerNameWidget({required this.name, this.fontSize = 18, super.key});

  final String name;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final badge = theme.brightness == Brightness.light;
    return Container(
      padding: badge
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 1)
          : EdgeInsets.zero,
      decoration: badge
          ? BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            )
          : null,
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.labelMedium.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.25,
          color: badge ? cs.onPrimary : cs.primary,
        ),
      ),
    );
  }
}

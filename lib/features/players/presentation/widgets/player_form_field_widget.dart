import 'package:flutter/material.dart';

import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/widgets/labeled_field_widget.dart';
import 'package:dart_lodge/features/players/domain/validators.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// The name of a player, on the pages that create and edit one.
class PlayerFormFieldWidget extends StatelessWidget {
  const PlayerFormFieldWidget({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    this.error,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final PlayerNameError? error;

  static const int _maxLength = 30;

  String? _errorText(AppLocalizations l10n) => switch (error) {
        PlayerNameError.empty => l10n.playersNameEmpty,
        PlayerNameError.tooLong => l10n.playersNameTooLong,
        PlayerNameError.duplicate => l10n.playersNameExists,
        PlayerNameError.unknown => l10n.playersNameErrorGeneric,
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final error = _errorText(l10n);
    // The label above names the field for screen readers too.
    return MergeSemantics(
      child: LabeledFieldWidget(
        label: l10n.setupPlayerNameLabel,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: true,
          maxLength: _maxLength,
          // The count only matters close to the limit.
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  currentLength < _maxLength * 0.8
                  ? null
                  // Merged into the field, it would have the whole field read
                  // again at each letter while an error shows.
                  : ExcludeSemantics(
                      child: Text(
                        '$currentLength/$maxLength',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
          onChanged: onChanged,
          onSubmitted: (_) => onSubmitted(),
          style: AppTextStyles.titleLarge.copyWith(color: cs.onSurface),
          decoration: InputDecoration(
            error: error == null
                ? null
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: cs.error,
                      ),
                      const SizedBox(width: AppSpacing.space2),
                      Expanded(
                        child: Text(
                          error,
                          style: AppTextStyles.labelMedium.copyWith(
                            color: cs.error,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

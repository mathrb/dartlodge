import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/utils/app_theme.dart';
import 'pulsing_next_button_widget.dart';

/// Bottom bar of a board (DESIGN_SYSTEM.md §7.1): undo, then the main action.
class GameBottomBarWidget extends StatelessWidget {
  const GameBottomBarWidget({
    required this.nextLabel,
    required this.onUndo,
    required this.onNext,
    this.pulseNext = false,
    super.key,
  });

  final String nextLabel;

  /// Null disables the button.
  final VoidCallback? onUndo;

  /// Null disables the button.
  final VoidCallback? onNext;

  /// See [PulsingNextButtonWidget.pulse].
  final bool pulseNext;

  static const double _buttonSize = 56;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final undoLabel = AppLocalizations.of(context).gameUndoLastDart;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          top: BorderSide(color: cs.outline, width: AppTheme.outlineWidth),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  fixedSize: const Size.square(_buttonSize),
                  minimumSize: const Size.square(_buttonSize),
                  padding: EdgeInsets.zero,
                  iconSize: 24,
                ),
                onPressed: onUndo,
                child: Icon(Icons.undo, semanticLabel: undoLabel),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PulsingNextButtonWidget(
                  label: nextLabel,
                  onPressed: onNext,
                  pulse: pulseNext,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

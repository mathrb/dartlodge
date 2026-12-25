import 'package:flutter/material.dart';
import 'package:dart_lodge/core/widgets/app_dialog_widget.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../domain/models/game_state.dart';

/// Mandatory dialog for ambiguous round-cap leg termination — user must pick
/// a winner; dismiss via back/barrier is blocked.
class CapWinnerSelectionDialogWidget extends StatefulWidget {
  const CapWinnerSelectionDialogWidget({
    required this.competitors,
    required this.onSelect,
    super.key,
  });

  final List<CompetitorState> competitors;
  final ValueChanged<String> onSelect;

  @override
  State<CapWinnerSelectionDialogWidget> createState() =>
      _CapWinnerSelectionDialogWidgetState();
}

class _CapWinnerSelectionDialogWidgetState
    extends State<CapWinnerSelectionDialogWidget> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      child: AppDialogWidget(
        title: l10n.gameRoundLimitReached,
        content: l10n.gameNoAutoWinner,
        actions: [
          DialogAction(
            label: l10n.gameSetWinner,
            onPressed: _selectedId == null
                ? null
                : () => widget.onSelect(_selectedId!),
          ),
        ],
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: widget.competitors.map((c) {
            final selected = _selectedId == c.competitorId;
            return ChoiceChip(
              label: Text(c.name),
              selected: selected,
              onSelected: (_) => setState(() => _selectedId = c.competitorId),
            );
          }).toList(),
        ),
      ),
    );
  }
}

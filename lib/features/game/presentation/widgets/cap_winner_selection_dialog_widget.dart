import 'package:flutter/material.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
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
        child: Column(
          children: [
            for (var i = 0; i < widget.competitors.length; i += 2) ...[
              if (i > 0) const SizedBox(height: AppSpacing.space2),
              Row(
                children: [
                  Expanded(child: _option(widget.competitors[i])),
                  const SizedBox(width: AppSpacing.space2),
                  Expanded(
                    child: i + 1 < widget.competitors.length
                        ? _option(widget.competitors[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _option(CompetitorState competitor) {
    final cs = Theme.of(context).colorScheme;
    final selected = _selectedId == competitor.competitorId;
    // Merged, so that the button itself is announced as selected.
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        selected: selected,
        child: OutlinedButton(
          // Selected: the text colour, never the accent (DESIGN_SYSTEM.md §7.2).
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space2),
            textStyle: AppTextStyles.titleMedium,
            backgroundColor: selected ? cs.onSurface : null,
            foregroundColor: selected ? cs.surface : cs.onSurface,
          ),
          onPressed: () =>
              setState(() => _selectedId = competitor.competitorId),
          child: Text(
            competitor.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/app_dialog_widget.dart';

/// Legs won so far, one entry per player, in seat order.
typedef LegStandings = List<({String name, int legs, bool wonLeg})>;

class LegCompleteModalWidget extends StatelessWidget {
  const LegCompleteModalWidget({
    required this.winnerName,
    required this.legNumber,
    required this.onNextLeg,
    this.standings = const [],
    this.onUndo,
    super.key,
  });

  final String winnerName;
  final int legNumber;
  final VoidCallback onNextLeg;

  /// The match score: `Luke 1 – 0 Fallon` for two players, a line per player
  /// for more. Nothing is shown when it is empty or for a player alone.
  final LegStandings standings;

  /// Undoes the leg-winning dart (closing the modal first), which reopens the
  /// won leg mid-turn; the boards wire it to `undoLegWinningDart`, which also
  /// takes back any dart scored into the new leg while the modal was open.
  /// Lets a mis-tap or a camera misread on the deciding dart be corrected.
  /// The action is hidden when null.
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final undo = onUndo;
    return AppDialogWidget(
      title: l10n.gameLegWonBy(legNumber, winnerName),
      actions: [
        if (undo != null)
          DialogAction(
            label: l10n.gameUndoLastDart,
            onPressed: undo,
            autoClose: true,
          ),
        DialogAction(
          label: l10n.gameNextLeg,
          onPressed: onNextLeg,
          autoClose: true,
        ),
      ],
      child: switch (standings.length) {
        0 || 1 => null,
        2 => _TwoPlayers(standings: standings),
        _ => _ManyPlayers(standings: standings),
      },
    );
  }
}

Widget _name(
  BuildContext context,
  ({String name, int legs, bool wonLeg}) player, {
  TextAlign align = TextAlign.start,
}) {
  final cs = Theme.of(context).colorScheme;
  return Text(
    player.name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    style: AppTextStyles.titleMedium.copyWith(
      color: player.wonLeg ? cs.onSurface : cs.onSurfaceVariant,
      fontWeight: player.wonLeg ? FontWeight.w700 : null,
    ),
  );
}

class _TwoPlayers extends StatelessWidget {
  const _TwoPlayers({required this.standings});

  final LegStandings standings;

  @override
  Widget build(BuildContext context) {
    final [first, second] = standings;
    return Row(
      children: [
        Expanded(child: _name(context, first)),
        const SizedBox(width: AppSpacing.space2),
        Text(
          '${StatFormatter.fmtInt(first.legs)} – '
          '${StatFormatter.fmtInt(second.legs)}',
          maxLines: 1,
          softWrap: false,
          textScaler: AppTheme.scoreNumeralTextScaler(context),
          style: AppTextStyles.scoreMedium.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(width: AppSpacing.space2),
        Expanded(child: _name(context, second, align: TextAlign.end)),
      ],
    );
  }
}

class _ManyPlayers extends StatelessWidget {
  const _ManyPlayers({required this.standings});

  final LegStandings standings;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final player in standings)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(child: _name(context, player)),
                const SizedBox(width: AppSpacing.space2),
                Text(
                  StatFormatter.fmtInt(player.legs),
                  textScaler: AppTheme.scoreNumeralTextScaler(context),
                  style: AppTextStyles.scoreCompact.copyWith(
                    color: player.wonLeg ? cs.onSurface : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

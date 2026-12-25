import 'package:flutter/material.dart';
import 'package:dart_lodge/core/widgets/bottom_sheet_frame_widget.dart';
import 'package:dart_lodge/core/widgets/dropdown_field_widget.dart';
import 'package:dart_lodge/core/widgets/labeled_field_widget.dart';
import 'package:dart_lodge/core/widgets/segmented_choice_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
import 'package:dart_lodge/features/game/presentation/utils/config_labels.dart';
import 'package:dart_lodge/features/game/presentation/widgets/config_stepper_widget.dart';

/// A bottom-sheet panel that lets the user adjust game configuration.
/// Uses a copy-on-open (draft) pattern: edits are local until Apply is tapped.
/// Returns the updated [GameConfig] via [Navigator.pop] on Apply, or null on
/// discard (swipe dismiss / barrier tap).
class GameConfigPanel extends StatefulWidget {
  const GameConfigPanel({
    super.key,
    required this.initialConfig,
  });

  final GameConfig initialConfig;

  @override
  State<GameConfigPanel> createState() => _GameConfigPanelState();
}

class _GameConfigPanelState extends State<GameConfigPanel> {
  late GameConfig _draftConfig;

  static const _strategies = ['straight', 'double', 'master'];
  static const _checkoutModes = ['fixed', 'random', 'progressive'];

  static List<String> _strategyLabels(AppLocalizations l10n) =>
      [for (final s in _strategies) x01StrategyLabel(l10n, s)];

  /// Segment value standing for Custom in the X01 Type row. Never a valid
  /// starting score, so it cannot collide with a preset.
  static const int _setSegment = -1;

  /// First value Custom offers when the sheet opens on a preset.
  static const int _defaultCustomScore = 1001;

  /// Whether Custom is the selected X01 Type segment. Kept apart from the score
  /// itself: stepping onto 301/501/701/901 keeps Custom and its stepper shown.
  late bool _customSelected;

  /// Last custom starting score, restored when Custom is selected again.
  late int _customScore;

  @override
  void initState() {
    super.initState();
    _draftConfig = widget.initialConfig;
    final x01 = widget.initialConfig.maybeMap(
      x01: (c) => c,
      orElse: () => null,
    );
    if (x01 != null &&
        !GameConfigurationConstants.isValidX01StartingScore(
          x01.startingScore,
        )) {
      // A stored score off the 201..1501 grid could never start a game, and
      // the stepper would only step between invalid values: snap it.
      _draftConfig = x01.copyWith(
        startingScore: GameConfigurationConstants.nearestX01StartingScore(
          x01.startingScore,
        ),
      );
    }
    final x01Score = _draftConfig.maybeMap(
      x01: (c) => c.startingScore,
      orElse: () => null,
    );
    _customSelected = x01Score != null &&
        !GameConfigurationConstants.x01StartingScores.contains(x01Score);
    _customScore = _customSelected ? x01Score! : _defaultCustomScore;
  }

  void _setCustomScore(X01GameConfig c, int score) {
    setState(() {
      _customScore = score;
      _draftConfig = c.copyWith(startingScore: score);
    });
  }

  // ── Actions ───────────────────────────────────────────────────────────────────

  void _apply() => Navigator.pop(context, _draftConfig);

  bool get _hasChanges => _draftConfig != widget.initialConfig;

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BottomSheetFrameWidget(
      title: l10n.setupGameConfig,
      footer: FilledButton(
        onPressed: _hasChanges ? _apply : null,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        child: Text(l10n.setupApply),
      ),
      child: SingleChildScrollView(
        // With the frame's own gap, the title is as far from the first field as
        // the fields are from each other.
        padding: const EdgeInsets.only(top: AppSpacing.space1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _buildConfigFields(l10n),
        ),
      ),
    );
  }

  List<Widget> _buildConfigFields(AppLocalizations l10n) {
    return _draftConfig.map(
      x01: (c) => _buildX01Fields(l10n, c),
      cricket: (c) => _buildCricketFields(l10n, c),
      aroundTheClock: (c) => _buildAroundTheClockFields(l10n, c),
      shanghai: (c) => _buildShanghaiFields(l10n, c),
      catch40: (_) => [],
      bobs27: (_) => [],
      checkoutPractice: (c) => _buildCheckoutPracticeFields(l10n, c),
      countUp: (c) => _buildCountUpFields(l10n, c),
    );
  }

  /// Two fields side by side. The boxes stay level when one label takes two
  /// lines.
  static Widget _pair(Widget left, Widget right) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: left),
          const SizedBox(width: AppSpacing.space4),
          Expanded(child: right),
        ],
      );

  /// The last row of the X01 and Cricket sheets.
  static Widget _roundsAndLegs(
    AppLocalizations l10n, {
    required int? rounds,
    required int legs,
    required ValueChanged<int?> onRounds,
    required ValueChanged<int> onLegs,
  }) =>
      _pair(
        _NumberField(
          label: l10n.setupSectionRounds,
          value: rounds,
          items: const [null, 10, 15, 20, 25, 50],
          onChanged: onRounds,
        ),
        LabeledFieldWidget(
          label: l10n.setupSectionLegsToWin,
          child: ConfigStepperWidget(
            value: legs,
            min: 1,
            max: 9,
            incrementSemanticLabel: l10n.setupLegsIncrement,
            decrementSemanticLabel: l10n.setupLegsDecrement,
            onDecrement: () => onLegs(legs - 1),
            onIncrement: () => onLegs(legs + 1),
          ),
        ),
      );

  List<Widget> _buildX01Fields(AppLocalizations l10n, X01GameConfig c) {
    return [
      LabeledFieldWidget(
        label: l10n.setupSectionType,
        // Presets plus Custom, which steps over the same range CreateGameUseCase
        // validates, so every value this sheet can return starts a game.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedChoiceWidget<int>(
              values: const [
                ...GameConfigurationConstants.x01StartingScores,
                _setSegment,
              ],
              labels: [
                for (final score in GameConfigurationConstants.x01StartingScores)
                  '$score',
                l10n.setupCustomScore,
              ],
              selected: _customSelected ? _setSegment : c.startingScore,
              onSelected: (v) => setState(() {
                _customSelected = v == _setSegment;
                _draftConfig = c.copyWith(
                  startingScore: _customSelected ? _customScore : v,
                );
              }),
            ),
            if (_customSelected) ...[
              const SizedBox(height: AppSpacing.space2),
              ConfigStepperWidget(
                  value: c.startingScore,
                  min: GameConfigurationConstants.x01MinStartingScore,
                  max: GameConfigurationConstants.x01MaxStartingScore,
                  incrementSemanticLabel: l10n.setupStartingScoreIncrement,
                  decrementSemanticLabel: l10n.setupStartingScoreDecrement,
                  onDecrement: () => _setCustomScore(
                    c,
                    c.startingScore -
                        GameConfigurationConstants.x01StartingScoreStep,
                  ),
                  onIncrement: () => _setCustomScore(
                    c,
                    c.startingScore +
                        GameConfigurationConstants.x01StartingScoreStep,
                  ),
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      LabeledFieldWidget(
        label: l10n.setupSectionInStrategy,
        child: SegmentedChoiceWidget<String>(
          values: _strategies,
          labels: _strategyLabels(l10n),
          selected: c.inStrategy,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(inStrategy: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      LabeledFieldWidget(
        label: l10n.setupSectionOutStrategy,
        child: SegmentedChoiceWidget<String>(
          values: _strategies,
          labels: _strategyLabels(l10n),
          selected: c.outStrategy,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(outStrategy: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      _roundsAndLegs(
        l10n,
        rounds: c.totalRounds,
        legs: c.legsToWin,
        onRounds: (v) =>
            setState(() => _draftConfig = c.copyWith(totalRounds: v)),
        onLegs: (v) => setState(() => _draftConfig = c.copyWith(legsToWin: v)),
      ),
    ];
  }

  List<Widget> _buildCricketFields(AppLocalizations l10n, CricketGameConfig c) {
    return [
      LabeledFieldWidget(
        label: l10n.setupSectionScoring,
        child: SegmentedChoiceWidget<String>(
          values: const ['standard', 'cut-throat', 'no-score'],
          labels: [
            l10n.statsScoringStandard,
            l10n.statsScoringCutThroat,
            l10n.statsScoringNoScore,
          ],
          selected: c.scoring,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(scoring: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      LabeledFieldWidget(
        label: l10n.setupSectionTargets,
        child: SegmentedChoiceWidget<String>(
          values: const ['fixed', 'random', 'crazy'],
          labels: [
            l10n.statsModeFixed,
            l10n.statsModeRandom,
            l10n.statsModeCrazy,
          ],
          selected: c.targetMode,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(targetMode: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      _roundsAndLegs(
        l10n,
        rounds: c.totalRounds,
        legs: c.legsToWin,
        onRounds: (v) =>
            setState(() => _draftConfig = c.copyWith(totalRounds: v)),
        onLegs: (v) => setState(() => _draftConfig = c.copyWith(legsToWin: v)),
      ),
    ];
  }

  List<Widget> _buildAroundTheClockFields(
      AppLocalizations l10n, AroundTheClockGameConfig c) {
    return [
      LabeledFieldWidget(
        label: l10n.setupSectionVariant,
        child: SegmentedChoiceWidget<String>(
          values: const ['standard', 'reverse', 'doublesOnly'],
          labels: [
            l10n.setupAtcStandard,
            l10n.setupAtcReverse,
            l10n.setupAtcDoublesOnly,
          ],
          selected: c.variant,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(variant: v)),
        ),
      ),
    ];
  }

  List<Widget> _buildCheckoutPracticeFields(
      AppLocalizations l10n, CheckoutPracticeGameConfig c) {
    final successes = _NumberField(
      label: l10n.setupSectionTargetSuccesses,
      value: c.targetSuccesses,
      items: const [null, 1, 2, 3, 5, 10, 20],
      onChanged: (v) =>
          setState(() => _draftConfig = c.copyWith(targetSuccesses: v)),
    );
    return [
      // Target mode (#636): fixed value / random range / progressive pyramid.
      LabeledFieldWidget(
        label: l10n.setupSectionCheckoutMode,
        child: SegmentedChoiceWidget<String>(
          values: _checkoutModes,
          labels: [for (final m in _checkoutModes) checkoutModeLabel(l10n, m)],
          selected: c.targetMode,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(targetMode: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      if (c.targetMode == 'fixed')
        _pair(
          _NumberField(
            label: l10n.setupSectionCheckout,
            value: c.fixedTarget,
            items: const [40, 60, 80, 100, 120, 140, 160, 170],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _draftConfig = c.copyWith(fixedTarget: v));
            },
          ),
          successes,
        )
      else ...[
        _pair(
          _NumberField(
            label: l10n.setupSectionFrom,
            value: c.minTarget,
            items: const [2, 40, 60, 80, 100],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _draftConfig = c.copyWith(minTarget: v));
            },
          ),
          _NumberField(
            label: l10n.setupSectionTo,
            value: c.maxTarget,
            items: const [100, 120, 140, 160, 170],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _draftConfig = c.copyWith(maxTarget: v));
            },
          ),
        ),
        const SizedBox(height: AppSpacing.space4),
        if (c.targetMode == 'progressive')
          _pair(
            _NumberField(
              label: l10n.setupSectionStep,
              value: c.progressionStep,
              items: const [5, 10, 15, 20],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _draftConfig = c.copyWith(progressionStep: v));
              },
            ),
            successes,
          )
        else
          successes,
      ],
    ];
  }

  List<Widget> _buildShanghaiFields(AppLocalizations l10n, ShanghaiGameConfig c) {
    return [
      _NumberField(
        label: l10n.setupSectionRounds,
        // `7` is the default on `ShanghaiGameConfig.totalRounds` (the
        // classic Shanghai rule plays the 20→bull set in 7 rounds), so
        // it must be selectable in the dropdown — otherwise the config
        // chip badge ("Shanghai · 7 Rounds") and the picker disagree
        // (#259). Round n targets board number n, and there is no
        // number above 20, so the list stops at 20. A draft that still
        // carries more rounds shows 20, because `DropdownButton` asserts
        // when its value is not one of its items.
        value: c.totalRounds >
                GameConfigurationConstants.shanghaiAllowedRounds.last
            ? GameConfigurationConstants.shanghaiAllowedRounds.last
            : c.totalRounds,
        items: GameConfigurationConstants.shanghaiAllowedRounds,
        onChanged: (v) {
          if (v == null) return;
          setState(() => _draftConfig = c.copyWith(totalRounds: v));
        },
      ),
    ];
  }

  List<Widget> _buildCountUpFields(AppLocalizations l10n, CountUpGameConfig c) {
    return [
      _NumberField(
        label: l10n.setupSectionRounds,
        value: c.totalRounds,
        items: GameConfigurationConstants.countUpAllowedRounds,
        onChanged: (v) {
          if (v == null) return;
          setState(() => _draftConfig = c.copyWith(totalRounds: v));
        },
      ),
    ];
  }
}

// ── Private helpers ───────────────────────────────────────────────────────────

/// Labelled dropdown for a number, or for "no limit" when the value is null.
class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  /// Also names the expander for screen readers, so each dropdown announces
  /// its own field.
  final String label;
  final int? value;
  final List<int?> items;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LabeledFieldWidget(
      label: label,
      child: DropdownFieldWidget<int?>(
        value: value,
        items: items,
        labelOf: (item) => item == null ? '∞' : '$item',
        semanticLabelOf: (item) => item == null ? l10n.setupNoLimit : null,
        expandSemanticLabel: l10n.setupExpandField(label),
        onChanged: onChanged,
      ),
    );
  }
}

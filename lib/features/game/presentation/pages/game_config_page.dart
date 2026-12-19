import 'package:flutter/material.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import 'package:dart_lodge/core/utils/app_colors.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/models/game_config.dart';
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

  /// Segment value standing for SET in the X01 Type row. Never a valid
  /// starting score, so it cannot collide with a preset.
  static const int _setSegment = -1;

  /// First value SET offers when the sheet opens on a preset.
  static const int _defaultCustomScore = 1001;

  /// Whether SET is the selected X01 Type segment. Kept apart from the score
  /// itself: stepping onto 301/501/701/901 keeps SET and its stepper shown.
  late bool _customSelected;

  /// Last custom starting score, restored when SET is selected again.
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
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Container(
                    width: 48,
                    height: 6,
                    decoration: BoxDecoration(
                      color: cs.outlineVariant.withValues(alpha: 0.4),
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusFull),
                    ),
                  ),
                ),
              ),
            ),
            // Scales down on one line rather than breaking mid-word at
            // large text sizes (DESIGN_SYSTEM §13).
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l10n.setupGameConfig,
                maxLines: 1,
                softWrap: false,
                style: tt.headlineMedium?.copyWith(
                  color: cs.onSurface,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.space4),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ..._buildConfigFields(l10n),
                    const SizedBox(height: AppSpacing.space6),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.space4),
            FilledButton(
              onPressed: _hasChanges ? _apply : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: cs.primaryFixed,
                foregroundColor: AppColors.onPrimaryFixed,
                disabledBackgroundColor: cs.surfaceContainerLow,
                disabledForegroundColor:
                    cs.onSurfaceVariant.withValues(alpha: AppTheme.opacityDisabled),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(AppTheme.radiusXLarge),
                ),
              ),
              child: Text(l10n.setupApply),
            ),
          ],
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

  List<Widget> _buildX01Fields(AppLocalizations l10n, X01GameConfig c) {
    return [
      _FieldSection(
        label: l10n.setupSectionType,
        // Presets plus SET. SET steps over the same range CreateGameUseCase
        // validates, so every value this sheet can return starts a game.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SegmentedOptionGroup<int>(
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
              _StepperContainer(
                child: ConfigStepperWidget(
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
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      _FieldSection(
        label: l10n.setupSectionInStrategy,
        child: _SegmentedOptionGroup<String>(
          values: const ['straight', 'double', 'master'],
          labels: const ['STRAIGHT', 'DOUBLE', 'MASTER'],
          selected: c.inStrategy,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(inStrategy: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      _FieldSection(
        label: l10n.setupSectionOutStrategy,
        child: _SegmentedOptionGroup<String>(
          values: const ['straight', 'double', 'master'],
          labels: const ['STRAIGHT', 'DOUBLE', 'MASTER'],
          selected: c.outStrategy,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(outStrategy: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _FieldSection(
              label: l10n.setupSectionRounds,
              child: _RoundsDropdown(
                fieldLabel: l10n.setupSectionRounds,
                value: c.totalRounds,
                items: const [null, 10, 15, 20, 25, 50],
                onChanged: (v) =>
                    setState(() => _draftConfig = c.copyWith(totalRounds: v)),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.space4),
          Expanded(
            child: _FieldSection(
              label: l10n.setupSectionLegsToWin,
              child: _StepperContainer(
                child: ConfigStepperWidget(
                  value: c.legsToWin,
                  min: 1,
                  max: 9,
                  incrementSemanticLabel: l10n.setupLegsIncrement,
                  decrementSemanticLabel: l10n.setupLegsDecrement,
                  onDecrement: () => setState(
                    () =>
                        _draftConfig = c.copyWith(legsToWin: c.legsToWin - 1),
                  ),
                  onIncrement: () => setState(
                    () =>
                        _draftConfig = c.copyWith(legsToWin: c.legsToWin + 1),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildCricketFields(AppLocalizations l10n, CricketGameConfig c) {
    return [
      _FieldSection(
        label: l10n.setupSectionScoring,
        child: _SegmentedOptionGroup<String>(
          values: const ['standard', 'cut-throat', 'no-score'],
          labels: const ['STANDARD', 'CUT-THROAT', 'NO SCORE'],
          selected: c.scoring,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(scoring: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      _FieldSection(
        label: l10n.setupSectionTargets,
        child: _SegmentedOptionGroup<String>(
          values: const ['fixed', 'random', 'crazy'],
          labels: const ['FIXED', 'RANDOM', 'CRAZY'],
          selected: c.targetMode,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(targetMode: v)),
        ),
      ),
      const SizedBox(height: AppSpacing.space4),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _FieldSection(
              label: l10n.setupSectionRounds,
              child: _RoundsDropdown(
                fieldLabel: l10n.setupSectionRounds,
                value: c.totalRounds,
                items: const [null, 10, 15, 20, 25, 50],
                onChanged: (v) =>
                    setState(() => _draftConfig = c.copyWith(totalRounds: v)),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.space4),
          Expanded(
            child: _FieldSection(
              label: l10n.setupSectionLegsToWin,
              child: _StepperContainer(
                child: ConfigStepperWidget(
                  value: c.legsToWin,
                  min: 1,
                  max: 9,
                  incrementSemanticLabel: l10n.setupLegsIncrement,
                  decrementSemanticLabel: l10n.setupLegsDecrement,
                  onDecrement: () => setState(
                    () => _draftConfig =
                        c.copyWith(legsToWin: c.legsToWin - 1),
                  ),
                  onIncrement: () => setState(
                    () => _draftConfig =
                        c.copyWith(legsToWin: c.legsToWin + 1),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildAroundTheClockFields(
      AppLocalizations l10n, AroundTheClockGameConfig c) {
    return [
      _FieldSection(
        label: l10n.setupSectionVariant,
        child: _SegmentedOptionGroup<String>(
          values: const ['standard', 'reverse', 'doublesOnly'],
          labels: const ['STANDARD', 'REVERSE', 'DOUBLES ONLY'],
          selected: c.variant,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(variant: v)),
        ),
      ),
    ];
  }

  List<Widget> _buildCheckoutPracticeFields(
      AppLocalizations l10n, CheckoutPracticeGameConfig c) {
    return [
      // Target mode (#636): fixed value / random range / progressive pyramid.
      _FieldSection(
        label: l10n.setupSectionCheckoutMode,
        child: _SegmentedOptionGroup<String>(
          values: const ['fixed', 'random', 'progressive'],
          labels: [
            l10n.checkoutModeFixed,
            l10n.checkoutModeRandom,
            l10n.checkoutModeProgressive,
          ],
          selected: c.targetMode,
          onSelected: (v) =>
              setState(() => _draftConfig = c.copyWith(targetMode: v)),
        ),
      ),
      if (c.targetMode == 'fixed')
        _FieldSection(
          label: l10n.setupSectionCheckout,
          child: _RoundsDropdown(
            fieldLabel: l10n.setupSectionCheckout,
            value: c.fixedTarget,
            items: const [40, 60, 80, 100, 120, 140, 160, 170],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _draftConfig = c.copyWith(fixedTarget: v));
            },
          ),
        )
      else ...[
        Row(
          children: [
            Expanded(
              child: _FieldSection(
                label: l10n.setupSectionFrom,
                child: _RoundsDropdown(
                  fieldLabel: l10n.setupSectionFrom,
                  value: c.minTarget,
                  items: const [2, 40, 60, 80, 100],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _draftConfig = c.copyWith(minTarget: v));
                  },
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.space2),
            Expanded(
              child: _FieldSection(
                label: l10n.setupSectionTo,
                child: _RoundsDropdown(
                  fieldLabel: l10n.setupSectionTo,
                  value: c.maxTarget,
                  items: const [100, 120, 140, 160, 170],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _draftConfig = c.copyWith(maxTarget: v));
                  },
                ),
              ),
            ),
          ],
        ),
        if (c.targetMode == 'progressive')
          _FieldSection(
            label: l10n.setupSectionStep,
            child: _RoundsDropdown(
              fieldLabel: l10n.setupSectionStep,
              value: c.progressionStep,
              items: const [5, 10, 15, 20],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _draftConfig = c.copyWith(progressionStep: v));
              },
            ),
          ),
      ],
      _FieldSection(
        label: l10n.setupSectionTargetSuccesses,
        child: _RoundsDropdown(
          fieldLabel: l10n.setupSectionTargetSuccesses,
          value: c.targetSuccesses,
          items: const [null, 1, 2, 3, 5, 10, 20],
          onChanged: (v) {
            setState(() => _draftConfig = c.copyWith(targetSuccesses: v));
          },
        ),
      ),
    ];
  }

  List<Widget> _buildShanghaiFields(AppLocalizations l10n, ShanghaiGameConfig c) {
    return [
      _FieldSection(
        label: l10n.setupSectionRounds,
        child: _RoundsDropdown(
          fieldLabel: l10n.setupSectionRounds,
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
      ),
    ];
  }

  List<Widget> _buildCountUpFields(AppLocalizations l10n, CountUpGameConfig c) {
    return [
      _FieldSection(
        label: l10n.setupSectionRounds,
        child: _RoundsDropdown(
          fieldLabel: l10n.setupSectionRounds,
          value: c.totalRounds,
          items: GameConfigurationConstants.countUpAllowedRounds,
          onChanged: (v) {
            if (v == null) return;
            setState(() => _draftConfig = c.copyWith(totalRounds: v));
          },
        ),
      ),
    ];
  }
}

// ── Private helpers ───────────────────────────────────────────────────────────

class _FieldSection extends StatelessWidget {
  const _FieldSection({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: tt.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: AppSpacing.space2),
        child,
      ],
    );
  }
}

class _SegmentedOptionGroup<T> extends StatelessWidget {
  const _SegmentedOptionGroup({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
      ),
      child: Row(
        children: [
          for (int i = 0; i < values.length; i++)
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                child: Material(
                  color: values[i] == selected
                      ? cs.primaryFixed
                      : Colors.transparent,
                  child: InkWell(
                    onTap: () => onSelected(values[i]),
                    splashColor: cs.primaryFixed.withValues(alpha: AppTheme.opacityKineticIconBackground),
                    highlightColor: cs.primaryFixed.withValues(alpha: 0.08),
                    child: SizedBox(
                      height: 48,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Center(
                          // Scales down rather than clipping when many
                          // segments share the row at large text sizes.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[i],
                              style: tt.labelMedium?.copyWith(
                                color: values[i] == selected
                                    ? AppColors.onPrimaryFixed
                                    : cs.onSurfaceVariant,
                              ),
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StepperContainer extends StatelessWidget {
  const _StepperContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: AppTheme.opacityGhostBorderLight),
        ),
      ),
      child: Center(child: child),
    );
  }
}

class _RoundsDropdown extends StatelessWidget {
  const _RoundsDropdown({
    required this.fieldLabel,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  /// The label of the [_FieldSection] this dropdown sits in (ROUNDS,
  /// CHECKOUT, FROM, ...). Names the expander for screen readers, so each
  /// dropdown announces its own field rather than "rounds" for all of them.
  final String fieldLabel;
  final int? value;
  final List<int?> items;
  final ValueChanged<int?> onChanged;

  /// The section captions are all caps (ROUNDS, TO); screen readers may spell
  /// short all-caps words letter by letter, so speak them in sentence case.
  static String _sentenceCase(String label) => label.isEmpty
      ? label
      : label[0].toUpperCase() + label.substring(1).toLowerCase();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: AppTheme.opacityGhostBorderLight),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: value,
          isExpanded: true,
          icon: Icon(
            Icons.expand_more,
            color: cs.primaryFixed,
            semanticLabel: l10n.setupExpandField(_sentenceCase(fieldLabel)),
          ),
          dropdownColor: cs.surfaceContainerLow,
          style: tt.bodyLarge?.copyWith(color: cs.onSurface),
          items: items
              .map(
                (item) => DropdownMenuItem<int?>(
                  value: item,
                  child: item == null
                      ? Text('∞', semanticsLabel: l10n.setupNoLimit)
                      : Text('$item'),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

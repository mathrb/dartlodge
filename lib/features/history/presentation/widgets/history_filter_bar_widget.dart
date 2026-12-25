import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dart_lodge/core/utils/app_spacing.dart';
import 'package:dart_lodge/core/utils/app_text_styles.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/core/widgets/text_measurer.dart';
import 'package:dart_lodge/features/history/presentation/widgets/game_summary_card_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

/// Floor passed to `showDateRangePicker.firstDate`. Chosen pragmatically
/// as "before any game in this app could plausibly exist" — DartLodge
/// shipped its first build in 2026 and no migration brings in older
/// data, so 2020 is comfortably below the earliest possible game date.
/// Kept as a single named constant rather than a magic literal so a
/// future "tie firstDate to the earliest persisted game" provider can
/// replace this site without code-archaeology.
final DateTime _kFilterFirstDate = DateTime(2020);

/// The filters of the history list: game type and period, side by side while
/// their values fit, one above the other otherwise.
class HistoryFilterBarWidget extends StatelessWidget {
  final GameType? selectedGameType;
  final DateTime? selectedDateFrom;
  final DateTime? selectedDateTo;
  final ValueChanged<GameType?> onGameTypeChanged;
  final void Function(DateTime?, DateTime?) onDateRangeChanged;

  const HistoryFilterBarWidget({
    required this.selectedGameType,
    required this.selectedDateFrom,
    required this.selectedDateTo,
    required this.onGameTypeChanged,
    required this.onDateRangeChanged,
    super.key,
  });

  /// "1–7 Dec", or both months when they differ. The year is written unless
  /// both ends are in the current one.
  static String rangeLabel(BuildContext context, DateTime from, DateTime to) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final thisYear = DateTime.now().year;
    if (from.year != thisYear || to.year != thisYear) {
      final format = DateFormat.yMMMd(locale);
      final end = format.format(to);
      return DateUtils.isSameDay(from, to)
          ? end
          : '${format.format(from)} – $end';
    }
    final end = DateFormat('d MMM', locale).format(to);
    if (DateUtils.isSameDay(from, to)) return end;
    if (DateUtils.isSameMonth(from, to)) {
      return '${DateFormat('d', locale).format(from)}–$end';
    }
    return '${DateFormat('d MMM', locale).format(from)} – $end';
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final initial = (selectedDateFrom != null && selectedDateTo != null)
        ? DateTimeRange(start: selectedDateFrom!, end: selectedDateTo!)
        : null;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: _kFilterFirstDate,
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: initial,
      // A chosen day is a selected option, not an accent (DESIGN_SYSTEM §2).
      // The picker draws today with the primary colour whatever its theme.
      builder: (context, child) {
        final theme = Theme.of(context);
        final cs = theme.colorScheme;
        return Theme(
          data: theme.copyWith(
            colorScheme: cs.copyWith(
              primary: cs.onSurface,
              onPrimary: cs.surface,
              secondaryContainer: cs.surfaceContainer,
              onSecondaryContainer: cs.onSurface,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      onDateRangeChanged(picked.start, picked.end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final from = selectedDateFrom;
    final to = selectedDateTo;
    final hasRange = from != null && to != null;
    final type = selectedGameType;
    final typeValue = type == null
        ? l10n.historyFilterAll
        : GameSummaryCardWidget.gameTypeName(type);
    final rangeValue = hasRange
        ? rangeLabel(context, from, to)
        : l10n.historyFilterAnyDate;

    final typeField = MenuAnchor(
      menuChildren: [
        for (final option in <GameType?>[null, ...GameType.values])
          MenuItemButton(
            onPressed: () => onGameTypeChanged(option),
            leadingIcon: Icon(
              Icons.check,
              color: option == type ? null : Colors.transparent,
            ),
            style: MenuItemButton.styleFrom(
              minimumSize: const Size(200, 48),
              textStyle: AppTextStyles.bodyLarge,
            ),
            child: Semantics(
              selected: option == type,
              child: Text(
                option == null
                    ? l10n.historyFilterAll
                    : GameSummaryCardWidget.gameTypeName(option),
              ),
            ),
          ),
      ],
      builder: (context, controller, _) => _FilterField(
        label: l10n.historyFilterGameType,
        value: typeValue,
        trailing: const Icon(Icons.expand_more, size: _FilterField.iconSize),
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
    final rangeField = _FilterField(
      label: l10n.historyFilterDateRange,
      value: rangeValue,
      trailing: hasRange
          ? IconButton(
              icon: const Icon(Icons.close, size: _FilterField.iconSize),
              tooltip: l10n.historyFilterDateClear,
              onPressed: () => onDateRangeChanged(null, null),
            )
          : const Icon(
              Icons.calendar_today_outlined,
              size: _FilterField.iconSize,
            ),
      onTap: () => _pickDateRange(context),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space4,
        AppSpacing.space1,
        AppSpacing.space4,
        AppSpacing.space3,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 10.0;
          final measure = TextMeasurer.of(context);
          final half = (constraints.maxWidth - gap) / 2;
          final sideBySide =
              _FilterField.minWidth(
                    measure,
                    l10n.historyFilterGameType,
                    typeValue,
                  ) <=
                  half &&
              _FilterField.minWidth(
                    measure,
                    l10n.historyFilterDateRange,
                    rangeValue,
                    hasButton: hasRange,
                  ) <=
                  half;
          if (!sideBySide) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                typeField,
                const SizedBox(height: gap),
                rangeField,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: typeField),
              const SizedBox(width: gap),
              Expanded(child: rangeField),
            ],
          );
        },
      ),
    );
  }
}

/// An outlined button that shows the name of a filter above its value.
class _FilterField extends StatelessWidget {
  const _FilterField({
    required this.label,
    required this.value,
    required this.trailing,
    required this.onTap,
  });

  final String label;
  final String value;

  /// An icon, or a 48 dp button of its own.
  final Widget trailing;
  final VoidCallback onTap;

  static const double iconSize = 22;
  static const double _height = 54;
  static const double _start = AppSpacing.space3;

  static const TextStyle _labelStyle = AppTextStyles.labelSmall;
  static final TextStyle _valueStyle = AppTextStyles.labelMedium.copyWith(
    height: 1.2,
  );

  /// Narrowest field that shows both texts in full.
  static double minWidth(
    TextMeasurer measure,
    String label,
    String value, {
    bool hasButton = false,
  }) {
    final labelWidth = measure.width(label, _labelStyle);
    final valueWidth = measure.width(value, _valueStyle);
    return (labelWidth > valueWidth ? labelWidth : valueWidth).ceilToDouble() +
        _start +
        (hasButton ? 48 : iconSize + _start + AppSpacing.space1) +
        2 * AppTheme.outlineWidth;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final trailing = this.trailing;
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        side: BorderSide(color: cs.outline, width: AppTheme.outlineWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _height),
        child: Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: _height,
                    minWidth: double.infinity,
                  ),
                  alignment: AlignmentDirectional.centerStart,
                  padding: const EdgeInsetsDirectional.only(
                    start: _start,
                    end: iconSize + _start,
                    top: AppSpacing.space1,
                    bottom: AppSpacing.space1,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: _labelStyle.copyWith(color: cs.onSurfaceVariant),
                      ),
                      Text(
                        value,
                        style: _valueStyle.copyWith(color: cs.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (trailing is Icon)
              IgnorePointer(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: _start),
                  child: trailing,
                ),
              )
            else
              trailing,
          ],
        ),
      ),
    );
  }
}

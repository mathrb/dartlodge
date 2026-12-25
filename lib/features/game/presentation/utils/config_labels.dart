import '../../../../l10n/gen/app_localizations.dart';

/// Labels for the option values of a `GameConfig`, shared by the variant
/// picker, the configuration summary and the configuration sheet. The Cricket
/// variant name shown everywhere else is `cricketVariantLabel()`.

/// X01 in or out strategy: `straight`, `double` or `master`.
String x01StrategyLabel(AppLocalizations l10n, String strategy) =>
    switch (strategy) {
      'double' => l10n.setupStrategyDouble,
      'master' => l10n.setupStrategyMaster,
      _ => l10n.setupStrategyStraight,
    };

/// Around the Clock variant: `standard`, `reverse` or `doublesOnly`.
String atcVariantLabel(AppLocalizations l10n, String variant) =>
    switch (variant) {
      'reverse' => l10n.setupAtcReverse,
      'doublesOnly' => l10n.setupAtcDoublesOnly,
      _ => l10n.setupAtcStandard,
    };

/// Checkout Practice target mode: `fixed`, `random` or `progressive`.
String checkoutModeLabel(AppLocalizations l10n, String mode) => switch (mode) {
      'random' => l10n.checkoutModeRandom,
      'progressive' => l10n.checkoutModeProgressive,
      _ => l10n.checkoutModeFixed,
    };

---
paths:
  - "lib/**/presentation/**"
  - "lib/core/widgets/**"
  - "lib/app/**"
  - "test/**/presentation/**"
  - "docs/design/**"
  - "docs/UI_SCREEN_FLOWS*.md"
  - "lib/core/utils/app_*.dart"
  - "lib/core/utils/chalk.dart"
  - "test/core/widgets/**"
---

# UI, design tokens & navigation rules

> Loaded automatically by Claude Code when a file matching `paths` is opened. Other agents: open it from CLAUDE.md's Rules Index.

### Game config is edited in a bottom sheet, not a page
X01/Cricket in/out strategy, legs-to-win, and starting score are set via the configuration summary → `GameConfigPanel` bottom sheet on the player-selection screen (`Apply` commits). `GameConfigPage` exists but is unwired (and there is no "Custom" variant tile — it was removed pre-1.0, #684). The `Legs to win` `ConfigStepperWidget` +/- icon buttons carry localized `semanticLabel`s (`setupLegsIncrement`/`setupLegsDecrement`, #666 fixed); the X01 configuration summary surfaces `legsToWin` as a localized `setupLegsCount` segment, matching Cricket (#667 fixed). (E2E driving notes: `docs/E2E_REGRESSION.md` § Authoring specs.) Option names come from the ARB files, through `presentation/utils/config_labels.dart` when several places show them; darts terms that players use in English (Straight, Double, Master, Standard and Reverse of Around the Clock, Cut-Throat, Crazy) keep that value in every language, as in the rules texts. The Cricket variant name (`cricketVariantLabel()`) is a game name and stays English.

### Dart pickers: one per scoring mode (#799)
Entering and correcting a dart use the same picker within a scoring mode:
- **Camera-first (auto-scoring on):** the dart band's "+" (missed dart) and recorded-dart taps both open the full board via `ManualScoringInput`, so they follow the Simplified scoring keypad setting. This holds on X01, Count-Up and every practice game (`PracticeInputButtonsWidget(fullBoard: true)`). Cricket keeps its own target-scoped sheets.
- **Manual:** tapping a recorded status-bar dart of the current turn (until NEXT ROUND) opens the game's live-entry picker. That is the MISS/S/D/T bar for ATC and Shanghai (Doubles-Only S/T lock kept), the doubles bar for Bob's 27, or the keypad for X01, Count-Up, Catch 40 and Checkout. An ATC correction bar shows the target that dart was thrown at (`ActivePracticeNotifier.targetBeforeTurnDart`), not the live, already-advanced one.

### Colors
Always use themed color tokens from `docs/design/DESIGN_SYSTEM.md`. Never hardcode color values directly in widgets.

### DESIGN_SYSTEM specifics the review repeatedly catches
- Waiting players' scores use `cs.onSurfaceVariant`, the active one `cs.onSurface`, except on a solid accent fill (DESIGN_SYSTEM §2.4). Accent text goes through `AppTheme.accentForeground(context)` / `AppTheme.boardAccent(context)`.
- Score numerals never scale or wrap: constrain the container, never wrap a score in `FittedBox(scaleDown)`. They also ignore the user's text scale (`textScaler: AppTheme.scoreNumeralTextScaler(context)`, `maxLines: 1`, `softWrap: false`, DESIGN_SYSTEM §13). One sanctioned exception (#801), which scales a whole block, never a numeral on its own: `CameraFirstBody` scales its content block as a last resort once the camera is at its floor (scores never scroll off).
- Lines are chalk in the dark theme and straight in the light one: draw them with `AppTheme.lines` / `outlinedShapeOf` / `tableLines` / `drawingStroke`, never with a bare `Border` or `RoundedRectangleBorder(side: …)` (DESIGN_SYSTEM §2.5). Something faint uses `outlineVariant`; `outline` is white on slate. A block (card, key, chip, badge) goes through `AppTheme.blockDecoration` / `blockColor` + `blockShape`, never a `surfaceContainer` fill: it is a chalk frame in the dark theme and a tone in the light one.
- The accent is reserved for the uses listed in DESIGN_SYSTEM P4; a selected option uses the solid text colour; sentence case; no shadow, gradient or avatar.

### Navigation — `context.go()` vs `context.push()`
`context.go()` REPLACES the entire route stack — Android's physical back button then has nothing to pop and exits the app. Use `context.push()` for any forward navigation that should be back-poppable (Home → Stats/History/Players/Settings, list → detail, etc.). Reserve `context.go()` for intentional stack resets: game completion → home, post-deletion redirects, deep-link landing pages. If a screen MUST be reached via `go()` (e.g. the variant selection flow), wrap its body in `PopScope(canPop: false, onPopInvokedWithResult: (didPop, _) { if (!didPop) context.go(GameRoutes.home); })` like `variant_selection_page.dart` does, so the Android back button still works.

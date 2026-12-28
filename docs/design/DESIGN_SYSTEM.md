# Design System — DartLodge

**Themes:** Ardoise (dark), Encre (light)
**Last updated:** 2026-12-26
**Status:** In force

> Read colours, text styles and radii from the theme (§14), never from literals. Section numbers are stable because code comments cite them.

---

## 1. Overview & Principles

The app looks like the scoreboard next to a dartboard: chalk on slate in the dark theme, ink on pale paper in the light one. One typeface, flat surfaces, thin outlines, large numerals. The lines of the dark theme are drawn by hand, in white chalk (§2.5); its text and figures stay crisp, because the main reader stands 2.4 m away with darts in hand.

Both themes have the same layout and the same roles. Only the values in §2 differ, plus the few treatments listed in §2.4. The theme preference (light, system, dark) is persisted via `settingsProvider`.

### P1 — Structure comes from outlines and tone
Group content with a block, a 1.5 dp outline, or a divider between rows. A **block** (highlighted card, key, chip, badge) is a chalk frame in the dark theme and a tone fill in the light one, never both (§2.5). No shadow, gradient, glow or blur, anywhere.

### P2 — Small radii
4 dp for keys and badges, 6 dp for almost everything else (§6). No pill-shaped button, chip or card.

### P3 — State is always visible
The active player, the current score, the darts of the visit and the checkout are on screen at all times during play. State is never conveyed by colour alone: it also has a position, a fill, a label or an icon.

### P4 — The accent is rare
The accent (`primary`: yellow on slate, deep green on paper) means exactly four things:

1. whose turn it is and what that player scores (name, visit total, first in the line-up), or who won and what was won (badge, main figure, trophy; not in the history list, where every row has a winner);
2. a checkout;
3. the main action of the screen, at most one filled accent button;
4. on a chart or a dartboard drawing, what to look at: latest value, target, impacts.

A **selected option** is not an accent: it uses the solid text colour (chalk or ink) with the background colour as its text.

### P5 — The camera comes first
On a board with auto-scoring, the preview is the detector. It stays visible, at least 140 dp high, and the screen never scrolls (§7.5). The feature is always labelled "beta".

---

## 2. Color Tokens

### 2.1 Dark Palette — Ardoise

| Role | `ColorScheme` | Hex | Contrast on background / tone |
|---|---|---|---|
| Background | `surface` | `#22302E` | |
| Tone: drawings, progress tracks, open dropdown list | `surfaceContainer` and its variants | `#2D3D3A` | |
| Text, chalk | `onSurface` | `#FFFFFF` | 13.7 / 11.4 |
| Secondary text | `onSurfaceVariant` | `#CBD5D1` | 9.1 / 7.6 |
| Outline, divider | `outline` | `#FFFFFF` | 13.7 / 11.4 |
| Faint: dots, faded marks, idle tracks and frames | `outlineVariant` | `#6F827E` | 3.4 / 2.8 |
| Accent | `primary` | `#FFD94F` | 10.0 / 8.3 |
| Text on accent | `onPrimary` | `#22302E` | 10.0 on accent |
| Error, danger, Miss | `error` | `#FFB0A3` | 7.8 / 6.5 |
| Text on error | `onError` | `#22302E` | 7.8 on error |
| Camera area | `AppColors.cameraArea` | `#1B2725` | |
| Success, detection OK | `AppColors.success` | `#8FD6B4` | 8.1 / 6.8 |

### 2.2 Light Palette — Encre

| Role | `ColorScheme` | Hex | Contrast on background / tone |
|---|---|---|---|
| Background | `surface` | `#F6F9F8` | |
| Tone: cards, keys, chips | `surfaceContainer` and its variants | `#DFE9E5` | |
| Text | `onSurface` | `#17302B` | 13.3 / 11.3 |
| Secondary text | `onSurfaceVariant` | `#4A625B` | 6.2 / 5.3 |
| Outline, divider | `outline`, `outlineVariant` | `#7A938B` | 3.1 / 2.7 |
| Accent | `primary` | `#1F4A41` | 9.4 / 8.0 |
| Text on accent | `onPrimary` | `#FFFFFF` | 9.9 on accent |
| Error, danger, Miss | `error` | `#B3261E` | 6.2 / 5.3 |
| Text on error | `onError` | `#F6F9F8` | 6.2 on error |
| Camera area | `AppColors.cameraArea` | `#DFE9E5` | |
| Success, detection OK | `AppColors.success` | `#1F6B4F` | 6.1 / 5.2 |

Yellow is never text, nor a thin line, on a light background: it cannot reach the contrast minimum.

### 2.3 Surface Hierarchy

There are two levels, and only two: background and tone. In the dark theme the tone never makes a block: it stays inside drawings (dartboards), under progress bars and behind the open list of a dropdown. A dialog, sheet or menu uses the background colour with a 1.5 dp outline, over the scrim (`rgba(10, 18, 16, 0.6)`, no blur). All the `surfaceContainer*` roles resolve to the tone, so that a Material default never introduces a third grey.

The Encre outline and the faint colour are below 3:1 on the tone, so a line drawn with them on a tone fill cannot be the only sign that something is interactive. State indicators drawn on tone or on the camera area use `onSurfaceVariant` instead.

**Other Material roles.** They have no colour of their own: `primaryFixed`, `primaryFixedDim` and `primaryContainer` resolve to the accent, `onPrimaryFixed` and `onPrimaryContainer` to `onPrimary`; `secondary` to `onSurface` and `onSecondary` to `surface`; `secondaryContainer` and `errorContainer` to the tone, with `onSurface` and `error` on them; `inverseSurface` to `onSurface`.

### 2.4 Treatments that differ between themes

| Element | Ardoise | Encre |
|---|---|---|
| Active player's name on a board | accent text, no fill | white on an accent badge (`radiusSmall`, padding 8h / 1v) |
| Lines | hand-drawn chalk (§2.5) | straight, rounded corners |
| Block: highlighted card, key, chip, badge, thrown dart | chalk frame, no fill | tone fill, no outline |
| Active row or column (Cricket) | yellow chalk frame around the whole row or column, no fill; name and score in accent and text colours | solid accent fill; name `#FFDD6E`, score and marks `#FFFFFF`, secondary `#BAD0C8`, dots and faded marks `#7FA196`. No `onSurface` text or mark on this fill |
| Number closed by everybody (Cricket) | marks faded to `outlineVariant`, one white chalk bar across them, never across the number; number and dots `#8FA09B`, secondary text in a correction | marks faded, number struck through |
| Checkout route (camera-first band) | accent text | text colour on `#FFE27A`, `radiusSmall` |
| Visit total | accent | accent |

Contrast: 5.0:1 for a closed number on slate; 7.5:1 for the yellow name and 6.1:1 for secondary text on the green row; 11.0:1 for the route on yellow, 10.0:1 for the yellow route on slate.

### 2.5 Outlines

- Structural: 1.5 dp solid `outline`. Never lower its opacity.
- Keypad keys: 1 dp `outline`, all alike in the dark theme. Thinner than a card, because a full keypad has 63 of them.
- Disabled button or locked achievement: 1.5 dp `outlineVariant`. In the dark theme a faint block is always one of these.
- Active player's card: 2 dp solid accent.
- Empty dart slot or empty drop area: 1.5 dp dashed `outline`.
- Divider between rows: 1 dp `outline`.

**Chalk (Ardoise only).** Every line above is drawn by hand: a slightly uneven stroke with grain, the sides of a frame crossing at its corners, so radii (§6) apply to fills only. It takes the room of the straight line and is drawn a little wider, because the grain costs it weight. A stroke is one colour from end to end. It depends only on the size of its box: it never trembles, on a rebuild or a scroll. Drawings (dartboards, game icons, Cricket marks) use the same grain. Text, figures, fills, Material icons, sliders, switches, tabs, progress bars, small camera indicators and capture flashes do not.

In code, a line goes through `AppTheme.lines`, `outlinedShapeOf`, `tableLines` or `drawingStroke`, which pick the hand of the theme. A bare `Border` or `RoundedRectangleBorder` with a side stays straight in both. A block goes through `blockDecoration`, or `blockColor` with `blockShape` on a `Material`, never through `surfaceContainer`. A `Material` with an outline takes `outlineClip`: an anti-aliased clip would cut the outer half of the chalk.

### 2.6 Semantic Aliases (game-specific)

An alias with an `AppTheme` helper (`accentForeground`, `boardAccent`, `award`, `onAward`, `success`, `onSuccess`, `cameraArea`) is read through it. The others name a meaning: read the `ColorScheme` role they resolve to.

| Alias | Resolves to | Meaning |
|---|---|---|
| `boardAccent`, `accentForeground` | `primary` | Accent text and icons |
| `activePlayerBg` | §2.4, active row | Active player's row or column |
| `inactiveScore` | `onSurfaceVariant` | Score of a player who is waiting |
| `cricketClosed` | `onSurface`; `#FFFFFF` on the Encre active row | Cricket mark, closed or not. For a number closed by everybody, see §2.4 (`#7FA196` for the marks on the Encre active row): it is out of play |
| `win`, `award` | `primary` | Winner badge, trophy of an unlocked achievement |
| `onAward` | `onPrimary` | Text and icons on that fill |
| `success`, `onSuccess` | `AppColors.success`, `surface` | Detection OK, camera frame when calibrated |

### 2.7 Identity Palette (removed)

Players no longer have an avatar or a colour. A player is identified by name, and by turn number in the line-up. Do not add a colour per player.

---

## 3. Typography Tokens

### 3.1 Font Family

**Barlow Semi Condensed**, weights Medium (500), SemiBold (600) and Bold (700), for everything. Its narrow figures leave room for large scores. Fallback: `system-ui, sans-serif`.

The font is **bundled** in `assets/fonts/barlow_semi_condensed/` with its SIL OFL 1.1 licence and declared in `pubspec.yaml`: nothing is fetched at run time. **Using another weight means adding its `.ttf` there**, otherwise the nearest of the three is drawn. `test/core/utils/app_text_styles_assets_test.dart` checks the weights of the scale. Tests lay text out with the real font (`test/flutter_test_config.dart`).

### 3.2 Type Scale

| Token | Size | Weight | Line height | Usage |
|---|---|---|---|---|
| `headlineMedium` | 30 (26 in the header of a short screen, §7.1) | 600 | 1.1 | Page title in the header, dialog and sheet title (28 to 30) |
| `headlineLarge` | 40 | 600 | 1.0 | Winner's name, category title |
| `headlineSmall` | 28 | 600 | 1.1 | Configuration summary |
| `titleLarge` | 24 | 600 | 1.2 | Player name in the line-up, home entry |
| `titleMedium` | 20 | 600 | 1.2 | Section title |
| `titleSmall` | 19 | 600 | 1.2 | Setting name, list row |
| `bodyLarge` | 17 | 500 | 1.35 | Running text, dialog text |
| `bodyMedium` | 16 | 500 | 1.35 | Secondary description |
| `bodySmall` | 15 | 500 | 1.3 | Caption, explanation under a setting |
| `labelLarge` | 19 | 700 | 1.0 | Main button |
| `labelMedium` | 17 | 600 | 1.0 | Secondary button, chip, segment, field value |
| `labelSmall` | 15 | 600 | 1.2 | Over-line, metadata, table header. Floor: 14 |

**Score tokens** (weight 600, line height 1.0):

| Token | Size | Usage |
|---|---|---|
| `scoreActive` | 96 | Camera-first hero: X01 remaining score, practice target |
| `scoreLarge` | 72 | Active score on a manual X01 board |
| `scoreInactive` | 60 | Statistics headline |
| `scoreSlot` | 54 | Dart slot in the camera-first band, visit total on the manual card |
| `scoreMedium` | 52 | Visit total in the camera-first hero, end-of-game figure |
| `scoreRoute` | 46 | Checkout route in the camera-first band (36 in the compact size) |
| `scoreSmall` | 40 | Single opponent, history result |
| `scoreCompact` | 28 | Opponent chips with 2 or more opponents (32 on the manual X01 board up to four), statistics figures when 40 does not fit (32) |
| `scoreChip` | 24 | Floor of the X01 opponent chips |
| `segmentButton` | 20 | Keypad figure (23 on the Cricket keypad) |

**Fitting rule.** A score numeral never shrinks to fit, wraps or gets clipped. Its widget measures the widest numeral the game can show (at least `888`, more digits for a 1001 start or a Count-Up past 999) and steps down the ladder until it fits the container; past the floor, the container changes (chips wrap onto rows of equal width, header cells drop their padding). All the numerals of one row use the same token, so the size does not change on a turn switch.

- **X01 manual board** — `X01SpotlightCardWidget`: name on the left, `PPR 58.4` and the legs on the right; then the remaining score, and the visit total on the right (`BUST` in `error` once busted, secondary text at 0); then the checkout line, whose height is fixed so the card never jumps. On a short screen the two numerals are `scoreMedium` and `scoreSmall`. A double-in visit that never got in, or three misses, reads 0, not BUST. Below, `X01OpponentChipsWidget` in seat order without the active player: one full-width row for a single opponent, otherwise equal chips on one row (`X01ManualOpponentsWidget`; score 32 up to four opponents, 28 with five). Target: five opponents of `444` on one row at 360 dp.
- **Count-Up manual board** — the same card and the same opponents as X01, without the checkout line. Sizes are fitted to the largest total the game can reach, 180 per round plus the handicap, so they do not change past 999.
- **Cricket table header** — `CricketUnifiedTableWidget`: score, name, MPR and legs above each mark column. Columns are 82 dp wide with 1 or 2 players, then 64, 52, 44 and 38, plus 4 dp (2 dp from 5 players on) in the dark theme for the chalk frame; they get narrower on a small phone, so that the three keys of a number keep 48 dp each (40 with 6 players). The score takes the largest size that fits, from 50 down to 24 (22 with 6 players at 360 dp; lower only for a score of 1000 or more). **From 5 players on, names are written vertically**, bottom to top, cut past 90 dp or a fifth of the table height, and the MPR is left out.
- **Cricket camera-first strip** — `CricketMarksStripWidget`: score 46 up to 2 players, 36 up to 4, 30 beyond, one step less when the target columns would get narrower than their marks. On a short screen the legs take the place of the MPR.

The earlier width measurements were made with another font: re-measure at 360 and 412 dp when a board moves, and pin the result in a test.

### 3.3 Usage Rules

- **Sentence case everywhere.** No `toUpperCase()`, no letter spacing on labels. Only fixed darts terms keep their capitals (PPR, MPR, BUST, X01).
- Hierarchy comes from size and weight, then from secondary text colour. Not from the accent.
- An over-line above a hero numeral is secondary text, not the accent.
- A name that does not fit ends with an ellipsis. It never pushes a score.
- Game-board player names: 16 to 18, weight 700 for the active player, 600 for the others. On the X01 opponent chips: 15, or 14 with five opponents.
- Tabular alignment: figures in a table column are right-aligned.
- Minimum rendered size: 14.

---

## 4. Spacing Scale

Base unit: **4 dp**.

| Token | Value | Usage |
|---|---|---|
| `space1` | 4 dp | Gap between keys, icon gap |
| `space2` | 8 dp | Gap between chips, buttons, list cards |
| `space3` | 12 dp | Gap between blocks on a board, inner padding of a small card |
| `space4` | 16 dp | Page margin, card padding |
| `space5` | 20 dp | Dialog or sheet padding |
| `space6` | 24 dp | Gap between sections |
| `space8` | 32 dp | Large gap |
| `space12` | 48 dp | Around an empty-state message |

---

## 5. Elevation & Depth

There is no elevation. `elevation: 0` and a transparent `surfaceTintColor` and `shadowColor` on every Material component. What floats is told apart by the scrim and its outline.

### `AppTheme.opacity*` Tokens vs. Component-Local Alpha

Opacity is not a way to make a new colour: use a token. What remains allowed is ripple tuning on an `InkWell`, the scrim, chart grid lines (§7.3), the heatmap (§7.6) and the disabled state (§10.3). Always start from a theme colour, never from a raw `Color(0xFF…)`. A literal that appears in three widgets with the same meaning becomes an `AppTheme.opacity*` token.

---

## 6. Shape Tokens

| Token | Value | Context |
|---|---|---|
| `radiusSmall` | 4 dp | Keys, badges, small tags, status-bar dart badge |
| `radiusMedium` | 6 dp | Buttons, cards, fields, chips, dart slots, segmented choice, camera frame |
| `radiusLarge` | 10 dp | Dialog, menu |
| `radiusXLarge` | 12 dp | Bottom sheet, top corners only |
| `radiusFull` | 9999 | Switch, slider thumb, sheet handle, status dot |

No other value.

---

## 7. Components

### 7.1 Board Components

**Header** — 62 dp, 48 dp with a 26 title on a screen shorter than 700 dp; back arrow, page title, then icon buttons (menu, settings).

**Game status bar** — 40 dp on a camera-first board (34 dp on a screen shorter than 700 dp), 48 dp on a manual one so that the dart badges can be tapped (40 dp on a short screen), divider below, `labelSmall` in secondary text: configuration, round, leg. On a manual board, the darts of the visit sit on the right: thrown = block 30 dp high, missing = dashed. The badges open the correction, whose title line ends with the value being corrected. On a phone narrower than 400 dp, margins are smaller, and so are the slots when a turn total is shown, so that the metadata stays readable. The **turn total** follows the unit of the game: pin sum on Catch 40 and Checkout Practice; marks on Cricket (not below 400 dp, where the round and the legs need the room); hidden on Around the Clock, Bob's 27 and Shanghai, and on X01 and Count-Up, whose card already shows the visit total. A busted visit reads what it scored, 0, while its darts stay shown.

**Active player** — X01 and Count-Up manual: card with a 2 dp accent outline. Cricket: active row or column (§2.4). Other players: 1.5 dp outline or no container, everything in secondary text, full opacity.

**Keys** (`GameKeyWidget`) — flat, radius 4 dp, drawn 4 dp apart, at least 48 dp high. The gap belongs to the touch area of the keys around it, so a tap between two keys is never lost. On a screen shorter than 700 dp the gap is 3 dp, the text 18, and with six players the number keys go down to about 40 dp: they are ten per row and six rows deep.

In the dark theme every key has the same frame, 1 dp and no fill (§2.5). The fills and outlines below are those of the light theme.

| Key | Fill | Outline | Text | Extra |
|---|---|---|---|---|
| Single | tone | none | text | |
| Double | none | 1 dp | text, `D` prefix | 2 dots, 5 dp, secondary text |
| Triple | none | 1 dp | text, `T` prefix | 3 dots |
| 25, 50 | tone | none | text | |
| Miss | none | 1 dp | `error` | |

**Simplified keypad** — seven keys per row, blocks, text 30, 6 dp dots that follow the armed multiplier; `Bull` ends the third row and is disabled while Triple is armed. Below, Miss, Double and Triple: 60 dp high (48 dp on a short screen), 6 dp apart, 1.5 dp outline, radius 6 dp. Armed: like a selected segment.

On the Cricket keypad every key is a block, and dots (1, 2, 3) tell the multiplier; `25` and `50` share the last row equally. The keys of a number closed by everybody lose their frame or fill (§2.4); in a correction they keep it, because they can be tapped. Miss fills the header above the keys: 1.5 dp outline, radius 6 dp.

**Checkout** — an outlined 50 dp band in camera-first mode, the third line of the card in manual mode. Label in secondary text, route in the text colour. On the band the route is in `scoreRoute` (36 in the compact size) with the §2.4 colours: it is read from the oche. It is not a score numeral: the longest routes scale down to fit a narrow screen (about 39 at 360 dp). Out of range, the label stays alone, so that nothing moves.

**Bottom bar** — divider above, padding 12 dp. Undo: 56 × 56 dp, outlined, icon. Next player: filled accent, 56 dp high, takes the rest of the width.

**Practice target** (`PracticeTargetDisplayWidget`) — the same block on the manual and the camera-first boards: the active player's name with several players, the target in `scoreActive`, then the round or the progress at 18 in secondary text. On Bob's 27 and Shanghai that line is the score that decides the game: 26 (20 on a short screen), text colour, `error` below 0. A bust takes its place, in `error`.

**Practice dartboard** (`DartboardHighlightWidget`) — a line drawing, 360 dp wide at most: 1 dp outlines, alternate segments in tone, numbers at 19 in secondary text. The target segment is filled with the accent, its number is 24, bold, in the text colour. When only doubles count, only its double ring is filled.

**Practice target bar** (`PracticeInputButtonsWidget`) — Miss (outlined, `error`), then the single, the double (2 dots) and the triple (3 dots) of the current target: 72 dp high (56 dp on a short screen), 6 dp apart, blocks, text 24. Bob's 27 has Miss and the double only. With Doubles Only, the single and the triple are dimmed and disabled.

### 7.2 Page Components

**Buttons** — radius 6 dp.

| Kind | Height | Look |
|---|---|---|
| Main | 56 dp in a footer, 52 dp in a card or dialog | accent fill, `onPrimary`, `labelLarge` |
| Secondary | same as its neighbour | 1.5 dp outline, text colour, `labelMedium` |
| Danger | 52 dp | `error` fill, `onError`. Only in a confirmation. Elsewhere, a destructive action is outlined or plain, in `error` |
| Text | 48 dp | text colour, underlined when it is a link |

When a main and a secondary button share a row, the secondary comes first with its own width, and the main one takes the rest.

**Footer** (`PageFooterWidget`) — fixed at the bottom of the page, divider above, padding 12 dp. It holds the page's actions.

**Segmented choice** — one outlined box, 52 dp in a form, options of equal width, no gap. Selected: text-colour fill, background-colour text, weight 700. Label above, 8 dp gap, `labelMedium` in secondary text. When it governs nothing at the moment (its own switch is off), it is disabled and shows no selection.

**Chips** — blocks, radius 6 dp, 8 dp apart, 48 dp touch height. Selected: like a segment. They share the row width.

**Field and dropdown** — outline, 52 dp, value in the text colour, label above in secondary text. Focused: 2 dp outline in the text colour. Error: `error` outline and a message below.

**Stepper** — outlined box, minus and plus at the ends (52 dp each), value in the centre.

**Switch** — on: text-colour track, background-colour thumb. Off: track outlined in the faint colour, secondary-text thumb. **Slider** — text-colour track and thumb, rest in the faint colour, value on the right of its label.

**Setting row** — name in `titleSmall`, explanation in `bodySmall`, control on the right, no leading icon. A chevron opens a page or a dialog, another icon says where the row leads (browser, delete). A segmented choice or a slider goes below, on the full width. Groups (`SettingGroupWidget`) have a divider above and, when needed, a small secondary-text title. The reason of a disabled row keeps its colour.

**Tip** — icon in secondary text on the left, title in `titleSmall`, text in `bodyMedium` secondary.

**List row** — 60 dp or more, divider between rows. A list of tappable cards (choices, history) uses outlined cards 12 dp apart instead.

**Player row** (`PlayerCardWidget`) — 68 dp, divider, name in `titleLarge`, last activity in `labelSmall` secondary, menu button on the right.

**Achievement** (`AchievementCard`) — unlocked: block, trophy in the accent, date in secondary text. Locked: outlined in `outlineVariant`, trophy in the faint colour, and for a counter a progress bar in the text colour with its numbers on the right.

**Home entry** — outlined card, 76 dp, drawing of the game family, name in `titleLarge`, content in `bodyMedium` secondary, chevron in the text colour. The page has 24 dp margins and no bottom padding, so that it fits 360 × 640. The pages below are plain 50 dp rows: 20 dp icon, name in `titleSmall`, descriptor in secondary text on the right.

**Game choice** — page title in `headlineLarge`, then outlined cards: a starting score in `scoreMedium` (88 dp) or a name in `headlineMedium` (80 dp), rules button, chevron in secondary text. X01 and Cricket start with the latest played configuration, in a block.

**Configuration summary** — block, 56 dp, variant name then settings, edit icon. It opens the configuration sheet. A game without settings has neither the icon nor the tap.

**Line-up** — outlined 64 dp rows: drag handle, turn number, name, average, handicap, remove button. The first player's number is in the accent. **Roster** — name buttons, three per row, 52 dp, outlined; selected ones are filled with a check mark; when the line-up is full, the others are disabled. Every multiplayer mode takes 6 players at most.

**Badge** — radius 4 dp, `labelSmall` 700. Winner or goal reached: accent fill. Neutral outcome (draw, stopped early, eliminated): block.

**Summary block** — outlined, split by vertical dividers; label in `labelSmall`, figure in a score token.

**Statistics headline** (`StatsFiguresWidget`) — a summary block of two figures in `scoreInactive`, or three in `scoreSmall`. When a figure does not fit its share, they all step down to `scoreSmall`, then to 32; past that, or when a label word does not fit, they go one above the other.

**Table** — header in `labelSmall`; rows 40 to 46 dp with dividers; row label in secondary text; the winner's or main column in the text colour, the others in secondary text.

**Result card** (`PostGameHeroCard`) — outlined; badge, name in `headlineLarge` and a secondary line on the left; the figures on the right behind an outline, the first one in `scoreMedium`, the next in `scoreSmall`. With more than two figures, or when a word would break, they go below in two columns. In the history, a first line names the game and its date, and the figures are always below. Only the first figure takes the accent, and none does when there is nothing to celebrate (draw, stopped early, eliminated, score below 0).

**Comparison table** (`PostGameStatsBreakdown`) — one column per player, figures aligned on the right, 42 dp rows (48 dp when the label opens a definition). When the columns do not fit, the first two stats become a table with one row per player, and a player selector (`PlayerSelectorWidget`: a segmented choice, or chips when the names do not fit) gives the others. No horizontal scroll.

**Game card** (`GameSummaryCardWidget`) — outlined; game and day in `labelMedium`, winner in `titleLarge` with an outlined trophy in the text colour, the other players in `titleSmall` secondary. The score is `scoreSmall` between two players, otherwise one figure per line.

**Turn table** (`TurnBreakdownTableWidget`) — no box, no fill. The players of a round are one block: its number on the first line, a divider above it. Darts in plain text, figures aligned on the right, the winner's lines in the text colour. When the columns do not fit, one block per turn with a label before each value.

**Filter field** — outlined, 54 dp, the name in `labelSmall` secondary above the value in `labelMedium`, icon on the right.

**Snack bar** — text-colour fill, background-colour text and icon, floating above the footer.

**Tabs** — text, 3 dp text-colour bar under the selected one, as wide as the tab.

### 7.3 Trend Chart

One series: 2.5 dp line in the text colour, round points of 4 dp with a ring in the background colour. The last point is larger, in the accent, with its value written above it, or below it when the line comes down to it. Three horizontal grid lines, straight, in the faint colour at 45 % opacity, with their values on the left. The x axis names the first and last point (a leg or a drill). No fill under the line, no second axis. Tapping a point gives its value.

### 7.4 Overlays & Modals

- **Dialog** — background colour, 1.5 dp outline, radius 10 dp, padding 22 dp, 24 dp side margins. Title `headlineMedium`, text in `bodyLarge` secondary, then the buttons: side by side while both labels fit (§7.2), stacked otherwise with the main one on top. A dialog that only informs has one outlined button. Always `AppDialogWidget`, except the language list (`SimpleDialog`).
- **Bottom sheet** — background colour, outline on top, radius 12 dp, handle 48 × 5 dp. Always `BottomSheetFrameWidget`.
- **Menu** — background colour, outline, 48 dp rows with an icon.
- **Snack bar** — text-colour fill, background-colour text, radius 6 dp, above the footer.
- **Empty state** — icon in secondary text, one sentence in `titleMedium`, and the action that fills the page when there is one. **Error** — same, with a filled retry button. **Loading** — centred spinner, 44 dp, 5 dp stroke, text colour on a tone track.
- Entry: slide up 200 ms `easeOut`; dismiss: 200 ms `easeIn`.

### 7.5 Camera-First / At-Distance Readability

The phone is mounted near the board and read from the oche, 2.4 m away. The layout, from top to bottom: status bar, hero, checkout, other players, dart band, camera, bottom bar. The components are shared by all games; manual boards keep the compact ones.

- **Hero** (`HeroMetricWidget`) — active player's name, the main value in `scoreActive`, and a trailing slot to its right: a small label above the visit total in `scoreMedium`, accent, or `BUST` in `error`. The numeral is one line and never scales on its own.
- **Dart band** (`ProminentDartBandWidget`) — three slots 110 dp high. Thrown: block, `scoreSlot`; a long label (`MISS`) may scale down. Empty: dashed, with a plus sign when a missed dart can be entered.
- **Other players** — X01 and Count-Up: one chip for one opponent, a row of equal chips for more; the live PPR is shown up to three opponents, and not in the compact size with several of them. With five, names are 14 and the row reaches 10 dp from the edges (8 dp in the compact size). Cricket: one row per player with the marks, in the order of the targets of the game, never a hard-coded 15 to 20. Practice, manual board too: one centred chip per player, name and value (28) on one line, while the whole roster fits; two-line chips as above otherwise.
- **Camera** — takes what is left, 140 dp at least. Frame 3 dp: `success` when the board is recognised, `outlineVariant` when the camera has nothing to say (never calibrated, turn full), `onSurfaceVariant` while it finds part of the board, `error` when the board is lost. "beta" tag in a corner. Below, a dot and a sentence that say what the camera sees, and its menu, which opens above that line. An alert (calibration lost, camera moved) replaces the dot by a warning sign and turns the sentence to `error`; a lost calibration adds a full-width re-aim button. A full turn is not an alert.
- **Camera off** (`CameraIdleView`) — icon, "Auto-scoring ready" with the "beta" tag or the reason the last start failed, and the start button. The icon goes first when room is short.
- **Aim view** — opaque blocks over the full-screen camera, 480 dp wide at most. Top, `AimStatusBanner`: a 96 dp diagram with the four markers (found = filled in `success`, seen weakly = small core, missing = hollow), the count at 30, what to do at 17. Its frame is `outline`, then `success` when ready, never `error`: a board that is not framed yet is not a fault. Bottom, `AimControlsWidget`: zoom, photo, cancel, and the way into the game, filled only when the four markers are found. After a sustained failure, `AimExplanationPanel` takes the room between the two (`AimBlocksLayout`), and its prose scrolls when it needs more.
- **Compact size** — when the body between status bar and bottom bar is under 530 dp (`kCompactBodyHeight`), hero, checkout band, chips, Cricket marks and dart band (70 dp slots) switch to a smaller size through `CameraFirstDensity`, instead of shrinking touch targets and outlines.
- **Giving way** — nothing scrolls. The camera shrinks first, down to 140 dp; past that, the block above it scales down as a whole (`CameraFirstBody`, #801).

### 7.6 Heatmap / dartboard widget

Impacts are drawn over a line-drawn dartboard (`HeatmapDartboardWidget`); the density logic is in `lib/core/widgets/heatmap_density.dart`.

- **Colour** — one hue: the accent, whose opacity rises with density, from transparent. The multicolour ramp goes away. Beyond the double ring the density fades out before the edge of the widget, so a miss is never cut off.
- **Board** — circle in tone, wires in the outline colour, segment numbers around it. Numbers are needed now: without the usual black, white, red and green, they are what tells where the 20 is. This replaces the earlier decision (#617) for the numbers only. There is still no legend and no density scale: the heatmap shows where darts land, not how many.
- **Density constants** — `kHeatGridExtent = 1.1`, `kHeatNoiseRadius = 1.5`, `kHeatGridResolution = 64`, unchanged. The blur radius adapts to the number of points.
- The realistic dartboard colours of `dartboard_face_painter.dart` remain intentional literals wherever that painter still draws a real board. Do not flag them in audits.

---

## 8. Do's and Don'ts

**Do**

- Take every colour, size and radius from a token.
- Leave space empty when there is little to show.
- Check each screen in both themes, at 360 × 640 dp, with a long name and in the longest language.
- Give a disabled or destructive action a sentence that explains it.

**Don't**

- Use the accent for a selected option, a title, an icon or a decoration.
- Put yellow text or lines on a light background.
- Add a shadow, gradient, glow, blur or third surface level.
- Write labels in capitals.
- Add a bottom navigation bar: it takes height from every screen.
- Give players a colour or an avatar.

---

## 9. Minimum Tap Target Rules

**Absolute minimum: 48 × 48 dp** for any interactive element. When the drawing is smaller, the touch area is not.

| Element | Touch target |
|---|---|
| Practice target bar | 56 dp high at least × ¼ of the row |
| Cricket key | 48 dp wide (40 with 6 players under 400 dp); the rows share the height of the table |
| Segment cell, 10-column grid (X01, Catch 40, Checkout Practice) | 48 dp × one tenth of the row: 36 dp on a 360 dp screen, 41 dp on 412 dp, gaps included |
| Undo | 56 × 56 dp |
| Next player, footer button | 56 dp high |
| Chip, segment, dialog button | 48 dp high at least |
| Dart badge in the manual status bar | 48 dp high, drawn at 30 dp |
| Player row | 56 dp at least |

The 10-column grid is an **accepted exception** on width: its cells are packed so that all 20 numbers fit two rows per tier. Every cell carries a full semantics label.

---

## 10. Interactive States

### 10.1 Pressed

Ripple in the text colour at 8 %. No scale effect: darts are entered fast.

### 10.2 Focused (keyboard, accessibility)

2 dp outline in the text colour, 2 dp away from the element.

### 10.3 Disabled

Block in `outlineVariant` with secondary text for a main button; foreground at 38 % for the rest. No ripple. The reason is given next to it or in a `Tooltip`.

### 10.4 Active Player

See §7.1 and §2.4. The name also changes weight and the row or card changes fill or outline, so the turn can be read without colour.

### 10.5 Bust

`BUST` in `error` replaces the visit total, the thrown darts stay visible, and the checkout route clears. On a manual board the card outline turns to `error` for 1.1 s. No full-screen overlay: the scoreboard stays readable.

### 10.6 Win

The end-of-leg dialog, or the end-of-game page: winner badge, name, main figure, then the comparison table and the footer actions. A draw has no winner badge and no accent figure.

### 10.7 Loading

See §7.4.

---

## 11. Animation Guidelines

- 200 ms for small transitions, 350 ms for page transitions and panels. `easeOut` in, `easeIn` out.
- Active score: 250 ms linear counter. Other scores change at once.
- No decorative animation during play.
- Respect `MediaQuery.disableAnimations`: everything becomes instant.

---

## 12. Iconography

Material `Icons.*`, outlined variants, 24 dp, text colour (secondary text for an accessory). The game families have their own line drawings, 32 dp (`GameCategoryIcon`). An icon-only button has a `Tooltip`. An icon goes with a text unless it is one of the well-known ones: back, close, undo, edit, menu, add.

**App icon** — a chalk dartboard on slate with filled segments, and a yellow chalk dart. The board is exactly centred: the dart sticks out of it and does not shift it. Slim barrel, fine tip, thin gap around the dart. A simplified drawing is used at small sizes.

---

## 13. Accessibility

- **Contrast:** 4.5:1 for all text, 3:1 for icons and state indicators. The values in §2 are computed; a new pair must be computed too, and pinned in a contrast test.
- **Semantics:** every icon button and image has a label. Scoreboards are read in turn order, active player first. Keys read "Single 20", "Double 20", "Triple 20".
- **Text scaling:** layouts must not break at 1.4×.
  - Game-board score numerals are already large: they ignore the text scale (`AppTheme.scoreNumeralTextScaler`, max 1.0) and render `maxLines: 1, softWrap: false`.
  - Narrow key labels (Cricket keys, X01 keypad, 25 and 50) scale down on one line (`FittedBox(scaleDown)`). They are not score numerals.
  - In the game status bar, the metadata scales down first, so that the dart badges stay on screen.
  - Player statistics: tabs keep equal widths while their labels fit, and scroll otherwise; headline figures stack when one cannot show its label without breaking a word; time-range labels and table values scale down on one line, with a `space2` gap between columns.
  - Achievements: one full-width card per row, sized to its content; texts wrap without a line limit.
  - Settings and game setup: segment labels and the sheet title scale down on one line; the configuration summary wraps to two lines at most and keeps its edit icon.

---

## 14. Implementation Files

| File | Purpose |
|---|---|
| `lib/core/utils/app_colors.dart` | `AppColors` / `AppColorsDark`: colour constants of both themes |
| `lib/core/utils/app_text_styles.dart` | `AppTextStyles`: the scale of §3.2 |
| `lib/core/utils/app_theme.dart` | `AppTheme.light()` / `AppTheme.dark()`, component themes, radii, helpers of §2.6 |
| `lib/core/utils/chalk.dart` | `Chalk`: strokes and grain of §2.5, and the borders built on them |
| `lib/core/utils/app_spacing.dart` | Spacing constants |
| `lib/core/widgets/` | Shared components of §7: `AppHeader`, `AppDialogWidget`, `BottomSheetFrameWidget`, `SegmentedChoiceWidget`, `SettingGroupWidget`, `LabeledFieldWidget`, `DropdownFieldWidget`, `FilterChipRowWidget`, `StatsTableWidget`, `EmptyStateWidget`, `ErrorRetryWidget`, `LoadingSpinnerWidget`, `DashedOutlineWidget`, `LineDividerWidget`, `ChalkBarWidget`, `PageFooterWidget`, `PlayerSelectorWidget`, `PostGameHeroCard`, `PostGameStatsBreakdown` |
| `lib/features/game/presentation/widgets/` | Board components of §7.1 and §7.5: `ActivePlayerNameWidget`, `CheckoutBandWidget`, `DartboardHighlightWidget`, `GameBottomBarWidget`, `HeroMetricWidget`, `ProminentDartBandWidget`, `CameraFirstBody`, `CameraFirstDensity` |
| `lib/features/auto_scorer/presentation/widgets/` | Camera blocks of §7.5: `CameraPreviewFrame`, `BetaTag`, `CameraIdleView`, `AimBlocksLayout`, `AimStatusBanner`, `AimControlsWidget`, `AimExplanationPanel`; `SkippableFooterWidget`, `CalibrationMarkerDiagram` |
| `lib/app/app.dart` | `themeMode` read from `settingsProvider`; falls back to `ThemeMode.system` if it fails |

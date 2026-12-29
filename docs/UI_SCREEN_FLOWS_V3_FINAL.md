# UI Screen Flow Specifications

**Status:** Authoritative
**Version:** 5.0.0
**Companion specs:**
- `docs/design/SCREEN_SPECS.md` — detailed per-screen layout, typography, color, and notes
- `docs/design/DESIGN_SYSTEM.md` — design tokens (color, typography, spacing, radius)

All token names referenced in this document (e.g. `colorPrimary`, `textHeadingMedium`) are defined in `DESIGN_SYSTEM.md`. All per-screen detail lives in `SCREEN_SPECS.md`. This document covers navigation structure, screen index, and flow overview.

---

## Navigation Structure

The app uses a **hub-and-spoke** pattern.

- **Home** is the single hub. All other screens are spokes reachable from Home.
- There is **no persistent bottom navigation bar** anywhere in the app.
- **Settings** is accessed via the settings icon in the header of Home, Variant Selection and Player Selection, from the board menus and from the post-game summary.
- Every sub-screen has only a back button in its AppBar — no other persistent nav chrome.
- **Game boards** (X01, Cricket, Count Up, Practice) are full-screen with no AppBar navigation chrome.
- Sub-screen state does not need to be preserved between visits — reload-on-entry is acceptable.
- No `StatefulShellRoute` / persistent navigation stack is needed.

### Navigation Semantics (`context.push` vs `context.go`)

`go_router` is wired in `lib/app/app_router.dart`. The intent rule:

- **`context.push`** — back-poppable forward navigation. Used for every Home → spoke jump (Statistics, History, Players, Settings), list → detail, and Settings → Auto-Scorer Settings. The Android/OS back button pops back to the previous screen.
- **`context.go`** — intentional stack resets that must NOT be back-poppable: game start → board, board/post-game → Home, and post-deletion / erase-all-data redirects.
- **`PopScope(canPop: false)`** wraps screens reached via `go()` that still need a working hardware back button (e.g. Variant Selection redirects back to Home on pop).
- **`GoRoute.onExit`** guards the active boards (X01 / Cricket / Practice). It runs for in-app `context.go`, browser back/forward, and OS gesture — showing a confirm-before-leave dialog so an in-progress game can't be silently abandoned (#319). It short-circuits (no dialog) when the game is already complete in the DB. Count Up has no `onExit` guard.

---

## Navigation Flow

```mermaid
graph TD
    HOME["/  Home"] --> VS["/game/variant-selection/:category"]
    HOME --> STATSROOT["/stats  Stats (player picker)"]
    HOME --> HIST["/history  History"]
    HOME --> PL["/players  Player List"]
    HOME --> SETTINGS["/settings  Settings"]

    SETTINGS --> ASS["/settings/auto-scoring  Auto-Scorer Settings"]

    VS --> PS["/game/player-selection"]
    PS -. "config bottom sheet (no route)" .-> PS
    PS --> X01["/game/active/x01/:gameId  X01 Board"]
    PS --> CRICK["/game/active/cricket/:gameId  Cricket Board"]
    PS --> COUNTUP["/game/active/count-up/:gameId  Count Up Board"]
    PS --> PRAC["/practice-board/:gameId  Practice Board"]

    X01 --> PGS["/post-game/:gameId  Post-Game Summary"]
    CRICK --> PGS
    COUNTUP --> PGS
    PRAC --> PGS

    PGS --> HOME

    STATSROOT --> STATS["/stats/player/:playerId  Player Stats"]
    PL --> STATS
    PL --> EDIT["/players/:playerId/edit  Edit Player"]
    STATS --> EDIT
    STATS --> ACH["/achievements/:playerId  Achievements"]
    PL --> CP["/players/add  Create Player"]

    HIST --> GD["/game/history/:gameId  Game Detail"]
```

---

## Screen Index

| # | Screen | Route |
|---|--------|-------|
| 1 | Home | `/` |
| 2 | Variant Selection | `/game/variant-selection/:category` |
| 3 | Player Selection | `/game/player-selection` |
| 4 | Game Config (modal bottom sheet — no route) | — |
| 5 | X01 Board | `/game/active/x01/:gameId` |
| 6 | Cricket Board | `/game/active/cricket/:gameId` |
| 6b | Count Up Board | `/game/active/count-up/:gameId` |
| 7 | Practice Board | `/practice-board/:gameId` |
| 7a | — Around the Clock | (subtype of 7) |
| 7b | — Bob's 27 | (subtype of 7) |
| 7c | — Catch-40 | (subtype of 7) |
| 7d | — Shanghai | (subtype of 7) |
| 7e | — Checkout Practice | (subtype of 7) |
| 8 | Player List | `/players` |
| 9 | — (removed: merged into 14) | — |
| 10 | Create Player | `/players/add` |
| 11 | Edit Player | `/players/:playerId/edit` |
| 12 | Stats Root (player picker) | `/stats` |
| 14 | Player Statistics | `/stats/player/:playerId` |
| 14a | Achievements | `/achievements/:playerId` |
| 15 | Post-Game Summary | `/post-game/:gameId` |
| 16 | History | `/history` |
| 17 | Game Detail | `/game/history/:gameId` |
| 18 | Settings | `/settings` |
| 19 | Auto-Scorer Settings | `/settings/auto-scoring` |

> Number 13 is intentionally absent — a Leaderboard route is reserved for a future screen and is not yet implemented.

---

## Per-Screen Summaries

For full layout details, typography, and color usage see `docs/design/SCREEN_SPECS.md`.

### 1. Home (`/`)

```
┌─────────────────────────────┐
│  DartLodge               ⚙ │  ← sliders → Settings (AppHeader trailing)
├─────────────────────────────┤
│  [◎ X01                   ] │  ← outlined game cards
│  [  301, 501, 701        ›] │    (76dp tall, full-width)
│  [⊗ Cricket               ] │
│  [  Strategic Play       ›] │
│  [⚄ Casual                ] │
│  [  Shanghai, Count-Up   ›] │
│  [➶ Practice              ] │
│  [  Improve Skills       ›] │
│  Statistics    Analyze Data │  ← nav rows (icon, no card chrome)
│  History           Sessions │
│  Players             Roster │
└─────────────────────────────┘
```

- A single `Column` that fits a 360 × 640 screen; it scrolls (`SingleChildScrollView`) only at large system text. There is **no** 2×2 grid and **no** "coming soon" block.
- **Four game cards**, in order: X01 (→ `variant-selection/x01`), Cricket (→ `.../cricket`), Casual (→ `.../casual`), Practice (→ `.../practice`). Each is outlined, 76dp tall, full-width, with a line drawing (`GameCategoryIcon`), a sentence-case name, a subtitle, and a trailing chevron. Tapping resets `gameSetupProvider` then `context.push`es the matching Variant Selection.
- **Three nav rows** below the cards: Statistics (→ `/stats`), History (→ `/history`), Players (→ `/players`). These are plain `InkWell` rows (icon + name + right-aligned descriptor, which goes under the name at large text), NOT game cards — Statistics is a nav row, not a game card.
- The settings icon (`Icons.tune`, tooltip "Settings") is the `AppHeader` trailing action. Variant Selection and Player Selection carry the same action.

---

### 2. Variant Selection (`/game/variant-selection/:category`)

```
┌─────────────────────────────┐
│  ← DartLodge             ⚙ │
│  X01                        │  ← category title
│  [Latest played            ] │  ← tone card, X01 and Cricket only
│  [501   In  Out  Legs      ] │
│  [501                  ⓘ ›] │  ← outlined cards, 88dp (numbers) or 80dp (names)
│  [301                  ⓘ ›] │    ⓘ → rules sheet; tap → Player Selection
│  …                          │
└─────────────────────────────┘
```

- The path parameter is **`:category`**, not a game type. Valid values: `x01`, `cricket`, `casual`, `practice` (one per Home game card).
  - `x01` — 501 / 301 / 701 / 901.
  - `cricket` — standard / cut-throat / no-score × fixed / random / crazy target modes.
  - **`casual`** — Shanghai and Count-Up.
  - `practice` — Around the Clock, Bob's 27, Catch-40, Checkout Practice.
- A single tap pre-selects the variant and navigates directly to Player Selection — no confirm button.
- Reached via `context.push` from Home; the page wraps its body in `PopScope(canPop: false)`, which pops, or goes to Home when the stack is empty (deep link).
- When the user comes back from Player Selection, the chosen variant has a heavier outline in the text colour.
- **Rules sheet** (`showRules`) — bottom sheet, 85 % of the height at most: title, tagline in secondary text, sections, then the related variants in a tone block.

---

### 3. Player Selection (`/game/player-selection`)

```
┌─────────────────────────────┐
│  ← DartLodge             ⚙ │
│  [501  Double Out, 1 leg  ✎] │  ← configuration summary, tone block
│  Active lineup    2 / 6 players │
│  [⠿ 1 Luke   Avg 51.2 HCP 0 ⊖] │  ← one card per player, throwing order
│  [⠿ 2 Fallon Avg —    HCP 0 ⊖] │
│  Roster         + New player │
│  [✓ Luke ] [✓ Fallon] [Hugo ] │  ← names, three per row
│  [Inès   ] [Nora    ]        │
├─────────────────────────────┤
│  [Start game]               │  ← footer, disabled while the lineup is empty
└─────────────────────────────┘
```

- Everything between the header and the footer is one scrollable. Dragging a card near an edge scrolls it.
- The summary opens the Game Config bottom sheet (Screen 4). Catch 40 and Bob's 27 have nothing to configure: it has no edit icon and cannot be tapped.
- Tapping a name of the roster adds the player to the lineup or takes them out. When the lineup is full, the other names are disabled and a tooltip says why.
- "New player" opens a bottom sheet with one field (`CreatePlayerSheetWidget`). The new player joins the lineup, if it is not full.
- An empty lineup shows a dashed box; an empty roster shows a button to add a player.
- Turn order matters: drag a card by its handle to reorder.

---

### 4. Game Config — Modal Bottom Sheet (no route)

> Game Config is **not** a routed screen. It is a `showModalBottomSheet<GameConfig>` opened from the configuration summary on Player Selection (`player_selection_page.dart`). There is no `/game/config` URL.

```
┌─────────────────────────────┐
│          ▬▬▬                │
│  Configuration              │
│  Type                       │
│  [301|501|701|901|Custom]   │
│  [−        601          +]  │  ← Custom only
│  In strategy                │
│  [Straight|Double|Master]   │
│  Out strategy               │
│  [Straight|Double|Master]   │
│  Rounds        Legs to win  │
│  [∞      ▾]    [−   2   +]  │
│  [         Apply         ]  │
└─────────────────────────────┘
```

- `BottomSheetFrameWidget`: the fields scroll, the title and Apply stay in place.
- Cricket: scoring, targets, rounds and legs. Around the Clock: variant. Shanghai and Count-Up: rounds. Checkout: target mode, then checkout and target successes (fixed), from, to and target successes (random), plus the step (progressive). Catch 40 and Bob's 27 have no sheet.
- Changes are local until Apply is tapped; it is disabled while nothing has changed. Dismissing the sheet cancels.

---

### 5. X01 Board (`/game/active/x01/:gameId`)

Full-screen, no AppBar nav chrome. `GoRoute.onExit` shows a confirm-before-leave dialog for any in-progress exit (#319).

```
AppBar: "501" / "Leg 1 of 3"                          [⋮]
Dart indicator: [60] [T20] [○] [○]
──────────────────────────────────────────────
▌ALICE                      PPR 58.4 · LEGS 1   ← spotlight card (active)
▌312                          TURN 60
▌CHECKOUT              T20 · T18 · D8  (≤170, reachable only)
──────────────────────────────────────────────
[ BOB 501 ] [ CAROL 441 ] …   ← opponent chips, seat order
──────────────────────────────────────────────
Segment input grid:
  [ MISS ]  [ 25 ]  [ 50 ]           ← row 0 (miss / SB / DB)
  [ 20 ][ 19 ]…[ 12 ][ 11 ]         ← rows 1–2 (singles 20→1)
  [D20 ][D19 ]…[D12 ][D11 ]         ← rows 3–4 (doubles ·· )
  [T20 ][T19 ]…[T12 ][T11 ]         ← rows 5–6 (triples ···)
──────────────────────────────────────────────
[↩ Undo]                    [NEXT ROUND]
```

- Segment grid is grouped by **multiplier** (not by number): singles / doubles / triples, each spanning 2 rows of 10.
- Double and triple keys carry a small `D` / `T` prefix before the number (the notation of the checkout route, dart chips and history), plus dots below it as a secondary cue: 2 = double, 3 = triple. The prefix is visual only: the key's screen-reader name stays "Double 12" / "Triple 19".
- The spotlight card shows the remaining and the visit total side by side (`BUST` once the visit busted); its checkout line keeps a fixed height and shows the label alone when no route is reachable. Details in DESIGN_SYSTEM §3.2.
- Active player: spotlight card with a 4dp `primaryFixed` left accent bar; opponents are chips in seat order without the active player.
- Singles: `colorSurface`; doubles: `colorPrimaryContainer`; triples: `colorPrimary` background.

**Camera-first variant.** When auto-scoring is on and a camera preview is available (`cameraFirst = autoScoringOn && cameraPreview != null`, #477), the board switches to an alternate at-distance-readable layout: a `HeroMetricWidget` for the active player's score (name above, visit total on the right), a `CheckoutBandWidget`, an `X01OtherPlayersStripWidget` for opponents, and a `ProminentDartBandWidget` carrying the dart indicator (the status bar hides its darts). The manual segment grid above is the `else` layout.

---

### 6. Cricket Board (`/game/active/cricket/:gameId`)

Full-screen, no AppBar nav chrome. `GoRoute.onExit` confirm-before-leave (#319). Unified table — scoreboard columns and input button columns share the same rows.

```
AppBar: DartLodge                                    [⋮]
Status: Cricket  Round 4  Leg 1/3      5 M [T20] [ ] [ ]
──────────────────────────────────────────────────────
| 64      | 32      | [          Miss          ]  |  ← header row
| Alice   | Bob     |                             |
| MPR 2.1 | MPR 1.8 |                             |
──────────────────────────────────────────────────────
| ⊗       | X       | [ 20 ] | [ 20 ] | [ 20 ] |
| /       | ⊗       | [ 19 ] | [ 19 ] | [ 19 ] |
| X       | X       | [ 18 ] | [ 18 ] | [ 18 ] |
| ·       | /       | [ 17 ] | [ 17 ] | [ 17 ] |
| ·       | ·       | [ 16 ] | [ 16 ] | [ 16 ] |
| ·       | ·       | [ 15 ] | [ 15 ] | [ 15 ] |
| ·       | ·       | [    25    ] | [    50    ] |  ← no triple for the bull
──────────────────────────────────────────────────────
| [undo] | [            Next player             ]  |
```

Mark symbols: `·` (0 marks) → `/` (1) → `X` (2) → `⊗` (3+).
Closed rows (all players ≥3 marks): marks in the outline colour, keys struck through, without fill and disabled.
All keys share one fill; one, two or three dots tell the multiplier.

**Camera-first variant.** Like X01, when `cameraFirst` is active the board uses the at-distance layout (#477): `HeroMetricWidget` for the active player's marks/score, a `CricketMarksStripWidget` for the per-target mark state, and `ProminentDartBandWidget` for the darts.

---

### 6b. Count Up Board (`/game/active/count-up/:gameId`)

Full-screen, no AppBar nav chrome. The casual "Count Up" game (score-accumulation, fixed rounds). Same layout as the X01 board, without the checkout. Unlike X01/Cricket/Practice, this board has **no** `GoRoute.onExit` confirm guard. Completion routes to Post-Game Summary.

---

### 7. Practice Board (`/practice-board/:gameId`)

Full-screen, no AppBar nav chrome. `GoRoute.onExit` confirm-before-leave (#319). Five sub-types share a common chrome:

```
AppBar: DartLodge                                    [⋮]
Status: [mode]  Round 4 / 20          [20] [D20] [ ]
────────────────────────────────────────────────────
  PracticeTargetDisplayWidget: name (2+ players), target,
    round, progress or score
  PracticePlayersStripWidget (ATC / Shanghai, 2+ players: the others' target / score)
  DartboardHighlightWidget (Expanded; line drawing, target in the accent)
    — Catch 40 and Checkout Practice: the keypad instead
────────────────────────────────────────────────────
  Target bar (varies per sub-type — see below)
────────────────────────────────────────────────────
  [undo]  [ Next round / Next player / Next target ]
```

Up to 6 players in Around the Clock and Shanghai. Games saved with more before that limit still open.

**7a. Around the Clock** — subtitle "Number: N / 20". Input: `[Miss] [N] [DN] [TN]`. Action: next round (next player with 2+), enabled from the first dart. Ends when target advances past 20.

**7b. Bob's 27** — subtitle "Target: D{N}". Score starts at 27; can go negative. Input: `[Miss] [Double N]`. Action: next round. Ends early if score ≤ 0 after any round.

**7c. Catch-40**: targets 61 to 100, up to two visits of three darts each. The hero is what is left on the target; the line under it is "Target {T}, visit {V}/2, score {S}". Input: the keypad. Action: `NEXT TARGET`, enabled once the target is checked out or its six darts are thrown. When the target is checked out, the line reads "Checked out! +{points}, score {S}" with the points already added.

**7d. Shanghai** — subtitle "Round N / {total}". Input: `[Miss] [N] [DN] [TN]`. Shanghai bonus if all three hit in one turn. Action: next round (next player with 2+).

**7e. Checkout Practice**: the hero is what is left; the line under it is "{successes} checkouts, {n} darts thrown", or "Success {successes}/{target}, {n} darts thrown" with a success target. Input: the keypad, with its MISS key. Action: `NEXT ROUND`, enabled from the first dart; the drill ends from the menu or when the success target is reached. After a checkout, the line reads "Checked out! {successes} checkouts" until `NEXT ROUND`.

**Checkout route (7c, 7e).** `CheckoutBandWidget` under the target, on the manual and camera layouts, shows the double-out route for what is left, when it fits in the darts left in the visit. "Show checkout" in the menu hides it for players who practise from memory. The choice is an app preference (on by default) shared by both drills, not part of the game configuration.

**Camera-first variant.** When `cameraFirst` is active (#477), the practice board uses the at-distance layout: `PracticeTargetDisplayWidget` for the current target, a `PracticePlayersStripWidget`, and `ProminentDartBandWidget` for the darts.

---

### 8. Player List (`/players`)

```
┌─────────────────────────────┐
│  [←]  Players          [+]  │
│  Alice                    ⋮ │
│  Last active: Today         │
├─────────────────────────────┤
│  Bob                      ⋮ │
│  Last active: 3 days ago    │
└─────────────────────────────┘
```

- Minimum row height 68 dp. Tap row → Player Statistics (Screen 14).
- Each row has a ⋮ menu: **Edit** → Edit Player (Screen 11); **Delete** → the delete-player flow below.
- Empty state: icon, "No players yet" and a button that adds the first player.

**Delete-player flow** (shared by the Player List menu and Edit Player — `showDeletePlayerFlow`). A player who belongs to any game (completed, in progress or abandoned) can never be deleted, so past games and stats stay correct. The flow checks `PlayerRepository.hasGameHistory` *before* offering a destructive action:
- **No games** → confirmation dialog "Delete {name}? This cannot be undone." with a `colorError` Delete button → delete.
- **Has games** → an info dialog instead, "Can't delete {name}" / "{name} has played games. Players with games can't be deleted, so past games and stats stay correct. You can rename them instead." with **Rename** (pushes Edit Player; just closes when already on it) and **OK**. No destructive button.
- If the check itself fails, the confirmation dialog is shown. The "Cannot delete a player with game history" snackbar stays as the fallback when a game starts between the check and the delete.

---

### 9. Player Detail — removed

Merged into Player Statistics (Screen 14), the only player page: a Player List row tap opens it, and its header has the Edit action. Nothing is served at `/players/:playerId`; the number is kept so the other screen numbers stay stable.

---

### 10. Create Player (`/players/add`)

```
┌─────────────────────────────┐
│  [←]  New player            │
│  Player name                │
│  [ Name field             ] │
│  ⚠ error message            │
├─────────────────────────────┤
│  [ Create player ]          │  ← footer
└─────────────────────────────┘
```

- An empty or already used name is refused on submit, with the reason under the field. Max 30 characters; the counter shows from 24.

---

### 11. Edit Player (`/players/:playerId/edit`)

Edits an existing player's name. Reached from the Player List ⋮ menu, the Edit action (✏) on Player Statistics (Screen 14) and the **Rename** action of the delete-player flow; the route receives the current name via `extra`. Save validation mirrors Create Player (non-empty, unique). Save and Back return to the previous screen. After a successful delete the page pops with `true`, and Player Statistics then closes too, so the user returns to the screen that opened Player Statistics (the Player List or the `/stats` picker; the Player List when it was the only route) rather than to the statistics of a deleted player.

Same layout as Create Player, with Save in the footer. The **Delete player** button, under the field, runs the delete-player flow (Screen 8). For a player with games it stays visible but disabled, with the hint "Players with games can't be deleted." under it; it is also disabled while that check loads, and enabled if the check fails.

---

### 12. Stats Root (`/stats`) — Player Picker

`StatsTabPage`. Reached from the Home **Statistics** nav row. One row per player (name, chevron); a tap pushes their Player Statistics (Screen 14). Without players, an empty state offers to create one.

---

### 14. Player Statistics (`/stats/player/:playerId`)

```
┌─────────────────────────────┐
│  [←]  Alice           ✏  🏆 │  ← AppHeader: player name, Edit, trophy → Achievements
├─────────────────────────────┤
│   X01     Cricket  Practice │  ← 3 game-type tabs
├─────────────────────────────┤
│  🏆 Achievements          › │  ← achievements row (X01 tab only) → Achievements
│     3 / 15 unlocked, latest: First Win
│  [All X01] [501] [301] …    │  ← variant chips
│  [Last 10|Last 100|All]     │  ← time range (segmented choice)
│  ┌ Avg PPR ───┬ Checkout % ┐│  ← headline: one block of figures
│  │ 51.8       │ 30%        ││
│  └────────────┴────────────┘│
│  Legs won 7/14       5 games│
│  PPR per leg (line chart)   │  ← one-line "Need ≥2 games" note below 2 points
│  Stats detail (table)       │
│  Impact heatmap (all-time)  │  ← StatsHeatmapSectionWidget
└─────────────────────────────┘
```

- **Three tabs:** X01, Cricket, Practice, each rendering full stats (headline, selectors, trend chart, detail table). There is no placeholder tab. (The Cricket tab adds a target-mode + variant chip selector; the Practice tab adds a game-type chip selector and an annotated dartboard for Around the Clock.)
- **Headline** (`StatsFiguresWidget`): X01 gives the 3-dart average (PPR) and checkout %, Cricket MPR and hit rate; a line below gives legs won / played and the game count. Practice gives three figures per drill.
- **Order of the filters:** on X01 they come before the headline, on Cricket after it, on Practice the drill chips come first and the time range follows the figures.
- **Trend chart** (`TrendChartWidget`): one figure, one value per leg (X01, Cricket) or per drill (Practice). A rate keeps a 0–100 % axis; any other figure gets three round grid values around its data.
- **No games for the selection:** the headline, trend, table and heatmap give way to an empty state ("No Cricket games to show"); the selectors stay so the filter can be widened. Win % shows "—" without games and has no BEST value.
- **Edit** (✏) in the AppHeader trailing actions, left of the trophy → `context.push` Edit Player (Screen 11) with the current name as `extra`. Disabled while the player loads, on a load error, and when the player does not exist. If the player is deleted on the Edit page, this page closes too.
- **Back** pops; when the page is the only route (deep link, web reload, app restoration) it goes to the Player List instead.
- **Achievements trophy** (🏆) in the AppHeader trailing actions → `/achievements/:playerId` (Screen 14a).
- **Achievements row** at the top of the X01 tab: "Achievements", "3 / 15 unlocked, latest: First Win" and a chevron; tapping it pushes `/achievements/:playerId` (Screen 14a). It shows "0 / 15 unlocked" when nothing is unlocked yet, so new players see that achievements exist. The statistics feature renders it through the `playerAchievementsEntryBuilder` core seam, wired in `main.dart`.
- **All-time impact heatmap** (`StatsHeatmapSectionWidget`) at the bottom of the X01 / Cricket / Practice tabs — see "Heatmap surfaces" below. It is **aggregated all-time per gameType** and explicitly **ignores** the Last 10 / Last 100 / All time-range selector. Auto-hidden when the player has no located darts for that gameType.
- Reached from a Player List row tap or the Home Statistics row (via the `/stats` player picker).

---

### 14a. Achievements (`/achievements/:playerId`)

`AchievementsPage`. Reached from the achievements row or the trophy action on Player Statistics, or from the "View" action of an unlock toast. Under the page title, the player's name and the count of unlocks ("3 / 15 unlocked"). Lists the player's unlocked / locked achievements (epic #521) as one full-width card per row (trophy, title, full description, then the unlock date or the counter progress), unlocked first. Back returns to the previous screen, or to Player Statistics when the page is the only route.

**Unlock toast.** When a completed game unlocks achievements, each player who unlocked something gets one toast that names them and every achievement they unlocked with a trophy icon ("Sam unlocked First 180", or "Sam unlocked 3 achievements: First 180, First Win, Nine-Darter"). Its "View" action pushes that player's `/achievements/:playerId`. The toast still dismisses itself after 4 s (`persist: false`); toasts for several players queue one at a time.

---

### 15. Post-Game Summary (`/post-game/:gameId`)

```
┌─────────────────────────────┐
│  ← DartLodge            ⚙   │
│ ┌─────────────┬───────────┐ │
│ │ [Winner]    │  Avg PPR  │ │  ← PostGameHeroCard
│ │ Alice       │   72.3    │ │
│ │ 2 legs won  │  Darts 43 │ │
│ └─────────────┴───────────┘ │
│  Statistics breakdown       │  ← PostGameStatsBreakdown
│               Alice    Bob  │
│  Avg PPR       72.3   54.1  │
│  Darts           43     42  │
│  …                          │
│  Impact heatmap             │  ← GameHeatmapSectionWidget
│  [Alice | Bob]              │
├─────────────────────────────┤
│  [Done]  [   Play again   ] │  ← fixed footer
└─────────────────────────────┘
```

- The header and the footer are fixed; the body scrolls. Back and "Done" go to Home, "Play again" to the player selection with the same configuration.
- Every player is in the breakdown; the result card shows the winner. A Count-Up draw, or a game ended from the menu, shows "No winner" with a neutral badge. X01, Cricket and Count-Up games ended from the menu return to Home: that state is seen from the history.
- Practice drills played alone show the result card only. Catch 40 adds the per-target table of the game detail (Screen 17), through the `drillRoundsBuilder` seam in `core/`.
- **Per-game impact heatmap** (`GameHeatmapSectionWidget`): renders detected dart impacts for the game on a mock dartboard. A player selector chooses whose impacts to show (games with several players). The whole section is **auto-hidden** when the game has no located darts (e.g. a fully-manual game).

---

### 16. History (`/history`)

```
┌─────────────────────────────┐
│ ← History                   │
├─────────────────────────────┤
│ [Game type ▾] [Date range ▦]│  ← filters
├─────────────────────────────┤
│ X01 501              Today  │
│ Luke 🏆                     │
│ Fallon              2 – 1   │
├─────────────────────────────┤
│ Count-Up         Yesterday  │
│ Nora 🏆                412  │
│ Luke                   380  │
│ Hugo                   305  │
└─────────────────────────────┘
```

- Reached from Home History card. Infinite scroll; `loadNextPage()` fires within 200px of bottom.
- Each card shows the game, its variant in lower case, the day, and the players: the winner first with a trophy, then the best scores. X01 and Cricket show the legs won (one figure for two players, none for a game played alone), Count-Up and Shanghai the points. Drills show the player only.
- Scores are read card by card as the list builds them (`gameScoreboardProvider`); the names are there at once.
- **Filters:** a menu for the game type, the Material range picker for the dates. The cross in the date field clears the dates only. The two fields stack when a value does not fit.
- Loading: centred spinner. Empty state: icon + "No completed games yet", or "No games match these filters" with a **Clear filters** button.

---

### 17. Game Detail (`/game/history/:gameId`)

```
┌─────────────────────────────┐
│ ← Game detail               │
├─────────────────────────────┤
│ X01, 501       Today, 21:34 │
│ Luke       2 – 1     Fallon │
│ [Winner]           Opponent │
├─────────────────────────────┤
│              Luke    Fallon │
│ Avg PPR      72.3      61.2 │
│ …                           │
├─────────────────────────────┤
│ Leg breakdown               │
│ Leg 1  Luke    17 darts  ⌄  │
│ Leg 2  Fallon  21 darts  ⌄  │
└─────────────────────────────┘
```

- X01, Cricket and Count-Up: the result, then the figures of the players in the same order. One line per player when they are more than two or when their names do not fit. A game without a winner has an "Ended early" or a "Tie" badge.
- A tap on a leg opens its turns, then its figures. A game of one leg shows its turns directly, under "Turn breakdown".
- Drills and Shanghai: the result card of the post-game summary, with the game and its date on its first line. Checkout Practice adds its rounds, Catch 40 one line per target: darts, points, running total, caught or not.

---

### 18. Settings (`/settings`)

```
┌─────────────────────────────┐
│  AppBar: "Settings"  [←]   │
├─────────────────────────────┤
│  Theme                      │
│   [Light | System | Dark]   │
│  Language                   │
│   Language     System  →    │
│  Sound                      │
│   Sound effects    toggle   │
│  Scoring                    │
│   Simplified keypad toggle  │
│  Auto-scoring               │
│   Camera (beta)        →    │
│  About                      │
│   Version          1.0.0    │
│  Feedback                   │
│   Crash reporting  toggle   │
│   Contact us           →    │
│   Report a bug         →    │
│  Danger zone                │
│   Erase all data            │
└─────────────────────────────┘
```

- Entry points: see *Navigation* above. Back returns to the page that opened it (`context.pop`, falling back to `context.go(home)`).
- **Theme** — a 3-way `SegmentedChoiceWidget` (Light / System / Dark). Not a Dark-Mode toggle.
- **Language** — locale selector (`null` = system locale); part of the i18n epic.
- **Sound effects** — `SwitchListTile` toggling the sound-effects opt-in.
- **Auto-Scoring** — a `ListTile` that `context.push`es Auto-Scorer Settings (Screen 19).
- **About** — Version (read from `appVersionProvider`).
- **Scoring** — toggle of the simplified scoring keypad.
- **Feedback** — crash-reporting toggle, contact address, and "Report a bug", which opens a text dialog and submits via `Sentry.captureFeedback`.
- **Danger zone** — "Erase all data" (destructive, `colorError`); confirms, then clears the database, the saved camera recordings (training frames + recorded sessions) and any leftover export zip, then `context.go(home)`. Settings are kept (wiping them would re-enable crash reporting and reset the recording opt-ins). Wired through the core `eraseAllDataProvider` / `localDataErasersProvider` seam; `main.dart` registers the auto-scorer eraser.

---

### 19. Auto-Scorer Settings (`/settings/auto-scoring`)

`AutoScorerSettingsPage` (in the `auto_scorer` feature). Reached from the Auto-Scoring `ListTile` in Settings. Controls:

- **Notice** — shown at the top while auto-scoring is off. Nothing is hidden or locked: the rows below act on recordings already on the device.
- **Setup tips** — review-only re-read of the camera setup tips (diagram of the four calibration points, then the tips). On the game path the same page has a footer: "Don't show this again" and "Continue to camera".
- **Status and news (beta)** — opens the community page in the browser.
- **Use auto-scoring** — master opt-in for camera detection during games.
- **Detection model** — version, state and a "Check now" button. Hidden where model updates are not supported (web, iOS).
- **Auto-advance when board is cleared** — opt-in to auto-advance the turn on a confirmed board-clear, and the wait before it (Fast / Normal / Safe). With the opt-in off, no wait is selected.
- **Record for debugging & training** — one opt-in for the session traces and the board photos. "What to capture" (All / Mistakes only) shows no selection while it is off. Both modes also save a photo when a new dart most likely hides an earlier one of the visit.
- **Your contribution** — number of training photos on the device.
- **Export recordings** — one zip with the photos and the sessions. A page says what it holds and where to send it, then the share sheet opens; a prompt offers to clear afterwards.
- **Delete recordings** — removes the saved frames and recorded sessions (and any unsent export zip) from the device without exporting them; confirms with the counts, says "Nothing to delete." when empty. The recording rows are hidden where neither store exists (web).
- **Detection thresholds** — two confidence sliders (Calibration confidence, Dart confidence), 5% to 90%.
- **Technical display** — draws the raw detection boxes on the camera preview.

---

## Cross-Screen Patterns

### Heatmap surfaces (#571)

Dart-impact heatmaps render located dart positions on a mock dartboard. There are two surfaces, both **auto-hidden when there are no located darts** (e.g. a fully-manual game has no impact positions):

| Surface | Widget | Scope |
|---|---|---|
| Post-Game Summary (Screen 15) | `GameHeatmapSectionWidget` | This game only; per-player selector for multi-competitor games. |
| Player Statistics (Screen 14) | `StatsHeatmapSectionWidget` | All-time, aggregated per gameType tab (X01 / Cricket / Practice). **Ignores** the Last 10 / Last 100 / All time-range selector. |

### Loading States

| Context | Pattern |
|---|---|
| Page or list initial load | Centred spinner (`LoadingSpinnerWidget`, DESIGN_SYSTEM §7.4) |
| List pagination | Small `CircularProgressIndicator` centered below last item |
| Button async action | `SizedBox(20×20)` `CircularProgressIndicator(strokeWidth: 2)` replaces button text |

### Error States

| Context | Pattern |
|---|---|
| Full page error | `ErrorRetryWidget` (DESIGN_SYSTEM.md §7.4) |
| Snackbar (transient) | `colorErrorContainer` background, `colorOnErrorContainer` text, auto-dismiss 4s |
| Validation error (inline) | Field border `colorError`; helper text below in `colorError`, `textBodySmall` |

### Empty States

`EmptyStateWidget` (DESIGN_SYSTEM.md §7.4): icon, one sentence, and the action that fills the page when there is one.

### Dialogs

`AppDialogWidget` (DESIGN_SYSTEM.md §7.4). The confirming action is the last one; it is filled in the accent, or in `error` when it is destructive.

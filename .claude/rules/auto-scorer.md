---
paths:
  - "lib/features/auto_scorer/**"
  - "test/features/auto_scorer/**"
  - "test/fixtures/auto_scorer_sessions/**"
  - "lib/**/*camera*"
  - "lib/**/*dart_input_sink*"
  - "lib/**/*board_page.dart"
  - "test/**/*board_page*_test.dart"
  - "docs/AUTO_SCORER*.md"
  - "lib/core/**/*auto_scorer*"
  - "lib/core/game/capture_correction_sink.dart"
  - "lib/features/game/presentation/widgets/prominent_dart_band_widget.dart"
  - "lib/features/game/presentation/widgets/game_status_bar_widget.dart"
  - "lib/features/game/presentation/widgets/hero_metric_widget.dart"
  - "lib/features/game/presentation/widgets/cricket_marks_strip_widget.dart"
  - "lib/features/game/presentation/widgets/practice_players_strip_widget.dart"
  - "lib/features/game/presentation/widgets/practice_target_display_widget.dart"
---

# Auto-scorer / camera / capture rules

> Loaded automatically by Claude Code when a file matching `paths` is opened. Other agents: open it from CLAUDE.md's Rules Index.

### Auto-scorer camera preview
The preview is `YOLOView` (a native platform view from `ultralytics_yolo`; the app has no `package:camera` / `CameraPreview`). It fills its parent — a `Stack(fit: StackFit.expand)` sized by the board's `Expanded` (#760); no `AspectRatio` wrapper is needed. Detection runs on YOLOView's native analysis frame (the raw landscape sensor buffer), **served as-is — the app does not rotate it**. The model needs the board roughly upright, so a portrait-held phone (board sideways in the landscape buffer) detects poorly until the model is trained for that orientation (#393); the app-side fix is **not** rotation (a rotation auto-detect was tried and dropped — it can't tell upright from upside-down). Preview-display orientation and detection-input orientation are independent — don't conflate them.

### Auto-scorer camera (YOLOView path)
The in-game preview + aim view run a live `YOLOView` with native streaming inference (`onResult` ~3 Hz, `inferenceFrequency: 3`) — NOT a `takePicture`/`_busy` polling loop (`_detectTick`/`_tick`/`_busy` are gone). Frame stills come from `YOLOViewController.capturePhoto(withOverlays: false)`. The auto/fire-and-forget callers (`_captureEmitted`/`_captureCorrected`) run in a `try/catch` (a dropped capture must never disrupt scoring) with no busy guard. The one user-triggered manual button — the aim view's `_capture`; the in-game preview's was removed in #745, where every capture worth having is automatic — instead `tapToFocus(0.5,0.5)` + awaits `kAutoScorerFocusSettle` before the shot (capturePhoto does NOT autofocus, so a manual still is otherwise blurry) and holds a `_capturing` flag that disables the button while in flight (debounces double-taps); that flag does NOT gate the auto callers, which can still interleave. Every manual path also gates on `dataCollectionEnabledProvider` before persisting (like the auto paths). This is the only detection path: `AutoScorerSession` has no detector of its own and only consumes YOLOView's `DetectionFrame`s via `processDetectionFrame` (the old `takePicture` → `DartDetector` predict path was removed).

### Auto-scorer capture sidecar is a probe contract
The `CaptureRecord` JSON shape (`capture_record.dart`) is the `ddp-preprocess` ingest contract. Adding a key = coordinated edit: `toJson` + `fromJson` (with a backward-compat default for old sidecars) + `withCorrection` (preserve it) + the `unorderedEquals` key-set test in `capture_record_test.dart` (fails CI otherwise). Probe-side consumption needs a reciprocal change in the probe repo.

### Occlusion captures
`DartTracker` reports the earlier darts of a visit that a newer one most likely hides (`TrackerUpdate.occludedDarts`, rule in `_reportOcclusions`). Observation only: it must never change `newDarts` or `status`, which the replay fixtures check. The preview stores the frame in both capture modes (`t<turn>-o<seq>`, or the emission's own capture in "All" mode) with the last detected position under `occluded_darts`, never under `predicted_darts`.

### Device-session regression fixtures (#488)
`SessionReplayer` rebuilds the tracker from the fixture's EMBEDDED `TrackerSegment` config, so a raw capture replays with its original (possibly buggy) config — its recorded outcomes ARE the bug. To use a capture as a regression test for a fix, hand-edit the embedded config in the fixture to the fixed value and assert `isFaithful == false` (the fixed replay must diverge from the buggy recording) + the corrected invariants on `frame.replayed` — never assert against the recorded outcomes.

### Capture writes respect the opt-in
Any path that persists a training capture (emission, manual button, or correction-driven) MUST gate on `dataCollectionEnabledProvider` — the store is non-null even when the toggle is off, so an ungated write silently hoards frames the user opted out of.

### `DartInputSink` carries `submitDart` AND `advanceTurn`
The auto-scorer→game port has two methods. `advanceTurn()` backs the opt-in "auto-advance when board is cleared" feature (`autoAdvanceOnClearEnabledProvider`, default off): the YOLOView preview calls it when the session reports `SessionFrameResult.boardClearedAfterThrow` — a board-clear (`TrackerPhase.rebaselined`) **after a dart the camera emitted this turn**, decided by `AutoAdvanceGate` (`domain/tracking/auto_advance.dart`, owned by `AutoScorerSession`). The gate is armed only by a camera emission (never by leftover darts on the board, never by a hand-added dart — an all-manual turn waits for NEXT), and **every** board-clear or camera move disarms it, whether or not the sink actually advanced; `onTurnAdvanced()`/`removeDarts()` reset it. Arming on `dartsOnBoard` or resetting only on `activeTurnSignal` goes stale when a sink declines (practice skips a 0-dart turn) and fires mid-turn for the next player (#805). `rebaselined` also fires on a pending-only empty board at turn start, so an unarmed clear must never advance. Each board's sink impl must **no-op when a modal/celebration is pending or the game is complete** (X01's `advanceTurn` dismisses the bust/leg modals, so without the guard an auto-advance would blow past an unacknowledged win; cricket's `nextPlayer` doesn't dismiss them — the guard is the sole safety net) and must bump `activeTurnSignal` like the manual NEXT button. The gate is pure and unit-tested; the widget trigger is device-only. The board-clear itself is a **confirm-before-clear** gate: the board must read empty for `DartTrackerConfig.emptyFramesToRebaseline` consecutive *calibrated* frames before `_rebaseline()` fires (confirmed darts are retained meanwhile, so a dart reappearing before the threshold resets the count and re-matches without re-emitting). The default is **9 frames ≈ 3s at `kAutoScorerInferenceHz`=3** — deliberately long so a transient dart-detection flicker or brief darts-only occlusion (~1s) is NOT mistaken for a pull (premature advance + double-counted dart, #499); a genuine pull leaves the board empty for several seconds and still clears. **With auto-advance on, the session overrides K with the player's "Board-clear wait" preset** (`BoardClearWait` fast/normal/safe = 5/6/9 frames ≈ 1.7/2/3 s, default normal; `emptyFramesToRebaselineFor`, snapshotted at session start in `auto_scorer_board_overlay.dart`, #800). The floor of 5 is pinned by `session_499_regression_test.dart`: the #499 recording's worst dropout on a still-occupied board is 4 frames (K=4 fails the replay) — never add a preset below 5. With auto-advance off at session start, K stays 9 (both settings are snapshotted; a mid-session toggle applies on the next camera start).

### Camera/device-only changes aren't widget-testable
(no `YOLOView` platform view in `flutter test`, no web camera) — verify on a real device. PR builds upload the debug APK as a 7-day artifact (`build-apk.yml`); download it from the PR's *Build APK* Actions run (or `gh run download <id>`) to sideload without merging. Different signing key than local/release builds → uninstall the existing app first.

### Camera-first board layout + tests
Boards branch on `cameraFirst = autoScoringOn && cameraPreview != null` — the camera-first column lives behind `if (cameraFirst)` (manual layout in `else`), `GameStatusBarWidget(showDarts: false)` moves the darts to `ProminentDartBandWidget`, and the primary state uses `HeroMetricWidget` / per-game strips (`X01OtherPlayersStripWidget`, `CricketMarksStripWidget`, `PracticePlayersStripWidget`; `PracticeTargetDisplayWidget`). Inside `if (cameraFirst)`, Dart promotes `cameraPreview` non-null — call it WITHOUT `!` (else `unnecessary_non_null_assertion`). Unlike the live `YOLOView` preview, the camera-first **chrome IS widget-testable**: override `autoScoringEnabledProvider` with a fake whose `build()` returns true AND `boardCameraPreviewBuilderProvider.overrideWithValue((c, id) => const SizedBox(key: ValueKey('camera-stub')))`. Default board tests run in manual mode (neither overridden → `cameraFirst` false).

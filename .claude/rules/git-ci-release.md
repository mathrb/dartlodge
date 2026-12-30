---
paths:
  - ".github/**"
  - "tools/**"
  - "android/**"
  - "web/**"
  - ".metadata"
  - "distribution/**"
  - "pubspec.yaml"
  - "analysis_options.yaml"
  - ".gitignore"
  - ".claude/settings.json"
  - "lib/main.dart"
  - "docs/RELEASES.md"
  - "docs/BUILD.md"
---

# Git, CI, release & build-tooling rules

> Loaded automatically by Claude Code when a file matching `paths` is opened. Other agents: open it from CLAUDE.md's Rules Index.
> The everyday workflow rules (branch-first, PR titles, squash-merge, stage explicit paths, commit generated files, analyze-before-push) are inline in CLAUDE.md's *Workflow essentials* — this file holds the longer-form detail and the rarer gotchas.

### PR reviews
Every PR — including small or "obvious" ones — gets reviewed via the `code-review:code-review` skill before merge. Self-review via `gh pr diff` is not sufficient. The skill's own command file describes its pipeline; don't restate it here. It checks compliance against `CLAUDE.md` files only, so when the review must enforce a domain rule, the rule stays in its `.claude/rules/` file and also gets a tripwire in the `CLAUDE.md` Rules Index. Fix every real finding, including those the skill does not post. CI must be green before merging.

### Analyze in CI (full detail)
`test.yml` runs `flutter analyze --no-fatal-infos`. Warnings block CI; infos are advisory. ~190 info-level lints are tolerated (deprecated `overrideWith`, `curly_braces_in_flow_control_structures`, `avoid_print` in test infra). Cleaning them is optional polish — never tighten this flag without raising it. Claude Code agents are gated by the `git push` PreToolUse hook in `.claude/settings.json` (`tools/agent-hooks/git_guard.py push`, same grep as below; blocks on warnings/errors or a failed analyze run). **Everyone else: always run project-wide `flutter analyze --no-fatal-infos` before pushing — `flutter analyze <path>` may not surface unused-import / unused-variable warnings that the project-wide variant catches.** For a fast pre-push check that filters out the info noise, grep: `flutter analyze --no-fatal-infos 2>&1 | grep -E '^\s*(warning|error) •'` — empty output means CI-clean. Run this **after** your last file change, not just once early in the session: warnings introduced by later test/import edits will otherwise slip through.

### Releases are tag-driven
Pushing a tag triggers `release.yml`. A pre-release tag `vX.Y.Z-rcN` builds the signed APK + AAB, publishes them to GitHub Releases and uploads the AAB to Play closed testing. A stable tag `vX.Y.Z` never rebuilds: it goes on a commit that already has an RC, republishes that RC's binaries and promotes its versionCode to Play production. Every merge to `main` whose `Test` run passes also auto-tags `v<pubspec-version>-rc<N>` (N = next-available rc number) via `auto-rc.yml` (a `workflow_run` trigger on `Test`; a red `main` commit gets no RC) and publishes a pre-release — devs do not push RC tags manually. Never manually upload an APK to a release. Tags must point to a commit that's reachable from `main` (`release.yml` enforces this). A stable tag also needs Play release notes in `distribution/whatsnew/` for every app language, rewritten since the previous stable and merged before the RC you promote (checked by `tools/release/check-whatsnew.sh` in `release.yml`; `test.yml` checks presence and length). Full process in `docs/RELEASES.md`.

### Android builds in CI go through `tools/retry-on-network-error.sh`
Maven Central rate-limits CI runners (HTTP 429), and `flutter build` only retries after 100 ms. The wrapper in `build-apk.yml` and `release.yml` retries after 30 s, then 90 s, only on download errors; a compilation error still fails at once. The Gradle cache lowers the risk but does not remove it: only `main` writes it, from a release build, so debug-only dependencies of PR builds are never cached.

### Version bumps
When asked to bump the version, edit only `pubspec.yaml`'s `version:` field (e.g. `1.0.0+0` → `1.1.0+0`) in a `chore: bump version to X.Y.Z` PR. The `+N` suffix is a placeholder; CI overrides `versionCode` from `github.run_number` on tag builds.

### `android/` and `web/` are tracked; CI never runs `flutter create`
Edit the platform files directly. The Android settings that differ from the Flutter template carry a comment in `android/app/build.gradle.kts` and `android/gradle.properties`. `key.properties` and keystores stay gitignored (`android/.gitignore`): never commit them. `flutter create` also upgrades `pubspec.lock` unless it gets `--no-pub`, which is how APKs once shipped versions the tests never ran with; CI now installs with `flutter pub get --enforce-lockfile`, so a lock that does not satisfy `pubspec.yaml` fails the build. Launcher icons are committed too: after a change to `app_icon*.png` or the `flutter_launcher_icons` config, run `dart run flutter_launcher_icons` and commit the result. Flutter bump: see `docs/BUILD.md`, "Platform folders".

### `flutter create` drops a stray `test/widget_test.dart`
Running `flutter create` (for `ios/`, or on a Flutter bump) re-creates a default `test/widget_test.dart` that references a non-existent `MyApp`. It's untracked so CI never sees it, but it fails local `flutter test` and trips `flutter analyze` with a phantom `MyApp isn't a class` error — don't chase it as a real regression. `rm test/widget_test.dart` after scaffolding.

### "Unused" in `lib/` may be forgotten wiring
When `flutter analyze` flags an unused field, parameter, or import in `lib/`, check whether it represents incomplete wiring (a setter that updates a field nothing reads, a constructor param never used in the body) before deleting. If unsure, ask — silent deletion can lock in a no-op user-facing control as the intended behavior.

### Sentry error handlers
`SentryFlutter.init` auto-installs `FlutterError.onError` and `PlatformDispatcher.instance.onError` via `FlutterErrorIntegration` and `OnErrorIntegration` (sentry_flutter ≥ ~7.x; current pin `^10.6.0`). Do NOT add manual handlers in `main.dart` — they would override Sentry's wiring and silence the crash pipeline. See the `lib/main.dart` header comment. **Crash reporting is opt-out (default on):** `main.dart` reads `kCrashReportingPrefKey` from SharedPreferences *before* `SentryFlutter.init` and skips init entirely when disabled (so the handlers are installed only when enabled), surfacing the toggle via the `CrashReportingEnabled` provider in Settings → Feedback. A clean runtime re-init isn't supported and native crashes bypass `beforeSend`, so the toggle takes effect on the next launch — do NOT "fix" the conditional wrapper into an unconditional call. The `Report a Bug` action gates on `Sentry.isEnabled` (a safe `NoOpHub` no-op when off) so feedback is never silently dropped.

### Shared agent guard rails (`.claude/settings.json`)
`.claude/settings.json` is committed (un-ignored in `.gitignore`); personal overrides go in `.claude/settings.local.json`. It denies `git add -A` / `--all` / `.` and `git push … main` / `…:main` (deny beats any allow, at any scope), and wires two PreToolUse hooks to `tools/agent-hooks/git_guard.py`: `push` (analyze gate, only for pushes from a dartlodge checkout) and `commit` (blocks `pubspec.lock` / `.flutter-plugins-dependencies` without a `pubspec.yaml` change or a `(deps)` commit scope). A PreToolUse hook runs *before* the command, so the script parses the command itself (shlex, heredoc bodies and `#` comments stripped, split on `;`/`&&`/`|`, following `cd <dir>` and `git -C <dir>`): it counts paths that a `git add` earlier in the same command will stage, reads `-a` only from the real `git commit` arguments, and checks the repo the command targets rather than the session root. The settings `if` filter is best-effort (it also fires on commands Claude Code can't parse), so a command without a real `git push` / `git commit` segment is allowed at once; an untokenizable command skips the gate with a non-blocking warning. The deny rules are guard rails, not a security boundary (`git -C dir add -A` slips through); `main` is also protected server-side by the PR ruleset.

# DartLodge

A **local-first**, open-source darts scoring and statistics app for Android and
iOS, built with Flutter. Plays offline by default; statistics are computed by
replaying the local game-event log so they always reflect the current data.

**Try it in your browser:** <https://mathrb.github.io/dartlodge/app/> — the
latest `main` is auto-deployed to GitHub Pages. To install it on Android or host
the web app yourself, see [Install](#install).

## Game modes

- **X01** — 301 / 501 / 701 / 901 with configurable starting score, double-out / straight-out / master-out, leg/match formats
- **Cricket** — Standard, No-Score, Cut Throat, Random
- **Around the Clock** — single / double / triple variants
- **Bob's 27**, **Catch 40**, **Shanghai**
- **Checkout Practice** (170 finishing drill)

Per-player statistics (averages, checkout %, MPR, first-9 average, high-score
buckets) are tracked across all game types.

## Status

Release-candidate cycle for 1.0. Local play, scoring, history and statistics
work end-to-end on Android and web. iOS builds are not tested yet.

The app is **local-only**: there is no account system, no remote backend and no
cloud sync. Everything is stored on the device (SQLite on Android, IndexedDB in
the browser).

**Camera auto-scoring (BETA):** an optional on-device YOLO model can read darts
from the phone camera (Android). It is experimental; manual scoring always
works.

## Install

### Android

Download the latest `dartlodge-<version>.apk` from
[GitHub Releases](https://github.com/mathrb/dartlodge/releases) and sideload it
(allow "install unknown apps" for your browser or file manager). Release
candidates are published as pre-releases; each APK ships with a `.sha256`
checksum file. Newer APKs upgrade the installed app in place.

### Web (hosted)

Open <https://mathrb.github.io/dartlodge/app/>. Nothing to install.

### Web (self-hosted)

The web app is a static bundle: no server-side component and no database to
run. Build it once, then serve the folder with any static file server.

```bash
git clone https://github.com/mathrb/dartlodge.git && cd dartlodge
flutter create --platforms=web .
printf "import 'package:drift/wasm.dart';\n\nvoid main() {\n  WasmDatabase.workerMainForOpen();\n}\n" > web/drift_worker.dart
flutter pub get
dart compile js -O4 -o web/drift_worker.dart.js web/drift_worker.dart
SQLITE_VERSION=$(grep -A7 "^  sqlite3:$" pubspec.lock | grep version | sed -E 's/.*"([^"]+)".*/\1/')
curl -fL -o web/sqlite3.wasm \
  "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-${SQLITE_VERSION}/sqlite3.wasm"
flutter build web --release            # add --base-href "/sub/path/" if not served at /
```

The output is in `build/web/`. For example, with Docker Compose:

```yaml
services:
  dartlodge:
    image: nginx:alpine
    ports:
      - "8080:80"
    volumes:
      - ./build/web:/usr/share/nginx/html:ro
    restart: unless-stopped
```

The app uses hash-based routes, so no rewrite rules are needed. Data lives in
each browser's IndexedDB; clearing site data wipes your games. A self-built
bundle has no crash reporting (see below).

## Running

Flutter Web (Chrome) is the primary development target. iOS / Android builds
work but require platform-specific setup.

### Web (recommended for development)

A one-time asset setup is required after `flutter pub get`:

```bash
# Compile the Drift web worker
dart compile js -O4 -o web/drift_worker.dart.js web/drift_worker.dart

# Download sqlite3.wasm matching your pubspec.lock version
grep -A7 "^  sqlite3:$" pubspec.lock | grep version
curl -L -o web/sqlite3.wasm \
  "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-<VERSION>/sqlite3.wasm"
```

Then:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d chrome
# or for headless / remote access:
flutter run -d web-server --web-port 8087 --web-hostname 0.0.0.0
```

See [`docs/BUILD.md`](docs/BUILD.md) for full build troubleshooting.

### Android

The `android/` folder is intentionally gitignored and scaffolded per machine:

```bash
flutter create --platforms=android --org app .   # one-time, after fresh clone
bash tools/post-create-android.sh                 # override applicationId to app.dartlodge
flutter build apk --debug                         # or --release
```

Requires JDK 17 and the Android SDK on `PATH`. See `tools/release-debug.sh` for
the local sideload flow.

CI also produces release APKs via `.github/workflows/build-apk.yml`.

### iOS

Standard Flutter iOS workflow. Open `ios/Runner.xcworkspace` in Xcode and run on
a simulator or device after `flutter pub get`.

## Tests

```bash
flutter test                    # full suite
flutter test -r failures-only   # errors only
flutter analyze                 # static analysis
```

## Architecture

Feature-first Clean Architecture with strict layer boundaries.

- **Frontend (Flutter):** Riverpod (`@riverpod` codegen) for state, Freezed for
  immutable models, GoRouter for navigation.
- **Persistence:** SQLite via `sqflite` on mobile, `drift` (sqlite3 WASM) on
  web. Repository abstraction selects the backend in
  `lib/core/persistence/database_provider.dart`.
- **Game logic:** Every change to game state is appended to `game_events` as a
  typed event. Statistics are pure projections — never stored.
- **Crash reporting:** Sentry, compiled in only when a build passes
  `--dart-define=SENTRY_DSN=<dsn>` (the official APKs and the hosted web app
  do; a self-built bundle without it has none). Where it is compiled in, users
  can turn it off in Settings (takes effect on the next launch).

Detailed references:
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — concise overview
- [`docs/ARCHITECTURE_COMPLETE.md`](docs/ARCHITECTURE_COMPLETE.md) — full reference
- [`docs/DATABASE_DDL.md`](docs/DATABASE_DDL.md) — schema
- [`docs/STATE_MANAGEMENT.md`](docs/STATE_MANAGEMENT.md) — Riverpod conventions
- [`docs/games/`](docs/games/) — formal scoring rules and transition tables

## Contributing

Issues and PRs welcome. Before opening a PR, run `flutter test` and
`flutter analyze`.

`CLAUDE.md` is a behaviour contract for AI coding agents (Claude Code etc.) and
not required reading for human contributors — but it does mirror the
architecture rules below, so it's a fast way to learn the conventions.

## License

MIT — see [`LICENSE`](LICENSE).

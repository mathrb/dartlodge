# Build Guide

## Prerequisites

- Flutter SDK (3.x or later) with web support enabled
- Dart SDK (comes with Flutter)
- Python 3 (for local web serving)

```bash
flutter config --enable-web
flutter pub get
```

After any change to a `@freezed` class or `@riverpod` provider, regenerate code before building:

```bash
dart run build_runner build --delete-conflicting-outputs
```

---

## Web

Flutter Web is the primary development and debug target. Game logic and UI behave identically to mobile; native-only features (camera, SQLite) are stubbed on web. The data layer uses Drift with IndexedDB via SQLite WASM instead of sqflite.

### One-time web asset setup

`web/` is tracked, except two assets that `flutter build web` does **not** produce: build them once per machine. Once present in `web/`, the build copies them into `build/web/` automatically.

#### 1. Compile the Drift web worker

```bash
dart compile js -O4 -o web/drift_worker.dart.js web/drift_worker.dart
```

You only need to recompile `web/drift_worker.dart` when the `drift` package version changes.

#### 2. Download sqlite3.wasm

The WASM binary must match the `sqlite3` version resolved in `pubspec.lock`. Check the version first:

```bash
grep -A7 "^  sqlite3:$" pubspec.lock | grep version
```

Then download the matching release from the sqlite3.dart GitHub releases:

```bash
curl -L -o web/sqlite3.wasm \
  "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-<VERSION>/sqlite3.wasm"
```

Example for version `3.9.4`:

```bash
curl -L -o web/sqlite3.wasm \
  "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.4/sqlite3.wasm"
```

Repeat this step whenever `sqlite3` is upgraded in `pubspec.lock`.

### Building

```bash
flutter build web
```

Both `drift_worker.dart.js` and `sqlite3.wasm` will be copied into `build/web/` as part of the build.

### Serving locally

Use Flutter's built-in web server to serve the app with correct MIME types:

```bash
flutter run -d web-server --web-port 8087 --web-hostname 0.0.0.0
```

This serves the app from the `build/web` directory with proper `.wasm` MIME type handling and binds to `0.0.0.0` so the app is reachable from other machines on the network.

Then open `http://<machine-ip>:8087` in any browser.

### Troubleshooting

| Error | Cause | Fix |
|---|---|---|
| `TypeError: Response has unsupported MIME type 'text/html' expected 'application/wasm'` | Serving with plain `python3 -m http.server` | Use `flutter run -d web-server` instead |
| `GET /sqlite3.wasm 404` | `web/sqlite3.wasm` not downloaded | Run the `curl` download step above |
| `GET /drift_worker.dart.js 404` | Worker not compiled | Run `dart compile js` step above |
| `ProviderException: Tried to use a provider that is in error state` | Any of the above asset errors cause the database provider to fail | Fix the underlying 404 first |
| Blank page, no error shown | 0-byte or invalid font files declared in `pubspec.yaml` block Flutter's first frame | Remove unused font declarations; never commit empty placeholder font files |
| Blank page, no error shown | CanvasKit loaded from gstatic CDN, blocked by `Cross-Origin-Embedder-Policy: require-corp` | `web/flutter_bootstrap.js` sets `canvasKitBaseUrl: "canvaskit/"` to use the locally bundled copy |
| Spinner never resolves / database never opens | `WasmDatabase.open()` starts a dedicated web worker and waits for its handshake. The handshake hangs permanently in Firefox and Edge (even without `crossOriginIsolated`). | `database_factory_web.dart` uses the `WasmDatabase` factory constructor instead, loading SQLite WASM directly on the main thread. `IndexedDbFileSystem` provides persistence. The `drift_worker.dart.js` file and `sqlite3.wasm` are still required in `web/` but the worker is not used. |

---

## Mobile (Android / iOS)

```bash
flutter run                # connected device or emulator
flutter build apk          # Android release APK
flutter build ios          # iOS release (requires macOS + Xcode)
```

Mobile uses drift on native SQLite; no web asset setup is needed.

### Building Android APKs

`android/` is tracked, so a fresh clone builds as is:

```bash
flutter build apk --debug                         # or --release
```

A local release build is signed with the debug key, unless `android/key.properties` (gitignored) points to a keystore.

Requires JDK 17 + Android SDK on `PATH` (`JAVA_HOME`, `ANDROID_HOME`). Non-interactive shells (incl. Bash tool calls) don't load `~/.bashrc` — use `tools/release-debug.sh` or prepend env exports inline. CI also produces release APKs.

**Sideloading to a phone:** `tools/release-debug.sh` bumps `versionCode`, rebuilds, and copies the APK to `releases/dartlodge-debug-<version>.apk` (folder gitignored). Serve `releases/` by whichever method (Python http.server, nginx, docker — devs choose). In-place upgrades require both an increased `versionCode` AND a matching signing key; debug builds on the same machine share `~/.android/debug.keystore` so upgrades just work; mixing local debug ↔ CI release ↔ another machine forces uninstall. Android identifies apps by `applicationId` + signing key, NOT by APK filename — different filenames with the same identity all upgrade the same installed app.

---

## Platform folders

`android/`, `web/` and `.metadata` are sources: edit them by hand and review the diff. CI builds them as committed and never runs `flutter create`.

**Launcher icons** are committed. After a change to `app_icon*.png` or to the `flutter_launcher_icons` section of `pubspec.yaml`:

```bash
dart run flutter_launcher_icons   # then commit android/app/src/main/res/ and web/
```

**Flutter bump.** The folders do not follow the Flutter templates by themselves. When a bump asks for a platform change (build warning, breaking-changes page), apply the migration guide by hand. To see what the new template changed, generate it next to the project and compare:

```bash
flutter create --no-pub --platforms=android,web --org app --project-name dart_lodge /tmp/template
diff -r /tmp/template/android android
diff -r /tmp/template/web web
```

Do not run `flutter create .` in the project: without `--no-pub` it upgrades every dependency in `pubspec.lock`, and it adds a stray `test/widget_test.dart`.

---

## Running tests

```bash
flutter test                                          # all tests
flutter test test/contracts/                          # repository contract tests only
flutter test test/features/players/                  # single feature
```

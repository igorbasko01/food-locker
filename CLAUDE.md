# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

FoodLocker is a Flutter (mobile, primarily Android) app with two shipped features: daily **weight** tracking + analytics, and in-meal **bite** counting + pacing. On Android it also connects to the bite-tracker **bracelet** over BLE (status and battery only, no bite data yet; see Bracelet below). State is exposed to the UI via Provider. The two features use different local stores: weight is on Hive CE, bite is on Drift/SQLite (see Architecture); the bracelet stores nothing. Despite the app's name, there is no food-logging feature; a former `food`/`days` feature no longer exists in `lib/`.

## Commands

- `flutter pub get` — install dependencies
- `flutter analyze` — static analysis / lint (rules from `analysis_options.yaml` → `flutter_lints`)
- `flutter test` — run all tests
- `flutter test test/features/weight/weight_manager_test.dart` — run a single test file
- `flutter test --name "substring"` — run tests whose description matches
- `flutter run` — run on a connected device/emulator (see `.agents/skills/flutter-emulator-run/SKILL.md` for the emulator workflow)
- `dart run build_runner build --delete-conflicting-outputs` — regenerate generated code: Hive adapters after changing a `@HiveType`/`@HiveField` model, and the Drift database (`bite_database.g.dart`) after changing a bite table
- `dart run tool/update_web_assets.dart` — re-download `web/drift_worker.js` and `web/sqlite3.wasm` at the versions `pubspec.lock` resolves (see Bite store on web)
- `dart run tool/generate_service_worker.dart` — after `flutter build web`, write `build/web/service_worker.js` (see Offline on web)
- `./setup.sh` — one-time local setup; points `core.hooksPath` at `.githooks`
- Web e2e (see `e2e/README.md`): `flutter build web --base-href=/ --no-web-resources-cdn`, then `dart run tool/generate_service_worker.dart`, then in `e2e/`: `npm ci` and `npx playwright test` (`npx playwright install chromium` once if no matching browser is installed; `E2E_CHROMIUM_PATH` points it at a pre-installed Chromium instead)

`flutter analyze` and `flutter test` gate pushes locally (`.githooks/pre-push`). PRs to `main` are gated by CI on those two (`.github/workflows/flutter_ci.yml`) and on the `e2e_web` suite (`.github/workflows/e2e_web.yml`). Run analyze and test before pushing, and the e2e suite when touching UI (see Testing).

Flutter is available in Claude Code cloud sessions: the cloud environment installs it at session start (the project's pinned version, else latest stable, as CI uses), so run `flutter analyze` and `flutter test` there as you would locally. If `flutter` is missing, push the branch and let the `flutter_ci.yml` workflow run `flutter analyze` and `flutter test` on the PR, then read the CI result to verify.

## Code Generation

`*.g.dart` files (e.g. `lib/features/weight/data/hive_weight_entry.g.dart`, `lib/features/bite/data/bite_database.g.dart`) and `lib/hive_registrar.g.dart` are generated and checked in — do not edit them by hand. After adding or changing a Hive model, or adding a new `@HiveType`, rerun `build_runner`. Hive `typeId`s must be unique and stable across the app's history (weight uses 3 and 4); reusing an old id breaks existing users' stored boxes, so pick a fresh id rather than renumbering. The bite store is Drift: rerun `build_runner` after changing a `@DriftDatabase` table, and bump `BiteDatabase.schemaVersion` with a matching migration so existing users' SQLite files upgrade.

## Architecture

Code is organized as `lib/features/<feature>/data` (domain + persistence) and `lib/ui` (`pages/`, `widgets/`, shell, theme). The dependency wiring lives in `lib/main.dart`: Hive is initialized and the `weights` box opened, the Drift `BiteDatabase` is opened, and both features' repositories/managers, plus the `BraceletManager`, are provided through a `MultiProvider` before `runApp`. `AppShell` is a four-tab `BottomNavigationBar` (Home / Weight / Bite / Settings) over an `IndexedStack`. Home is the daily-actions screen: a "Weekly change" header whose `TodayWeightButton` logs today's weight or edits it once logged and carries the current week's change (never the weight itself), the 52-week heatmap (weeks before the first weigh-in drawn as dotted "not started" cells, the current week outlined) with its legend, and the bite counter (`BiteCounter`: today's count inside the button, a pacing ring around it, a one-line meal status under it, and the meal wake-lock). On a first launch `AppShell` lays `HomeTutorial` (`lib/ui/widgets/home_tutorial.dart`) over everything: three swipeable cards, each spotlighting the Home widget it explains through the `HomeTutorialTargets` keys `HomePage` attaches. Skip or Done sets the `tutorial_seen` preference through `SettingsManager.markTutorialSeen`, and `main.dart` sets it at startup for anyone who already has weights, bites or a height, so only a fresh install sees it. The Bite tab is the `BiteAnalyticsPage`, which reloads each time it is shown.

Key layering for the weight feature:

- **`WeightEntry`** (`weight.dart`) — one weigh-in: a `date` and a `weight`. Plain and public; it carries no stored kilograms or unit.
- **`HiveWeightEntry` / `WeightUnit`** (`hive_weight_entry.dart`) — the Hive record behind it (`date`, `kilograms`, legacy `unit`); `HiveWeightEntry` is Hive type 4, `WeightUnit` type 3. Only `PersistentWeightRepository` (which maps to and from `WeightEntry`) and the box setup in `main.dart` use it.
- **`Weight` / `WeightChange`** (`weight.dart`) — an undated amount (a reading, a mean, a low) and a signed difference (`weight.diff(other)`, a weekly change, a trend). Never stored. The amount is private: both are built with `Weight(value, system)` / `WeightChange(value, system)` and read only through a `MeasurementSystem` — `stringify(system, {decimals = 2})` and `value(system)` — with `MeasurementSystem.metric` wherever storage, backups or analytics need the figure; `WeightChange.value` is rounded to what `stringify` prints, so a colour or arrow picked from it agrees with the digits.
- **`WeightRepository`** — abstract persistence interface. `WeightRepositoryHelper` is a mixin providing shared lowest-weight logic + caching. `PersistentWeightRepository` (Hive-backed) is the one implementation, injected as a `Provider<WeightRepository>` so callers depend on the interface, not the box.
- **`WeightManager extends ChangeNotifier`** — the UI-facing state holder (`ChangeNotifierProvider`). It owns the in-memory `_weights` list and, after every mutation, re-reads from the repository and `notifyListeners()` to stay consistent. Wraps `WeightAnalytics`.
- **`WeightAnalytics`** — pure computation over the repository (lowest all-time / last 30 / last 7 days).

Dates are treated as day-granular throughout: repository keys and equality normalize to `(year, month, day)`, so "one entry per day" is the invariant. When adding mutation paths, follow the existing pattern (write through the repository, then refresh `_weights` from it).

Settings preferences are a third store, on `shared_preferences` rather than Hive or Drift: `SettingsRepository` (interface, implemented by `PreferencesSettingsRepository`) holds the single current values that are not a dated series — the height in centimetres, the `MeasurementSystem` weights and heights are displayed in, and whether the Home tutorial was seen — and `SettingsManager` exposes them to the UI (see Preferences below). An unset height is `null`, never a default.

The bite feature mirrors this shape (interface + manager) on Drift instead of Hive:

- **`BiteDatabase`** (`bite_database.dart`) — two tables: `bites` (append-only `at_ms` epoch-millis log; only the raw timestamp is stored) and `pacing_config` (versioned `b1_s`/`b2_s` thresholds, a slowly-changing dimension seeded with a default on first run).
- **`BiteRepository`** — persistence interface; `DriftBiteRepository` is the production impl, injected as a `Provider<BiteRepository>`.
- **`BiteManager extends ChangeNotifier`** — UI state for the bite counter on Home: owns today's count and drives the pacing ticker/zone in memory. Counts, inter-bite deltas, and pacing zones (`PacingZone`) are all **derived at read time** from the stored timestamps, never persisted.

### Bracelet (Android only)

`lib/features/bracelet/data` talks to the bite-tracker bracelet (firmware: `igorbasko01/bite-tracker-bracelet`, `firmware/ble`) over BLE with `universal_ble` (BSD-3, chosen over `flutter_blue_plus`, whose license charges for commercial use):

- **`BraceletConnection`** (`bracelet_connection.dart`) — the interface (scan, connect, disconnect, shutdown, and streams for connection state, battery, charging and status), with an `isSupported` flag. `createBraceletConnection()` picks the platform's implementation through a conditional import, like `AppUpdates`: `bracelet_connection_io.dart` returns `UniversalBleBraceletConnection` on Android and `UnsupportedBraceletConnection` on every other platform, and `bracelet_connection_web.dart` always returns the unsupported one.
- **`UniversalBleBraceletConnection`** is the **only** file allowed to import `universal_ble`, so no app code on web references the plugin; `test/features/bracelet/bracelet_platform_isolation_test.dart` enforces this. Flutter's web plugin registrant still registers the plugin's own web implementation, which is expected and never called.
- **`BraceletManager extends ChangeNotifier`** — UI state for the link and every reading, provided on all platforms so lookups never throw. Nothing is persisted, and reconnecting is manual.
- **`parseBraceletStatus`** (`bracelet_status.dart`) decodes the 5-byte Status payload (LE uint32 uptime seconds, uint8 `ResetReason`).

UI: the Bluetooth button in the Bite tab's app bar (blue while connected) opens `BraceletPage`. It is built only when `isSupported` is true, so the web build has no route to the bracelet; never show a disabled placeholder instead. Nothing Bluetooth-related belongs under `web/`. The app's `minSdk` is 31 (Android 12), so only the `BLUETOOTH_SCAN` / `BLUETOOTH_CONNECT` permissions are declared; the plugin requests them at runtime (`UniversalBle.requestPermissions`). Tests use `test/helpers/fake_bracelet_connection.dart`.

### Bite store on web

On web, `BiteDatabase()` runs on `web/sqlite3.wasm` and `web/drift_worker.js`, vendored from the `sqlite3-<version>` and `drift-<version>` GitHub releases matching `pubspec.lock`. `tool/vendored_web_assets.json` records the version and sha256 each was fetched at; after any `flutter pub upgrade` that moves `drift` or `sqlite3`, run `dart run tool/update_web_assets.dart` and commit the result — `test/web/web_shell_test.dart` fails until you do. Drift picks a storage tier per browser and logs it with any `missingFeatures` on open. With no COOP/COEP headers (the default; `web/_headers` could add them on Cloudflare Pages) the reachable tiers are `opfsShared` (Firefox), `sharedIndexedDb` (browsers with `SharedWorker`: one worker hosts the database for every tab, so multi-tab is safe), and `unsafeIndexedDb` (no `SharedWorker`: each tab holds its own copy, and concurrent writes from two tabs can overwrite each other). `opfsLocks` is the only tier that needs cross-origin isolation, and none of the headerless tiers loses data in single-tab use, so isolation is not needed unless the logged tier on a target browser turns out to be `unsafeIndexedDb` and multi-tab use matters.

### Offline on web

Flutter's generated `flutter_service_worker.js` is a self-unregistering stub, so `web/flutter_bootstrap.js` loads the app without `serviceWorkerSettings` and registers our own `service_worker.js` instead. That worker does not exist in `web/`: `tool/generate_service_worker.dart` writes it into `build/web` after the build, from `tool/service_worker.template.js` plus a manifest of every build file's sha256, and both CI workflows run it right after `flutter build web`. It precaches the whole build on first visit and serves it cache-first, keyed by content hash so an update re-downloads only changed files; Flutter's runtime fonts from `fonts.gstatic.com` are not in the build, so the worker caches them as they are first fetched online, in a separate `foodlocker-fonts` cache; a new deploy takes effect on the next launch after the worker updates. When a new worker takes over a page an older one served, the bootstrap raises a flag and event that `AppUpdates` (`lib/core/app_updates.dart`, web/native behind a conditional import like `StoragePersistence`) surfaces, and `AppShell` shows a "new version" snackbar whose Reload action is the only thing that reloads; the bootstrap also re-checks for a new worker whenever the app returns to the foreground. Any new web build step must run the generator afterwards or the deployed site loses offline support.

### Preferences

Weights are **kilograms everywhere** and heights **centimetres everywhere** — stored and computed. Weights travel between widgets as `Weight` / `WeightChange` rather than raw doubles. `HiveWeightEntry.unit` is legacy provenance only: it is always written as `kilograms` and no computation reads it. One `MeasurementSystem` preference (metric / imperial) governs how both are shown and typed, so nobody can pick pounds and centimetres; it lives on `shared_preferences` (`SettingsRepository` / `PreferencesSettingsRepository`, surfaced by `SettingsManager`), and conversion happens at the display and input boundary: weights through `Weight` / `WeightChange` (`stringify`, `value`, and `Weight(typed, system)` for input), heights through `lib/core/units.dart`, which also holds the `MeasurementSystem` enum and the pound conversion those types use. A widget that renders or accepts a weight or height takes the system as a parameter; pages read it from `SettingsManager`.

### Backup / restore

`SerializationService` (Settings tab) exports/imports one backup spanning **every** store, in either `BackupFormat`: a zip (the native default) or `TextBackupCodec`'s single `.txt` (the web default, because Chrome's Web Share API refuses `.zip`), which holds the same per-store CSV entries under `[name]` section lines. Import accepts both and tells them apart by content, not extension. Each dataset owns a per-store codec — `WeightBackupCodec` (`weight.csv`, a `date,value` pair in kilograms; the `unit` column older archives also carry is ignored on import), `BiteBackupCodec` (`bites.csv`, raw `at_ms`), `PacingConfigBackupCodec` (`pacing_config.csv`, the threshold versions), and `ProfileBackupCodec` (`profile.csv`, the stored height) — and `SerializationService` coordinates them into a single archive, which `BackupFormat` packs as zip or text. `restoreFromBackup` is the destructive clear-then-restore core, kept separate from file-picker/IO so it stays unit-testable (`clearAllData` is the same clear with nothing restored after it, behind the Settings "Clear All Data" action); it always replaces weights, and replaces bites / pacing config / profile only when the archive actually carries that entry (an older backup missing an entry leaves that store untouched), deduping on import (repeated instants for bites, repeated `effective_ms` for config). Core CSV helpers live in `lib/core/` (`csv_serializer.dart`, `where.dart`).

## Testing

Tests mirror `lib/` under `test/`. Tests run against the production repositories over in-memory storage, through the helpers in `test/helpers/test_repositories.dart`: `openTestWeightRepository()` (a `PersistentWeightRepository` on an in-memory Hive box) and `createTestSettingsRepository(...)` (a `PreferencesSettingsRepository` on mocked `shared_preferences`); for bite tests use `BiteDatabase.forTesting(NativeDatabase.memory())` or a fake `BiteRepository`. `test/features/weight/hive_ce_migration_test.dart` guards persistence/migration behavior — treat it as a compatibility contract when touching models or `typeId`s.

The Playwright suite in `e2e/tests/` drives the built web app in headless Chromium through Flutter's semantics tree and finds widgets by accessible name: the bottom-nav buttons (matched as `^Weight\s+Tab \d of 4`), "Log a bite" (whose label also carries today's count, `Log a bite. 3 bites today`), Home's "Tap the button for each bite" hint, the weight button's "Today's weight logged" label, the Weight tab's add button as the last unlabelled button, each tutorial card as one group named `<title> <text> <n> of 3`, and stat tiles by their `<label>: <value>` node (e.g. `Max lost: --`). A PR that changes UI labels, tabs or those widgets must run it locally and update `e2e/tests/` in the same PR. A fresh browser opens on the tutorial, which blocks Home's semantics, so every spec not about it calls `skipTutorial(context)` first. Flutter-web workarounds (enabling semantics, typing with `page.keyboard.type`, the wake-lock stub) are documented in `e2e/README.md`; the wake-lock stub in `e2e/tests/helpers.js` exists because of issue #180 and should be removed when #180 is fixed.

## Commit Messages & Releases

This project uses **Conventional Commits** — always prefix commit messages and PR titles with `feat:`, `fix:`, `chore:`, `docs:`, `refactor:`, `test:`, etc. On every push to `main`, the **release-please** CI workflow (`.github/workflows/release-please.yml`) reads these commits to calculate the next version, bump `pubspec.yaml`, and update `CHANGELOG.md` via a release PR — so the prefix directly drives versioning (`feat:` → minor, `fix:` → patch, `!`/`BREAKING CHANGE:` → major). Do not bump the version manually. `RELEASING.md` documents the full flow and `build_install_release.sh` builds/installs a release APK.

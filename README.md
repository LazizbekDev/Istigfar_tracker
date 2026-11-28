# Istig'for — seans, kalibrlash va maqsad kuzatuvchisi

**English** · [O'zbekcha](README.uz.md)

An offline-first Android app (Flutter) for tracking Istighfar sessions, a
personal calibrated recitation pace, daily consistency and progress toward a
target. The whole UI is in Uzbek (Latin). No account, no backend, no ads, no
analytics: all data stays on the device.

## Features

| Area | What it does |
|---|---|
| **Sessions** (Bosh sahifa) | "Boshlash" starts a timestamp-based session; pause/resume by tapping the central pebble or the "Pauza" button; "To'xtatish va saqlash" saves it. The session survives backgrounding, process death and reboots, and is restored on launch. |
| **Counts** | Each session is `exact` (user-entered, never changed automatically), `estimated` (active minutes × stable pace, rounded) or `none` (duration only, when no calibration exists). Estimates are always shown with `~` and a "Taxminiy" label. |
| **Previous sessions** | "+ Avvalgi seansni qo'shish": duration (h/min), optional date (defaults to today, no future dates), optional exact count, optional note, optional estimate. |
| **Calibration** (Kalibrlash) | Full-screen measurement (1/2/3 min): tap the tasbeh pad once per istighfar — the timer starts on the first tap, so no reaction delay — or switch to entering the total at the end. Live pace, comparison with earlier measurements, early stop, correction of the tapped total. Statistics: average, median, highest, lowest, count; measurements can be deleted after confirmation. |
| **Calendar** (Taqvim) | Monthly grid with active days, current streak, longest streak, active days, per-day details, and adding a session to a selected day. |
| **Statistics** (Statistika) | Target progress, exact/estimated/combined totals, total time, daily average, streaks, plus weekly/monthly bar charts (count or minutes). |
| **History** (Seans tarixi) | All sessions grouped by day, filterable by date range and by timed/manual; open, edit (manual sessions), or delete after confirmation. |
| **Settings** (Sozlamalar) | Target, optional daily reminder (off by default), JSON export/import, full reset with double confirmation. |

## Pace used for estimates ("Hisobdagi tezlik")

Calibration is done with focused attention and runs faster than ordinary
recitation (a real case: 66/min in calibration vs 55/min in a normal session).
So estimates use an **effective pace**:

1. **Attention correction** — calibration median × correction (default
   **87%**, adjustable 70–100% on the Kalibrlash screen).
2. **Verified sessions** — a timed session (≥ 1 min) where the user entered
   the exact count measures the real pace. With 1–2 verified sessions the
   pace is blended (⅓, ⅔ weight); from 3 on, only their median is used.

New sessions store the effective pace they were estimated with; existing
sessions are never recalculated.

## Key rules

- **Timing** is always computed from stored timestamps
  (`started_at`, `paused_at`, `paused_total_ms`), never from a UI counter.
  Paused time is excluded. Values are clamped so a clock moved backwards can
  never produce a negative duration.
- **Only one active session** can exist (DB constraint `slot = 1` plus a
  transactional start). Finishing is atomic: the active row is removed and the
  session inserted in one transaction, so a double tap cannot save twice.
- **Historical estimates are frozen.** Each session stores `pace_used` and
  `calibration_version`. Adding or deleting calibrations only affects
  *future* sessions. Editing a manual session's duration re-estimates with
  that session's own stored pace.
- **No invented numbers.** Without a calibration, sessions are saved with
  duration only and projections say that calibration is needed.
- **Calendar days** are fixed at creation (`local_date`), so changing the
  device timezone never moves past sessions to another day. Future dates never
  count as active. The current streak stays alive until the end of today, and
  is purely informational — no warnings or penalties.
- **Progress**: `remaining = max(0, target − completed)`;
  `remaining time = remaining / stable pace`. Exceeding the target is shown
  normally.

## Architecture

```
lib/
  core/          theme (design tokens), DateKey, Uzbek formatters, id generator
  domain/        entities (Session, CalibrationMeasurement, ActiveSession)
                 logic: count_estimator, pace_calculator, session_factory,
                        progress_calculator, activity_calculator (streaks, calendar)
  data/          database/app_database.dart  (SQLite schema + migrations)
                 repositories/ (sessions, calibrations, active session, settings)
                 backup/backup_service.dart  (export, validated import, reset)
  services/      notification_service.dart   (optional daily reminder)
  presentation/  providers/ (Riverpod), widgets/, screens/
```

- Business logic in `domain/` is pure Dart with no Flutter or I/O.
- State: `flutter_riverpod` 3 (`Notifier`/`AsyncNotifier`, no code generation).
  Statistics are derived providers computed from stored sessions.
- Storage: SQLite via `sqflite` (WAL mode). Small settings (target, reminder,
  breathing-aura toggle) use `shared_preferences`.

### Database schema (version 1)

| Table | Purpose |
|---|---|
| `sessions` | id, started_at, ended_at, active_seconds (>0), local_date, source (timed/manual), count_type (exact/estimated/none), exact_count, estimated_count, pace_used, calibration_version, note, created_at, updated_at |
| `calibrations` | id, measured_at, duration_seconds (>0), count (>0), pace |
| `active_session` | the single unfinished session (slot = 1) |
| `meta` | key/value, e.g. `calibration_version` |

**Migrations:** bump `AppDatabase.schemaVersion`, add the upgrade statements
under the new version in `_migrations`, and update `_createLatest`. Upgrades
run step by step; a downgrade refuses to open instead of dropping data.

### Backup format

`Sozlamalar → Eksport (JSON)` writes
`{"app":"istigfar_tracker","format_version":1,"settings":{...},"sessions":[...],"calibrations":[...]}`.
Import parses and validates the **whole** file first; nothing is written if
any record is invalid. Then it **merges** in one transaction: records with an
existing id are kept unchanged, so an import can never overwrite or delete data.

## Setup and build

Requirements: Flutter (stable, Dart ≥ 3.12), Android SDK, JDK 17.

```bash
flutter pub get
flutter test                 # unit, database, state and widget smoke tests
flutter run                  # on a connected Android device / emulator
flutter build apk --release  # build/app/outputs/flutter-apk/app-release.apk
```

### Release build for testers (split per ABI)

```bash
./scripts/build_release.sh
```

This runs analysis and tests, then builds signed, minified release APKs into
`dist/istigfar-<version>/`:

| File | Which phones |
|---|---|
| `Istigfar-<v>-arm64-v8a.apk` | Almost all modern Android phones (2017+) — **share this one** |
| `Istigfar-<v>-armeabi-v7a.apk` | Old/budget 32-bit phones |
| `Istigfar-<v>-x86_64.apk` | Emulators / Chromebooks |

App identity: name **Istig'for**, application id `uz.sakina.istigfar`,
Android 8.0+ (minSdk 26). For each new test build, bump `version:` in
`pubspec.yaml` (e.g. `1.0.1+2`) so testers can install it over the old one.

**Signing key — keep it safe.** The release key is
`android/keystore/istigfar-release.jks`, with passwords in
`android/key.properties`. Both are git-ignored. Back them up somewhere private:
if the key is lost, future builds cannot update an installed app (testers
would have to uninstall and lose their local data). Without
`key.properties` the release build falls back to the debug key.

### Icon

Adaptive vector icon (lotus over still water) in
`android/app/src/main/res/drawable/ic_launcher_foreground.xml` on
`#1B382B`, with an Android 13 themed (monochrome) layer and a separate white
notification icon `ic_notification.xml`.

Fonts (Outfit, Inter, SIL Open Font License) are bundled in `assets/fonts/`,
so the app needs no network access.

## Android notes

- Reminders use `flutter_local_notifications` with inexact daily scheduling
  (no exact-alarm permission needed). On Android 13+ the app asks for the
  notification permission only when the user turns the reminder on. Reminders
  are re-scheduled on app start (to follow timezone changes) and after reboot.
- `WAKE_LOCK` keeps the screen on during active sessions and calibration.
- Core library desugaring is enabled (required by the notifications plugin).

## Tests

`test/domain/` — timing, pause/resume, estimates, exact vs estimated, average
/ median / stable pace, target progress, remaining time, streaks, calendar
aggregation.
`test/data/` — SQLite persistence and recovery after reopen, duplicate
protection, atomic finish, calibration history preservation, add/edit/delete
recalculation through the Riverpod layer, backup round trip and rejection of
invalid files, reset.
`test/widget/` — renders all four tabs with real data, and the full
tap-to-count calibration flow.

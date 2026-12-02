# Morci

Cozy personal day tracker: "today I felt X and did Y". Free, no ads, no accounts.
Repo: https://github.com/eskelt/Morci (public)

## Tech
- Flutter 3.29 (do not upgrade the SDK), Dart 3.7, Android only.
- Material 3, provider for state, sqflite for storage, sqflite_common_ffi for tests.
- Application id: com.diego.morci. Debug builds use applicationIdSuffix ".debug",
  so they can be installed next to the release app.
- Structure: lib/data, lib/features/<feature>, lib/theme.
- UI text in Spanish.
- Data never leaves the phone. INTERNET permission is used ONLY for the update
  check. No analytics.
- Database migrations are versioned and never destructive: updating the app must
  keep all data. Every migration has a test.

## Core features
### Entries
- Several entries per day. Each one saves date and time automatically (editable).
- An entry has a mood (1-5) and, all optional: trackers and a note.
- A tracker can also be logged without a mood.
- Logging a mood takes two taps: pick the face, save.
- Future dates are not allowed.

### Trackers
- Types: yes/no (e.g. "Caca"), counter (glasses of water), scale 1-5 (energy),
  duration (hours of sleep).
- Name, emoji, color, group (Salud, Casa, Ocio...). Create, edit, reorder, archive.
- Sensible examples on first launch, all editable.
- "Not recorded" is different from "no" and from zero.
- Phase 2 adds an "options" type: one-tap labels instead of exact numbers
  (what mood-journal apps do, e.g. sleep: Bien / Regular / Mal). Options come
  in exclusive groups: one choice per group, groups combine. Example for sleep:
  {Bien, Regular, Mal} + {Temprano, Tarde} -> "Bien" and "Temprano" together
  is valid, "Bien" and "Regular" is not. Which trackers use it and their
  options are defined at the start of phase 2. Default trackers move from
  duration to options where it fits. Duration stays available, with quick
  value chips plus fine +/- adjustment.
- Exception for phase 2 only: there are no users yet besides the developer,
  so this change may drop existing tracker data. From then on, migrations are
  never destructive.

### Calendar
- Monthly view, cells colored by average mood of the day.
- Filter chips: select trackers; matching days show their emojis, others are
  dimmed. A day matches if ANY selected filter applies.
- Year in pixels view, colored by mood or by a chosen tracker.
- Tap a day to see and edit its entries.

### Stats (paid features in other apps)
- Mood trend: week, month, year.
- Per tracker: frequency, current and best streak, weekday distribution.
- "What goes with a good day": average mood on days with vs without each tracker.
  Only show it with at least 5 days on each side. Never claim causality.
- Goals such as "3 times a week", with progress. Gentle wording, no guilt.

### Also paid elsewhere
- Several daily reminders (local notifications; handle Android 13 permission and
  core library desugaring).
- App lock with PIN and biometrics (local_auth needs FlutterFragmentActivity).
- Export/import all data as JSON, export CSV, automatic weekly local backup.
- Photos and voice notes attached to entries.

## Look and feel: cozy, chill, lofi
- Light theme "Tarde": background #F6EFE6, surface #FFF9F2, primary #A5715A,
  secondary #8FA68A, text #3E322C.
- Dark theme "Noche": background #1E1B2E, surface #2A2640, primary #B8A1E3,
  secondary #F2B5A7, text #EDE6F2.
- Mood colors 1..5 (pastel red to green): #E8908A, #F4B9A3, #F3D98B, #C3DD9E,
  #8DC99B.
- Five original mood faces drawn with CustomPainter. Each expression is
  recognisable without color.
- Home header: a small animated scene (window, plant, steaming mug) that changes
  with the time of day. Drawn in code, no external images.
- Font: Nunito bundled in assets (OFL). No runtime font downloads.
- Corner radius 20, soft shadows, generous spacing, 200-400 ms ease animations,
  light haptics. Respect "reduce motion".
- Text contrast at least 4.5:1; adjust a shade if a color fails.
- Navigation: Hoy, Calendario, Stats, Ajustes.

## CI/CD
### .github/workflows/ci.yml (pull_request to main)
flutter pub get, flutter analyze, flutter test, flutter build apk --debug.

### .github/workflows/release.yml (push to main, paths-ignore: '**.md')
- permissions: contents: write. Use a concurrency group.
- Java 21 (temurin). subosito/flutter-action with the exact local Flutter version.
- Run analyze and test first.
- Decode secret KEYSTORE_BASE64 to a file. Sign with KEY_ALIAS and
  KEYSTORE_PASSWORD (same password for store and key). Passwords come from
  environment variables, never written to the repo.
- Without signing variables, local release builds fall back to debug signing;
  the release workflow must FAIL if any secret is missing.
- flutter build apk --release --build-name=1.0.${{ github.run_number }}
  --build-number=${{ github.run_number }}
- gh release create v1.0.${{ github.run_number }} with morci.apk attached and
  --generate-notes.
- Never commit *.jks or key.properties.

## In-app update
- On start and on resume (at most every 6 hours):
  GET https://api.github.com/repos/eskelt/Morci/releases/latest (no token).
- Compare tag_name with the installed version (package_info_plus), numerically.
- If newer: dialog with version and release notes, buttons "Actualizar" and
  "Más tarde". "Actualizar" opens the APK asset URL in the browser (url_launcher,
  external application).
- Ajustes has "Buscar actualizaciones" and shows the current version.
- Network errors are silent on automatic checks. Disabled in debug builds.
- Unit test the version comparison.

## Phases (one branch and one pull request each)
0. Project skeleton, theme, both workflows, signing, in-app update
1. Data model, repository, tests, entry screen, mood faces
2. Trackers management
3. Calendar, filters, year in pixels
4. Stats and goals
5. Reminders and app lock
6. Export/import, backup, photos, voice notes
7. Visual polish and home header animation

## Later (not now)
Home screen widget, Google Drive backup, PDF export, ambient lofi sounds.

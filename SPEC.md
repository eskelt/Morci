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

### Trackers (phase 2)
- Types: yes/no, counter (free-text unit, e.g. "vasos"), scale 1-5, duration
  (quick value chips plus fine +/- adjustment), and options.
- Options type: one-tap labels instead of exact numbers. Up to 2 groups, up to
  4 options per group. Each option is an emoji or a text, the user picks. One
  choice per group, groups combine, and a group may stay unpicked. Example,
  Sueño: {Bien, Regular, Mal} + {Temprano, Tarde} -> "Bien" + "Temprano" is
  valid, "Bien" + "Regular" is not, "Bien" alone is valid.
- Yes/no is a toggle (phase 3): tapping the row marks it done and highlights
  it, tapping again unmarks it. There is no separate "no": not done and not
  recorded are the same. Old "no" values (0) read as not done.
- Any tracker value can be cleared back to "not recorded": tapping the chosen
  value again clears it (scale, quick values, options), and counter and
  duration have a clear button. For counter, duration, scale and options
  "not recorded" is still different from zero.
- A tracker has name, emoji, color and category. Create, edit, reorder,
  archive, unarchive. No delete.
- The type of a tracker cannot change once created; to change it, create a new
  tracker (and archive the old one).
- Archived trackers are hidden from Hoy and from filters. Their past logs stay
  visible in the history (calendar, stats).
- Color: fixed pastel palette that matches the theme.
- Emoji picker: bundled list of ~300-400 common emojis with Spanish names and
  synonyms, searchable in Spanish, plus a field to paste any emoji. No
  network.
- Default trackers on first launch, all editable:
  - Salud: Sueño 😴 (options {Bien, Regular, Mal} + {Temprano, Tarde}),
    Energía ⚡ (scale 1-5), Caca 💩 (yes/no), Gimnasio 🏋️ (yes/no),
    Caminar 🚶 (yes/no).
  - Ocio: Leer 📚 (yes/no).
  Mood is not a tracker: it stays as the row of faces.

### Categories (phase 2)
- Categories organise sections (Hoy, tracker list) and filters. They carry no
  other meaning.
- Default: Salud and Ocio. The user can create, rename, reorder and delete
  categories.
- Renaming or deleting a category never changes its trackers or their logs:
  trackers of a deleted category move to "Sin categoría", which always exists
  and cannot be deleted.

### Tracker management screen (phase 2)
- Reached from an edit button next to the "Trackers" title in Hoy and from an
  entry in Ajustes. No new navigation tab.
- Lists trackers by category; archived ones in a separate collapsed section.
- Reorder by dragging, within a category and across categories (dragging into
  another category moves it there).

### Data (phase 2)
- Exception for phase 2 only: there are no users yet besides the developer,
  so the migration may drop existing trackers and their logs and reseed the
  defaults. Entries and moods are kept. From then on, migrations are never
  destructive.

### Calendar (phase 3)
- A Mes / Año switch at the top. Weeks start on Monday.
- Month view: arrows and swipe change month; future days are disabled. Each
  day cell shows the face and color of the average mood of the day (mean of
  its entries that have a mood, rounded). Days without mood stay neutral.
- Filter chips (active trackers only; archived ones are not offered): a day
  matches if ANY selected tracker applies on any of its entries; matching
  days show the emojis of the matching trackers, others are dimmed. Filters
  start empty each time.
- A tracker applies on a day when: yes/no is done; counter > 0; scale,
  duration or options have any value.
- Year in pixels: columns are months, rows are days 1..31 (so the year fills
  the screen height), arrows change year. Colored by mood (average) or by a chosen tracker: the tracker's color
  where it applies (more intense for higher counter/scale/duration values),
  with its emoji in the legend (a pixel is too small for an emoji).
- Archived trackers still count in the history.
- Tap a day: a sheet lists its entries (time, face, trackers, note). Each
  entry can be edited (mood, trackers, note, time) and deleted. "Añadir
  entrada a este día" opens the entry screen with that date. Editing reuses
  the entry screen in edit mode.

### Stats (phase 4)
- A Semana / Mes / Año selector (last 7, 30 or 365 days, counting today)
  drives the whole screen. Layout: mood trend, goals, "what goes with a good
  day", then the trackers list. Tapping a tracker opens its detail.
- Mood trend: a line drawn with CustomPainter (no chart library), one point
  per day in Semana and Mes, one per week (Monday start) in Año. Days without
  mood are gaps, never zero. Shows the period's average mood.
- Per tracker: frequency "X días de los últimos N" and %, current and best
  streak in days, and Monday-to-Sunday bars. Uses the calendar's "applies"
  rule. Today not logged yet does not break the current streak.
- "Qué acompaña a un buen día": average mood on days with vs without each
  tracker, among days with mood in the period, sorted by the difference.
  Fixed sentence "Esto muestra coincidencias, no causas". Fewer than 5 days
  on either side: greyed out with "Faltan datos".
- Goals: optional, one per tracker, "N veces por semana" (1..7) or "N veces
  al mes" (1..31), counted in days where it applies; set in the tracker
  editor. Progress "2 de 3 esta semana" in Stats (with a bar) and under the
  tracker in Hoy. When met: "¡Meta de la semana cumplida! 🌱". Nothing
  negative when missed; the next period starts from zero. Trackers with a
  goal also show a streak of periods met (the current one never breaks it).
- Data: migration v4 adds `goal_count` and `goal_period` to `trackers`
  (NULL = no goal). Non-destructive, with its test.

### Reminders (phase 5)
- Up to 5 daily reminders, each with its time and an on/off switch, in
  Ajustes. Every day, no weekday choice.
- Local notifications (flutter_local_notifications), inexact mode (no exact
  alarm permission). Android 13+ asks for permission when adding or turning
  one on; denied, it stays off with a gentle toast.
- Each notification gets a random text. All texts live in `ReminderTexts`
  (`lib/features/reminders/reminder_texts.dart`).
- One notification per day is scheduled for the next 30 days and rescheduled
  on every app start and change. Rescheduled after reboot.
- Tapping a notification opens Hoy.
- Not done: skipping a reminder when something was already logged.
- App lock (PIN, biometrics) dropped from the plan.

### Also paid elsewhere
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
5. Reminders
6. Export/import, backup, photos, voice notes
7. Visual polish and home header animation

## Later (not now)
Home screen widget, Google Drive backup, PDF export, ambient lofi sounds.

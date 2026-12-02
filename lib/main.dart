import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'data/database.dart';
import 'data/entry_repository.dart';
import 'data/tracker_repository.dart';
import 'features/entries/entry_composer.dart';
import 'features/reminders/reminder_scheduler.dart';
import 'features/reminders/reminders_controller.dart';
import 'features/settings/settings_controller.dart';
import 'features/startup/storage_error_app.dart';
import 'features/update/update_check_store.dart';
import 'features/update/update_checker.dart';
import 'features/update/update_coordinator.dart';
import 'features/update/update_controller.dart';
import 'features/update/version_source.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  final settings = SettingsController(SharedPreferencesSettingsStore(prefs));
  await settings.load();

  final versionSource = PackageInfoVersionSource();
  final updates = UpdateController(
    coordinator: UpdateCoordinator(
      checker: UpdateChecker(http.Client()),
      versionSource: versionSource,
      store: SharedPreferencesUpdateStore(prefs),
    ),
    versionSource: versionSource,
  );

  // Base de datos versionada. Si no abre, no se arranca en memoria: lo
  // registrado se perdería al cerrar. Se muestra el error con «Reintentar».
  final Database db;
  try {
    db = await MorciDatabase.open(
      p.join(await databaseFactory.getDatabasesPath(), 'morci.db'),
    );
  } catch (error) {
    runApp(StorageErrorApp(error: error, onRetry: main));
    return;
  }
  final EntryRepository entries = SqfliteEntryRepository(db);
  final TrackerRepository trackers = SqfliteTrackerRepository(db);

  final composer = EntryComposer(entries: entries, trackers: trackers);
  await composer.load();

  // Recordatorios: al abrir se reprograman los próximos días. Si el sistema
  // falla al programar, la app arranca igual.
  late final RemindersController reminders;
  final scheduler = await LocalNotificationsScheduler.create(
    onTap: () => reminders.notificationTapped(),
  );
  reminders = RemindersController(
    store: SharedPreferencesSettingsStore(prefs),
    scheduler: scheduler,
  );
  try {
    await reminders.load();
  } catch (error) {
    debugPrint('No se pudieron programar los recordatorios: $error');
  }

  runApp(
    MorciApp(
      settings: settings,
      updates: updates,
      entries: entries,
      trackers: trackers,
      composer: composer,
      reminders: reminders,
    ),
  );
}

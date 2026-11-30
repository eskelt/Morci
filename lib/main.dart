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
import 'features/settings/settings_controller.dart';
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

  // Base de datos versionada; si algo falla al abrir, la app arranca en
  // memoria para no bloquear el registro.
  final (EntryRepository entries, TrackerRepository trackers) =
      await _openRepos();

  final composer = EntryComposer(entries: entries, trackers: trackers);
  await composer.load();

  runApp(
    MorciApp(
      settings: settings,
      updates: updates,
      entries: entries,
      trackers: trackers,
      composer: composer,
    ),
  );
}

Future<(EntryRepository, TrackerRepository)> _openRepos() async {
  try {
    final path = p.join(
      await databaseFactory.getDatabasesPath(),
      'morci.db',
    );
    final db = await MorciDatabase.open(path);
    return (SqfliteEntryRepository(db), SqfliteTrackerRepository(db));
  } catch (_) {
    return (InMemoryEntryRepository(), InMemoryTrackerRepository());
  }
}

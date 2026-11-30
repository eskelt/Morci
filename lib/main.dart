import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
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

  runApp(MorciApp(settings: settings, updates: updates));
}

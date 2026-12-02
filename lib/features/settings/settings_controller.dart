import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistencia simple de preferencias (clave/valor).
abstract interface class SettingsStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class SharedPreferencesSettingsStore implements SettingsStore {
  SharedPreferencesSettingsStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<String?> read(String key) async => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) async =>
      _prefs.setString(key, value);
}

/// En memoria, para tests y builds de prueba.
class InMemorySettingsStore implements SettingsStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

/// Tema elegido por la persona: sistema, "Tarde" (claro) o "Noche" (oscuro).
class SettingsController extends ChangeNotifier {
  SettingsController(this._store);

  static const String _themeKey = 'theme_mode';

  final SettingsStore _store;
  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;

  Future<void> load() async {
    final saved = await _store.read(_themeKey);
    _themeMode = _decode(saved);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    await _store.write(_themeKey, mode.name);
  }

  static ThemeMode _decode(String? saved) {
    for (final mode in ThemeMode.values) {
      if (mode.name == saved) return mode;
    }
    return ThemeMode.system;
  }
}

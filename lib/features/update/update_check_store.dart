import 'package:shared_preferences/shared_preferences.dart';

/// Persistencia del timestamp del último chequeo, para no pedir la release
/// más de una vez cada 6 horas.
abstract interface class UpdateCheckStore {
  Future<int?> lastCheckMs();
  Future<void> setLastCheckMs(int epochMs);
}

class SharedPreferencesUpdateStore implements UpdateCheckStore {
  SharedPreferencesUpdateStore(this._prefs);

  static const String _key = 'last_update_check_ms';

  final SharedPreferences _prefs;

  @override
  Future<int?> lastCheckMs() async => _prefs.getInt(_key);

  @override
  Future<void> setLastCheckMs(int epochMs) async =>
      _prefs.setInt(_key, epochMs);
}

/// Implementación en memoria para tests.
class MemoryUpdateCheckStore implements UpdateCheckStore {
  int? _lastCheckMs;

  @override
  Future<int?> lastCheckMs() async => _lastCheckMs;

  @override
  Future<void> setLastCheckMs(int epochMs) async => _lastCheckMs = epochMs;
}

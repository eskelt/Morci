import 'package:flutter/foundation.dart';

import 'update_coordinator.dart';
import 'version_source.dart';

/// Estado del chequeo de actualización, expuesto a la UI.
class UpdateController extends ChangeNotifier {
  UpdateController({
    required UpdateCoordinator coordinator,
    required InstalledVersionSource versionSource,
  })  : _coordinator = coordinator,
        _versionSource = versionSource;

  final UpdateCoordinator _coordinator;
  final InstalledVersionSource _versionSource;

  UpdateCheckResult? _lastResult;
  bool _checking = false;
  String? _installedVersion;

  UpdateCheckResult? get lastResult => _lastResult;
  bool get isChecking => _checking;
  String? get installedVersion => _installedVersion;

  Future<String> loadInstalledVersion() async {
    _installedVersion ??= await _versionSource.installedVersion();
    return _installedVersion!;
  }

  Future<UpdateCheckResult> check({bool force = false}) async {
    _checking = true;
    notifyListeners();
    final result = await _coordinator.check(force: force);
    _lastResult = result;
    _checking = false;
    notifyListeners();
    return result;
  }
}

import 'package:flutter/foundation.dart';

import 'app_version.dart';
import 'update_check_store.dart';
import 'update_checker.dart';
import 'version_source.dart';

enum UpdateCheckStatus { skipped, upToDate, networkError, newRelease }

class UpdateCheckResult {
  const UpdateCheckResult(this.status, [this.release]);

  final UpdateCheckStatus status;
  final ReleaseInfo? release;

  bool get isNewRelease => status == UpdateCheckStatus.newRelease;
  bool get isNetworkError => status == UpdateCheckStatus.networkError;
}

/// Decide cuándo se consulta GitHub: al abrir, al volver de `resumed`,
/// y como máximo una vez cada [minInterval] (6 h).
///
/// En builds de debug el chequeo automático está desactivado: las builds
/// debug se numeran con sufijo y no corresponden a releases publicadas.
class UpdateCoordinator {
  UpdateCoordinator({
    required UpdateChecker checker,
    required InstalledVersionSource versionSource,
    required UpdateCheckStore store,
    Duration minInterval = const Duration(hours: 6),
    int Function()? clock,
    bool allowDebugChecks = false,
  })  : _checker = checker,
        _versionSource = versionSource,
        _store = store,
        _minInterval = minInterval,
        _allowDebugChecks = allowDebugChecks,
        _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final UpdateChecker _checker;
  final InstalledVersionSource _versionSource;
  final UpdateCheckStore _store;
  final Duration _minInterval;
  final bool _allowDebugChecks;
  final int Function() _clock;

  /// [force] es el botón "Buscar actualizaciones" de Ajustes: ignora el
  /// intervalo mínimo, pero deja la marca de timestamp para no castigar
  /// la red en el próximo chequeo automático.
  Future<UpdateCheckResult> check({bool force = false}) async {
    if (kDebugMode && !_allowDebugChecks) {
      return const UpdateCheckResult(UpdateCheckStatus.skipped);
    }
    final now = _clock();
    if (!force) {
      final last = await _store.lastCheckMs();
      if (last != null && now - last < _minInterval.inMilliseconds) {
        return const UpdateCheckResult(UpdateCheckStatus.skipped);
      }
    }
    await _store.setLastCheckMs(now);
    final installed = await _versionSource.installedVersion();
    final release = await _checker.fetchLatest();
    if (release == null) {
      return const UpdateCheckResult(UpdateCheckStatus.networkError);
    }
    if (!isRemoteNewer(release.tagName, installed)) {
      return const UpdateCheckResult(UpdateCheckStatus.upToDate);
    }
    return UpdateCheckResult(UpdateCheckStatus.newRelease, release);
  }
}

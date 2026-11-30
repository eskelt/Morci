import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morci/features/update/update_check_store.dart';
import 'package:morci/features/update/update_checker.dart';
import 'package:morci/features/update/update_coordinator.dart';
import 'package:morci/features/update/version_source.dart';
import 'package:morci/features/update/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

final String _releaseJson = jsonEncode({
  'tag_name': 'v1.0.99',
  'name': 'v1.0.99',
  'body': 'Notas de la release',
  'assets': [
    {'browser_download_url': 'https://download/mori.apk'},
  ],
});

class CountingChecker {
  CountingChecker(this.body, {this.statusCode = 200});

  final String body;
  final int statusCode;
  int calls = 0;

  UpdateChecker get checker => UpdateChecker(MockClient((request) async {
        calls++;
        return http.Response(body, statusCode,
            headers: {'content-type': 'application/json'});
      }));
}

void main() {
  const sixHours = Duration(hours: 6);

  UpdateCoordinator build({
    required CountingChecker client,
    required UpdateCheckStore store,
    required int Function() clock,
    String installed = '1.0.0',
    bool allowDebugChecks = true,
  }) {
    return UpdateCoordinator(
      checker: client.checker,
      versionSource: FixedVersionSource(installed),
      store: store,
      clock: clock,
      allowDebugChecks: allowDebugChecks,
    );
  }

  group('chequeo de actualización', () {
    test('la primera vez encuentra la release nueva', () async {
      final client = CountingChecker(_releaseJson);
      final store = MemoryUpdateCheckStore();
      var now = 1000;
      final coordinator = build(
        client: client,
        store: store,
        clock: () => now,
      );

      final result = await coordinator.check();
      expect(result.status, UpdateCheckStatus.newRelease);
      expect(result.release!.apkUrl, 'https://download/mori.apk');
      expect(result.release!.notes, 'Notas de la release');
      expect(client.calls, 1);
      expect(await store.lastCheckMs(), 1000);
    });

    test('dentro de las 6 horas no vuelve a tocar la red', () async {
      final client = CountingChecker(_releaseJson);
      final store = MemoryUpdateCheckStore();
      var now = 1000;
      final coordinator = build(client: client, store: store, clock: () => now);

      await coordinator.check();
      now = 1000 + sixHours.inMilliseconds - 1;
      final second = await coordinator.check();
      expect(second.status, UpdateCheckStatus.skipped);
      expect(client.calls, 1);
    });

    test('pasadas las 6 horas vuelve a comprobar', () async {
      final client = CountingChecker(_releaseJson);
      final store = MemoryUpdateCheckStore();
      var now = 1000;
      final coordinator = build(client: client, store: store, clock: () => now);

      await coordinator.check();
      now = 1000 + sixHours.inMilliseconds;
      final second = await coordinator.check();
      expect(second.isNewRelease, isTrue);
      expect(client.calls, 2);
    });

    test('el botón manual salta el intervalo', () async {
      final client = CountingChecker(_releaseJson);
      final store = MemoryUpdateCheckStore();
      var now = 1000;
      final coordinator = build(client: client, store: store, clock: () => now);

      await coordinator.check();
      now = 1000 + 1;
      final manual = await coordinator.check(force: true);
      expect(manual.isNewRelease, isTrue);
      expect(client.calls, 2);
    });

    test('la red caída se reporta como error, sin excepción', () async {
      final client = CountingChecker('not json', statusCode: 503);
      final store = MemoryUpdateCheckStore();
      final coordinator = build(
        client: client,
        store: store,
        clock: () => 1000,
      );

      final result = await coordinator.check();
      expect(result.status, UpdateCheckStatus.networkError);
    });

    test('la versión instalada ya es la última', () async {
      final client = CountingChecker(_releaseJson);
      final store = MemoryUpdateCheckStore();
      final coordinator = build(
        client: client,
        store: store,
        clock: () => 1000,
        installed: '1.0.99',
      );

      final result = await coordinator.check();
      expect(result.status, UpdateCheckStatus.upToDate);
    });

    test('en debug el chequeo automático está desactivado', () async {
      final client = CountingChecker(_releaseJson);
      final store = MemoryUpdateCheckStore();
      final coordinator = UpdateCoordinator(
        checker: client.checker,
        versionSource: const FixedVersionSource('1.0.0'),
        store: store,
        clock: () => 1000,
      );

      final result = await coordinator.check();
      expect(result.status, UpdateCheckStatus.skipped);
      expect(client.calls, 0);
    });

    test('comparar versiones se apoya en AppVersion', () {
      expect(isRemoteNewer('v1.0.99', '1.0.0'), isTrue);
    });
  });
}

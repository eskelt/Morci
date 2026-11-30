import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morci/features/update/update_checker.dart';
import 'package:flutter_test/flutter_test.dart';

UpdateChecker checkerWith(http.Client client) => UpdateChecker(client);

void main() {
  group('UpdateChecker', () {
    test('parsea la release y saca la URL del APK', () async {
      final body = jsonEncode({
        'tag_name': 'v1.2.0',
        'name': 'Morci 1.2.0',
        'body': 'Calendario y stats',
        'assets': [
          {'browser_download_url': 'https://x/notes.txt'},
          {'browser_download_url': 'https://x/morci.apk'},
        ],
      });
      final client = MockClient((request) async {
        expect(request.url.toString(),
            'https://api.github.com/repos/eskelt/Morci/releases/latest');
        return http.Response(body, 200, headers: {'content-type': 'application/json'});
      });

      final release = await checkerWith(client).fetchLatest();
      expect(release, isNotNull);
      expect(release!.tagName, 'v1.2.0');
      expect(release.title, 'Morci 1.2.0');
      expect(release.apkUrl, 'https://x/morci.apk');
    });

    test('una release sin APK deja apkUrl vacía', () async {
      final body = jsonEncode({'tag_name': 'v2.0.0', 'name': 'v2.0.0', 'body': ''});
      final client = MockClient((_) async => http.Response(body, 200));

      final release = await checkerWith(client).fetchLatest();
      expect(release!.apkUrl, isNull);
    });

    test('status != 200 da null', () async {
      final client = MockClient((_) async => http.Response('{"tag_name":"v1"}', 403));
      expect(await checkerWith(client).fetchLatest(), isNull);
    });

    test('JSON basura o excepción de red dan null', () async {
      final broken = MockClient((_) async => http.Response('no-json', 200));
      expect(await checkerWith(broken).fetchLatest(), isNull);

      final offline = MockClient((_) async => throw Exception('sin red'));
      expect(await checkerWith(offline).fetchLatest(), isNull);
    });
  });
}

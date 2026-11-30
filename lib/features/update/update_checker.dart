import 'dart:convert';

import 'package:http/http.dart' as http;

/// La última release publicada en GitHub.
class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.title,
    required this.notes,
    required this.apkUrl,
  });

  final String tagName;
  final String title;
  final String notes;

  /// URL del APK de la release, si la release adjunta uno.
  final String? apkUrl;

  factory ReleaseInfo.fromJson(Map<String, dynamic> json) {
    final assets = (json['assets'] as List<dynamic>?) ?? const [];
    String? apk;
    for (final asset in assets) {
      if (asset is! Map<String, dynamic>) continue;
      final url = asset['browser_download_url'] as String?;
      if (url != null && url.toLowerCase().endsWith('.apk')) {
        apk = url;
        break;
      }
    }
    return ReleaseInfo(
      tagName: json['tag_name'] as String? ?? '',
      title: json['name'] as String? ?? (json['tag_name'] as String? ?? ''),
      notes: json['body'] as String? ?? '',
      apkUrl: apk,
    );
  }
}

/// Consulta `releases/latest` del repo. Sin token: es una llamada pública.
class UpdateChecker {
  UpdateChecker(this._client, {String owner = 'eskelt', String repo = 'Morci'})
      : _url = Uri.https('api.github.com', '/repos/$owner/$repo/releases/latest');

  final http.Client _client;
  final Uri _url;

  /// `null` en cualquier fallo (red, JSON inesperado, status != 200):
  /// los chequeos automáticos son silenciosos.
  Future<ReleaseInfo?> fetchLatest() async {
    try {
      final response = await _client.get(
        _url,
        headers: const {'Accept': 'application/vnd.github+json'},
      );
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      return ReleaseInfo.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
}

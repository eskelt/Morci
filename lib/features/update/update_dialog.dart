import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_checker.dart';

typedef LaunchUrl = Future<bool> Function(String url);

Future<bool> _openExternally(String url) => launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );

/// Diálogo de actualización: "Actualizar" abre la URL del APK en el
/// navegador externo; "Más tarde" lo pospone.
Future<void> showUpdateDialog(
  BuildContext context,
  ReleaseInfo release, {
  LaunchUrl? launcher,
}) {
  final launch = launcher ?? _openExternally;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text('Hay una versión nueva: ${release.tagName}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (release.notes.isNotEmpty) Text(release.notes),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Más tarde'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (release.apkUrl != null) {
                launch(release.apkUrl!);
              }
            },
            child: const Text('Actualizar'),
          ),
        ],
      );
    },
  );
}

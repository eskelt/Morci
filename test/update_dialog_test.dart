import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:morci/features/update/update_checker.dart';
import 'package:morci/features/update/update_dialog.dart';

void main() {
  testWidgets('el diálogo ofrece Actualizar y abre la URL del APK',
      (tester) async {
    final opened = <String>[];
    const release = ReleaseInfo(
      tagName: 'v1.0.42',
      title: 'Morci 1.0.42',
      notes: 'Calendario mensual.',
      apkUrl: 'https://github.com/eskelt/Morci/releases/download/v1.0.42/morci.apk',
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          return TextButton(
            onPressed: () => showUpdateDialog(
              context,
              release,
              launcher: (url) async {
                opened.add(url);
                return true;
              },
            ),
            child: const Text('abrir'),
          );
        },
      ),
    ));

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.textContaining('v1.0.42'), findsOneWidget);
    expect(find.text('Calendario mensual.'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);
    expect(find.text('Actualizar'), findsOneWidget);

    await tester.tap(find.text('Más tarde'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);

    // Volver a abrir y pulsar Actualizar: cierra el diálogo y lanza la URL.
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();

    expect(find.text('Actualizar'), findsNothing);
    expect(opened, ['https://github.com/eskelt/Morci/releases/download/v1.0.42/morci.apk']);
  });

  testWidgets('una release sin APK no abre nada', (tester) async {
    final opened = <String>[];
    const release = ReleaseInfo(tagName: 'v2.0.0', title: 'v2.0.0', notes: '', apkUrl: null);

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          return TextButton(
            onPressed: () => showUpdateDialog(
              context,
              release,
              launcher: (url) async {
                opened.add(url);
                return true;
              },
            ),
            child: const Text('abrir'),
          );
        },
      ),
    ));

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();

    expect(opened, isEmpty);
  });
}

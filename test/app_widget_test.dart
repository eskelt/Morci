import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:morci/app.dart';
import 'package:morci/features/settings/settings_controller.dart';
import 'package:morci/features/update/update_check_store.dart';
import 'package:morci/features/update/update_checker.dart';
import 'package:morci/features/update/update_coordinator.dart';
import 'package:morci/features/update/update_controller.dart';
import 'package:morci/features/update/version_source.dart';

final String _releaseJson = jsonEncode({
  'tag_name': 'v1.0.99',
  'name': 'v1.0.99',
  'body': 'Notas',
  'assets': [{'browser_download_url': 'https://download/morci.apk'}],
});

class CallCounter {
  int value = 0;
}

Future<MorciApp> buildApp({CallCounter? counter}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsController(SharedPreferencesSettingsStore(prefs));
  await settings.load();

  final versionSource = const FixedVersionSource('1.0.0');
  final updates = UpdateController(
    coordinator: UpdateCoordinator(
      checker: UpdateChecker(MockClient((_) async {
        if (counter != null) counter.value++;
        return http.Response(_releaseJson, 200);
      })),
      versionSource: versionSource,
      store: MemoryUpdateCheckStore(),
    ),
    versionSource: versionSource,
  );

  return MorciApp(settings: settings, updates: updates);
}

void main() {
  testWidgets('arranca con la navegación Hoy, Calendario, Stats, Ajustes',
      (tester) async {
    await tester.pumpWidget(await buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Calendario'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.textContaining('dos toques'), findsOneWidget);
  });

  testWidgets('en debug la comprobación automática no toca la red',
      (tester) async {
    final counter = CallCounter();
    await tester.pumpWidget(await buildApp(counter: counter));
    await tester.pumpAndSettle();

    // `allowDebugChecks: true` es la única vía para que el test pueda
    // forzar un chequeo manual; la ruta automática la bloquea kDebugMode.
    expect(counter.value, 0);
  });

  testWidgets('Ajustes enseña la versión y el botón de buscar actualizaciones',
      (tester) async {
    await tester.pumpWidget(await buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();

    expect(find.text('Versión instalada: 1.0.0'), findsOneWidget);
    expect(find.text('Buscar actualizaciones'), findsOneWidget);
    expect(find.text('Recordatorios'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('sin anuncios'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('sin anuncios'), findsOneWidget);
  });

  testWidgets('en debug el botón manual avisa sin llamar a GitHub',
      (tester) async {
    final counter = CallCounter();
    await tester.pumpWidget(await buildApp(counter: counter));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar actualizaciones'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('desactivado en builds de debug'), findsOneWidget);
    expect(counter.value, 0);

    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('desactivado en builds de debug'), findsNothing);
  });

  testWidgets('elegir Noche cambia el tema y lo guarda', (tester) async {
    await tester.pumpWidget(await buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Noche'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');

    final context = tester.element(find.text('Ajustes'));
    expect(Theme.of(context).brightness, Brightness.dark);
  });
}

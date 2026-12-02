import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../app.dart';
import '../../theme/morci_theme.dart';

/// Se muestra cuando la base de datos no abre. Antes la app seguía en memoria
/// y lo registrado se perdía al cerrarla sin avisar: ahora no se deja
/// registrar nada que no se vaya a guardar.
class StorageErrorApp extends StatelessWidget {
  const StorageErrorApp({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Morci',
      debugShowCheckedModeBanner: false,
      theme: MorciTheme.tarde,
      darkTheme: MorciTheme.noche,
      locale: morciLocale,
      supportedLocales: const [morciLocale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          return Scaffold(
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text('🫖', style: TextStyle(fontSize: 48), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  Text(
                    'No se pudieron abrir tus datos',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tus registros siguen en el teléfono: Morci no ha borrado nada. '
                    'Para no perder lo que apuntes, no se puede registrar hasta que '
                    'la base de datos abra. Prueba a reintentar o a reiniciar el teléfono.',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    key: const ValueKey('retry-button'),
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                  const SizedBox(height: 20),
                  SelectableText(
                    'Detalle: $error',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

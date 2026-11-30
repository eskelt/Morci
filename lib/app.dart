import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'features/settings/settings_controller.dart';
import 'features/shell/morci_shell.dart';
import 'features/update/update_controller.dart';
import 'features/update/update_watcher.dart';
import 'theme/morci_theme.dart';
/// Raíz de la app: proveedores, temas Tarde/Noche y el watcher de
/// actualizaciones (arranque + resume).
class MorciApp extends StatelessWidget {
  const MorciApp({
    super.key,
    required this.settings,
    required this.updates,
    this.title = 'Morci',
  });

  final SettingsController settings;
  final UpdateController updates;
  final String title;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<UpdateController>.value(value: updates),
      ],
      child: Consumer<SettingsController>(
        builder: (context, settings, child) => MaterialApp(
          title: title,
          debugShowCheckedModeBanner: false,
          theme: MorciTheme.tarde,
          darkTheme: MorciTheme.noche,
          themeMode: settings.themeMode,
          home: UpdateWatcher(controller: updates, child: const MorciShell()),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'data/entry_repository.dart';
import 'data/tracker_repository.dart';
import 'features/entries/entry_composer.dart';
import 'features/reminders/reminder_scheduler.dart';
import 'features/reminders/reminders_controller.dart';
import 'features/settings/settings_controller.dart';
import 'features/shell/morci_shell.dart';
import 'features/update/update_controller.dart';
import 'features/update/update_watcher.dart';
import 'theme/morci_theme.dart';

/// La UI va en español, también los diálogos del SDK (fecha, hora).
const morciLocale = Locale('es');

/// Raíz de la app: proveedores, temas Tarde/Noche y el watcher de
/// actualizaciones (arranque + resume).
///
/// Los repositorios son opcionales: sin ellos la app usa la implementación en
/// memoria (arranque de prueba y tests). Se crean una sola vez, fuera del
/// `build`, para que el cambio de tema no reinicie los datos.
class MorciApp extends StatelessWidget {
  /// Los repositorios y el borrador se crean una sola vez, aquí, y se
  /// conservan entre reconstrucciones del tema.
  MorciApp({
    Key? key,
    required SettingsController settings,
    required UpdateController updates,
    EntryRepository? entries,
    TrackerRepository? trackers,
    EntryComposer? composer,
    RemindersController? reminders,
    String title = 'Morci',
  }) : this._(
         key: key,
         settings: settings,
         updates: updates,
         entries: entries ?? InMemoryEntryRepository(),
         trackers: trackers ?? InMemoryTrackerRepository(),
         composer: composer,
         reminders:
             reminders ??
             RemindersController(
               store: InMemorySettingsStore(),
               scheduler: InMemoryReminderScheduler(),
             ),
         title: title,
       );

  MorciApp._({
    Key? key,
    required this.settings,
    required this.updates,
    required this.entries,
    required this.trackers,
    EntryComposer? composer,
    required this.reminders,
    required this.title,
  }) : composer =
           composer ?? EntryComposer(entries: entries, trackers: trackers);

  final SettingsController settings;
  final UpdateController updates;
  final EntryRepository entries;
  final TrackerRepository trackers;

  /// El borrador vive fuera de `build`: cambiar el tema no lo reinicia.
  final EntryComposer composer;

  final RemindersController reminders;

  final String title;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<UpdateController>.value(value: updates),
        Provider<EntryRepository>.value(value: entries),
        Provider<TrackerRepository>.value(value: trackers),
        ChangeNotifierProvider<EntryComposer>.value(value: composer),
        ChangeNotifierProvider<RemindersController>.value(value: reminders),
      ],
      child: Consumer<SettingsController>(
        builder:
            (context, settings, child) => MaterialApp(
              title: title,
              debugShowCheckedModeBanner: false,
              theme: MorciTheme.tarde,
              darkTheme: MorciTheme.noche,
              themeMode: settings.themeMode,
              locale: morciLocale,
              supportedLocales: const [morciLocale],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: UpdateWatcher(
                controller: updates,
                child: const MorciShell(),
              ),
            ),
      ),
    );
  }
}

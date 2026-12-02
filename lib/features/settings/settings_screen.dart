import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/toast.dart';
import '../reminders/reminders_card.dart';
import '../trackers/tracker_management_screen.dart';
import '../update/update_controller.dart';
import '../update/update_coordinator.dart';
import '../update/update_dialog.dart';
import 'settings_controller.dart';

/// Ajustes: tema, recordatorios, trackers, versión instalada y "Buscar
/// actualizaciones". Exportar llega en una fase posterior.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    final updates = context.read<UpdateController>();
    updates.loadInstalledVersion().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _checkNow() async {
    final updates = context.read<UpdateController>();
    final result = await updates.check(force: true);
    if (!mounted) return;
    switch (result.status) {
      case UpdateCheckStatus.newRelease:
        await showUpdateDialog(context, result.release!);
      case UpdateCheckStatus.upToDate:
        _toast('Ya tienes la última versión.');
      case UpdateCheckStatus.networkError:
        _toast('No se pudo comprobar la versión. ¿Sin conexión?');
      case UpdateCheckStatus.skipped:
        _toast('El chequeo está desactivado en builds de debug.');
    }
  }

  void _toast(String message) {
    showMorciToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final updates = context.watch<UpdateController>();
    final theme = Theme.of(context);

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12, left: 4),
            child: Text('Ajustes de Morci', style: theme.textTheme.titleLarge),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tema', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  // Sin marca de seleccionado y en una sola línea: en pantallas
                  // estrechas el check empujaba el texto a una segunda línea.
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: _OneLine('Sistema'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: _OneLine('Tarde'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: _OneLine('Noche'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged:
                        (selection) => settings.setThemeMode(selection.first),
                  ),
                ],
              ),
            ),
          ),
          const RemindersCard(),
          Card(
            child: ListTile(
              key: const ValueKey('settings-trackers'),
              leading: const Icon(Icons.tune),
              title: const Text('Trackers y categorías'),
              subtitle: const Text('Crear, editar, ordenar y archivar'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openTrackerManagement(context),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Actualizaciones', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    updates.installedVersion == null
                        ? 'Versión: —'
                        : 'Versión instalada: ${updates.installedVersion}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: updates.isChecking ? null : _checkNow,
                    icon:
                        updates.isChecking
                            ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.system_update_alt),
                    label: const Text('Buscar actualizaciones'),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tus datos', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Morci es gratuito, sin anuncios y sin cuentas. '
                    'La única salida a la red es comprobar si hay versión nueva. '
                    'El resto de datos se queda en el teléfono.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Próximamente', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Exportar e importar, fotos y notas de voz.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rótulo que nunca salta de línea: si no cabe, se encoge.
class _OneLine extends StatelessWidget {
  const _OneLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, softWrap: false),
  );
}

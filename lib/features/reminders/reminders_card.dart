import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/palette.dart';
import '../../theme/toast.dart';
import 'reminder.dart';
import 'reminders_controller.dart';

/// Tarjeta de Ajustes: recordatorios diarios, cada uno con su hora y su
/// interruptor. Hasta [Reminder.max].
class RemindersCard extends StatelessWidget {
  const RemindersCard({super.key});

  static const String _denied =
      'Sin permiso para notificar. Actívalo en los ajustes de Android.';

  Future<TimeOfDay?> _pick(BuildContext context, TimeOfDay initial) =>
      showTimePicker(context: context, initialTime: initial);

  Future<void> _add(BuildContext context) async {
    final controller = context.read<RemindersController>();
    final time = await _pick(context, const TimeOfDay(hour: 21, minute: 0));
    if (time == null) return;
    final allowed = await controller.add(time.hour, time.minute);
    if (!allowed && context.mounted) showMorciToast(context, _denied);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RemindersController>();
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recordatorios', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Un aviso cada día a la hora que elijas.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: MorciPalette.muted(theme.colorScheme),
              ),
            ),
            for (final r in controller.reminders)
              _ReminderRow(
                reminder: r,
                onTime: () async {
                  final time = await _pick(
                    context,
                    TimeOfDay(hour: r.hour, minute: r.minute),
                  );
                  if (time != null) {
                    await controller.setTime(r.id, time.hour, time.minute);
                  }
                },
                onEnabled: (on) async {
                  final ok = await controller.setEnabled(r.id, on);
                  if (!ok && context.mounted) showMorciToast(context, _denied);
                },
                onRemove: () => controller.remove(r.id),
              ),
            const SizedBox(height: 4),
            TextButton.icon(
              key: const ValueKey('add-reminder'),
              onPressed: controller.canAdd ? () => _add(context) : null,
              icon: const Icon(Icons.add_alarm),
              label: Text(
                controller.canAdd
                    ? 'Añadir recordatorio'
                    : 'Máximo ${Reminder.max} recordatorios',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.reminder,
    required this.onTime,
    required this.onEnabled,
    required this.onRemove,
  });

  final Reminder reminder;
  final VoidCallback onTime;
  final ValueChanged<bool> onEnabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time =
        '${reminder.hour.toString().padLeft(2, '0')}:'
        '${reminder.minute.toString().padLeft(2, '0')}';
    return Row(
      key: ValueKey('reminder-${reminder.id}'),
      children: [
        TextButton(
          key: ValueKey('reminder-time-${reminder.id}'),
          onPressed: onTime,
          child: Text(
            time,
            style: theme.textTheme.headlineSmall?.copyWith(
              color:
                  reminder.enabled
                      ? null
                      : MorciPalette.muted(theme.colorScheme),
            ),
          ),
        ),
        const Spacer(),
        Switch(
          key: ValueKey('reminder-switch-${reminder.id}'),
          value: reminder.enabled,
          onChanged: onEnabled,
        ),
        IconButton(
          key: ValueKey('reminder-remove-${reminder.id}'),
          tooltip: 'Quitar',
          icon: const Icon(Icons.delete_outline),
          onPressed: onRemove,
        ),
      ],
    );
  }
}

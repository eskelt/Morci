import 'package:flutter/foundation.dart';

import '../settings/settings_controller.dart';
import 'reminder.dart';
import 'reminder_scheduler.dart';

/// Recordatorios: la lista guardada y lo programado en el sistema, siempre a
/// la par. Cada cambio guarda y reprograma.
class RemindersController extends ChangeNotifier {
  RemindersController({
    required SettingsStore store,
    required ReminderScheduler scheduler,
    DateTime Function()? clock,
  }) : _store = store,
       _scheduler = scheduler,
       _clock = clock ?? DateTime.now;

  static const String _key = 'reminders';

  final SettingsStore _store;
  final ReminderScheduler _scheduler;
  final DateTime Function() _clock;

  List<Reminder> _reminders = const [];

  List<Reminder> get reminders => List.unmodifiable(_reminders);
  bool get canAdd => _reminders.length < Reminder.max;

  /// Sube cada vez que se toca una notificación: la navegación vuelve a Hoy.
  final ValueNotifier<int> taps = ValueNotifier<int>(0);

  void notificationTapped() => taps.value++;

  /// Carga y reprograma: así la ventana de días por delante se renueva cada
  /// vez que se abre la app.
  Future<void> load() async {
    _reminders = Reminder.decodeAll(await _store.read(_key));
    notifyListeners();
    await _reschedule();
  }

  /// Añade uno a [hour]:[minute]. `false` si no hay permiso para notificar
  /// (se guarda igual, desactivado, para no perder la hora).
  Future<bool> add(int hour, int minute) async {
    if (!canAdd) return true;
    final allowed = await _scheduler.requestPermission();
    final id =
        _reminders.isEmpty
            ? 1
            : _reminders.map((r) => r.id).reduce((a, b) => a > b ? a : b) + 1;
    await _save([
      ..._reminders,
      Reminder(id: id, hour: hour, minute: minute, enabled: allowed),
    ]);
    return allowed;
  }

  Future<void> setTime(int id, int hour, int minute) =>
      _update(id, (r) => r.copyWith(hour: hour, minute: minute));

  /// Activar pide permiso; sin él, se queda desactivado y devuelve `false`.
  Future<bool> setEnabled(int id, bool enabled) async {
    if (enabled && !await _scheduler.requestPermission()) return false;
    await _update(id, (r) => r.copyWith(enabled: enabled));
    return true;
  }

  Future<void> remove(int id) => _save([
    for (final r in _reminders)
      if (r.id != id) r,
  ]);

  Future<void> _update(int id, Reminder Function(Reminder) change) =>
      _save([for (final r in _reminders) r.id == id ? change(r) : r]);

  Future<void> _save(List<Reminder> next) async {
    _reminders = [...next]..sort(
      (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
    );
    notifyListeners();
    await _store.write(_key, Reminder.encodeAll(_reminders));
    await _reschedule();
  }

  Future<void> _reschedule() =>
      _scheduler.replaceAll(planNotifications(_reminders, _clock()));

  @override
  void dispose() {
    taps.dispose();
    super.dispose();
  }
}

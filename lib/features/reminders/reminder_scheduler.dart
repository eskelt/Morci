import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'reminder.dart';
import 'reminder_texts.dart';

/// Programa las notificaciones en el sistema.
abstract interface class ReminderScheduler {
  /// Pide permiso para notificar (Android 13+). `true` si se puede.
  Future<bool> requestPermission();

  /// Sustituye todo lo programado por [planned].
  Future<void> replaceAll(List<PlannedNotification> planned);
}

/// No programa nada: guarda lo último pedido. Para tests y builds de prueba.
class InMemoryReminderScheduler implements ReminderScheduler {
  InMemoryReminderScheduler({this.allowed = true});

  /// Respuesta al pedir permiso.
  bool allowed;
  List<PlannedNotification> planned = const [];

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> replaceAll(List<PlannedNotification> planned) async =>
      this.planned = planned;
}

/// Con flutter_local_notifications. Modo inexacto: no necesita el permiso de
/// alarmas exactas y unos minutos de margen no importan en un recordatorio.
class LocalNotificationsScheduler implements ReminderScheduler {
  LocalNotificationsScheduler._(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  /// Inicializa el plugin y la zona horaria. [onTap] se llama al tocar una
  /// notificación con la app abierta o en segundo plano.
  static Future<LocalNotificationsScheduler> create({
    required VoidCallback onTap,
  }) async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Sin zona conocida se queda en UTC: mejor que no avisar.
    }
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (_) => onTap(),
    );
    return LocalNotificationsScheduler._(plugin);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? true;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      ReminderTexts.channelName,
      channelDescription: ReminderTexts.channelDescription,
    ),
  );

  @override
  Future<void> replaceAll(List<PlannedNotification> planned) async {
    await _plugin.cancelAll();
    for (final n in planned) {
      await _plugin.zonedSchedule(
        n.id,
        ReminderTexts.title,
        n.body,
        tz.TZDateTime.from(n.when, tz.local),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

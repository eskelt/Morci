import 'dart:convert';
import 'dart:math';

import 'reminder_texts.dart';

/// Un recordatorio diario a una hora.
class Reminder {
  const Reminder({
    required this.id,
    required this.hour,
    required this.minute,
    this.enabled = true,
  });

  /// Estable: identifica sus notificaciones programadas.
  final int id;
  final int hour;
  final int minute;
  final bool enabled;

  /// Máximo de recordatorios (spec).
  static const int max = 5;

  Reminder copyWith({int? hour, int? minute, bool? enabled}) => Reminder(
    id: id,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    enabled: enabled ?? this.enabled,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'enabled': enabled,
  };

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
    id: json['id'] as int,
    hour: json['hour'] as int,
    minute: json['minute'] as int,
    enabled: json['enabled'] as bool,
  );

  static String encodeAll(List<Reminder> reminders) =>
      jsonEncode([for (final r in reminders) r.toJson()]);

  static List<Reminder> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      return [
        for (final item in jsonDecode(raw) as List)
          Reminder.fromJson(item as Map<String, dynamic>),
      ];
    } on FormatException {
      return const [];
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.id == id &&
      other.hour == hour &&
      other.minute == minute &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, hour, minute, enabled);
}

/// Una notificación concreta que hay que programar.
class PlannedNotification {
  const PlannedNotification(this.id, this.when, this.body);

  final int id;
  final DateTime when;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is PlannedNotification &&
      other.id == id &&
      other.when == when &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, when, body);

  @override
  String toString() => 'PlannedNotification($id, $when, $body)';
}

/// Días por delante que se programan. Una notificación por día y no una
/// repetida, para que cada una lleve su texto; se reprograma al abrir la app.
const int plannedDays = 30;

/// Las notificaciones de los próximos [plannedDays] días de los recordatorios
/// activos, a partir de [now] (lo que ya pasó hoy no se programa). Cada una
/// con un texto al azar de [ReminderTexts.bodies].
List<PlannedNotification> planNotifications(
  List<Reminder> reminders,
  DateTime now, {
  Random? random,
}) {
  random ??= Random();
  final bodies = ReminderTexts.bodies;
  final today = DateTime(now.year, now.month, now.day);
  return [
    for (final r in reminders)
      if (r.enabled)
        for (var d = 0; d < plannedDays; d++)
          if (DateTime(today.year, today.month, today.day + d, r.hour, r.minute)
              case final at when at.isAfter(now))
            PlannedNotification(
              r.id * 100 + d,
              at,
              bodies[random.nextInt(bodies.length)],
            ),
  ];
}

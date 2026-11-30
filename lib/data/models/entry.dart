import 'package:intl/intl.dart';

import 'tracker.dart';

final DateFormat _dayFormat = DateFormat('yyyy-MM-dd');

/// Una entrada del diario: día, fecha y hora (editables), mood opcional
/// (1..5), trackers y nota opcionales.
class MorciEntry {
  const MorciEntry({
    this.id,
    required this.date,
    required this.loggedAt,
    this.mood,
    this.note,
    this.logs = const <TrackerLog>[],
  });

  /// `null` hasta que se guarda.
  final int? id;

  /// Día al que pertenece (siempre medianoche local).
  final DateTime date;

  /// Fecha y hora del registro, editables.
  final DateTime loggedAt;

  /// 1..5, `null` cuando sólo se registraron trackers.
  final int? mood;
  final String? note;
  final List<TrackerLog> logs;

  DateTime get day => DateTime(date.year, date.month, date.day);

  bool get hasMood => mood != null;

  /// Hay algo que guardar: un mood o al menos un tracker registrado.
  bool get hasContent => mood != null || logs.isNotEmpty;

  /// Dos entradas son la misma cuando tienen los mismos datos, incluidos
  /// los trackers en el mismo orden.
  @override
  bool operator ==(Object other) =>
      other is MorciEntry &&
      other.id == id &&
      other.date == date &&
      other.loggedAt == loggedAt &&
      other.mood == mood &&
      other.note == note &&
      _sameLogs(other.logs, logs);

  @override
  int get hashCode =>
      Object.hash(id, date, loggedAt, mood, note, Object.hashAll(logs));

  static bool _sameLogs(List<TrackerLog> a, List<TrackerLog> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  MorciEntry copyWith({
    int? id,
    DateTime? date,
    DateTime? loggedAt,
    int? mood,
    String? note,
    List<TrackerLog>? logs,
  }) =>
      MorciEntry(
        id: id ?? this.id,
        date: date ?? this.date,
        loggedAt: loggedAt ?? this.loggedAt,
        mood: mood ?? this.mood,
        note: note ?? this.note,
        logs: logs ?? this.logs,
      );
}

/// Clave de día para la base de datos: `yyyy-MM-dd`, ordenable como texto.
String dayKey(DateTime day) => _dayFormat.format(day);

/// Medianoche local del día de [dt].
DateTime startOfDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

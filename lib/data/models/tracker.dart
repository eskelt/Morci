/// Tipos de tracker del spec.
enum TrackerType {
  /// sí / no / no registrado
  yesNo,

  /// cuentas enteras (vasos de agua)
  counter,

  /// del 1 al 5 (energía)
  scale,

  /// horas (sueño)
  duration,
}

TrackerType trackerTypeFromName(String name) =>
    TrackerType.values.byName(name);

/// Un tracker: nombre, emoji, color, tipo y grupo (Salud, Casa, Ocio...).
class Tracker {
  const Tracker({
    this.id,
    required this.name,
    required this.emoji,
    required this.color,
    required this.type,
    required this.group,
    this.unit = '',
    this.sortOrder = 0,
    this.archived = false,
  });

  final int? id;
  final String name;
  final String emoji;

  /// ARGB, tal cual del spec: se usa para dibujar, no bajo texto.
  final int color;
  final TrackerType type;
  final String group;

  /// Textito tras el número ("vasos", "h"). Vacío en yesNo y scale.
  final String unit;
  final int sortOrder;
  final bool archived;

  Tracker copyWith({
    int? id,
    String? name,
    String? emoji,
    int? color,
    TrackerType? type,
    String? group,
    String? unit,
    int? sortOrder,
    bool? archived,
  }) =>
      Tracker(
        id: id ?? this.id,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        color: color ?? this.color,
        type: type ?? this.type,
        group: group ?? this.group,
        unit: unit ?? this.unit,
        sortOrder: sortOrder ?? this.sortOrder,
        archived: archived ?? this.archived,
      );

  @override
  String toString() => 'Tracker($name, $type, group $group, archived $archived)';
}

/// El valor registrado de un tracker. La ausencia de registro ("no
/// registrado") es un estado distinto de "no" (yesNo 0) y de cero
/// (counter 0): sólo hay fila en `entry_logs` si se registró.
class TrackerLog {
  const TrackerLog({required this.trackerId, required this.value});

  final int trackerId;
  final double value;

  @override
  bool operator ==(Object other) =>
      other is TrackerLog && other.trackerId == trackerId && other.value == value;

  @override
  int get hashCode => Object.hash(trackerId, value);
}

/// Deja el valor dentro del rango del tipo.
double normalizeTrackerValue(Tracker tracker, double value) {
  switch (tracker.type) {
    case TrackerType.yesNo:
      return value >= 0.5 ? 1 : 0;
    case TrackerType.counter:
      return value.clamp(0, 9999).roundToDouble();
    case TrackerType.scale:
      return value.clamp(1, 5).roundToDouble();
    case TrackerType.duration:
      return (value.clamp(0, 24) * 2).roundToDouble() / 2;
  }
}

/// Cómo se lee el valor en la interfaz, en español.
String trackerValueLabel(Tracker tracker, double value) {
  switch (tracker.type) {
    case TrackerType.yesNo:
      return value >= 0.5 ? 'sí' : 'no';
    case TrackerType.counter:
      final n = value.toInt();
      return tracker.unit.isEmpty ? '$n' : '$n ${tracker.unit}';
    case TrackerType.scale:
      return value.toInt().toString();
    case TrackerType.duration:
      final s = value == value.roundToDouble()
          ? value.toInt().toString()
          : value.toStringAsFixed(1);
      return tracker.unit.isEmpty ? '$s h' : '$s ${tracker.unit}';
  }
}

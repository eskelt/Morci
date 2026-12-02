/// Tipos de tracker del spec.
enum TrackerType {
  /// sí / no / no registrado
  yesNo,

  /// cuentas enteras (vasos de agua), con unidad libre
  counter,

  /// del 1 al 5 (energía)
  scale,

  /// horas
  duration,

  /// etiquetas de un toque, en hasta dos grupos excluyentes (sueño)
  options,
}

TrackerType trackerTypeFromName(String name) => TrackerType.values.byName(name);

/// Nombre del tipo en la interfaz.
String trackerTypeLabel(TrackerType type) => switch (type) {
  TrackerType.yesNo => 'Sí / no',
  TrackerType.counter => 'Contador',
  TrackerType.scale => 'Escala 1-5',
  TrackerType.duration => 'Duración',
  TrackerType.options => 'Opciones',
};

/// Límites del tipo opciones (spec): 2 grupos, 4 opciones por grupo.
const int maxOptionGroups = 2;
const int maxOptionsPerGroup = 4;

/// Periodo de una meta. Las semanas empiezan en lunes.
enum GoalPeriod { week, month }

/// Meta amable: [count] días que cuenta el tracker por [period].
class TrackerGoal {
  const TrackerGoal(this.count, this.period);

  final int count;
  final GoalPeriod period;

  /// «3 veces por semana».
  String get label =>
      '$count ${count == 1 ? 'vez' : 'veces'} '
      '${period == GoalPeriod.week ? 'por semana' : 'al mes'}';

  @override
  bool operator ==(Object other) =>
      other is TrackerGoal && other.count == count && other.period == period;

  @override
  int get hashCode => Object.hash(count, period);
}

/// Un tracker: nombre, emoji, color, tipo y categoría.
class Tracker {
  const Tracker({
    this.id,
    required this.name,
    required this.emoji,
    required this.color,
    required this.type,
    this.categoryId,
    this.unit = '',
    this.options = const <List<String>>[],
    this.sortOrder = 0,
    this.archived = false,
    this.goal,
  });

  final int? id;
  final String name;
  final String emoji;

  /// ARGB, de la paleta pastel: se usa para dibujar, no bajo texto.
  final int color;
  final TrackerType type;

  /// `null` es «Sin categoría».
  final int? categoryId;

  /// Textito tras el número ("vasos", "h"). Sólo contador y duración.
  final String unit;

  /// Sólo para [TrackerType.options]: hasta 2 grupos de hasta 4 etiquetas
  /// (emoji o texto). Dentro de un grupo se elige una; los grupos se combinan.
  final List<List<String>> options;
  final int sortOrder;
  final bool archived;

  /// Meta opcional (fase 4); `null` sin meta.
  final TrackerGoal? goal;

  /// [categoryId] y [goal] se pasan envueltos para poder ponerlo a `null`
  /// (mover a «Sin categoría»).
  Tracker copyWith({
    int? id,
    String? name,
    String? emoji,
    int? color,
    TrackerType? type,
    int? Function()? categoryId,
    String? unit,
    List<List<String>>? options,
    int? sortOrder,
    bool? archived,
    TrackerGoal? Function()? goal,
  }) => Tracker(
    id: id ?? this.id,
    name: name ?? this.name,
    emoji: emoji ?? this.emoji,
    color: color ?? this.color,
    type: type ?? this.type,
    categoryId: categoryId != null ? categoryId() : this.categoryId,
    unit: unit ?? this.unit,
    options: options ?? this.options,
    sortOrder: sortOrder ?? this.sortOrder,
    archived: archived ?? this.archived,
    goal: goal != null ? goal() : this.goal,
  );

  @override
  String toString() =>
      'Tracker($name, $type, category $categoryId, archived $archived)';
}

/// Una categoría: sólo organiza secciones y filtros. Renombrarla o borrarla
/// no cambia sus trackers.
class TrackerCategory {
  const TrackerCategory({this.id, required this.name, this.sortOrder = 0});

  final int? id;
  final String name;
  final int sortOrder;

  /// Nombre de la sección de los trackers sin categoría (`categoryId` null).
  static const String noneName = 'Sin categoría';

  TrackerCategory copyWith({int? id, String? name, int? sortOrder}) =>
      TrackerCategory(
        id: id ?? this.id,
        name: name ?? this.name,
        sortOrder: sortOrder ?? this.sortOrder,
      );

  @override
  bool operator ==(Object other) =>
      other is TrackerCategory &&
      other.id == id &&
      other.name == name &&
      other.sortOrder == sortOrder;

  @override
  int get hashCode => Object.hash(id, name, sortOrder);

  @override
  String toString() => 'TrackerCategory($id, $name)';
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
      other is TrackerLog &&
      other.trackerId == trackerId &&
      other.value == value;

  @override
  int get hashCode => Object.hash(trackerId, value);
}

/// Elección de un tracker de opciones, guardada en un solo número:
/// `primero + 5 · segundo`, donde 0 es «sin elegir» y 1..4 la opción.
/// Así cabe en `entry_logs.value` como los demás tipos. Ambos a 0 no se
/// guarda: es «no registrado».
class OptionChoice {
  const OptionChoice(this.first, this.second);

  /// 0 = sin elegir; 1..4 = índice de la opción + 1, por grupo.
  final int first;
  final int second;

  static const OptionChoice none = OptionChoice(0, 0);

  factory OptionChoice.decode(double value) {
    final v = value.round().clamp(0, 24);
    return OptionChoice(v % 5, v ~/ 5);
  }

  double encode() => (first + 5 * second).toDouble();

  bool get isEmpty => first == 0 && second == 0;

  /// Elección (1-based) del [group] (0 o 1).
  int of(int group) => group == 0 ? first : second;

  /// Toca la opción [index] (0-based) del [group]: la elige, o la quita si ya
  /// estaba elegida. Elegir una quita la otra del mismo grupo.
  OptionChoice toggle(int group, int index) {
    final pick = of(group) == index + 1 ? 0 : index + 1;
    return group == 0 ? OptionChoice(pick, second) : OptionChoice(first, pick);
  }

  @override
  bool operator ==(Object other) =>
      other is OptionChoice && other.first == first && other.second == second;

  @override
  int get hashCode => Object.hash(first, second);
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
    case TrackerType.options:
      // Cada grupo dentro de sus opciones; lo que no existe queda sin elegir.
      final c = OptionChoice.decode(value);
      int fit(int pick, int group) =>
          group < tracker.options.length &&
                  pick <= tracker.options[group].length
              ? pick
              : 0;
      return OptionChoice(fit(c.first, 0), fit(c.second, 1)).encode();
  }
}

/// Cómo se lee el valor en la interfaz, en español.
String trackerValueLabel(Tracker tracker, double value) {
  switch (tracker.type) {
    case TrackerType.yesNo:
      // Interruptor: hecho o no; un «no» antiguo (0) se lee como no hecho.
      return value >= 0.5 ? 'hecho' : 'no hecho';
    case TrackerType.counter:
      final n = value.toInt();
      return tracker.unit.isEmpty ? '$n' : '$n ${tracker.unit}';
    case TrackerType.scale:
      return value.toInt().toString();
    case TrackerType.duration:
      final s =
          value == value.roundToDouble()
              ? value.toInt().toString()
              : value.toStringAsFixed(1);
      return tracker.unit.isEmpty ? '$s h' : '$s ${tracker.unit}';
    case TrackerType.options:
      final c = OptionChoice.decode(value);
      return [
        for (var g = 0; g < tracker.options.length; g++)
          if (c.of(g) > 0 && c.of(g) <= tracker.options[g].length)
            tracker.options[g][c.of(g) - 1],
      ].join(' · ');
  }
}

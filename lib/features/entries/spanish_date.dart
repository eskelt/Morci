const List<String> _weekdays = <String>[
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

const List<String> _months = <String>[
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// `martes 30 de diciembre de 2026`, sin depender de la inicialización de
/// `intl` en el arranque.
String spanishDate(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${day.day} de ${_months[day.month - 1]} de ${day.year}';

/// `14:35`.
String spanishTime(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// `diciembre de 2026`.
String spanishMonth(int year, int month) => '${_months[month - 1]} de $year';

/// Inicial del mes: `E`, `F`…
String spanishMonthInitial(int month) => _months[month - 1][0].toUpperCase();

/// Iniciales de lunes a domingo (la semana empieza en lunes).
const List<String> spanishWeekdayInitials = <String>[
  'L', 'M', 'X', 'J', 'V', 'S', 'D',
];

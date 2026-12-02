/// Textos de las notificaciones de recordatorio, juntos para revisarlos.
/// Cada día se usa uno distinto, en rotación.
class ReminderTexts {
  ReminderTexts._();

  /// Título de la notificación.
  static const String title = 'Morci';

  /// Cuerpos posibles; se rotan por día y por recordatorio.
  static const List<String> bodies = [
    '¿Qué tal va el día? 🌱',
    '¿Cómo está siendo hoy?',
    'Pooping?',
    'Caquita?',
    'Cosita guapa',
    'Amorcito!',
    'Amorchochito!',
    'SARA!',
    'Guapi!',
    'Culazo',
    'Sé feliz amor',
    'Te quiero ❤️',
    'Qué mujer bufff',
    'Muy tarde! Muuuy tarde!',
    'Hola amiguitos de YouTube',
    'Hoy yo seré la luz que te guíe',
    'Ánimo'
  ];

  /// Nombre del canal en los ajustes de notificaciones de Android.
  static const String channelName = 'Recordatorios';
  static const String channelDescription =
      'Avisos a la hora que elijas para registrar cómo va el día.';
}

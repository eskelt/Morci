/// Textos de las notificaciones de recordatorio, juntos para revisarlos.
/// Cada aviso lleva uno al azar.
class ReminderTexts {
  ReminderTexts._();

  /// Título de la notificación.
  static const String title = 'Morci';

  /// Cuerpos posibles; cada aviso elige uno al azar.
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
    'Ánimo',
    'Jódete! ✊',
    'Sonríe 😄',
    "Esta es la validación que necesitas",
    "Lo estás haciendo genial!",
    "Sigue así!",
    "You're the bestest",
    "I love you ❤️",
    "ImíTaMe DiEgO ImItAmEeEeEeE",
    "Mimimimimimimimimimimimi",
    "Calladita"
  ];

  /// Nombre del canal en los ajustes de notificaciones de Android.
  static const String channelName = 'Recordatorios';
  static const String channelDescription =
      'Avisos a la hora que elijas para registrar cómo va el día.';
}

import 'dart:math' as math;
import 'dart:ui' show Color;

/// Utilidades de contraste (WCAG) para el requisito de accesibilidad:
/// el texto debe tener al menos 4.5:1 sobre su fondo.
///
/// Si un color de la marca no llega al umbral, se oscurece un paso
/// ([adjustForContrast]) hasta cumplirlo.
double relativeLuminance(Color color) {
  final red = _linear(color.r * 255.0);
  final green = _linear(color.g * 255.0);
  final blue = _linear(color.b * 255.0);
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
}

double _linear(double channel) {
  final c = channel / 255.0;
  return c <= 0.045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

/// Razón de contraste entre dos colores: de 1 (idénticos) a 21.
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final bright = math.max(la, lb);
  final dark = math.min(la, lb);
  return (bright + 0.05) / (dark + 0.05);
}

/// Peor contraste de un color de texto sobre una lista de fondos.
double worstContrast(Color text, List<Color> backgrounds) =>
    backgrounds.map((bg) => contrastRatio(text, bg)).reduce(math.min);

/// Oscurece un color un `amount` (0..1) conservando su matiz.
Color toneDown(Color color, double amount) {
  final factor = 1.0 - amount;
  return Color.fromARGB(
    _clamp255(color.a * 255.0),
    _clamp255(color.r * 255.0 * factor),
    _clamp255(color.g * 255.0 * factor),
    _clamp255(color.b * 255.0 * factor),
  );
}

int _clamp255(num value) {
  final rounded = value.round();
  if (rounded < 0) return 0;
  if (rounded > 255) return 255;
  return rounded;
}

/// Oscurece `background` en pasos del 4 % hasta que `onColor` alcance
/// `target` de contraste sobre él.
Color adjustForContrast(Color background, Color onColor, {double target = 4.5}) {
  var current = background;
  for (var step = 0; step < 40 && contrastRatio(onColor, current) < target; step++) {
    current = toneDown(current, 0.04);
  }
  return current;
}

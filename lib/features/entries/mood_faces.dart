import 'package:flutter/material.dart';

import '../../theme/contrast.dart';
import '../../theme/morci_theme.dart';
import '../../theme/motion.dart';
import '../../data/models/mood.dart';

/// Las cinco caras se dibujan con trazos: los rasgos se reconocen sin color
/// (el spec lo pide), y el color sólo acompaña.
typedef MoodFaceParts = ({Path head, Path eyes, Path mouth});

/// Trazos de la cara de [level] (1..5) dentro de un cuadro [size].
MoodFaceParts moodFaceParts(int level, Size size) {
  final s = size.width;
  final cx = s / 2;
  final cy = s / 2;
  final r = s * 0.36;

  final head = Path()
    ..addOval(Rect.fromLTWH(cx - r, cy - r, 2 * r, 2 * r));

  // Ojos por encima del centro, con sitio libre para la boca debajo.
  final eyeY = cy - r * 0.28;
  final eyeDX = r * 0.40;
  final eyes = Path();
  for (final dx in [-eyeDX, eyeDX]) {
    final x = cx + dx;
    // `out` apunta hacia el borde de la cara: -1 a la izquierda, 1 a la derecha.
    final out = dx < 0 ? -1.0 : 1.0;
    if (level == 5) {
      // ojos felices, arcos "^"
      eyes.moveTo(x - r * 0.17, eyeY + r * 0.07);
      eyes.quadraticBezierTo(x, eyeY - r * 0.20, x + r * 0.17, eyeY + r * 0.07);
    } else {
      final er = r * 0.09;
      eyes.addOval(Rect.fromCircle(center: Offset(x, eyeY), radius: er));
    }
    if (level == 1) {
      // cejas tristes: el extremo interior sube
      eyes.moveTo(x + out * r * 0.20, eyeY - r * 0.22);
      eyes.lineTo(x - out * r * 0.14, eyeY - r * 0.40);
    }
  }

  // Boca. `bend` > 0 baja el centro (sonrisa, ∪); < 0 lo sube (tristeza, ∩).
  // La boca triste baja un poco para no acercarse a los ojos.
  const bends = [-0.44, -0.22, 0.0, 0.30, 0.52];
  const widths = [0.40, 0.32, 0.36, 0.46, 0.56];
  final bend = r * bends[level - 1];
  final halfW = r * widths[level - 1];
  final mouthY = cy + r * (bend < 0 ? 0.52 : 0.30);
  final mouth = Path()
    ..moveTo(cx - halfW, mouthY)
    ..quadraticBezierTo(cx, mouthY + bend, cx + halfW, mouthY);
  if (level == 5) {
    // sonrisa abierta: se cierra con la línea de arriba
    mouth.close();
  }

  return (head: head, eyes: eyes, mouth: mouth);
}

/// Pinta la cara con un sólo color de trazo, y relleno opcional cuando se
/// elige esa cara.
class MoodFacePainter extends CustomPainter {
  const MoodFacePainter({
    required this.level,
    required this.color,
    this.fillColor,
    this.strokeWidth = 3.0,
  });

  final int level;
  final Color color;
  final Color? fillColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final parts = moodFaceParts(level, size);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (fillColor != null) {
      canvas.drawPath(
        parts.head,
        Paint()..style = PaintingStyle.fill..color = fillColor!,
      );
    }
    canvas.drawPath(parts.head, stroke);
    canvas.drawPath(parts.eyes, stroke);
    canvas.drawPath(parts.mouth, stroke);
  }

  @override
  bool shouldRepaint(MoodFacePainter old) =>
      old.level != level || old.color != color || old.fillColor != fillColor;
}

/// La cara, tappable. `key` en la llamada (`ValueKey('face-3')`) permite
/// localizarla en los tests.
class MoodFace extends StatelessWidget {
  const MoodFace({
    super.key,
    required this.level,
    this.size = 72,
    this.selected = false,
    this.onTap,
    this.strokeWidth = 3.0,
  });

  final int level;
  final double size;
  final bool selected;
  final VoidCallback? onTap;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final painter = MoodFacePainter(
      level: level,
      // Sin elegir: sólo el contorno en su color de mood, sin relleno (un
      // relleno translúcido se enturbiaba sobre el fondo oscuro de Noche).
      // Elegida: relleno pleno y trazo oscuro, legible en Tarde y en Noche.
      // En Tarde el pastel se pierde sobre el crema: se oscurece hasta 3:1
      // (mínimo WCAG para gráficos). En Noche el pastel ya contrasta.
      color: selected
          ? MorciColors.tardeText
          : Theme.of(context).brightness == Brightness.light
              ? adjustForContrast(MorciColors.moodColor(level), scheme.surface,
                  target: 3)
              : MorciColors.moodColor(level),
      fillColor: selected ? MorciColors.moodColor(level) : null,
      strokeWidth: strokeWidth,
    );
    final face = AnimatedScale(
      scale: selected ? 1.12 : 1.0,
      duration: MorciMotion.reduceMotion ? Duration.zero : MorciMotion.medium,
      curve: MorciMotion.curve,
      child: CustomPaint(size: Size.square(size), painter: painter),
    );
    return Semantics(
      label: Mood.label(level),
      selected: selected,
      onTap: onTap,
      child: GestureDetector(onTap: onTap, child: face),
    );
  }
}

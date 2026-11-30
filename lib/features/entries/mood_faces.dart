import 'package:flutter/material.dart';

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
  final eyeY = cy - r * 0.35;
  final eyeDX = r * 0.42;
  final eyes = Path();
  if (level == 5) {
    // ojos felices, dos arcos "^"
    for (final dx in [-eyeDX, eyeDX]) {
      final x = cx + dx;
      eyes.moveTo(x - r * 0.16, eyeY + r * 0.08);
      eyes.quadraticBezierTo(x, eyeY - r * 0.18, x + r * 0.16, eyeY + r * 0.08);
    }
  } else {
    final er = level == 1 ? r * 0.13 : level == 2 ? r * 0.11 : r * 0.10;
    for (final dx in [-eyeDX, eyeDX]) {
      eyes.addOval(Rect.fromLTWH(cx + dx - er, eyeY - er, 2 * er, 2 * er));
      if (level == 1) {
        // párpados caídos, hacia afuera
        final sign = dx < 0 ? -1 : 1;
        eyes.moveTo(cx + dx - er, eyeY - er * 0.6);
        eyes.lineTo(cx + dx + sign * er * 2.2, eyeY - er * 2.4);
      }
    }
  }

  // Boca. `drop` positivo va hacia abajo (coordenadas de canvas): eso es
  // un gesto de desagrado; negativo, sonrisa.
  final mouthY = cy + r * 0.42;
  final halfW = r * (level == 5 ? 0.60 : level == 4 ? 0.48 : level == 3 ? 0.42 : 0.40);
  final drop = r * (level == 1
      ? 0.30
      : level == 2
          ? 0.14
          : level == 3
              ? 0
              : level == 4
                  ? -0.16
                  : -0.34);
  final mouth = Path()
    ..moveTo(cx - halfW, mouthY)
    ..quadraticBezierTo(cx, mouthY + drop, cx + halfW, mouthY);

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
      color: scheme.onSurface,
      fillColor: selected ? MorciColors.moodColor(level).withValues(alpha: 0.55) : null,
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

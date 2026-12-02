import 'package:flutter/material.dart';

import '../../theme/morci_theme.dart';
import '../../theme/palette.dart';
import 'stats_logic.dart';

/// Línea del mood (1 abajo, 5 arriba). Los huecos cortan la línea: un día
/// sin mood no es un mood bajo. Cada punto lleva el color de su cara.
class MoodTrendChart extends StatelessWidget {
  const MoodTrendChart({super.key, required this.points});

  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Gráfica de la tendencia del mood',
      child: CustomPaint(
        size: Size.infinite,
        painter: _TrendPainter(
          points: points,
          grid: MorciPalette.border(scheme).withValues(alpha: 0.6),
          line: MorciPalette.muted(scheme),
          label: Theme.of(
            context,
          ).textTheme.labelSmall!.copyWith(color: MorciPalette.muted(scheme)),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.grid,
    required this.line,
    required this.label,
  });

  final List<TrendPoint> points;
  final Color grid;
  final Color line;
  final TextStyle label;

  static const double _left = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - 6;
    final w = size.width - _left - 6;
    double y(double mood) => 3 + h * (5 - mood) / 4;
    double x(int i) =>
        _left + (points.length <= 1 ? w / 2 : w * i / (points.length - 1));

    final gridPaint =
        Paint()
          ..color = grid
          ..strokeWidth = 1;
    for (var level = 1; level <= 5; level++) {
      canvas.drawLine(
        Offset(_left, y(level.toDouble())),
        Offset(size.width, y(level.toDouble())),
        gridPaint,
      );
      final tp = TextPainter(
        text: TextSpan(text: '$level', style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y(level.toDouble()) - tp.height / 2));
    }

    final linePaint =
        Paint()
          ..color = line.withValues(alpha: 0.7)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
    Path? path;
    for (var i = 0; i < points.length; i++) {
      final m = points[i].mood;
      if (m == null) {
        if (path != null) canvas.drawPath(path, linePaint);
        path = null;
        continue;
      }
      final o = Offset(x(i), y(m));
      path == null
          ? path = (Path()..moveTo(o.dx, o.dy))
          : path.lineTo(o.dx, o.dy);
    }
    if (path != null) canvas.drawPath(path, linePaint);

    final radius = points.length > 40 ? 2.5 : 4.0;
    for (var i = 0; i < points.length; i++) {
      final m = points[i].mood;
      if (m == null) continue;
      canvas.drawCircle(
        Offset(x(i), y(m)),
        radius,
        Paint()..color = MorciColors.moodColor(m.round()),
      );
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.points != points || old.grid != grid || old.line != line;
}

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:morci/data/models/mood.dart';
import 'package:morci/features/entries/mood_faces.dart';

const Size _box = Size(100, 100);
const int _px = 100 * 100;

/// Píxeles de la cara, pintada con el color y el trazo pedidos.
Future<Uint8List> raster(int level,
    {Color? fill,
     double stroke = 3,
     Color color = const Color(0xFF121212)}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  MoodFacePainter(
    level: level,
    color: color,
    fillColor: fill,
    strokeWidth: stroke,
  ).paint(canvas, _box);
  final image = recorder.endRecording().toImageSync(100, 100);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  image.dispose();
  return bytes;
}

/// La silueta, sin color: sólo dónde hay trazo.
Future<List<bool>> maskOf(int level,
    {double stroke = 3,
     Color color = const Color(0xFF121212)}) async {
  final data = await raster(level, stroke: stroke, color: color);
  return [for (var i = 0; i < _px; i++) data[i * 4 + 3] > 40];
}

/// Píxeles pintados que no son de un solo tono: la cara se pinta con un único
/// color, sin añadidos de otros tonos.
Future<int> offHue(int level) async {
  final data = await raster(level);
  var n = 0;
  for (var i = 0; i < _px; i++) {
    if (data[i * 4 + 3] > 40) {
      final r = data[i * 4], g = data[i * 4 + 1], b = data[i * 4 + 2];
      // El color de prueba es gris: todo trazo debe ser gris.
      if (r != g || g != b) n++;
    }
  }
  return n;
}

int painted(List<bool> mask) => mask.where((p) => p).length;

int differences(List<bool> a, List<bool> b) {
  var n = 0;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) n++;
  }
  return n;
}

/// El punto medio de la boca: revela si cae (desagrado) o sube (sonrisa).
double mouthMidY(int level) {
  final metric = moodFaceParts(level, _box).mouth.computeMetrics().first;
  return metric.getTangentForOffset(metric.length / 2)!.position.dy;
}

void main() {
  test('hay cinco caras, y cada una se dibuja ocupando sitio', () async {
    expect(Mood.levels, [1, 2, 3, 4, 5]);
    for (final level in Mood.levels) {
      expect(painted(await maskOf(level)), greaterThan(250),
          reason: 'la cara $level se dibuja y se ve');
    }
  });

  test('el trazo se ve: un ancho mayor pinta más', () async {
    final thin = painted(await maskOf(3, stroke: 2));
    final thick = painted(await maskOf(3, stroke: 6));
    expect(thick, greaterThan(thin * 1.5),
        reason: 'el ancho pedido es el ancho del trazo');
  });

  test('la cara se reconoce sin color: la silueta no depende del color',
      () async {
    for (final level in Mood.levels) {
      final dark = await maskOf(level, color: const Color(0xFF121212));
      final light = await maskOf(level, color: const Color(0xFFFFFFFF));
      expect(differences(dark, light), 0,
          reason: 'la cara $level tiene la misma silueta en cualquier color');
      expect(await offHue(level), 0,
          reason: 'la cara $level se pinta con un solo color, sin añadidos');
    }
  });

  test('las cinco siluetas son distintas entre sí', () async {
    final masks = <int, List<bool>>{};
    for (final level in Mood.levels) {
      masks[level] = await maskOf(level);
    }
    for (final a in Mood.levels) {
      for (final b in Mood.levels) {
        if (b <= a) continue;
        expect(differences(masks[a]!, masks[b]!), greaterThan(60),
            reason: 'las caras $a y $b se distinguen por la forma, no por el color');
      }
    }
  });

  // El centro de la boca respecto a sus extremos: más arriba es un gesto
  // triste (∩), más abajo una sonrisa (∪). En el canvas la y crece hacia abajo.
  test('la boca cambia de curva: 1 y 2 tristes, 3 plana, 4 y 5 sonríen', () {
    double bend(int level) {
      final metric = moodFaceParts(level, _box).mouth.computeMetrics().first;
      final end = metric.getTangentForOffset(0)!.position.dy;
      // El punto de la boca más alejado de la altura de los extremos, con
      // signo: sirve también para la sonrisa abierta (contorno cerrado).
      var most = 0.0;
      for (var i = 0; i <= 100; i++) {
        final y = metric.getTangentForOffset(metric.length * i / 100)!.position.dy;
        if ((y - end).abs() > most.abs()) most = y - end;
      }
      return most;
    }
    expect(bend(3).abs(), lessThan(0.5), reason: '3: boca recta');
    expect(bend(1), lessThan(-3), reason: '1: centro arriba, gesto triste');
    expect(bend(2), lessThan(-1), reason: '2: algo triste');
    expect(bend(2), greaterThan(bend(1)), reason: '2 es menos duro que 1');
    expect(bend(4), greaterThan(2), reason: '4: centro abajo, sonrisa');
    expect(bend(5), greaterThan(bend(4)), reason: '5 sonríe más que 4');
  });

  test('la boca está bajo los ojos y nada se sale de la cara', () {
    for (final level in Mood.levels) {
      final parts = moodFaceParts(level, _box);
      final head = parts.head.getBounds();
      expect(head.center.dx, 50, reason: 'la cara está centrada');
      expect(head.height, head.width, reason: 'la cara es redonda');

      final eyes = parts.eyes.getBounds();
      final mouth = parts.mouth.getBounds();
      expect(eyes.top, greaterThan(head.top));
      expect(eyes.bottom, lessThan(mouth.top), reason: 'la boca va bajo los ojos');
      expect(mouth.left, greaterThan(head.left), reason: 'la boca dentro de la cara');
      expect(mouth.right, lessThan(head.right));
      expect(mouth.bottom, lessThan(head.bottom));
      expect(eyes.center.dx, closeTo(50, 0.01), reason: 'ojos simétricos');
      expect(mouth.center.dx, closeTo(50, 0.01), reason: 'boca centrada');
    }
  });

  test('la cara seleccionada se rellena por dentro sin perder la silueta',
      () async {
    final plain = await maskOf(4);
    final data = await raster(4, fill: const Color(0x8C000000));
    final filled = [for (var i = 0; i < _px; i++) data[i * 4 + 3] > 40];
    for (var i = 0; i < plain.length; i++) {
      if (plain[i]) expect(filled[i], isTrue, reason: 'el trazo sigue ahí');
    }
    expect(painted(filled), greaterThan(painted(plain)),
        reason: 'elegida: se rellena, y eso se nota');
  });

  test('las caras se llaman en español y llevan su color de mood', () {
    expect(Mood.levels.map(Mood.label), ['Mal', 'Bajo', 'Normal', 'Bien', 'Genial']);
    expect(Mood.color(1), const Color(0xFFE8908A));
    expect(Mood.color(2), const Color(0xFFF4B9A3));
    expect(Mood.color(3), const Color(0xFFF3D98B));
    expect(Mood.color(4), const Color(0xFFC3DD9E));
    expect(Mood.color(5), const Color(0xFF8DC99B));
    expect(Mood.isValid(0), isFalse);
    expect(Mood.isValid(6), isFalse);
    expect(Mood.isValid(3), isTrue);
  });

  testWidgets('sin elegir, la cara es sólo contorno; elegida, se rellena',
      (tester) async {
    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: const Row(children: [
          MoodFace(key: ValueKey('a'), level: 2),
          MoodFace(key: ValueKey('b'), level: 2, selected: true),
        ]),
      ));
      MoodFacePainter painterOf(String key) => tester
          .widget<CustomPaint>(find.descendant(
              of: find.byKey(ValueKey(key)), matching: find.byType(CustomPaint)))
          .painter! as MoodFacePainter;
      expect(painterOf('a').fillColor, isNull);
      expect(painterOf('b').fillColor, Mood.color(2));
    }
  });
}

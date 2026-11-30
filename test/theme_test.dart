import 'package:flutter_test/flutter_test.dart';
import 'package:morci/theme/contrast.dart';
import 'package:morci/theme/morci_theme.dart';

void main() {
  const target = 4.5;

  group('contraste de texto', () {
    test('Tarde: el texto sobre los fondos donde se usa', () {
      final fondos = [
        MorciColors.tardeBackground,
        MorciColors.tardeSurface,
        MorciColors.tardeSecondaryFill,
      ];
      expect(worstContrast(MorciColors.tardeText, fondos) >= target, isTrue);
    });

    test('Noche: el texto sobre los fondos donde se usa', () {
      final fondos = [
        MorciColors.nocheBackground,
        MorciColors.nocheSurface,
        MorciColors.nocheSecondary,
      ];
      expect(worstContrast(MorciColors.nocheText, fondos) >= target, isTrue);
    });

    test('el color de marca Tarde se oscurece un tono para el texto', () {
      // La marca #A5715A no llega al umbral con texto claro encima, así que
      // el relleno primario se ajusta y sí lo alcanza.
      expect(contrastRatio(MorciColors.tardeSurface, MorciColors.tardePrimary) < target, isTrue);
      expect(MorciColors.tardePrimaryFill, isNot(MorciColors.tardePrimary));
      expect(contrastRatio(MorciColors.tardeSurface, MorciColors.tardePrimaryFill) >= target,
          isTrue);
    });

    test('el primario de Noche también pasa con texto encima', () {
      expect(contrastRatio(MorciColors.nocheBackground, MorciColors.nochePrimary) >= target,
          isTrue);
    });

    test('cada color de relleno pasa con su color de texto asignado', () {
      for (final theme in [MorciTheme.tarde, MorciTheme.noche]) {
        final scheme = theme.colorScheme;
        expect(contrastRatio(scheme.onSurface, scheme.surface) >= target, isTrue);
        expect(contrastRatio(scheme.onPrimary, scheme.primary) >= target, isTrue);
        expect(contrastRatio(scheme.onSecondary, scheme.secondary) >= target, isTrue);
        expect(contrastRatio(scheme.onError, scheme.error) >= target, isTrue);
      }
    });
  });

  group('esquema de color', () {
    test('los colores del spec están en el tema', () {
      final tarde = MorciTheme.tarde.colorScheme;
      expect(tarde.surface, MorciColors.tardeSurface);
      expect(MorciTheme.tarde.scaffoldBackgroundColor, MorciColors.tardeBackground);
      expect(tarde.onSurface, MorciColors.tardeText);
      expect(tarde.secondary, MorciColors.tardeSecondaryFill);

      final noche = MorciTheme.noche.colorScheme;
      expect(noche.primary, MorciColors.nochePrimary);
      expect(noche.secondary, MorciColors.nocheSecondary);
      expect(noche.onSurface, MorciColors.nocheText);
    });

    test('los textos secundarios también pasan el umbral', () {
      final tarde = MorciTheme.tarde.colorScheme;
      expect(contrastRatio(tarde.onSurfaceVariant, tarde.surfaceContainer) >= target, isTrue);
      expect(contrastRatio(tarde.onSurfaceVariant, tarde.surfaceContainerHigh) >= target, isTrue);

      final noche = MorciTheme.noche.colorScheme;
      expect(contrastRatio(noche.onSurfaceVariant, noche.surfaceContainer) >= target, isTrue);
      expect(contrastRatio(noche.onSurfaceVariant, noche.surfaceContainerHigh) >= target, isTrue);
    });

    test('la esquina redondeada y la fuente del spec', () {
      expect(MorciTheme.radius, 20);
      expect(MorciTheme.tarde.textTheme.bodyMedium!.fontFamily, 'Nunito');
      expect(MorciTheme.noche.textTheme.bodyMedium!.fontFamily, 'Nunito');
    });

    test('los cinco colores de mood existen, son distintos y no se salen del rango', () {
      expect(MorciColors.moodColors.length, 5);
      expect(MorciColors.moodColors.toSet().length, 5);
      expect(MorciColors.moodColor(1), MorciColors.moodColors.first);
      expect(MorciColors.moodColor(5), MorciColors.moodColors.last);
      expect(MorciColors.moodColor(0), MorciColors.moodColors.first);
      expect(MorciColors.moodColor(6), MorciColors.moodColors.last);
    });
  });
}

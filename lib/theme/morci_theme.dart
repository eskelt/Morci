import 'package:flutter/material.dart';

import 'contrast.dart';

/// Paleta del spec. Los colores de marca se usan tal cual para dibujar
/// (mood, escenas, iconos); para rellenos con texto encima se ajustan
/// un tono con [adjustForContrast] para llegar a 4.5:1.
class MorciColors {
  MorciColors._();

  // Tarde (claro)
  static const tardeBackground = Color(0xFFF6EFE6);
  static const tardeSurface = Color(0xFFFFF9F2);
  static const tardePrimary = Color(0xFFA5715A);
  static const tardeSecondary = Color(0xFF8FA68A);
  static const tardeText = Color(0xFF3E322C);

  // Noche (oscuro)
  static const nocheBackground = Color(0xFF1E1B2E);
  static const nocheSurface = Color(0xFF2A2640);
  static const nochePrimary = Color(0xFFB8A1E3);
  static const nocheText = Color(0xFFEDE6F2);

  /// Marca "de dibujo": la escena y los acentos la pintan tal cual; nunca
  /// es relleno debajo de texto.
  static const nocheSecondaryBrand = Color(0xFFF2B5A7);

  /// Rellenos accesibles: #A5715A y #F2B5A7 no llegan a 4.5:1 con texto
  /// encima, así que el relleno se ajusta un tono (el spec lo pide).
  static final tardePrimaryFill = adjustForContrast(tardePrimary, tardeSurface);
  static final tardeSecondaryFill = adjustForContrast(tardeSecondary, tardeText);
  static final nocheSecondaryFill = adjustForContrast(nocheSecondaryBrand, nocheText);

  /// El secundario de Noche se usa como relleno con texto, y el tema lo
  /// expone ya ajustado: el valor pasa el umbral.
  static final nocheSecondary = nocheSecondaryFill;

  /// Colores de mood 1..5, pastel: rojo, rojo claro, amarillo, verde claro,
  /// verde.
  static const moodColors = <Color>[
    Color(0xFFE8908A),
    Color(0xFFF4B9A3),
    Color(0xFFF3D98B),
    Color(0xFFC3DD9E),
    Color(0xFF8DC99B),
  ];

  /// Índice seguro: fuera de 1..5 se queda en el extremo más cercano.
  static Color moodColor(int mood) =>
      moodColors[(mood - 1).clamp(0, moodColors.length - 1)];
}

/// La app se construye con estas dos semillas: `MorciTheme.tarde` y
/// `MorciTheme.noche`.
class MorciTheme {
  MorciTheme._();

  static const double radius = 20.0;
  static const String fontFamily = 'Nunito';

  static final ThemeData tarde = _build(
    brightness: Brightness.light,
    background: MorciColors.tardeBackground,
    surface: MorciColors.tardeSurface,
    text: MorciColors.tardeText,
    primaryFill: MorciColors.tardePrimaryFill,
    secondaryFill: MorciColors.tardeSecondaryFill,
    container: const Color(0xFFFBF4EA),
    containerHigh: const Color(0xFFF2EADD),
    containerLow: const Color(0xFFF0E7DB),
    containerHighest: const Color(0xFFECE3D5),
    onContainer: const Color(0xFF6E5B50),
    bright: const Color(0xFFFFFDF7),
    lowest: const Color(0xFFFFFFFF),
    outline: const Color(0xFF8C7C70),
    outlineVariant: const Color(0xFFC7B8AC),
    shadow: const Color(0x1E3E322C),
  );

  static final ThemeData noche = _build(
    brightness: Brightness.dark,
    background: MorciColors.nocheBackground,
    surface: MorciColors.nocheSurface,
    text: MorciColors.nocheText,
    primaryFill: MorciColors.nochePrimary,
    secondaryFill: MorciColors.nocheSecondary,
    container: const Color(0xFF2A2640),
    containerHigh: const Color(0xFF322D47),
    containerLow: const Color(0xFF221E35),
    containerHighest: const Color(0xFF3A3450),
    onContainer: const Color(0xFFBFB8D0),
    bright: const Color(0xFF3A3450),
    lowest: const Color(0xFF171427),
    outline: const Color(0xFF9A93AC),
    outlineVariant: const Color(0xFF4A4559),
    shadow: const Color(0x33000000),
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color text,
    required Color primaryFill,
    required Color secondaryFill,
    required Color container,
    required Color containerHigh,
    required Color containerLow,
    required Color containerHighest,
    required Color onContainer,
    required Color bright,
    required Color lowest,
    required Color outline,
    required Color outlineVariant,
    required Color shadow,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: primaryFill,
      onPrimary: brightness == Brightness.light ? MorciColors.tardeSurface : MorciColors.nocheBackground,
      primaryContainer: containerHigh,
      onPrimaryContainer: text,
      secondary: secondaryFill,
      onSecondary: text,
      secondaryContainer: containerHigh,
      onSecondaryContainer: text,
      tertiary: secondaryFill,
      onTertiary: text,
      tertiaryContainer: containerHigh,
      onTertiaryContainer: text,
      error: const Color(0xFFB3261E),
      onError: const Color(0xFFFFF1F0),
      surface: surface,
      onSurface: text,
      surfaceDim: containerLow,
      surfaceBright: bright,
      surfaceContainerLowest: lowest,
      surfaceContainerLow: containerLow,
      surfaceContainer: container,
      surfaceContainerHigh: containerHigh,
      surfaceContainerHighest: containerHighest,
      onSurfaceVariant: onContainer,
      outline: outline,
      outlineVariant: outlineVariant,
      shadow: shadow,
      surfaceTint: primaryFill,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    // Nunito es una fuente variable: `fontWeight` elige la instancia del
    // eje `wght`, así que basta con registrar la familia.
    final textTheme = base.textTheme.apply(fontFamily: fontFamily);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 1.5,
        shadowColor: shadow,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: text,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: surface,
        indicatorColor: containerHigh,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: const WidgetStatePropertyAll(IconThemeData(size: 24)),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius / 2)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: _buttonStyle(radius),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _buttonStyle(radius),
      ),
      textButtonTheme: TextButtonThemeData(style: _buttonStyle(radius)),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius / 2)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: container,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: outlineVariant),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  static ButtonStyle _buttonStyle(double radius) => ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        ),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      );
}



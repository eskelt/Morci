# Progreso

## Fase 0 — esqueleto, tema, workflows, firmado, actualización in-app · ✅ completada

Rama: `feat/phase-0`. Nada se toca de `main` a mano: cada fase entra por PR.

### Hecho
- **Esqueleto**: `flutter create --platforms=android --org com.diego --project-name morci`.
  `applicationId com.diego.morci`, debug con `applicationIdSuffix ".debug"` y
  `versionNameSuffix "-debug"`. `org.gradle.jvmargs=-Xmx2G`. Kotlin 2.2.0 y
  Java 17 en el módulo (package_info_plus 9 se compila con Kotlin 2.2 / Java 17,
  con 1.8.22 el build de Android falla).
- **Firmado**: `android/app/build.gradle.kts` lee `android/key.properties`
  (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`; store y clave usan la
  misma contraseña). Sin `key.properties` la build de release firma con claves
  debug. `android/key.properties`, `*.jks` y `*.keystore` están en `.gitignore`.
- **Tema** (`lib/theme/`): semillas Tarde (#F6EFE6 / #FFF9F2 / #A5715A / #8FA68A /
  #3E322C) y Noche (#1E1B2E / #2A2640 / #B8A1E3 / #F2B5A7 / #EDE6F2), radio 20,
  Nunito empaquetado en `assets/fonts` (OFL), 5 colores de mood, animaciones
  200-400 ms con `easeOutCubic` y respeto a "reducir movimiento".
  `lib/theme/contrast.dart` calcula el contraste WCAG y `adjustForContrast`
  oscurece un tono hasta 4.5:1: `tardePrimaryFill`, `tardeSecondaryFill` y
  `nocheSecondaryFill` son los **rellenos**; la marca cruda (`tardePrimary`,
  `nocheSecondaryBrand`) sólo dibuja. En Noche el texto sobre el secundario
  usa el relleno ajustado (#7E5F57 → 4.70:1); `scheme.onSecondary` es el color
  de texto del tema.
- **Actualización in-app** (`lib/features/update/`): `AppVersion.parse` +
  comparación numérica (`isRemoteNewer`), `UpdateChecker` (GET
  `api.github.com/repos/eskelt/Morci/releases/latest`, extrae la URL del APK),
  `UpdateCoordinator` (mínimo 6 h entre chequeos, **desactivado en debug**),
  `UpdateWatcher` (arranque + `resumed`), diálogo "Actualizar" / "Más tarde"
  (`url_launcher`, aplicación externa), Ajustes con "Buscar actualizaciones" y
  la versión instalada. Los errores de red en chequeos automáticos son
  silenciosos.
- **Shell** (`lib/features/shell/morci_shell.dart`): NavigationBar con Hoy,
  Calendario, Stats, Ajustes (textos en español, páginas de marcador de
  posición). Los rótulos de la barra son el único `Text` con esos nombres:
  las páginas no repiten el título en un AppBar, y Ajustes se titula
  "Ajustes de Morci".
- **Ajustes**: tema (SegmentedButton Sistema/Tarde/Noche, persistido en
  `shared_preferences` como `theme_mode`), versión instalada, botón de
  chequeo, avisos de privacidad. Los avisos usan `lib/theme/toast.dart`
  (OverlayEntry con fundido y cierre por su propio timer) porque el timer de
  auto-cierre de `ScaffoldMessenger` se crea en el `build` posterior a la
  animación de apertura: un `SnackBar` de 2600 ms seguía visible tras
  `pump(3s)` en los tests.
- **Workflows**: `ci.yml` (pull_request a main: pub get, analyze, test,
  build apk --debug, Java 17, Flutter 3.29.0) y `release.yml` (push a main,
  `paths-ignore: '**.md'`, `permissions: contents: write`, concurrency group,
  **Java 21 temurin**, analyze+test primero, **falla si falta algún secreto**,
  descodifica `KEYSTORE_BASE64` → `android/morci-release.jks`, escribe
  `key.properties`, `flutter build apk --release
  --build-name=1.0.<run_number> --build-number=<run_number>`,
  `gh release create` con `morci.apk` y `--generate-notes`).

### Tests (39, todos en verde)
`app_version_test`, `theme_test`, `settings_controller_test`,
`update_checker_test`, `update_coordinator_test`, `update_dialog_test`,
`app_widget_test`. `flutter analyze` sin avisos; `flutter build apk --debug` OK.

### Avisos conocidos
- Gradle avisa que los plugins Android piden NDK 27.0.12077973 y el proyecto usa
  26.3.11579264 (`flutter.ndkVersion`). El build funciona; no se sube el NDK
  para no depender de qué versión trae la imagen de GitHub Actions.
- Flutter avisa que el soporte x86 desaparece tras 3.27. No afecta: el target
  es ARM.

### Falta por fase
- **Fase 1**: modelo de datos (`lib/data`), repository con sqflite
  (`sqflite_common_ffi` en tests), migraciones versionadas con test, pantalla
  de entrada y las 5 caras de mood con `CustomPainter`.
- Fase 2: trackers · Fase 3: calendario, filtros, año en píxeles · Fase 4:
  stats y metas · Fase 5: recordatorios y bloqueo · Fase 6: exportar/importar,
  backup, fotos, notas de voz · Fase 7: pulido visual y escena de la cabecera.

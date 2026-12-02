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

## Fase 1 — modelo de datos, repository, migraciones, pantalla de entrada y las 5 caras · ✅ completada

Rama: `feat/phase-1`.

### Hecho
- **Modelos** (`lib/data/models/`): `Mood` (1..5, etiquetas en español y los 5 colores
  de la fase 0) y `TrackerType` (sí/no, contador, escala 1..5, duración en horas)
  con `unit`, `normalizeTrackerValue` (recorta por tipo: 0/1, 0..9999, 1..5,
  0..24 en pasos de media hora), `trackerValueLabel` ('sí'/'no', '3 vasos',
  '7.5 h') y `trackerTypeFromName`. `Tracker` (nombre, emoji, color, grupo
  Salud/Casa/Ocio, `sortOrder`, `archived`) y `MorciEntry` (fecha, `loggedAt`
  editable, mood opcional, nota opcional, `TrackerLog` por tracker). La ausencia
  de fila de registro es «No registrado», y no es lo mismo que `no` ni que 0.
  `MorciEntry` tiene `==`/`hashCode` (los registros se comparan uno a uno) y
  `copyWith`, que conserva el `id` cuando no se le da uno.
- **Esquema** (`lib/data/database.dart`), versión 1: `trackers`, `entries`,
  `entry_logs` (clave (entry_id, tracker_id), `ON DELETE CASCADE`), `meta` e
  índices, con `PRAGMA foreign_keys = ON`. Versión 2: `entries.updated_at` con
  `ALTER TABLE` y relleno del pasado; ninguna migración borra datos. Una base
  nueva se construye con la versión 1 y se le aplican las migraciones en el mismo
  orden que en `onUpgrade`, así que crear y actualizar comparten código. Cada
  migración tiene su test (`test/database_test.dart`): v1 → v2 (datos y `meta`
  conservados) y base nueva en `latestVersion`.
- **Repositorios** (`lib/data/entry_repository.dart`,
  `lib/data/tracker_repository.dart`): una interfaz y dos implementaciones
  (sqflite y en memoria) que pasan la misma suite de contratos
  (`test/entry_repository_test.dart`, `test/tracker_repository_test.dart`):
  guardar, actualizar, borrar (borrar una entrada se lleva sus registros; borrar
  un tracker se lleva los suyos), `forDay`, `inRange`, `count`, `ensureSeeded`
  (8 ejemplos: Caca 💩, Agua 💧 vasos, Sueño 😴 h, Energía ⚡, Caminar 🚶 h,
  Leer 📚 h, Domino 🎲 partidas, Ordenar 🧺), archivar y reordenar. Orden
  estable: `forDay` = `logged_at DESC, id DESC`; `inRange` =
  `date ASC, logged_at ASC, id ASC`. Un tracker nuevo entra al final de su lista.
- **Borrador** (`lib/features/entries/entry_composer.dart`): `EntryComposer`
  (ChangeNotifier) guarda la fecha, la hora, la cara y los trackers de la entrada
  que se está escribiendo. `setDate`/`setTime` rechazan lo futuro (`clock`
  inyectable); `toggleMood`, `cycleYesNo` (no registrado → sí → no → no
  registrado), `inc`/`dec`/`inc1` (contadores de 1 y de media hora), `scale`,
  `setNote`, `save` (escribe y limpia el borrador) y `load` (lo registrado hoy).
- **Las 5 caras** (`lib/features/entries/mood_faces.dart`):
  `MoodFacePainter` dibuja con `CustomPainter` con un solo trazo y un solo
  color: cabeza, ojos y boca. Nivel 1: ojos con párpado y boca caída; 2: casi
  planos; 3: puntos y línea recta; 4: puntos y sonrisa; 5: ojos en «^» y sonrisa
  ancha. `MoodFace` pone `Semantics(label: Mood.label(level))` (la cara se nombra
  en español) y `GestureDetector` con la clave `face-N`.
- **Pantalla de entrada** (`lib/features/entries/entry_screen.dart`), en la
  pestaña Hoy del shell: `ListView` con la fecha y la hora editables
  (`date-button`, `time-button`, `DatePickerDialog`/`TimePickerDialog`), el aviso
  «Guarda con dos toques…», la fila de caras (`FaceRow` con `LayoutBuilder`:
  tamaño = (ancho/5) recortado a 44..72 px, para que no desborde en 360 px), la
  lista de hoy (`TodayList`, con hora, trackers y nota, y `delete-${entry.id}`
  por fila), los trackers agrupados con su control (`log-$id`, `dec-$id`,
  `inc-$id`, `inc1-$id`, `scale-$id-$i`), la nota (`note-field`) y «Guardar»
  (`save-button`) fijo en `Scaffold.bottomNavigationBar`. Guardar son dos toques;
  guardar con el borrador vacío avisa y no crea nada; un tracker solo se guarda
  sin cara. `spanish_date.dart` da «25 de noviembre de 2026» y «10:00».
- Los avisos usan `showMorciToast` (`lib/theme/toast.dart`) y `palette.dart`
  centraliza los colores y las radios usados por la pantalla.

### Tests (117, todos en verde)
`database_test` (migraciones), `entry_repository_test` y
`tracker_repository_test` (los mismos contratos en sqflite y en memoria),
`entry_composer_test` (13: fecha/hora, día futuro, dos toques, trackers, nota),
`mood_faces_test` (8: cada cara rasterizada se distingue en un solo color, y la
fila entra en una pantalla estrecha sin desborde) y `entry_screen_test` (15 de
widgets: caras, grupos y siembra, sí/no, contadores, escalas, duración, nota,
borrar, día futuro rechazado, y «Guardar»). `flutter analyze` sin avisos;
`flutter build apk --debug` OK.

### Notas de la fase
- La `ListView` es perezosa: lo que sale del área visible se descarta. El helper
  `reveal` de `test/entry_screen_test.dart` vuelve arriba del todo y baja en
  pasos de casi una pantalla, dejando lo buscado dentro del área visible;
  `ensureVisible` lo ponía en el borde de arriba y descartaba las caras que la
  prueba necesitaba ver después. Las pantallas se abren a 360x800 px
  (`tester.view.physicalSize` + `addTearDown(tester.view.reset)`) para comprobar
  el desborde real.
- `showDatePicker` limita `lastDate` a `DateTime.now()` y el diálogo de hora no
  deja horas futuras: el día futuro se prueba llamando a `setDate`/`setTime` con
  el reloj fijo (`TestClock`: 25 de noviembre de 2026, 10:00).
- Los diálogos de fecha y hora salen en inglés ('OK'/'Cancel') porque el SDK no
  trae `flutter_localizations`. Se puede añadir en una fase si hace falta.

### Falta por fase
- Fase 3: calendario, filtros, año en píxeles · Fase 4: stats y metas · Fase 5:
  recordatorios y bloqueo · Fase 6: exportar/importar, backup, fotos, notas de
  voz · Fase 7: pulido visual y escena de la cabecera.

## Arreglos tras instalar la fase 1

Rama: `fix/phase-1-bugs`.
- La barra de estado de Android tapaba la parte de arriba: el cuerpo del shell
  va dentro de `SafeArea(bottom: false)`.
- El chequeo de actualización al abrir la app ya no espera las 6 h (`force`);
  al volver de `resumed` sigue limitado a una vez cada 6 h.
- Caras: la boca estaba invertida (el 1 sonreía y el 5 estaba triste). Ahora
  1 lleva cejas tristes y boca ∩, 5 ojos «^» y sonrisa abierta. Se rellenan
  siempre con su color (30 % sin elegir, pleno elegida, con trazo oscuro).
  Colores de mood nuevos, pastel de rojo a verde: #E8908A, #F4B9A3, #F3D98B,
  #C3DD9E, #8DC99B (SPEC actualizado).
- Ajustes: las cards tienen 6 px de margen vertical (`cardTheme`), y los
  botones de tema no muestran el check y no saltan de línea.

## Arreglos: datos, idioma y hora del borrador

Rama: `fix/db-error-locale`.
- Si la base de datos no abre, ya no se arranca en memoria (lo registrado se
  perdía al cerrar sin avisar): `StorageErrorApp` explica el error, muestra el
  detalle y ofrece «Reintentar».
- `flutter_localizations` con `locale: es`: los selectores de fecha y hora
  salen en español. Obliga a fijar `intl` en 0.19.0 (lo fija el SDK).
- El borrador fijaba la fecha y hora al crearse y no se renovaban: una entrada
  guardada horas después llevaba la hora vieja, y con la app abierta de un día
  a otro se grababa en el día anterior. Ahora, si no se editaron a mano, se
  toma el momento de guardar; tras guardar vuelven a «ahora», y al volver a la
  app (`resumed`) se refrescan. La lista «Hoy» es siempre la de hoy.
- Pendiente para la fase 3: editar entradas (hoy sólo se pueden borrar).

## Arreglos: caras en Noche y escala táctil

Rama: `fix/faces-night-scale`.
- Las caras sin elegir ya no llevan relleno translúcido (se enturbiaba sobre
  el fondo de Noche): sólo contorno en su color de mood, oscurecido hasta 3:1
  en Tarde. Elegida: relleno pleno y trazo oscuro.
- La escala 1..5 (Energía) va en su propia línea: cinco botones numerados de
  40 px con área táctil de 48 dp; se rellenan los niveles hasta el elegido.
- SPEC: tipo «opciones» con grupos excluyentes, para definir en la fase 2.

## Fase 2 — gestión de trackers y categorías · ✅ completada

Rama: `feat/phase-2`.

### Hecho
- **Modelo** (`lib/data/models/tracker.dart`): tipo `options` (hasta 2 grupos
  de hasta 4 etiquetas, emoji o texto). La elección se guarda en un número,
  `primero + 5·segundo` (0 = sin elegir), en `entry_logs.value` como los
  demás tipos: `OptionChoice` codifica, decodifica y alterna (elegir otra del
  grupo la sustituye, tocar la elegida la quita). `TrackerCategory`; el
  tracker tiene `categoryId` (null = «Sin categoría»).
- **Migración v3** (excepción del spec, sin usuarios): rehace `trackers` y
  `entry_logs`, crea `categories`; conserva entradas, moods y notas.
  `trackers.category_id` con `ON DELETE SET NULL`; `entry_logs.tracker_id`
  con `ON DELETE RESTRICT` (no se borran trackers con registros).
- **Repositorio**: sin borrado de trackers; `move`, categorías
  (`categories`, `saveCategory`, `reorderCategories`, `deleteCategory`, que
  deja sus trackers sin categoría). `save` conserva el tipo guardado.
- **Ejemplos**: Salud (Sueño opciones {Bien, Regular, Mal} + {Temprano,
  Tarde}, Energía escala, Caca, Gimnasio, Caminar sí/no) y Ocio (Leer sí/no).
  Paleta pastel fija en `lib/data/tracker_colors.dart`.
- **Secciones** (`lib/data/tracker_sections.dart`): agrupa por categoría con
  «Sin categoría» al final; Hoy omite las vacías, la gestión las muestra.
- **Hoy**: botón ✏️ junto a «Trackers», opciones como chips por grupo,
  duración con valores rápidos (0.5, 1, 2, 4, 8 h) y ±½.
- **Gestión** (`lib/features/trackers/`): lista arrastrable con cabeceras de
  categoría; soltar un tracker bajo otra cabecera lo mueve de categoría
  (`dropTracker`, función pura). Archivados plegados, con «Desarchivar».
  Editor: nombre, emoji, color, categoría (y crear una), tipo sólo al crear,
  unidad, opciones; archivar. Categorías: crear, renombrar, reordenar, borrar
  con confirmación. Entrada también desde Ajustes.
- **Emojis** (`emoji_catalog.dart`): ~330 emojis con nombres y sinónimos en
  español; búsqueda sin tildes por principio de palabra; campo para pegar
  cualquiera.

### Tests (143, todos en verde)
Nuevos: migración v2 → v3, `SET NULL` de categorías, `RESTRICT` de registros,
contrato de categorías y tipo fijo, codificación de opciones,
`tracker_layout_test` (secciones, arrastre dentro y entre categorías,
búsqueda de emojis) y `tracker_management_test` (crear con opciones,
validación, tipo bloqueado, archivar/desarchivar, emoji, crear y borrar
categoría). `test/support/test_trackers.dart` añade un contador (Agua) y una
duración (Siesta) a los ejemplos para seguir probando esos tipos.

### Notas
- El arrastre se prueba en `dropTracker` (lógica pura); no hay test de gesto
  de arrastre en widgets.
- `dart format` (estilo de Dart 3.7) se aplicó a los archivos tocados.

## Fase 3 — calendario, filtros, año en píxeles y edición · ✅ completada

Rama: `feat/phase-3`.

### Hecho
- **Sí/no como interruptor** (cambio de spec): tocar la fila la marca y la
  resalta; otra vez, la desmarca. Ya no hay «no»; un 0 antiguo se lee como
  no hecho. **Desmarcar cualquier valor**: tocar el valor elegido lo quita
  (escala, valores rápidos, opciones) y contador y duración tienen ✕.
- **Resumen por día** (`lib/features/calendar/day_summary.dart`, puro): mood
  medio de las entradas con mood (cara redondeada), valores por tracker
  (contador y duración suman, escala y sí/no el mayor, opciones la última),
  `trackerApplies` (sí/no hecho, contador > 0, resto cualquier valor),
  intensidad para el año y rejilla del mes con lunes primero.
- **Calendario** (`calendar_screen.dart`): Mes / Año. Mes con flechas y
  deslizar, sin pasar del mes actual; cada día con la cara del mood medio;
  filtros por trackers activos (vacíos al abrir): los días que cumplen
  CUALQUIERA muestran sus emojis, el resto se atenúa; futuros
  deshabilitados. Año en píxeles (meses × días) por mood o por tracker, con
  intensidad según el valor y el emoji en la leyenda.
- **Hoja del día** (`day_sheet.dart`): entradas con hora, cara, trackers y
  nota (también de archivados); editar, borrar con confirmación y «Añadir
  entrada a este día».
- **Edición**: `EntryComposer.startEditing` / `startOnDay`; «Guardar» hace
  `update` de la misma entrada. Al editar, los trackers archivados con valor
  en la entrada siguen visibles para no perderlo. `EntryScreen(standalone:)`
  con barra de título y vuelta atrás al guardar.
- Arreglo: el campo de nota no se vaciaba al guardar; ahora sigue al
  borrador.

### Tests (162, todos en verde)
Nuevos: `day_summary_test` (media, agregación por tipo, filtros, intensidad,
rejilla), `calendar_screen_test` (caras, navegación, filtros, futuros, hoja
del día, editar, borrar, añadir, año por mood y por tracker), composer en
modo edición y desmarcar en Hoy.

## Fase 4 — stats y metas · ✅ completada

Rama: `feat/phase-4`.

### Hecho
- **Metas** (`TrackerGoal`, `GoalPeriod`): una por tracker, N veces por
  semana o al mes, en el editor («Meta (opcional)», vacío = sin meta).
  Migración v4 no destructiva (`goal_count`, `goal_period`), con test.
- **Lógica de stats** (`lib/features/stats/stats_logic.dart`, pura):
  periodos, tendencia (diaria o semanal en Año, con huecos), media,
  frecuencia, días de la semana, racha en días, progreso y racha de metas,
  «qué acompaña a un buen día».
- **Stats** (`stats_screen.dart`, `mood_trend_chart.dart`,
  `tracker_stats_screen.dart`): Semana / Mes / Año, gráfica propia, metas con
  barra, lista con/sin y aviso de coincidencias, ficha por tracker.
- **Hoy**: bajo cada tracker con meta, «2 de 3 esta semana» o el aviso
  amable de meta cumplida.
- **Calendario**: el año en píxeles va con meses en columnas y días en filas,
  para que ocupe el alto de la pantalla.

### Tests (177, todos en verde)
Nuevos: `stats_logic_test`, `stats_screen_test`, migración v3 → v4, meta en
el repositorio, en el editor y en el composer.

## Fase 5 — recordatorios · 🔍 en revisión

Rama: `feat/phase-5`. El bloqueo con PIN y huella se quita del plan.

### Hecho
- **Recordatorios** (`lib/features/reminders/`): hasta 5, con hora e
  interruptor, en una tarjeta de Ajustes. Se guardan en preferencias.
- **Textos** en `ReminderTexts`, para revisarlos; cada aviso, uno al azar.
- **Programación**: una notificación por día para los próximos 30 días, se
  reprograma al abrir y en cada cambio. Modo inexacto. Permiso de Android 13
  al añadir o activar; sin permiso queda apagado.
- **Tocar el aviso** lleva a Hoy.
- Android: desugaring, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED` y los
  receivers del plugin.

### Tests (186, todos en verde)
Nuevos: `reminders_test` (plan, rotación, guardado, controlador, permiso,
máximo, tarjeta).

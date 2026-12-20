# Workflow State — Jellybris

> Documento operativo para agentes (humanos o subagentes) que ejecutan la hoja de ruta de Jellybris.
> Fuente: hoja de ruta acordada de **9 etapas** (base/plataformas → visor y anotaciones → UI/UX → plugin propio y sincronización → Linux → progreso de lectura, blobs de cliente y estadísticas → madurez de sincronización y anotaciones → descargas y lectura aumentada → estudio y perfiles multiusuario).
>
> **Regla de oro:** las decisiones marcadas como `Pendiente` **no se asumen ni se implementan por adelantado**. Cuando una tarea llegue a una de ellas, se detiene esa parte, se elige una opción, se documenta en el Registro de decisiones y después se implementa.
>
> **Actualización 2026-12-15:** D-01 a D-05 han sido decididas por el usuario y se incorporan como base fija del desarrollo. Se añade la Etapa 5 (Linux).
>
> **Actualización 2026-12-16:** por instrucción expresa del usuario se adelanta el inicio de la Etapa 4 tras E3-T3. E4-T1..E4-T11 quedan completadas: plugin propio Jellyfin 12.x en .NET 10 (API REST, SQLite, validación/seguridad, empaquetado ZIP, `manifest.json` y release `v0.1.0.1` en **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris**) y cliente Flutter (AnnotationApi/DTOs, cola local-first, motor de sincronización con conflictos/backoff/conectividad, modo degradado e integración UI/login/lectores). Falta solo E4-T12 (validación E2E contra Jellyfin 12.4 real).

> **Actualización 2026-12-16 (hoja de ruta):** se añade la **Etapa 6 — Progreso de lectura, blobs de cliente y estadísticas**, y se formalizan las recomendaciones post-Etapa 6 en las **Etapas 7–9**: madurez de sincronización y anotaciones, descargas y lectura aumentada, y estudio y perfiles multiusuario. Se ejecutarán en orden después de completar las Etapas 1–6.
>
> **Actualización 2026-12-17:** **Etapa 8 — Descargas y lectura aumentada** completada (E8-T1..E8-T4), release app `v2.5.0` (`2.5.0+12`) publicada con 10 assets. `flutter test` 342/342; `flutter analyze lib` sin errores; builds release Windows, Android y Linux (Docker) correctas. Siguiente etapa planificada: **Etapa 9 — Estudio y perfiles multiusuario**.
>
> **Actualización 2026-12-17 (fix TTS v2.5.1):** corregido el fallo de TTS que devolvía `"{}"` al elegir un capítulo EPUB (el `Promise` de `getChapterText` se serializaba como objeto vacío en WebView2; ahora la extracción usa el callback `onChapterText` + `requestChapterText` con caché, validación y fallback síncrono `getCurrentChapterText`) y añadido modo audiolibro que sanea la puntuación/símbolos antes de enviar texto al motor (`sanitizeTextForSpeech` y `splitTextForTts` por párrafos/frases). `flutter test` 351/351; `flutter analyze lib` sin errores; builds release Windows/Android/Linux correctas; release `v2.5.1` (`2.5.1+13`) publicada con 10 assets.
>
> **Actualización 2026-12-18 (ajustes UX y caché compartida):** descargas compartidas entre perfiles del dispositivo en `shared_downloads/<serverKey>/<entryId>/` con referencias por perfil (`.refs.json`), migración/deduplicación automática de descargas existentes y liberación del archivo solo al borrar el último perfil que lo usa; barra de navegación móvil flotante con márgenes/touch targets cómodos; Configuración reorganizada por categorías (Cuenta, Lectura, Anotaciones, Apariencia, Sistema) con una sola sección visible a la vez. `flutter test` 416/416.
>
> **Actualización 2026-12-17 (Etapa 9 — Estudio y perfiles multiusuario):** E9-T1 y E9-T2 implementadas: modo estudio con flashcards generadas desde anotaciones, algoritmo SM-2 documentado, sesiones de repaso, estadísticas locales y export/import JSON; perfiles multiusuario con Isar, descargas, credenciales y preferencias aisladas por cuenta, migración sin pérdida del perfil único y cambio rápido sin cerrar sesión. flutter test 414/414; flutter analyze lib sin errores; release v2.6.0 (2.6.0+16) publicada con 10 assets.
>
> **Actualización 2026-12-17 (biblioteca y Continuar Leyendo v2.5.3):** cards tipo portada en biblioteca y colecciones con rejilla adaptativa y fallback tipográfico; filtro Todos/Favoritos con contador y sincronización local-first de favoritos mediante `/Jellybris/Favorites`; Continuar Leyendo sincronizado con `GET /Jellybris/Progress`, progreso remoto fusionado con entradas locales, aviso de descarga pendiente y botón Descargar que pasa a Continuar/Escuchar tras descargar. Plugin `0.2.4.0` (SQLite v5, favoritos y listado de progreso). `flutter test` 397/397; `flutter analyze lib` sin errores; builds release Windows/Android/Linux correctas; release `v2.5.3` (`2.5.3+15`) publicada con 10 assets.
>
> **Actualización 2026-12-17 (UX lectura v2.5.2):** TTS con pausas reales por coma/punto y coma/frase/párrafo (`TtsUtterance`, `pauseAfter`), resaltado de la frase en EPUB (span `jb-tts-highlight` en `reader.js`) y PDF (overlay ámbar con `findNormalizedTextMatch`/`buildHighlightRectsFromCharBoxes`), cambio automático de página al avanzar, barra de lectura usada como loader indeterminado mientras carga cada lector, progreso de lectura que puede bajar al volver al inicio (eliminado `math.max` en EPUB y `clampedProgress > entry.progress` en EPUB clásico), títulos de libro resueltos en conflictos de anotaciones compactando/expandiendo GUIDs canónicos (`resolveAnnotationConflictTitle`), traducciones ES completas en Continuar leyendo, ficha de libro y edición; `flutter test` 367/367; `flutter analyze lib` sin errores; builds release Windows/Android/Linux correctas; release `v2.5.2` (`2.5.2+14`) publicada con 10 assets.

---

## 1. Convenciones de trabajo

### Estados

| Marca | Significado |
| --- | --- |
| `[x]` | Hecho y verificado en el estado actual del repositorio. |
| `[ ]` | Pendiente. |
| `[~]` | Parcial: hay base, pero falta lo indicado en la tarea. |
| `⛔` | Bloqueada por una decisión pendiente. |

### Reglas para el agente

1. **Trabajar en orden de etapa** (1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9). No empezar la siguiente sin cumplir el criterio de cierre de la anterior, salvo instrucción expresa. La Etapa 5 (Linux) puede adelantarse en paralelo a partir de la Etapa 1 si hay entorno Linux/WSL/CI, pero no se cierra hasta que las Funcionalidades de las Etapas 2–4 funcionen también en Linux. Las Etapas 7–9 son posteriores a la Etapa 6 y no se inician hasta finalizarla.
2. **Antes de tocar una tarea:** leerla completa, revisar sus referencias y comprobar si tiene una decisión pendiente asociada.
3. **Al terminar una tarea:** marcar la casilla, añadir una línea en `Registro de progreso` (fecha, agente, tarea, commit, evidencia) y actualizar el estado de la etapa si aplica.
4. **Al tomar una decisión:** rellenar la fila correspondiente en `Registro de decisiones` con fecha, opción elegida, motivo e impacto. Cambiar el estado de la decisión de `Pendiente` a `Tomada`.
5. **No romper Windows.** Toda tarea de código debe dejar `flutter analyze lib` sin errores y `flutter test` en verde antes de hacer commit.
6. **No romper Android.** Cuando la tarea afecte a código común o a `pubspec.yaml`, validar también la build Android si el entorno lo permite; si no, dejarlo anotado como riesgo.
7. **No romper Linux.** A partir de la Etapa 5, todo cambio en código común debe comprobar `flutter build linux --release` (en WSL/Ubuntu/CI) antes de considerarse terminado.
8. **No eliminar avisos legales.** Mantener `LICENSE`, `LICENSE.md` y `THIRD_PARTY_NOTICES.md`; la marca es Jellybris y el autor de la adaptación es Amaru221. No reintroducir logos antiguos.
9. **No usar la vía rápida de la Etapa 4.** El plugin será propio de Jellybris (C#/.NET); no se instalará `jellyfin-plugin-bookreader` como solución final.
10. **Commits pequeños y descriptivos.** Un commit por tarea o por bloque lógico; indicar en el mensaje el ID de tarea (`E2-T5`, `E5-T1`, etc.) cuando aplique.
11. **No hacer force-push a `main`** ni reescribir historial salvo petición explícita del usuario.

### Entorno conocido (esta máquina)

- **Proyecto:** raíz del repositorio Jellybris (paquete Dart `jellybris`).
- **Flutter:** 3.50.3 (Dart 3.14.3). Puede no estar en el PATH global; añadir la carpeta `bin` del SDK de Flutter al inicio de cada shell:
  ```powershell
  $env:Path = '<ruta-del-sdk>\flutter\bin;' + $env:Path
  ```
- **Visual Studio:** 2026 Community con escritorio C++ (`flutter doctor` Windows OK).
- **Android:** toolchain completo (E1-T5): `cmdline-tools` 13114758, licencias aceptadas, Android SDK 36 y Build Tools 36.0.0; `flutter doctor` sin avisos; APK debug compilado correctamente.
- **Linux:** estrategia E5-T1 = **Docker Ubuntu 24.04 + Flutter 3.50.3** (`docker/linux-dev.Dockerfile`, imagen `jellybris-linux-dev:3.50.3`); Docker Desktop 29.7.2 operativo. La imagen incluye `libcurl4-openssl-dev` (sentry) y `openjdk-21-jdk-headless` + `JAVA_HOME` (plugin FFI `jni`). **`flutter build linux --release` y `flutter test` (13/13) funcionan dentro del contenedor (E5-T2/E5-T3).** La app Linux empaqueta su propio 7-Zip 26.06 (`linux/tools/7zz` → `data/tools/7zz`).
- **Submódulos:** solo `submodules/tentacle`. `jellybook_epub_view` se retiró como submódulo en E2-T7 y se usa la copia vendorizada `third_party/jellybook_epub_view`; `epubx` está vendorizado en `third_party/epubx`.
- **NuGet (Windows):** `flutter_inappwebview_windows` necesita `nuget` en el `PATH` para descargar WebView2/WIL/nlohmann.json. En Windows, `nuget.exe` 8.0.1 está en `D:\Personal-D\tools\nuget`; anteponerlo al `PATH` al compilar. En CI lo instala `nuget/setup-nuget@v2`. `windows/CMakeLists.txt` define `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` para MSVC 2026.
- **Plugin Jellyfin (.NET):** la Etapa 4 usa **.NET 10** (`net10.0`) con `Jellyfin.Controller` / `Jellyfin.Model` 12.4.0 y `Microsoft.Data.Sqlite` 10.0.16 (SQLitePCLRaw 2.1.14). El SDK 10.0.405 está instalado localmente en `C:\Users\null221\.dotnet10` (no está en el `PATH` global; anteponerlo en cada shell). El proyecto, los tests y la documentación del plugin viven en el repositorio externo **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris**; allí `dotnet test Jellyfin.Plugin.Jellybris.sln` pasa 132/132 y el build Release es correcto. Release `v0.2.0.0` publicada con el ZIP empaquetado (`Jellyfin.Plugin.Jellybris-0.2.0.0.zip` + `.sha256`) y el manifiesto de repositorio Jellyfin (array JSON) en `https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json`. E6-T1 añade sincronización de progreso de lectura en 3 niveles y conflicto `409` (`Controllers/ProgressController.cs`, `Services/IReadingProgressStore.cs`, migración SQLite v2, `docs/plugin-progress.md`, commit `a8eb68a` del repo del plugin); E6-T2 añade el batch `PUT /Jellybris/Progress/batch` de hasta 100 libros con conflictos por elemento y escritura transaccional (commit `ee0afe4`); E6-T3 añade blobs JSON opacos de cliente en SQLite v3 (`Controllers/BlobsController.cs`, `Services/IClientDataBlobStore.cs`, `docs/plugin-blobs.md`, commit `3453b91`); E6-T4 añade sesiones de lectura (`Controllers/SessionsController.cs`, `Services/IReadingSessionStore.cs`, SQLite v4, tarea programada `CloseInactiveReadingSessionsTask` con timeout configurable de 30 min por defecto, `docs/plugin-sessions.md`, commit `2321062`); E6-T5 añade estadísticas de lectura (`GET /Jellybris/Statistics`, `Services/ReadingStatisticsService.cs`, `Services/ReadingStatisticsCalculator.cs`, `docs/plugin-statistics.md`, commit `119536e`). Cliente Flutter E4-T6 en `lib/services/annotation_api.dart` y `lib/models/annotation_dto.dart` (ver `docs/plugin-client.md`). Cola local-first y motor de sincronización E4-T7/E4-T8 en `lib/services/annotation_sync_queue.dart`, `annotation_sync_engine.dart` y `annotation_sync_service.dart` (ver `docs/plugin-sync.md`). Controlador/UI de sincronización E4-T9/E4-T10 en `lib/services/annotation_sync_controller.dart`, `lib/widgets/annotation_sync_banner.dart` y `lib/widgets/annotations_panel.dart`, con hooks en login y lectores (ver `docs/plugin-sync-ui.md`).
- **Pruebas:** `flutter test` tiene 414 pruebas (incluye E8: cola de descargas reanudable, TTS, diccionario/traducción/Wikipedia, diálogo de consulta e integración de ayudas de lectura; fix v2.5.1 de extracción EPUB por callback y saneado de puntuación; y v2.5.2 de pausas/resaltado TTS, utilidades de resaltado PDF, loader de barra de progreso, progreso regresivo, resolución de títulos de conflictos y traducciones ES). `test/test_bootstrap.dart` copia la librería nativa de Isar (`isar.dll`/`libisar.so`/`libisar.dylib`) desde la caché de pub a la raíz del proyecto si no existe (está en `.gitignore`). El actualizador in-app se documenta en `docs/updates.md` y se puede probar contra un servidor local con `--dart-define=JELLYBRIS_UPDATE_API_BASE=http://127.0.0.1:8099`. El lector EPUB antiguo/Linux usa la copia vendorizada y parcheada `third_party/jellybook_epub_view` (ver `third_party/README.md`). `flutter_tts` 4.2.5 está vendorizado en `third_party/flutter_tts` con soporte de Kotlin integrado de AGP 9 (ver `third_party/README.md`).
- **Cuidado con `window_manager`:** en `lib/main.dart` se importa `package:window_manager/legacy.dart`. **No importar `package:window_manager/window_manager.dart`** (API nueva basada en `cnativeapi`): activa un hook nativo que deja colgado `flutter test` en este entorno.
- **CMake:** si se cambia `BINARY_NAME` o el nombre del proyecto Windows, borrar `build/` antes de reconstruir para evitar errores de caché de CMake.
- **Release actual:** `v2.6.0` (`2.6.0+16`) en GitHub; `dist/` está ignorado por Git. Assets: `Jellybris-Windows-x64.zip` (+ `.sha256`, empaquetado con `scripts/package_windows.ps1`, instalador `scripts/Install-Jellybris.ps1`), `Jellybris-Setup-Windows-x64.exe` (+ `.sha256`, instalador autónomo con la app integrada y `scripts/JellybrisInstaller.cs`), `Jellybris-Android.apk` (+ `.sha256`, firmado con la clave de release en `D:\Personal-D\garcis\Proyects\Jellybris-signing` y `android/key.properties` ignorado por Git), `Jellybris-Linux-x64.tar.gz` (+ `.sha256`, bundle portable con `7zz` incluido) y `jellybris_2.6.0+16_amd64.deb` (+ `.sha256`, paquete Debian/Ubuntu). La release `v2.6.0` incluye los 10 assets (Windows ZIP/Setup, Android APK firmado, Linux tar.gz/.deb y sus `.sha256`) con modo estudio flashcards SM-2, perfiles multiusuario aislados, cards tipo portada, favoritos sincronizados, Continuar Leyendo sincronizado, loader deslizante y navegación de escritorio con flechas/rueda. Plugin recomendado `0.2.4.0`.
- **CI:** `.github/workflows/ci.yml` (D-08) con jobs Windows, Android y Linux en push/PR a `main`; el job Linux (E5-T8) ejecuta analyze, tests, build release, empaquetado `.tar.gz`/`.deb` con SHA-256, smoke Xvfb y publica el artifact `Jellybris-Linux-x64`.

### Comandos de verificación habituales

```powershell
# Añadir primero la carpeta bin del SDK de Flutter al PATH de la shell
flutter analyze lib
flutter test
flutter build windows --release
powershell -ExecutionPolicy Bypass -File .\scripts\package_windows.ps1
```

```bash
# En Linux / WSL2 / CI Ubuntu
flutter pub get
flutter analyze lib
flutter test
flutter build linux --release
```

```powershell
# Entorno Linux en Docker (Windows)
docker build -f docker\linux-dev.Dockerfile -t jellybris-linux-dev:3.50.3 docker
docker run --rm jellybris-linux-dev:3.50.3 flutter doctor -v
docker run --rm -v "${PWD}:/workspace" -w /workspace jellybris-linux-dev:3.50.3 bash -lc "flutter pub get && flutter build linux --release"
```

---

## 2. Estado actual del repositorio

- **Repositorio:** `https://github.com/Amaru221/Jellybris` (remoto `origin`); `upstream` apunta a JellyBookOrg/JellyBook.
- **Release pública:** `v2.0.0`.
- **Licencia:** MIT para Jellybris (Amaru221) conservando avisos originales de JellyBook y submódulos.
- **Workflow de CI:** eliminado el workflow Android heredado; no hay CI activa actualmente.

### Veredicto por etapa

| Etapa | Estado | Resumen |
| --- | --- | --- |
| 1. Base y plataformas | ✅ Completada (100 %) | Windows y Android compilan; `flutter doctor` limpio; dependencias auditadas y servicios extraídos; CI en GitHub Actions (Windows + Android) y ADR 0001 escritos. |
| 2. Paquetes y visor con anotaciones | ✅ Completada (100 %) | Isar con `BookAnnotation` y repositorio offline-first (E2-T1/E2-T5), lector EPUB Epub.js (E2-T2), lector PDF pdfrx único (E2-T3/E2-T7), visor CBZ/CBR con marcadores/notas/zonas (E2-T4), UI de anotación local (E2-T6), motores antiguos retirados/justificados (E2-T7) y pruebas de persistencia/offline (E2-T8). |
| 3. UI/UX escritorio + móvil | 🟡 Parcial (~95 %) | Base adaptativa y atajos; E3-T1 (teclado, menús contextuales, zoom PDF con Ctrl+rueda, ayuda de atajos), E3-T2 (panel de notas adaptativo con filtros y estado de sincronización), E3-T3 (pantallas heredadas adaptativas y ancho de línea EPUB 800 px) y E3-T4 (pruebas responsive 360/768/1280/1920, navegación y panel de notas, overflow corregido) completadas; falta preparación iOS/macOS (E3-T5, requiere Mac/Xcode). |
| 4. Plugin propio y sincronización | 🟡 Parcial (~90 %) | Código, tests y documentación del plugin en el repositorio externo **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris**: E4-T1 (alcance MVP congelado), E4-T2 (proyecto en C#/.NET 10 con Jellyfin 12.4.0, `BasePlugin`, DI y manifiestos), E4-T3 (controlador REST autenticado `/Jellybris/Annotations` con aislamiento por usuario, validación de acceso al `itemId`, tombstones y `Sync` incremental), E4-T4 (SQLite `DataPath/Jellybris/annotations.db` con migraciones `user_version`, índices, WAL, backups online e integrity check), E4-T5 (límites/validación centralizada, errores estructurados y pruebas de integración/aislamiento) y E4-T11 (ZIP + `manifest.json` + guía de instalación, release `v0.1.0.0`) completadas en el repo del plugin; E4-T6 (`AnnotationApi` + `AnnotationDto` en Flutter, detección de plugin ausente), E4-T7 (cola local-first con filtros por ítem, tombstones, `applyRemote`/`markSynced`), E4-T8 (motor pull-first/push-second, cursores incrementales, fusión por `updatedAt`+`revision`, copias de conflicto, tombstones, backoff y recuperación de conectividad), E4-T9 (modo degradado con banner/snackbar y bloqueo nulo de lectura/anotaciones) y E4-T10 (panel con estados/errores/reintento, hooks de login/libro y subida tras cambios locales) completadas en JellyBris. Falta solo E4-T12 (validación E2E contra Jellyfin 12.4 real). |
| 5. Linux (desarrollo y compilación) | 🟡 Parcial (~95 %) | Entorno Docker, build Linux, matriz de plugins, 7-Zip empaquetado, tests Linux, servicios de plataforma XDG/keyring/diálogos/audio (E5-T1..E5-T4), lectores/anotaciones (E5-T5), UI/UX Linux (E5-T6), empaquetado Linux tar.gz + .deb con checksums (E5-T7, D-09) y CI Linux con smoke Xvfb y artifact (E5-T8) completados; falta validación E2E (E5-T9). |
| 6. Progreso de lectura, blobs de cliente y estadísticas | 🟡 Parcial (~95 %) | E6-T1..E6-T6 completadas: plugin Jellyfin `0.2.0.0` (`132/132` tests; release v0.2.0.0 con ZIP + SHA-256) con progreso en 3 niveles + batch, blobs JSON opacos, sesiones con cierre automático por inactividad (30 min por defecto), estadísticas y SQLite v4; Flutter (`227/227` tests Windows+Linux) con `ReadingSyncApi`, DTOs, Isar (`ReadingProgressLocal`, `ClientDataBlobLocal`), cola de pendientes, fusión de conflictos `409`, sincronización en login/apertura/cambios/conectividad, sesiones desde lectores, modo degradado, pantalla de estadísticas en Ajustes y README ampliado; release app `v2.4.0` (`2.4.0+6`) con builds Windows/Android/Linux. E6-T7 parcial: empaquetado, documentación, releases y tests de integración con SQLite real (dos dispositivos/aislamiento/conflictos offline) completados; queda la validación contra Jellyfin 12.4 real/Docker (no hay imagen 12.4.0 disponible en el registro Docker local) junto a E4-T12/E5-T9. |
| 7. Madurez de sincronización y anotaciones | ✅ Completada (100 %) | E7-T1..E7-T7 completadas: centro de conflictos, búsqueda global offline, exportar/importar y backup/restore con integridad, diagnóstico avanzado de sincronización, ajustes del lector por Client Data Blobs y panel de administración del plugin (`0.2.2.0`); prueba de integración Etapa 7 sobre Isar real, `flutter test` 293/293, `flutter analyze lib` sin errores, plugin 142/142 y release app `v2.4.4` (`2.4.4+10`) con Windows/Android/Linux y 10 assets con SHA-256. |
| 8. Descargas y lectura aumentada | ✅ Completada (100 %) | E8-T1..E8-T4 completadas: `DownloadManager` con cola persistente por prioridad/concurrencia, pausa/reanudación/cancelación, `Range`/`If-Range`, reintentos con backoff, integridad (tamaño/firma ZIP-RAR/SHA-256) y UI en descarga/Descargas; TTS con `TtsController`/`flutter_tts` (EPUB capítulos, PDF páginas, selección, voz/idioma/velocidad y degradación clara en Linux); diccionario/traducción/Wikipedia con caché, privacidad, modo offline e interruptor de servicios externos; 49 pruebas nuevas (`flutter test` 342/342), `flutter analyze lib` sin errores, builds Windows/Android/Linux (Docker) y release `v2.5.0` (`2.5.0+12`) con 10 assets. |
| 9. Estudio y perfiles multiusuario | ✅ Completada (100 %) | E9-T1 (modo estudio/flashcards con SM-2, generación desde anotaciones, sesiones de repaso, estadísticas y export/import JSON), E9-T2 (perfiles multiusuario con Isar/descargas/credenciales/preferencias aisladas, migración sin pérdida y cambio rápido) y E9-T3 (tests 414/414, docs `study-mode.md`/`profiles.md`, builds Windows/Android/Linux y release `v2.6.0`) completadas. |
| 10. Sistema de logros | 🟡 Parcial (~90 %) | Implementado el sistema completo en la app: catálogo de 84 tarjetas, 5 rarezas con marcos geométricos, contador/barra y fases bloqueadas, servicio de métricas y eventos, Isar por perfil (`achievement_local`), metadatos Jellyfin (`Entry` + `fetchBooks`), hooks en lectores/TTS/diccionario/Wikipedia/valoraciones/anotaciones/favoritos/colecciones, expositor en Estadísticas, pantalla de logros, popup de celebración estilo Reddit y sincronización cliente por blobs (logros + valoraciones) con fusión monotónica. `flutter test` 428/428 y `flutter analyze lib` sin errores. Pendiente: añadir los GUIDs reservados al plugin externo (`Jellyfin.Plugin.Jellybris`) y builds/release (E10-T7). |

### Decisiones ya fijadas (no reabrir sin petición del usuario)

- **D-01:** base de datos local = **Isar**.
- **D-02:** motor EPUB con anotaciones = **Epub.js + WebView2** mediante `flutter_inappwebview`.
- **D-03:** motor PDF con anotaciones = **pdfrx**.
- **D-04:** MVP de la Etapa 4 = **subrayados, notas y marcadores**; exportar/importar/compartir quedan para después.
- **D-05:** el plugin soportará **Jellyfin 12.x** como mínimo.
- **Etapa 4:** plugin propio de Jellybris en C#/.NET (no `jellyfin-plugin-bookreader`).
- Nombre: **Jellybris**; autor de la adaptación: **Amaru221**; iconos de cristal propios; se conserva el aviso de copyright original de JellyBook por MIT.
- Objetivo multiplataforma: Windows, Android y Linux; iOS/macOS quedan preparados para cuando haya hardware/entorno.

---

## 3. Decisiones

### 3.1 Decisiones tomadas

| ID | Decisión | Elección | Implicaciones | Fecha |
| --- | --- | --- | --- | --- |
| **D-01** | Base de datos local | **Isar** | No se migra a `sqflite_common_ffi`. `BookAnnotation` será una colección Isar con *codegen*. Se mantienen `Entry`, `Folder` y `Login`. | 2026-12-15 |
| **D-02** | Motor EPUB con anotaciones | **Epub.js + WebView2** con `flutter_inappwebview` | Puente JS↔Dart para selección, CFI, resaltados, notas y posición. En Windows se usa WebView2; en Android/iOS/macOS el WebView nativo; en Linux se usará el WebView disponible (ver D-10). `jellybook_epub_view` queda como *fallback* hasta alcanzar paridad. | 2026-12-15 |
| **D-03** | Motor PDF con anotaciones | **pdfrx** | Sustituye a `pdfx`. Debe cubrir zoom, selección de texto, resaltados, notas, búsqueda y localizadores por página/rectángulos. `pdfx` queda como *fallback* hasta alcanzar paridad. | 2026-12-15 |
| **D-04** | Alcance del MVP de la Etapa 4 | **Subrayados + notas + marcadores** | Exportar/importar, compartir, etiquetas avanzadas y estadísticas pasan al backlog futuro. | 2026-12-15 |
| **D-05** | Compatibilidad del plugin Jellyfin | **Jellyfin 12.x mínimo** | El manifiesto del plugin declara compatibilidad con 12.x (`TargetAbi`/`MinServerVersion` 12.0.0.0, `MaxServerVersion` 12.99.99.99); la versión validada de referencia es 12.4.0. `TargetFramework` fijado en E4-T2 a **net10.0** con paquetes `Jellyfin.Controller`/`Jellyfin.Model` 12.4.0. | 2026-12-15 |
| **D-06** | Futuro de `unrar_file` y `flutter_background_service` | **Mantener encapsulados** | `unrar_file` se usa solo en Android/iOS; en escritorio se usa 7-Zip (Windows/Linux) o la estrategia que resuelva D-07 en macOS. `flutter_background_service` se usa solo en Android/iOS a través de `BackgroundServiceCompat`; en escritorio no se necesita. No se sustituyen por ahora. | 2026-12-15 |
| **D-08** | Plataforma de CI y matriz | **GitHub Actions**: Windows (`windows-latest`) + Android (`ubuntu-latest`) + Linux (`ubuntu-latest`) | Flutter 3.50.3 fijado; Windows ejecuta analyze + tests + build release; Android ejecuta build APK debug con Java 21 y SDK 36/Build Tools 36-37; Linux (añadido en E5-T8) ejecuta analyze + tests + build release + empaquetado `tar.gz`/`.deb` con SHA-256 + smoke Xvfb y publica el artifact. | 2026-12-15 (Linux 2026-12-16) |
| **D-07** | Extracción RAR en Linux y macOS | **Linux: empaquetar 7-Zip 26.06 (`7zz`)**; macOS se decidirá en E3-T5 | `7zz` oficial x64 + licencia en `linux/tools/`, instalado en `data/tools/7zz`; `ArchiveExtractor` lo busca junto al ejecutable y luego en PATH. Motivo: el `7zip` 23.01 de Ubuntu 24.04 no soporta RAR5 de WinRAR 7.x. | 2026-12-15 |
| **D-10** | Motor WebView para Epub.js en Linux | **C: mantener `jellybook_epub_view` como lector EPUB temporal en Linux** | `flutter_inappwebview` 6.1.5 no soporta Linux; `flutter_inappwebview_linux` es beta y depende de WPE WebKit (ausente en Ubuntu 24.04); `webview_cef` queda como candidato futuro para paridad Epub.js. | 2026-12-15 |
| **D-09** | Formato de distribución Linux | **D: combinación `tar.gz` portable + `.deb`** | El `tar.gz` mantiene el actualizador in-app y funciona en cualquier distro x64; el `.deb` integra escritorio/iconos/dependencias en Ubuntu/Debian (referencia Ubuntu 24.04). AppImage queda como formato futuro opcional. | 2026-12-16 |

### 3.2 Decisiones pendientes (puertas)

> No implementar la parte afectada hasta que la decisión esté tomada y registrada en el Registro de decisiones.

| ID | Decisión | Opciones | Recomendación inicial | Se necesita en | Estado |
| --- | --- | --- | --- | --- | --- |
| **D-09** | Formato de distribución Linux | A) `tar.gz` portable. B) `.deb`. C) AppImage. D) Combinación. | Empezar por `tar.gz` + `.deb` (o AppImage si se prioriza portabilidad); decidir al empaquetar. | E5-T7 | Tomada — opción D (`tar.gz` + `.deb`) |

### 3.3 Registro de decisiones

| Fecha | ID | Decisión tomada | Motivo | Impacto / tareas afectadas | Agente |
| --- | --- | --- | --- | --- | --- |
| 2026-12-15 | — | Plugin propio de Jellybris en C#/.NET | Requisito explícito | Etapa 4 completa | Usuario |
| 2026-12-15 | D-01 | Mantener Isar | Decisión del usuario | E2-T1, E2-T5, E5-T5 | Usuario |
| 2026-12-15 | D-02 | Epub.js + WebView2 (`flutter_inappwebview`) | Decisión del usuario | E2-T2, E2-T7, E3-T1, E5-T3, E5-T5 | Usuario |
| 2026-12-15 | D-03 | pdfrx | Decisión del usuario | E2-T3, E2-T7, E3-T1, E5-T3, E5-T5 | Usuario |
| 2026-12-15 | D-04 | MVP: subrayados, notas y marcadores | Decisión del usuario | E4-T1, E4-T10, backlog | Usuario |
| 2026-12-15 | D-05 | Jellyfin 12.x mínimo (referencia 12.4.0) | Decisión del usuario | E4-T2, E4-T4, E4-T12 | Usuario |
| 2026-12-15 | D-06 | Mantener `unrar_file` y `flutter_background_service` encapsulados como plugins solo-móviles | No bloquean Windows/Linux y evitan una sustitución innecesaria ahora | E1-T6, E5-T3 | Asistente |
| 2026-12-15 | D-08 | GitHub Actions con jobs Windows y Android (Flutter 3.50.3) | Decisión del usuario; cubre la matriz de la Etapa 1 y deja Linux para E5-T8 | E1-T7, E5-T8 | Usuario |
| 2026-12-15 | D-07 | Empaquetar 7-Zip 26.06 `7zz` en Linux; macOS pendiente en E3-T5 | El 7-Zip de Ubuntu 24.04 no extrae RAR5 de WinRAR 7.x; empaquetar garantiza paridad con Windows | E5-T3, E5-T4, E5-T7, E3-T5 | Asistente |
| 2026-12-15 | D-10 | Mantener `jellybook_epub_view` como lector EPUB temporal en Linux | `flutter_inappwebview` no soporta Linux; la implementación Linux es beta y depende de WPE WebKit no disponible en Ubuntu 24.04; CEF queda como candidato futuro | E2-T2, E5-T3, E5-T5, backlog | Asistente |
| 2026-12-16 | D-09 | Distribución Linux en dos formatos: `tar.gz` portable + `.deb` | Mantiene compatibilidad con el actualizador in-app y cubre Ubuntu/Debian con integración de escritorio, iconos, docs y dependencias declaradas sin añadir AppImage por ahora | E5-T7, E5-T8, docs/linux-packaging.md | Asistente |
| 2026-12-16 | D-05 | `TargetFramework` del plugin fijado a `net10.0`; paquetes Jellyfin 12.4.0; ABI mínimo 12.0.0.0 y referencia probada 12.4.0 | Los paquetes `Jellyfin.Controller`/`Jellyfin.Model` 12.4.0 declaran `net10.0`, que es el framework del SDK de plugins de Jellyfin 12.x | E4-T2..E4-T5, E4-T11, E4-T12, repo del plugin | Asistente |
| 2026-12-16 | — | Almacenamiento del plugin en SQLite (`Microsoft.Data.Sqlite` 10.0.16) en `<DataPath>/Jellybris/annotations.db`, con `PRAGMA user_version`, WAL, clave `(UserId, Id)`, índices por `(UserId, ItemId)` y `UpdatedAt`, backups online e integrity check | Opción recomendada en E4-T4 por concurrencia, índices, migraciones y copias; `Microsoft.Data.Sqlite` 10.0.16 evita la vulnerabilidad conocida de SQLitePCLRaw 2.1.11 y fija 2.1.14 | E4-T4, E4-T5, E4-T11, E4-T12, docs del repo del plugin | Asistente |
| 2026-12-17 | — | TTS con `flutter_tts` 4.2.5 vendorizado en `third_party/flutter_tts` (parche AGP 9 con Kotlin integrado); motor abstracto `TtsEngine` con degradación a no soportado en Linux/fallos | Es la opción multiplataforma madura (Windows/Android/iOS/macOS/Web); el vendorizado replica el patrón de `flutter_inappwebview_android` y evita el fallo de Gradle con `android.builtInKotlin=true`; Linux clásico (D-10) muestra aviso claro sin bloquear el lector | E8-T2, E8-T4, `pubspec.yaml`, `third_party/README.md` | Asistente |
| 2026-12-17 | — | Diccionario/traducción/Wikipedia con servicios externos desactivables, caché opcional (memoria + `SharedPreferences`, máx. 80 entradas) y aviso de privacidad en diálogo y Configuración | Permite usar las ayudas al seleccionar texto sin acoplar el lector a la red; el usuario controla las peticiones externas y el modo offline siempre es explícito | E8-T3, E8-T4, `docs/reading-aids.md` | Asistente |
| 2026-12-20 | D-11 | Sistema de logros: catálogo base de 80 logros del txt (corregido el conteo; el txt dice 80) + 4 tarjetas nuevas (Notas creadas, Diccionario, Wikipedia, Lectura en voz alta/TTS) = 84 tarjetas; rarezas estáticas por umbrales del txt (5 niveles); contador + barra de progreso por logro; logros multiphase con fases futuras bloqueadas; arte vacío permitido (`icon: ''`) | Aprobado por el usuario el 2026-12-20 (voz/TTS aclarado en D-16) | Etapa 10 completa | Usuario |
| 2026-12-20 | D-12 | Redefiniciones aprobadas: Tarde de lluvia → sesión de tarde (17:00–20:00); Etiquetador → 5 colecciones (`Folder`); Crítico de bolsillo → valoraciones con `Entry.rating` (fases 1/5/10) sincronizadas por blob; Año nuevo/Cierre de telón → leer/terminar el 1 ene/31 dic; Doble formato → dos formatos digitales/ebook+audiolibro; Cazador de pendientes → empezar un favorito; Sin remordimientos → resetear a 0 % un libro con progreso previo > 0 %; Minimalista → 0 libros activos durante 7 días consecutivos; Número capicúa → total/sesión de páginas palindrómico ≥ 100 | Sin añadir estados ni campos nuevos de interfaz (respuesta "No" a estados DNF/Por leer); se usan datos existentes | Etapa 10, E10-T1/T3/T4/T5 | Usuario |
| 2026-12-20 | D-13 | Ampliar captura de metadatos desde Jellyfin: autores, país del autor vía ítem Person (productionLocations), géneros, idioma original, serie y año; `Entry.rating` como valoración del usuario y sincronización de valoraciones por blob | El usuario confirma que los datos de autor vienen en Jellyfin | Etapa 10, E10-T2/T5; `Entry`, `fetchBooks`, plugin | Usuario |
| 2026-12-20 | D-14 | Logros por perfil aislados en Isar y sincronizados entre dispositivos mediante Client Data Blobs del plugin (blob global de logros + blob global de valoraciones, GUIDs reservados) con fusión monotónica; modo degradado local si el plugin no está disponible/actualizado | Aprobado por el usuario | Etapa 10, E10-T5; requiere nueva versión del plugin con GUIDs reservados | Usuario |
| 2026-12-20 | D-15 | Textos de logros sin requisito de idiomas (español base); no se añaden traducciones ARB para esta etapa | Aprobado por el usuario | Etapa 10, E10-T6 | Usuario |
| 2026-12-20 | D-16 | El logro de voz usa el TTS existente (`ttsStarted`, lectura en voz alta), no dictado speech-to-text; añadir **Expositor de logros** dentro de la pantalla de Estadísticas de lectura (`ReadingStatisticsScreen`) y popup de celebración estilo Reddit al salir de la lectura cuando se completa un logro/fase | Aclaración y nuevos requisitos del usuario | Etapa 10, E10-T3/T4/T6 | Usuario |
| 2026-12-20 | D-17 | Assets de logros convertidos de PNG a WebP (calidad 90, method=4, 1024×1024) en `assets/badges/` y registrados en `pubspec.yaml`; originales PNG conservados en la carpeta `logros` | Reducción de 23,8 MB a 2,3 MB (−90,4 %) sin pérdida apreciable para ilustraciones; el txt ya usaba rutas `.webp` | Etapa 10, E10-T1/T6 | Usuario |
| 2026-12-20 | D-18 | Familias de marco definitivas por rareza: Común → Heráldico, Poco común → Radiante, Raro → Cristal, Épico → Arcano, Legendario → Radiante (con ornamentación legendaria completa). Efectos animados con reloj compartido (`AchievementFrameClock`): aura pulsante, barrido de brillo, arcos giratorios, rayos, gemas, orbes y partículas | Elegido por el usuario tras probar los conceptos en `tool/achievements_preview` | `lib/widgets/rarity_frame_painter.dart`, `lib/widgets/achievement_badge.dart`, E10-T6 | Usuario |
| 2026-12-20 | D-19 | 13 iconos propios nuevos convertidos a WebP calidad 90 en `assets/badges/` (`completista`, `critico-bolsillo`, `notas-creadas`, `diccionario-buscas`, `wikipedia-buscas`, `tts-uso`, `archivero`, `aniversario`, `cazador-pendientes`, `reencuentro`, `ladrillo-domado`, `monstruo-tinta`, `bocado-rapido`) y asignados en `achievements_catalog.dart`; `tts-uso` deja de estar vacío | Archivos nuevos aportados por el usuario en la carpeta `logros` (25,1 MB PNG → 2,4 MB WebP) | `assets/badges/`, `lib/data/achievements_catalog.dart`, `tool/achievements_preview/catalog.js` | Usuario |
| 2026-12-20 | D-20 | Plugin `Jellyfin.Plugin.Jellybris 0.2.5.0` publicado con `AchievementsGlobalItemId` y `RatingsGlobalItemId` accesibles sin ítem de biblioteca (GET/PUT/batch) y test de aislamiento; 150/150 tests | Necesario para sincronizar logros y valoraciones por Client Data Blobs (D-14) | Repo externo `Jellyfin.Plugin.Jellybris` release `v0.2.5.0` | Asistente |

---

## 4. Etapa 1 — Cerrar la base y habilitar plataformas

**Objetivo:** proyecto compilable en Windows y Android, con llamadas específicas de plataforma encapsuladas en servicios.
**Estado:** ✅ Completada (100 %) — cerrada el 2026-12-15.

### Tareas

- [x] **E1-T1 — Verificar entorno Windows.** Flutter 3.50.3 y Visual Studio 2026 con C++ de escritorio operativos; `flutter doctor` Windows OK.
- [x] **E1-T2 — Windows habilitado.** Existe `windows/` con runner C++/CMake, icono, metadatos, recursos y `data/tools/7z.exe`; la build Release compila y arranca.
- [x] **E1-T3 — Android preservado.** Existe `android/` con identificadores `com.amaru221.jellybris`; también se mantiene `ios/`.
- [x] **E1-T4 — Servicios de aislamiento base creados.**
  - `lib/utils/app_paths.dart`: rutas de datos y biblioteca, nombres seguros, URL, *zip-slip*.
  - `lib/utils/background_service_compat.dart`: no invoca `flutter_background_service` fuera de Android/iOS.
  - `lib/services/archive_extractor.dart`: `unrar_file` en móvil, 7-Zip en escritorio.
  - `lib/utils/scroll_behavior.dart`: arrastre con ratón en escritorio.
  - `lib/main.dart`: ventana y `SystemChrome` condicionados por plataforma.
  - `lib/providers/login.dart`: nombre/dispositivo según plataforma.
- [x] **E1-T5 — Completar toolchain Android.**
  - Instalado `cmdline-tools` 13114758 y aceptadas las licencias del SDK.
  - Instalados `platforms;android-36` y `build-tools;36.0.0`; `flutter doctor` sin avisos (Android SDK 36.0.0).
  - APK debug compilado: `build/app/outputs/flutter-apk/app-debug.apk` (~109 MB).
  - Ajustes necesarios: AGP 9.1.0 → 9.1.1 en `android/settings.gradle`, BOM eliminado de `android/app/build.gradle`, `kotlin.incremental=false` en `android/gradle.properties` (evita el fallo de cierre de cachés incrementales de Kotlin en Windows).
- [x] **E1-T6 — Auditar dependencias y servicios pendientes.**
  - Eliminadas dependencias no usadas: `cupertino_icons`, `drop_cap_text`, `like_button`, `turn_page_transition`, `flutter_settings_screens`, `open_filex`, `cached_network_image`, `palette_generator_master`, `flutter_html` y el dev dependency `flutter_gen_runner`.
  - **D-06 tomada:** se mantienen `unrar_file` y `flutter_background_service` encapsulados como plugins solo-móviles.
  - Nuevos servicios comunes:
    - `lib/services/device_info_service.dart` (usado por `login.dart`).
    - `lib/services/secure_storage_service.dart` (usado por `login.dart`).
    - `lib/services/image_picker_service.dart` (usado por `EditScreen.dart`).
    - Se mantienen `lib/utils/background_service_compat.dart` y `lib/services/archive_extractor.dart` como encapsulación de plugins de plataforma.
  - Retirada la migración Android antigua (`migrateToNewVersion`, `moveFilesRecursive`, `_localPath`) de `lib/main.dart`; ahora usa `resolveLibraryDirectory()` directamente.
  - Verificado: `flutter analyze lib` sin errores, `flutter test` 11/11, `flutter build windows --release` OK y `flutter build apk --debug` OK.
- [x] **E1-T7 — Pruebas de matriz y CI.**
  - **D-08 tomada:** GitHub Actions con jobs Windows y Android en `.github/workflows/ci.yml` (push/PR a `main` y `workflow_dispatch`), Flutter 3.50.3 fijado.
  - Job **Windows** (`windows-latest`): `flutter pub get`, `flutter analyze lib`, `flutter test`, `flutter build windows --release`.
  - Job **Android** (`ubuntu-latest`): Java 21, SDK Android 36 y Build Tools 36.0.0/37.0.0, `flutter pub get`, `flutter build apk --debug`.
  - Smoke test de arranque/login añadido en `test/login_screen_smoke_test.dart` (marca Jellybris y controles de login); suite local: **12/12 tests**.
  - Pruebas manuales de login real contra Jellyfin registradas en el historial de la Release v2.0.0.
  - **CI en verde en GitHub Actions** (run `49591887735`): Windows (analyze + tests + build release) ✓ y Android (build APK debug) ✓. El paso de analyze usa `--no-fatal-infos --no-fatal-warnings` para no fallar por avisos heredados de JellyBook; los errores sí hacen fallar el job.
- [x] **E1-T8 — Documentar la base técnica (ADR breve).**
  - Creado `docs/adr/0001-base-tecnica.md` con plataformas, Isar (D-01), Epub.js/WebView (D-02), pdfrx (D-03), plugin Jellyfin 12.x (D-04/D-05), extracción de archivos, servicios de plataforma, ventana de escritorio, CI (D-08) y entorno Linux.
  - `README.md` y `workflow_state.md` sincronizados con la realidad.

### Criterio de cierre de Etapa 1

- `flutter doctor` sin avisos en Windows y Android.
- Build Release de Windows correcta.
- Build APK debug de Android correcta.
- Dependencias no usadas eliminadas y servicios de plataforma encapsulados.
- CI (o script equivalente) ejecutando tests + builds de ambas plataformas.
- `workflow_state.md` actualizado.

---

## 5. Etapa 2 — Visor con anotaciones y modelo local

**Objetivo:** lectores EPUB/PDF con selección y anotaciones, y anotaciones guardadas localmente de forma offline-first.
**Estado:** ✅ Completada (100 %).

### Lo que ya existe (no rehacer)

- [x] **Base de plugins:** `permission_handler` eliminado; RAR/CBR en Windows con 7-Zip empaquetado; `file_selector`, `path_provider` y `flutter_secure_storage` operativos en Windows.
- [x] **BD local en escritorio:** Isar con `isar.dll` de Windows abre en `%APPDATA%\...\Jellybris`. **Se mantiene Isar (D-01).**
- [x] **Lectores funcionales actuales:** `pdfx` para PDF, `jellybook_epub_view` para EPUB, visor propio para CBZ/CBR y `audioplayers` para audio. Son la base temporal/*fallback* hasta sustituirlos.
- [x] **Modelos actuales:** `Entry`, `Folder`, `Login` (Isar) en `lib/models/`.

### Tareas

- [x] **E2-T1 — Preparar Isar para anotaciones (D-01 tomada).**
  - Se mantiene Isar + `isar_flutter_libs`; no se añade `sqflite_common_ffi` ni se migran `Entry`, `Folder` o `Login`.
  - Creada la colección `BookAnnotation` en `lib/models/book_annotation.dart` con enum `AnnotationKind` (`highlight`, `note`, `bookmark`).
  - Campos: `id` (UUID cliente, índice único), `itemId`, `userId`, `kind`, `format`, `cfiStart`, `cfiEnd`, `page`, `rects`, `selectedText`, `note`, `color`, `createdAt`, `updatedAt`, `deletedAt`, `dirty`, `lastSyncedAt`, `serverRevision`; índices en `id`, `itemId`, `userId`, `dirty`.
  - *Codegen* con `dart run build_runner build --delete-conflicting-outputs` → `lib/models/book_annotation.g.dart`; `BookAnnotationSchema` registrado en `Isar.open(...)` de `main.dart`.
  - Test `test/book_annotation_model_test.dart`: alta de subrayado/nota/marcador, filtro por `itemId` + `userId`, estado `dirty`, edición y borrado lógico (*tombstone*).
  - **Verificado en Windows y Linux (Docker):** Isar con `libisar.so` pasa el test dentro del contenedor (ver E5-T3).
- [x] **E2-T2 — Integrar Epub.js + WebView2 con `flutter_inappwebview` (D-02 tomada).**
  - Nuevo lector `lib/screens/readingScreens/epubReader.dart` basado en `InAppWebView` + Epub.js; el lector clásico se conserva en `legacyEpubReader.dart` como *fallback* y como lector de Linux (D-10).
  - Recursos web en `assets/epub_reader/`: `reader.html`, `reader.css`, `reader.js`, `epub.min.js` (Epub.js 0.3.93) y `jszip.min.js` (JSZip 3.10.1).
  - Puente JS↔Dart:
    - `getBook` (Dart→JS: EPUB en base64, CFI inicial, tema, anotaciones), `onReady`, `onToc`, `onRelocated`, `onSelected`, `onAnnotationClicked`, `onExternalLink`, `onError`.
    - API JS `JellybrisReader.{next, prev, goTo, addAnnotation, removeAnnotation, clearSelection, setTheme}`.
  - Funciones integradas: apertura del EPUB, paginación, índice lateral (`endDrawer`), capítulo actual en la barra, barra de progreso, guardado/restauración de CFI y progreso en `Entry`, enlaces externos, atajos de teclado (flechas/RePág/AvPág/espacio/Inicio/F11), audio de acompañamiento y pantalla completa.
  - Anotaciones EPUB: al seleccionar texto se abre un diálogo para color + nota; se guarda en Isar (`BookAnnotation`, `dirty=true`) y se pinta el resaltado en Epub.js; al pulsar un resaltado se muestra la nota y se permite eliminar (*tombstone* + `removeAnnotation`). El repositorio formal y la UI completa llegan en E2-T5/E2-T6.
  - Windows: `flutter_inappwebview_windows` requiere `nuget` en PATH y `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` en `windows/CMakeLists.txt`; CI añade `nuget/setup-nuget@v2`.
  - Android: copia parcheada de `flutter_inappwebview_android` 1.1.3 en `third_party/` (AGP 9 rechaza `proguard-android.txt`).
  - **Verificación:** `flutter analyze lib` sin errores; 13/13 tests en Windows y Linux; `flutter build windows --release` OK; `flutter build apk --debug` OK; `flutter build linux --release` OK (con *fallback*). Lógica de `reader.js` + Epub.js probada en Chromium headless con un EPUB real: `getBook`, `onToc`, `onReady`, `onRelocated` y resaltado correctos. Queda la comprobación visual dentro de la ventana WebView2 real para E2-T6/E5-T9.
- [x] **E2-T3 — Integrar pdfrx (D-03 tomada).**
  - Sustituir `pdfx` por `pdfrx` en el lector PDF.
  - Soportar zoom, desplazamiento, salto de página, búsqueda, selección de texto, resaltados y notas.
  - Guardar localizadores por página/rectángulos de selección para las anotaciones.
  - Mantener `pdfx` como *fallback* hasta alcanzar paridad.
  - Verificar soporte de `pdfrx` en Windows, Android y Linux (y macOS/iOS cuando se aborde).
  - Implementación: `lib/screens/readingScreens/pdfReader.dart` usa `pdfrx` 3.7.0 (`PdfViewer.file`, `PdfViewerController`, `PdfTextSearcher`) y el lector anterior queda en `legacyPdfReader.dart` (`pdfx`) como *fallback* desde el aviso de error.
  - Funciones: zoom con botones/atajos (`+`, `-`, `0`, ajustar página), paneo/pinch, salto de página con diálogo y slider, búsqueda con resaltado de coincidencias y navegación anterior/siguiente, selección de texto con menú contextual («Resaltar o añadir nota») y acción en la barra superior, resaltados con color y notas guardados en Isar (`BookAnnotation.format='pdf'`, `page`, `rects` normalizados 0..1 por página, `selectedText`, `note`, `color`, `dirty=true`), borrado lógico al pulsar un resaltado (overlay `pageOverlaysBuilder` + `PdfOverlayInteractionRegion`).
  - `lib/utils/pdf_annotation_utils.dart`: conversión PDF→rectángulos normalizados y vuelta a la página renderizada (probada en `test/pdf_annotation_utils_test.dart`).
  - Dependencias: `pdfrx 3.7.0` y `pdfx 2.11.0` (fallback) requieren `archive ^4.7.1` e `image ^4.13.1` mediante `dependency_overrides`; `epubx 4.0.0` se vendoriza en `third_party/epubx` con `decodeImage(Uint8List)` parcheado para `image 4.x` (ver `third_party/README.md`).
  - **Verificación:** `flutter test` 51/51 en Windows y Linux; `flutter analyze lib` sin errores; `flutter build windows --release`, `flutter build linux --release` y `flutter build apk --debug` OK; prueba visual en Windows con el mock de Jellyfin: apertura del PDF de 3 páginas, zoom 100%→400%→ajuste, búsqueda de «Windows» (1/3 con resaltado), salto a página 3, selección de texto, creación de nota, overlay del resaltado y reapertura de la nota; Inicio vuelve a la página 1. En Linux/Android queda la comprobación visual (build y tests verdes).
- [x] **E2-T4 — Anotaciones en CBZ/CBR.**
  - Conservar el visor propio.
  - Añadir anotaciones por página (marcador, nota y, si aplica, zona/rectángulo).
  - Implementación en `lib/screens/readingScreens/cbrCbzReader.dart` (visor propio con `PageView`/`InteractiveViewer`, sin librería externa de lectura):
    - **Marcador**: botón en la barra superior (indicador relleno si la página actual tiene marcador); añade/elimina `BookAnnotation(kind: bookmark, format: cbz|cbr, page)` y muestra insignia en la página.
    - **Nota**: botón de nota → diálogo con validación de texto; `BookAnnotation(kind: note, page, note)`; insignia en la página y listado en el panel lateral.
    - **Zona/rectángulo**: botón de zona (o cancelar con `Esc`) → banner de modo selección → arrastrar sobre la página → diálogo de color + nota opcional → `BookAnnotation(kind: highlight|note, page, rects normalizados [l,t,r,b] 0..1, note, color)`. Overlay dibujado sobre la imagen con zoom/paneo y rejilla de página (`InteractiveViewer` + `LayoutBuilder` + `fittedImageRect`); insensible a cambios de tamaño/zoom.
    - **Panel de anotaciones** (`endDrawer`): lista ordenada por página con tipo, nota y eliminación (*tombstone* con `deletedAt`, `dirty=true`); al pulsar una entrada salta a su página en modo paginado. Al pulsar una zona/insignia se abre el detalle con nota y opción de eliminar.
    - Persistencia en Isar (`BookAnnotation`), filtrada por `itemId` + `userId` + `deletedAtIsNull` y formatos `cbz`/`cbr`; funciona igual para CBZ (ZIP) y CBR (RAR extraído con 7-Zip/`unrar_file`).
  - `lib/utils/annotation_rect_utils.dart`: `fittedImageRect`, `normalizeRectWithin`, `normalizedRectAt` con tests en `test/annotation_rect_utils_test.dart`.
  - **Verificación:** `flutter test` 58/58 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows/Android/Linux OK; prueba visual Windows con el mock de Jellyfin y `Quantum_Adventures.cbz`: marcador (insignia + snackbar), nota, zona arrastrada sobre la página (rectángulo amarillo), panel con las 3 anotaciones, detalle de la zona con nota y persistencia tras reiniciar la app.
- [x] **E2-T5 — Modelo local `BookAnnotation` y repositorio offline-first (Isar).**
  - Campos mínimos: `id`, `itemId`, `userId`, `kind` (`highlight`/`note`/`bookmark`), `format`, `cfiStart`, `cfiEnd`, `page`, `rects`, `selectedText`, `note`, `color`, `createdAt`, `updatedAt`, `deletedAt`, `dirty`, `lastSyncedAt`, `serverRevision`.
  - Colección Isar `BookAnnotation` con índices por `itemId` y `userId` (y `updatedAt` para sincronización) y `*.g.dart` generado.
  - Repositorio con CRUD local, consultas por `itemId`/`userId`, marcado de cambios pendientes y *tombstones*.
  - Tests unitarios de serialización, CRUD y filtros.
  - Implementación: `lib/services/book_annotation_repository.dart` (`BookAnnotationRepository`) como única capa de acceso a `BookAnnotation`:
    - Consultas: `getById`, `listForBook(itemId, userId, formats, kind, includeDeleted, updatedSince, sort)`, `watchForBook` (stream Isar), `pendingChanges` (orden por `updatedAt`, límite), `pendingUpserts`, `pendingTombstones`, `tombstones(olderThan)`, `changesSince(since)`.
    - Mutaciones locales/offline: `save`/`saveAll` (upsert por `id`, refresca `updatedAt`, marca `dirty=true` y conserva `isarId`/`createdAt`), `softDelete` (tombstone con `deletedAt`, `updatedAt`, `dirty=true`), `restore`, `deletePermanently`, `markSynced(serverRevision)` (`dirty=false`, `lastSyncedAt`, `serverRevision`), `purgeSyncedTombstones(olderThan)`.
    - Reloj inyectable (`clock`) para tests deterministas; sin red ni dependencias del servidor.
  - Modelo: `@Index()` añadido a `updatedAt` (codegen regenerado con `build_runner`); índices `itemId`, `userId`, `updatedAt`, `dirty` y `deletedAt`/`id` únicos.
  - Lectores refactorizados para usar el repositorio en lugar de escribir Isar directamente: `epubReader.dart` (formato `epub`), `pdfReader.dart` (formato `pdf`) y `cbrCbzReader.dart` (formatos `cbz`/`cbr`).
  - Tests: `test/book_annotation_repository_test.dart` (13 pruebas: save/upsert, saveAll, filtros por libro/usuario/formato/tipo/borrado, softDelete/restore, pendingChanges orden/límite, changesSince, markSynced, purga de tombstones, deletePermanently y watchForBook).
  - **Verificación:** `flutter test` 71/71 en Windows y Linux; `flutter analyze lib` sin errores; `flutter build windows --release`, `flutter build linux --release` y `flutter build apk --debug` OK.
- [x] **E2-T6 — UI mínima de anotación local.**
  - Seleccionar texto → barra flotante → elegir color / añadir nota → guardar.
  - Editar y borrar anotaciones localmente.
  - Marcadores de página en PDF y CBZ/CBR.
  - Sin servidor ni plugin todavía; todo debe funcionar sin conexión.
  - Implementación:
    - `lib/widgets/annotation_editor_dialog.dart`: diálogo compartido (`showAnnotationEditorDialog`, `AnnotationDraft`, `kAnnotationColors`) para crear/editar anotaciones con color, nota, vista previa del texto y validación de nota obligatoria; usado por EPUB, PDF y CBZ/CBR.
    - **EPUB** (`epubReader.dart`): al seleccionar texto en el WebView aparece una **barra flotante** inferior con 4 colores, botón «Nota» y cancelar. Tocar un color guarda el subrayado al instante; «Nota» abre el editor; se limpia la selección en JS tras guardar/cancelar y al cambiar de página. Al pulsar un resaltado se abre el detalle con **Editar**, **Eliminar** y Cerrar; editar actualiza color/nota/tipo y repinta el resaltado en Epub.js.
    - **PDF** (`pdfReader.dart`): barra flotante de selección con colores/Nota/cancelar (más acción en menú contextual); **marcador de página** en la barra superior con insignia en la página, botón en la barra y listado; nuevo **panel lateral de anotaciones** con salto a página, editar y eliminar; detalle con Editar/Eliminar/Cerrar; edición de color/nota/tipo en `BookAnnotation` y `BookAnnotationRepository`.
    - **CBZ/CBR** (`cbrCbzReader.dart`): detalle con **Editar** además de Eliminar; edición de color/nota/tipo reutilizando el diálogo compartido; botón de editar también en el panel lateral; marcadores, notas y zonas siguen funcionando offline.
  - Tests: `test/annotation_editor_dialog_test.dart` (4 pruebas de creación, nota obligatoria, edición precargada y cancelación). Total `flutter test`: 75/75.
  - **Verificación:** `flutter test` 75/75 en Windows y Linux; `flutter analyze lib` sin errores; builds release Windows/Android/Linux OK; prueba visual Windows (mock Jellyfin): PDF con marcador + insignia, barra flotante de selección, subrayado guardado con un toque y panel lateral con Editar/Eliminar; CBZ/CBR verificado en E2-T4 y editor compartido cubierto por tests.
- [x] **E2-T7 — Retirar motores antiguos cuando los nuevos alcancen paridad.**
  - Eliminar `pdfx` y `jellybook_epub_view` del `pubspec.yaml` (y el submódulo si deja de usarse) solo cuando los nuevos lectores cubran todas las funciones y estén probados en Windows, Android y Linux.
  - Actualizar `THIRD_PARTY_NOTICES.md` y `LICENSE.md` con los nuevos paquetes (Epub.js, `flutter_inappwebview`, `pdfrx`/PDFium) y retirar avisos de dependencias eliminadas.
  - Implementación:
    - `pdfx` eliminado de `pubspec.yaml`/`pubspec.lock`, `legacyPdfReader.dart` borrado y el aviso de error de `pdfReader.dart` ahora solo ofrece **Reintentar** (recarga `PdfViewer.file` con una nueva `ValueKey`); `pdfrx` es el único motor PDF.
    - Submódulo `submodules/jellybook_epub_view` retirado de `.gitmodules`/Git; la copia vendorizada `third_party/jellybook_epub_view` (parcheada) sigue siendo el lector EPUB de Linux (D-10) y *fallback* de escritorio. **Justificación:** `flutter_inappwebview` no tiene soporte Linux viable en Ubuntu 24.04 y E5-T5 aún no ha integrado un lector EPUB alternativo; el criterio de cierre de Etapa 2 permite motores antiguos justificados como *fallback*.
    - `THIRD_PARTY_NOTICES.md`, `README.md` y `docs/adr/0001-base-tecnica.md` actualizados: `pdfx` retirado, `jellybook_epub_view` vendorizado justificado por D-10, Epub.js/`flutter_inappwebview`/`pdfrx`/PDFium documentados.
  - **Verificación:** `flutter test` 82/82 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows/Android/Linux OK sin `pdfx`.
- [x] **E2-T8 — Pruebas de persistencia y offline.**
  - Las anotaciones sobreviven al reinicio de la app.
  - Funcionan en EPUB y PDF, con la app sin red.
  - Los localizadores (CFI/página/rectángulos) restauran la anotación correctamente tras reabrir el libro.
  - Implementación: `test/annotation_persistence_test.dart` (5 pruebas):
    - cierre y reapertura real de Isar sobre el mismo directorio conservando EPUB (CFI + texto + nota + color), PDF (página + rects) y CBZ (página + rects), todos `dirty`;
    - edición offline que sigue `dirty` y sobrevive al reinicio con `updatedAt` actualizado y `createdAt` original;
    - *tombstones* persistentes tras reinicio: excluidos por defecto, visibles con `includeDeleted`, en `pendingTombstones` y restaurables;
    - localizadores normalizados que vuelven a producir los rectángulos renderizados de PDF/CBZ y round-trip de geometría; CFI EPUB exacto;
    - operaciones de anotación con `HttpOverrides` que prohíben cualquier conexión de red (save/list/watch/softDelete/restore/markSynced) sin tocar la red.
  - **Verificación:** `flutter test` 87/87 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows/Android/Linux OK.

### Criterio de cierre de Etapa 2

- Subrayar, añadir notas y marcar páginas funciona en EPUB y PDF sin servidor.
- Las anotaciones persisten en Isar tras reiniciar y son recuperables por `itemId`.
- `BookAnnotation` y su repositorio tienen tests.
- Epub.js + WebView2 y pdfrx integrados y verificados en Windows; `jellybook_epub_view`/`pdfx` retirados o justificados como *fallback*.
- Windows sigue compilando y los tests pasan.

---

## 6. Etapa 3 — UI/UX completa escritorio y móvil

**Objetivo:** misma app cómoda en móvil, tablet y escritorio, con anotaciones utilizables con ratón, teclado y táctil.
**Estado:** 🟡 Parcial (~95 %). E3-T1..E3-T4 completadas; pendiente preparación iOS/macOS (E3-T5, requiere Mac/Xcode).

### Lo que ya existe (no rehacer)

- [x] **Atajos de teclado:** app (`Ctrl+K`, `Ctrl+1..4`, `F11`), cómics (flechas, `A/D`, espacio, RePág/AvPág, Inicio/Fin, `+/-/0`, `F11`), PDF (flechas, RePág/AvPág, espacio, Inicio/Fin, `F11`), audiolibros (espacio, flechas, `F11`).
- [x] **Diseño adaptativo base:** barra lateral en escritorio / navegación inferior en móvil (`homeScreen.dart`); login a dos columnas desde 900 px; rejilla responsive en biblioteca; ficha a dos columnas desde 760 px; Descargas, Continuar, Búsqueda, Colección y Configuración con anchos máximos.
- [x] **Límites de ancho:** EPUB 980 px, PDF/audiolibro con restricciones, tema e idioma del sistema.
- [x] **Lógica mayoritariamente Dart**, con código nativo limitado al runner de Windows y lectura del tamaño de pantalla.

### Tareas

- [x] **E3-T1 — Teclado y menús contextuales en lectores.**
  - Añadir atajos de teclado al lector EPUB (equivalente a PDF/cómics) a través del WebView/Epub.js.
  - Menú contextual al seleccionar texto: resaltar, color, añadir/editar nota, copiar, eliminar.
  - Añadir zoom al lector PDF con `pdfrx` (pinch, rueda/`Ctrl+rueda`, botones y atajos).
  - Atajos de anotaciones (por ejemplo crear nota, siguiente/anterior anotación) y ayuda visual de atajos.
  - Implementación:
    - **Diálogo de ayuda visual** compartido: `lib/widgets/shortcuts_help_dialog.dart` (`showKeyboardShortcutsDialog`, `ShortcutHelpEntry`) y test `test/shortcuts_help_dialog_test.dart`; accesible desde el botón de teclado de la barra superior y con `?`/`F1` en EPUB/PDF/CBZ/CBR.
    - **EPUB** (`epubReader.dart` + `assets/epub_reader/reader.js`):
      - `onKeyShortcut` desde el iframe (F11, `?`, `N`, `[`, `]`, `Escape`) y atajos en el `Focus` de Flutter; flechas/RePág/AvPág/espacio/Inicio siguen gestionados en JS.
      - Menú contextual al seleccionar (clic derecho en el WebView o botón «Más opciones» de la barra flotante): colores para resaltar/cambiar color, «Añadir/Editar nota», «Copiar», «Eliminar» y «Cancelar»; se apoya en `onSelectionMenu` y `_showSelectionContextMenu`.
      - Menú contextual al pulsar un resaltado/nota: selector de color, Editar nota, Copiar texto, Eliminar y Cerrar.
      - `N` crea una nota sobre la selección o en la posición actual; `[`/`]` saltan a la anotación anterior/siguiente (goTo CFI + aviso).
    - **PDF** (`pdfReader.dart`):
      - Menú contextual de selección de pdfrx ampliado con «Resaltar (amarillo/verde/azul/rosa)», «Añadir nota» y Copiar nativo; botón `Copiar` añadido al detalle.
      - Menú contextual de anotación (clic secundario sobre un resaltado o marcador): color, Editar, Copiar texto, Eliminar, Cerrar.
      - **Zoom con `Ctrl+rueda`** alrededor del puntero mediante `Listener` + `PointerSignalResolver` (sin bloquear el scroll normal de pdfrx), además de pinch, botones y atajos `+`/`-`/`0` existentes.
      - Atajos nuevos: `B` marcador, `N` nota de página (nuevo botón/acción y `BookAnnotation(kind: note)`), `[`/`]` anterior/siguiente anotación, `?`/`F1` ayuda.
    - **CBZ/CBR** (`cbrCbzReader.dart`): atajos `B` marcador, `N` nota, `Z` zona, `[`/`]` anterior/siguiente anotación, `?`/`F1` ayuda, `Escape` cierra panel; botón de ayuda en barra y panel; botón «Copiar» de nota en el detalle.
    - **Verificación:** `flutter test` 88/88 en Windows y Linux; `flutter analyze lib` sin errores; `node --check assets/epub_reader/reader.js` OK; builds Windows/Android/Linux OK. Prueba visual interactiva de los nuevos menús contextuales/atajos y del zoom `Ctrl+rueda` queda pendiente para E3-T4/E5-T9.
- [x] **E3-T2 — Panel de notas.**
  - Escritorio: panel lateral dentro del lector.
  - Móvil: hoja inferior o pantalla dedicada.
  - Lista, filtros por tipo/color, saltar a la anotación y estado de sincronización (local/pendiente/sincronizada/conflicto).
  - Implementación:
    - `lib/widgets/annotations_panel.dart`: panel compartido `AnnotationsPanel` con cabecera, contador, filtros por tipo (`Todos`/`Marcadores`/`Notas`/`Resaltados`) y por color, ordenación por página o fecha de creación, acciones de saltar/editar/eliminar y etiqueta de estado de sincronización por anotación.
    - Adaptativo con `wideAnnotationsLayoutBreakpoint = 840` (`isWideAnnotationsLayout`): en escritorio/tablet ancha se muestra como panel lateral fijo dentro del lector; en móvil se abre como hoja inferior (`showAnnotationsBottomSheet`, `showModalBottomSheet` con 82 % de altura y cierre seguro). En `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart` y `legacyEpubReader.dart` el botón «Anotaciones» de la barra superior alterna el panel lateral (escritorio) o abre la hoja inferior (móvil); `Escape` cierra el panel lateral; el salto desde el panel lleva al CFI/página de la anotación.
    - `lib/utils/annotation_sync_status.dart`: `AnnotationSyncStatus` (`local`, `pending`, `synced`, `conflict`) derivado de `dirty`, `lastSyncedAt`/`serverRevision` y el nuevo campo `conflict` de `BookAnnotation`; etiquetas `Local`/`Pendiente`/`Sincronizada`/`Conflicto`. `BookAnnotation` + codegen regenerado; `BookAnnotationRepository.markSynced` limpia `conflict`.
    - `test/annotations_panel_test.dart` (9 pruebas): clasificación de estados de sincronización, renderizado sin overflow en 360/768/1280/1920 px, escalado de texto 1.3x a 360 px, filtros por tipo/color, callbacks de saltar/editar/eliminar y umbral del layout adaptativo.
  - **Verificación:** `flutter test` 97/97 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows release, Linux release y Android debug OK.
- [x] **E3-T3 — Refactor adaptativo de pantallas heredadas.**
  - `lib/screens/EditScreen.dart`: eliminar anchos fijos basados en `MediaQuery`, sustituir el selector de fecha Cupertino en hoja inferior por un diálogo adaptativo.
  - `lib/screens/offlineBookReader.dart`: sustituir medidas fijas de móvil por layout responsive.
  - `lib/screens/AudioPicker.dart`: adaptar lista/hoja para escritorio y móvil.
  - Ajustar el ancho de línea del lector EPUB a ~700–800 px (valor recomendado: 800).
  - Implementación:
    - `EditScreen.dart`: layout con `LayoutBuilder` + `ConstrainedBox(maxWidth: 1100)`; portada y campos en fila a partir de 720 px y apilados en móvil; sin anchos fijos basados en `MediaQuery`; cubierta a tamaño acotado, valoración con `Wrap`, toolbar Markdown con `Wrap`, etiquetas en `Wrap`, y botones de guardado en `Wrap` (claves para tests).
    - Selector de fecha: se sustituye el `CupertinoDatePicker` en `showModalBottomSheet` por `showDatePicker` (diálogo adaptable con `DatePickerDialog`), con parseo seguro de la fecha inicial y actualización de `entry.releaseDate` al aceptar.
    - `offlineBookReader.dart`: métricas puras `OfflineBookLayout`/`offlineBookLayout(maxWidth)` (breakpoint 600 px, ancho máximo 1280 px, portadas de colección 132/176 px, altura proporcional, `gridMaxExtent` 170/220 px); colecciones en lista horizontal y biblioteca en `GridView.builder` con `SliverGridDelegateWithMaxCrossAxisExtent`, portada con `Expanded`/`AspectRatio`, estado vacío/carga sin alturas fijas de `MediaQuery`.
    - `AudioPicker.dart`: `showAudioPicker(context)` adaptativo (`audioPickerDialogBreakpoint = 720`): diálogo centrado con lista acotada en escritorio y hoja inferior modal (`showModalBottomSheet`) en móvil; `AudioPicker(embedded: ...)` reutilizable con cabecera/cierre, estado vacío sin `AlertDialog` dentro de lista y tolerancia a Isar no inicializado; los cuatro lectores usan `showAudioPicker`.
    - Ancho de línea EPUB: `assets/epub_reader/reader.css` limita `#viewer` a `max-width: 800px` centrado; el lector EPUB clásico/Linux reduce su `ConstrainedBox` de 980 a 800 px y `test/legacy_epub_formatting_test.dart` comprueba el nuevo límite.
    - `test/legacy_screens_responsive_test.dart` (14 pruebas): `EditScreen` en edición/preview a 360/768/1280/1920 px, diálogo de fecha adaptativo (cancelar/aceptar), `AudioPicker` embebido a los 4 anchos, `showAudioPicker` como diálogo en escritorio y hoja inferior en móvil, métricas de `offlineBookReader` y ancho de línea CSS de 800 px.
  - **Verificación:** `flutter test` 111/111 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows release, Linux release y Android debug OK.
- [x] **E3-T4 — Pruebas visuales/responsive.**
  - Verificar y, si es viable, cubrir con tests/widget tests en 360, 768, 1280 y 1920 px.
  - Revisar overflow, navegación y paneles de notas en cada tamaño.
  - Implementación:
    - `test/responsive_layout_test.dart` (13 pruebas):
      - `LoginScreen` a 360/768/1280/1920 px y a 360 px con escalado de texto 1.3x, sin overflow y con todos los campos/botones.
      - `HomeScreen` con navegación real por las 4 pestañas: shell móvil (hoja inferior GNav) a 360/768 px y shell de escritorio (barra lateral) a 1280/1920 px, verificando `DownloadsScreen`, `ContinueReadingScreen` y `SettingsScreen` sin excepciones.
      - Panel de notas: `showAnnotationsBottomSheet` abre, salta y cierra en 360/768 px; panel lateral de 340 px junto al lector cabe sin overflow en 1280/1920 px. (La suite de E3-T2 ya cubre el panel directo en los 4 anchos y el escalado 1.3x.)
    - Añadido `HomeScreen.desktopOverride` opcional (solo para tests) para poder validar ambos shells en el host de pruebas.
    - Correcciones reales detectadas por los tests:
      - `loginScreen.dart`: textos de los botones «Conectar»/«Lector offline» con `Flexible` para evitar overflow a 360 px y escalado 1.3x.
      - `homeScreen.dart`: GNav compacto por debajo de 420 px (padding, gap, icono y `textSize` 12) para evitar overflow del `Row` de la barra inferior a 360 px.
      - `downloadsScreen.dart`: acción «Open library folder» como `IconButton` con tooltip por debajo de 560 px en lugar de `TextButton.icon` para que quepa en la AppBar.
      - `continueReadingScreen.dart`: `_reload()` usa bloque en `setState` (devolvía un `Future` y provocaba assertion).
  - **Verificación:** `flutter test` 124/124 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows release, Linux release y Android debug OK. La verificación visual interactiva manual queda cubierta por widget tests + smoke Linux; el runtime gráfico completo se valida en E5-T9.

- [ ] **E3-T5 — Preparación iOS/macOS.**
  - Crear `macos/` cuando exista un Mac con Xcode.
  - Probar plugins en iOS/macOS (lectores, almacenamiento seguro, audio, anotaciones).
  - Resolver **D-07** para macOS (extracción RAR).
  - Evitar dependencias Windows en la lógica común; mantener `Platform.isWindows`/`isDesktopPlatform` encapsulados.

### Criterio de cierre de Etapa 3

- La app es usable en móvil, tablet y escritorio.
- Anotaciones cómodas con ratón, teclado y táctil (incluido menú contextual).
- Panel de notas operativo en escritorio y móvil.
- Tests responsive/tests de widget representativos pasando.
- Lógica común sin dependencias Windows obligatorias (compatible con Linux y macOS).

---

## 7. Etapa 4 — Plugin propio de Jellybris y sincronización

**Objetivo:** anotaciones por usuario sincronizadas entre dispositivos mediante un plugin propio de Jellyfin.
**Estado:** 🟡 Parcial (~90 %). E4-T1..E4-T11 completadas (adelantadas por instrucción expresa del usuario); falta solo E4-T12.

> **Fijado:** plugin propio en C#/.NET, Jellyfin **12.x mínimo** (D-05) y MVP de **subrayados, notas y marcadores** (D-04). **No** se usa `jellyfin-plugin-bookreader` como solución final. El código, los tests y la documentación del plugin viven en su repositorio propio: **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris** (extraído el 2026-12-16; release `v0.1.0.0` publicada). Las menciones a `docs/plugin-*.md`, `plugin/` o ficheros del plugin en el histórico corresponden a ese repositorio externo.

### 4.1 Plugin Jellyfin en C#/.NET

- [x] **E4-T1 — Congelar el alcance del MVP (D-04 tomada).**
  - Incluye: subrayados, notas y marcadores; crear, editar, borrar y listar.
  - No incluye (backlog): exportar/importar, compartir, etiquetas avanzadas, estadísticas.
  - Implementación: `docs/plugin-mvp.md` en el repo del plugin con objetivo, tipos/operaciones incluidas, reglas de seguridad (UserId desde identidad autenticada, acceso al itemId, aislamiento entre usuarios), modo degradado, fuera de alcance y criterios de aceptación.
- [x] **E4-T2 — Crear el proyecto de plugin para Jellyfin 12.x (D-05 tomada).**
  - Manifiesto `plugin.xml` con nombre, GUID, versión y rango de compatibilidad con **Jellyfin 12.x** (referencia probada: 12.4.0).
  - Fijar `TargetFramework` .NET al que use el SDK de plugins de Jellyfin 12.x.
  - Registrar el plugin con `BasePlugin` e inyección de dependencias.
  - Estructura de carpetas del plugin y proyecto de tests.
  - Implementación (repo externo): solución `Jellyfin.Plugin.Jellybris.sln`, proyecto y tests en `net10.0`, referencias `Jellyfin.Controller`/`Jellyfin.Model` 12.4.0 con `ExcludeAssets="runtime"`, GUID `e3c8cfac-dbf7-450c-a4e4-224c8911a638`, versión `0.1.0.0`, `Plugin : BasePlugin<PluginConfiguration>`, `PluginServiceRegistrator : IPluginServiceRegistrator` (DI), `plugin.xml` (`TargetAbi`/mínimo `12.0.0.0`, máximo `12.99.99.99`, probado `12.4.0.0`) y `meta.json`.
  - **Verificación:** `dotnet test` (6/6 inicial) y build Release 0 avisos/errores; manifiestos contrastados en tests.
- [x] **E4-T3 — Controlador REST autenticado.**
  - `[ApiController]` con `[Authorize]`.
  - Obtener el `UserId` desde la identidad autenticada por Jellyfin; **nunca** confiar en un `userId` enviado por el cliente.
  - Validar que el usuario tiene acceso al `itemId` antes de leer/escribir.
  - Endpoints:
    - `GET /Jellybris/Annotations?itemId=...` — lista las anotaciones del usuario.
    - `POST /Jellybris/Annotations` — crear/upsert.
    - `PUT /Jellybris/Annotations/{id}` — editar.
    - `DELETE /Jellybris/Annotations/{id}` — borrado lógico (*tombstone*).
    - `POST /Jellybris/Annotations/Sync` — lote de cambios + `since` para sincronización incremental.
  - Implementación (repo externo): `Controllers/AnnotationsController.cs` con `[ApiController]`, `[Authorize]`, ruta `Jellybris/Annotations`; `UserId` desde la claim `Jellyfin-UserId` (fallback `ClaimTypes.NameIdentifier`), acceso al `itemId` con `ILibraryManager.GetItemById<BaseItem>(itemId, userId)`, `GET` con `includeDeleted`, `POST` upsert, `PUT {id}`, `DELETE {id}` tombstone y `POST Sync` con lote atómico + `since` + filtro opcional `itemId`; DTOs camelCase/`kind` lowercase y `docs/plugin-api.md`.
  - **Verificación:** pruebas de controlador, usuario derivado del token, revisión, tombstones, sync incremental, rechazo sin escrituras parciales y serialización JSON.
- [x] **E4-T4 — Almacenamiento persistente.**
  - **Recomendado:** SQLite en la carpeta de datos del plugin (concurrencia, índices, migraciones); JSON por `{userId}_{itemId}` solo como alternativa MVP si se justifica.
  - Tabla/campos: `Id`, `UserId`, `ItemId`, `Kind`, `Format`, `CfiStart`, `CfiEnd`, `Page`, `Rects`, `SelectedText`, `Note`, `Color`, `CreatedAt`, `UpdatedAt`, `DeletedAt`, `Revision`.
  - Índices por `(UserId, ItemId)` y `UpdatedAt`; migraciones versionadas; copias/recuperación.
  - Implementación (repo externo): `Services/IAnnotationStore.cs` y `Services/SqliteAnnotationStore.cs` con `Microsoft.Data.Sqlite` 10.0.16/SQLitePCLRaw 2.1.14 en `<DataPath>/Jellybris/annotations.db`, PK compuesta `(UserId, Id)`, índices `(UserId, ItemId)`, `(UserId, UpdatedAt)` y `UpdatedAt`, migraciones con `PRAGMA user_version` (v1), WAL, `busy_timeout=5000`, `GetById/List/Upsert/UpsertMany/SoftDelete/GetChangesSince`, backup online (`CreateBackupAsync`) e `integrity_check`; registrado como singleton `IAnnotationStore`; `docs/plugin-storage.md`.
  - **Verificación:** pruebas de esquema/índices, round-trip, aislamiento, filtros, cambios incrementales, tombstones, lote atómico, backup y persistencia.
- [x] **E4-T5 — Validación, seguridad y pruebas del plugin.**
  - Límites de tamaño de notas/texto seleccionado, validación de DTOs, control de errores y códigos HTTP coherentes.
  - Tests unitarios y de integración; aislamiento estricto entre usuarios.
  - Implementación (repo externo): `Validation/AnnotationValidator.cs` (UUID/GUID, `format` máx. 32, `page` 0..1.000.000, CFI máx. 512 sin controles, `note`/`selectedText` máx. 10.000 sin controles salvo `\n`/`\r`/`\t`, `rects` en grupos de 4 finitos 0..1 máx. 4000 valores, `Sync` máx. 500 cambios), `Models/ApiErrorResponse.cs` y errores estructurados 400 (`validation_error`)/404 (`not_found`), normalización de UUIDs.
  - **Verificación:** `AnnotationValidatorTests` (8), `AnnotationsIntegrationTests` (4 con SQLite real, dos usuarios, reapertura, acceso por `itemId`, `userId` ignorado, límite de lote); suite del plugin 38/38; commit `d5612c1`.

### 4.2 Cliente Flutter

- [x] **E4-T6 — `AnnotationApi`.**
  - Cliente Dio/Tentacle con cabecera `Authorization` y token de sesión de Jellyfin.
  - DTOs y mapeo entre `BookAnnotation` local y el contrato del plugin.
  - Detección de plugin ausente/no disponible.
  - Implementación: `lib/services/annotation_api.dart` (Dio contra `/Jellybris/Annotations`, `AnnotationApiSession` desde `SharedPreferences`, cabecera `Authorization: MediaBrowser ... Token="..."`, `list/upsert/update/delete/sync/isPluginAvailable`, `AnnotationApiException` y `AnnotationApiErrorKind`), `lib/models/annotation_dto.dart` (`AnnotationDto.fromJson/fromLocal/toLocal/toRequestJson` sin `userId`, `AnnotationSyncResult`, `kind` lowercase, fechas UTC, tombstones, `serverRevision`/`lastSyncedAt`) y `docs/plugin-client.md`. Plugin ausente = `404` sin `code=not_found`, `405` o `501`; `404` con `code=not_found` = anotación no encontrada.
  - **Verificación:** `test/annotation_api_test.dart` (9 pruebas con adaptador Dio falso); commit `f2d53f5`.
- [x] **E4-T7 — Repositorio local-first y cola de sincronización.**
  - Leer siempre desde local; encolar altas/ediciones/borrados para subir.
  - Campos de estado: `dirty`, `lastSyncedAt`, `serverRevision`, `deletedAt`.
  - Implementación: `BookAnnotationRepository` ampliado (`pendingChanges/pendingUpserts/pendingTombstones` con filtro opcional `itemId`, `applyRemote` conservando `isarId` y limpiando `dirty`/`conflict` con `lastSyncedAt`/`serverRevision`/tombstones), `lib/services/annotation_sync_queue.dart` (`AnnotationSyncQueue`: `enqueueUpsert`, `enqueueDelete`, `pending`, `snapshot`, `pendingCount`, `markSynced`, `applyServerVersion`, `getById`) y `docs/plugin-sync.md`.
  - **Verificación:** `test/annotation_sync_queue_test.dart` (4 pruebas con Isar real); commit `ac6feb7`.
- [x] **E4-T8 — Motor de sincronización.**
  - Descargar al abrir el libro y al iniciar sesión.
  - Subir cambios al crear/editar/borrar (o en lote).
  - Reintentos con *backoff* y disparo al recuperar conectividad.
  - Fusión por `updatedAt` + `Revision`; resolución de conflictos y copia de conflicto si dos dispositivos editan la misma nota.
  - Borrados con *tombstones* para que no resuciten.
  - Implementación: `lib/services/annotation_sync_engine.dart` (`AnnotationSyncEngine.sync` pull-first/push-second, cursores por servidor+usuario+libro/global en `SharedPreferencesAnnotationSyncCursorStore`/`InMemoryAnnotationSyncCursorStore`, fusión por revisión/contenido/`updatedAt`, copia de conflicto con UUID nuevo, tombstones, `AnnotationSyncSummary`/`AnnotationSyncConflict`) y `lib/services/annotation_sync_service.dart` (`syncOnLogin`, `syncOnBookOpened`, `syncWithRetry` con backoff exponencial 3 intentos/1s×2^i solo para `networkError`/`serverError`, `startConnectivityRecovery` offline→online y helpers `connectivity_plus`); `docs/plugin-sync.md`.
  - **Verificación:** `test/annotation_sync_engine_test.dart` (6 pruebas con API falsa en memoria + Isar real) y `test/annotation_sync_service_test.dart` (6 pruebas); commit `ac6feb7`.
- [x] **E4-T9 — Modo degradado.**
  - Si el plugin no está instalado, la app sigue funcionando en local y muestra un aviso claro de “sincronización no disponible”, sin bloquear la lectura ni las anotaciones.
  - Implementación: `AnnotationSyncController` mapea `pluginUnavailable`/`error` a mensajes claros sin lanzar excepciones a login/lectores y conserva cambios locales/pendientes; `lib/widgets/annotation_sync_banner.dart` (`AnnotationSyncBanner` con «Sincronización no disponible»/«No se pudo sincronizar», explicación y botón de reintento; `maybeShowAnnotationSyncSnackBar` con acción «Reintentar» al abrir libro); `docs/plugin-sync-ui.md`.
  - **Verificación:** pruebas de controlador/panel/snackbar; commit `58e3853`.

### 4.3 Integración y publicación

- [x] **E4-T10 — Conectar la UI de notas con el repositorio y los estados de sincronización.**
  - Indicadores de estado, reintento manual y mensajes de error claros.
  - Implementación: `lib/services/annotation_sync_controller.dart` (`AnnotationSyncUiState` con fase/pendientes/última sincronización/error, hooks `onLogin`, `onBookOpened`, `retry`, `onLocalChange` con debounce y recuperación de conectividad); `lib/screens/loginScreen.dart` dispara `onLogin`; los cuatro lectores (EPUB moderno, PDF, CBZ/CBR y EPUB clásico/Linux) escuchan `syncGeneration` y recargan anotaciones locales, disparan `onBookOpened` y `onLocalChange` tras crear/editar/borrar y muestran snackbar degradado; `AnnotationsPanel` y hoja inferior integran `AnnotationSyncBanner` con estado/errores/reintento manual manteniendo estados por anotación y acciones; `docs/plugin-sync-ui.md`.
  - **Verificación:** `test/annotation_sync_controller_test.dart` (6 pruebas), `test/annotations_panel_test.dart` (+3 pruebas); commit `58e3853`.
- [x] **E4-T11 — Empaquetar y documentar el plugin.**
  - Generar DLL/ZIP instalable, documentar instalación en Jellyfin y publicar manifiesto de repositorio si se decide.
  - Implementación (repo externo): `scripts/package_plugin.ps1` (tests/build Release, ZIP con DLL, `.deps.json`, `.xml`, `plugin.xml`, `meta.json`, SQLite/SQLitePCLRaw, `runtimes/` y `LICENSE` sin `.pdb` ni ensamblados del servidor; `.sha256`; actualización de `manifest.json` con URL del release/MD5/timestamp), `manifest.json` publicado en `https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json`, `docs/plugin-installation.md` y release de GitHub `v0.1.0.0` con `Jellyfin.Plugin.Jellybris-0.1.0.0.zip` + `.sha256`.
  - **Verificación:** script ejecutado con 38/38 tests y build Release OK; ZIP ~17 MB con contenido/checksums correctos; release publicada; commit `6307823` en `origin/main` del repo del plugin.
- [ ] **E4-T12 — Validación extremo a extremo.**
  - Probar contra Jellyfin 12.4 real y contenedor Docker (con Jellyfin 12.x).
  - Verificar dos dispositivos con el mismo usuario y el aislamiento entre usuarios distintos.
  - Verificar cambios offline que se sincronizan al reconectar.

### Criterio de cierre de Etapa 4

- Una anotación creada en Windows aparece en Android y Linux (y macOS/iOS cuando estén) con el mismo usuario.
- Los cambios offline se sincronizan al reconectar.
- Un usuario no puede ver ni modificar anotaciones de otro.
- La app funciona en modo local si el plugin no está instalado.
- Plugin empaquetado, documentado y probado contra Jellyfin 12.x (referencia 12.4.0).

---

## 8. Etapa 5 — Linux: desarrollo y compilación

**Objetivo:** Jellybris funcional y empaquetado en Linux, reutilizando la lógica Dart común y los motores elegidos (Epub.js/WebView, pdfrx, Isar, plugin propio).
**Estado:** 🟡 Parcial (~95 %). E5-T1..E5-T8 completadas; pendiente validación extremo a extremo (E5-T9).

**Prerrequisitos:** Etapa 1 cerrada (base y CI). Puede avanzar en paralelo a las Etapas 2–4 en la parte de plataforma, pero para cerrar necesita los lectores, anotaciones y sincronización funcionando en Linux.

### Tareas

- [x] **E5-T1 — Verificar entorno Linux y estrategia de compilación.**
  - Estrategia elegida: **Docker Ubuntu 24.04 + Flutter 3.50.3** (`docker/linux-dev.Dockerfile`, imagen `jellybris-linux-dev:3.50.3`); Docker Desktop 29.7.2 operativo. El runner `ubuntu-latest` se añadirá en E5-T8.
  - Imagen con Flutter 3.50.3 Linux y dependencias: `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`, `libsecret-1-dev`, `libwebkit2gtk-4.1-dev`, `libgstreamer1.0-dev`, `libgstreamer-plugins-base1.0-dev`, `libasound2-dev`, `libjsoncpp-dev`, `g++`, `file`, `git`, `curl`, `unzip`, `xz-utils`, `zip`.
  - `flutter config --enable-linux-desktop` aplicado en la imagen.
  - `docker run --rm jellybris-linux-dev:3.50.3 flutter doctor -v`: Flutter ✓, Linux toolchain ✓ (clang 18.1.3, cmake 3.28.3, ninja 1.11.1, pkg-config 1.8.1), Connected device (Linux) ✓, Network ✓. Android/Chrome no están en el contenedor por diseño (es una imagen solo-Linux).
  - La compilación del proyecto en Linux (`flutter build linux --release`) queda para E5-T2+.
- [x] **E5-T2 — Revisar y ajustar la carpeta `linux/` y primer build.**
  - `linux/CMakeLists.txt`: `project(jellybris)`, `BINARY_NAME "jellybris"`, `APPLICATION_ID "com.amaru221.jellybris"`.
  - `linux/my_application.cc`: títulos «Jellybris», tamaño inicial 1320×860, mínimo 960×640 e icono cargado desde `data/flutter_assets/assets/images/logo_512.png`.
  - `lib/main.dart`: en Linux centra la ventana con `windowManager.center()` (implementación nativa de `window_manager`), sin usar la FFI de `user32.dll` (exclusiva de Windows).
  - Añadidos `linux/packaging/com.amaru221.jellybris.desktop` y `linux/packaging/jellybris.png` para el empaquetado de E5-T7.
  - Imagen Docker actualizada con `libcurl4-openssl-dev` (necesaria para `sentry-native`) y `openjdk-21-jdk-headless` + `JAVA_HOME` (necesaria para el plugin FFI `jni`).
  - **Primer build Linux correcto dentro del contenedor:** `✓ Built build/linux/x64/release/bundle/jellybris` (Ubuntu 24.04, Flutter 3.50.3). La pantalla completa `F11` sigue gestionándose vía `window_manager` en `homeScreen.dart`/lectores.
  - Nota para E5-T3: el plugin `sentry_flutter` exige `libcurl` en Linux y `jni` exige un JDK; ya están en la imagen. Queda validar en ejecución cada plugin (WebView, keyring, audio, etc.).
- [x] **E5-T3 — Matriz de plugins en Linux.**
  - Matriz completa documentada en `docs/linux-plugin-matrix.md` (soporte, dependencias del sistema, verificación y notas de cada plugin).
  - Verificados en compilación Linux: `audioplayers_linux`, `connectivity_plus`, `file_selector_linux`, `flutter_secure_storage_linux`, Isar (`libisar.so` + test), `pdfx`, `path_provider_linux`, `shared_preferences_linux`, `url_launcher_linux`, `window_manager`, `sentry_flutter`, `device_info_plus`, `image_picker` y `jni` (JDK 21 añadido a la imagen).
  - `pdfrx` 3.7.0 declara soporte Linux (se integrará en E2-T3).
  - **D-07 tomada (Linux):** se empaqueta 7-Zip 26.06 x64 como `linux/tools/7zz` (+ licencia), instalado en `data/tools/7zz`; `ArchiveExtractor` lo usa antes que el `PATH`. Motivo: el `7zip` 23.01 de Ubuntu 24.04 no extrae RAR5 de WinRAR 7.x. La parte macOS se decidirá en E3-T5.
  - **D-10 tomada:** `flutter_inappwebview` 6.1.5 no soporta Linux y `flutter_inappwebview_linux` (WPE WebKit, beta) no es viable en Ubuntu 24.04; se mantiene `jellybook_epub_view` como lector EPUB temporal en Linux y `webview_cef` queda como candidato futuro para paridad Epub.js.
  - **D-06 aplicada:** `unrar_file` y `flutter_background_service` siguen encapsulados y fuera de la build Linux.
  - **Verificación Linux:** `flutter test` 13/13 en el contenedor (incluye Isar con `libisar.so`, extracción RAR con `7zz` y renderizado EPUB) y `flutter build linux --release` OK; runtime de audio/keyring/ventana se validará en E5-T9.
- [x] **E5-T4 — Servicios de plataforma Linux.**
  - Rutas XDG: datos/ajustes en `~/.local/share`/`~/.config` (según `path_provider_linux`) y biblioteca por defecto en `Documents/Jellybris` o ruta XDG equivalente; documentar rutas.
  - Extracción RAR/CBR según D-07 (7-Zip/`unrar` del sistema, empaquetado o alternativa); documentar dependencias del paquete.
  - Almacén de credenciales vía keyring/libsecret; diálogo de carpetas nativo; salida de audio.
  - Implementación:
    - `lib/utils/xdg_paths.dart`: helpers puros para `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, `XDG_DOCUMENTS_DIR` y `~/.config/user-dirs.dirs` (expansión de `$HOME`, comillas, rechazo de rutas relativas), con 7 pruebas en `test/xdg_paths_test.dart`.
    - `lib/utils/app_paths.dart`: en Linux, `getAppDataDirectory()` usa `path_provider_linux` (`$XDG_DATA_HOME/<application-id>`) con *fallback* XDG explícito a `~/.local/share/com.amaru221.jellybris`; `getDefaultLibraryDirectory()` usa el directorio XDG de Documentos con *fallback* a `user-dirs.dirs`, `XDG_DOCUMENTS_DIR` o `~/Documents` y añade `Jellybris`.
    - `docs/linux-platform.md`: documentación completa de rutas XDG, 7-Zip `7zz` empaquetado (D-07), keyring/libsecret (`flutter_secure_storage_linux` con *fallback* si no hay Secret Service), diálogo nativo GTK (`file_selector_linux`), audio GStreamer (`audioplayers_linux`) y paquetes del sistema recomendados (Ubuntu 24.04).
    - `docs/linux-plugin-matrix.md` actualizado (pdfx retirado, pdfrx integrado, jellybook_epub_view vendorizado).
  - **Verificación:** `flutter test` 82/82 en Windows y Linux (incluye 7 pruebas XDG); `flutter analyze lib` sin errores; `flutter build linux --release` OK en Docker `jellybris-linux-dev:3.50.3`; `flutter build windows --release` y `flutter build apk --debug` OK. Runtime gráfico real (diálogo GTK, keyring, audio) pendiente de E5-T9.
- [x] **E5-T5 — Lectores y anotaciones en Linux.**
  - EPUB: en la primera versión Linux se mantiene `jellybook_epub_view` (D-10); las anotaciones se integrarán en ese lector o se pospondrá la paridad Epub.js hasta evaluar `webview_cef`.
  - PDF: `pdfrx` con zoom, selección, resaltados, notas y búsqueda.
  - CBZ/CBR y audiolibros con las mismas funciones que en Windows.
  - `BookAnnotation` en Isar y sincronización con el plugin de la Etapa 4.
  - Implementación:
    - **EPUB clásico/Linux** (`legacyEpubReader.dart`): integración con `BookAnnotationRepository`; botón de **marcador** por CFI actual, **nota** por CFI/capítulo, **barra flotante de selección** (`SelectionArea` sobre `EpubView`, texto sin WORD JOINER) con 4 colores, «Nota» y cancelar, y **panel lateral de anotaciones** con salto al CFI, editar y eliminar; las anotaciones se guardan con `format='epub'`, `cfiStart`, `selectedText`, `note`, `color`. En `third_party/jellybook_epub_view` se mantienen las correcciones de rayas, imágenes y títulos.
    - **PDF** (`pdfReader.dart`): el mismo lector `pdfrx` con zoom, paneo, búsqueda, selección, barra flotante, resaltados/notas, marcadores y panel de anotaciones — multiplataforma, también en Linux.
    - **CBZ/CBR** (`cbrCbzReader.dart`): visor propio con marcadores, notas, zonas, edición y panel — multiplataforma, también en Linux.
    - **Audiolibros/audio**: `audioplayers_linux` + GStreamer documentado en `docs/linux-platform.md` (runtime real en E5-T9).
    - **Persistencia/sync**: `BookAnnotation` en Isar vía `BookAnnotationRepository`, offline-first y preparado para la cola de sync; la sincronización efectiva con el plugin llegará con la Etapa 4 (E4-T7/E4-T8).
    - **Limitación conocida:** los subrayados del EPUB clásico/Linux se guardan y gestionan en el panel lateral, pero no se pintan inline sobre el texto en `flutter_html`; la paridad visual completa de Epub.js en Linux queda supeditada a evaluar `webview_cef` (D-10).
  - **Verificación:** `flutter test` 87/87 en Windows y Linux; `flutter analyze lib` sin errores; `flutter build linux --release` OK en Docker; `flutter build windows --release` y `flutter build apk --debug` OK. Prueba de runtime gráfico Linux pendiente de E5-T9.
- [x] **E5-T6 — UI/UX Linux.**
  - Barra lateral, atajos de teclado, menús contextuales, panel de notas y diálogos adaptados.
  - Pruebas de los mismos breakpoints (360, 768, 1280, 1920) y revisión de fuentes/escalado.
  - Implementación:
    - Panel de notas compartido (`AnnotationsPanel`) integrado también en el lector EPUB clásico de Linux (`legacyEpubReader.dart`): panel lateral en escritorio y hoja inferior en ventanas estrechas, filtros por tipo/color, estados de sincronización, salto por CFI, editar y eliminar.
    - Atajos de teclado en el lector EPUB clásico/Linux: `F11` pantalla completa, `B` marcador, `N` nota, `[`/`]` anotación anterior/siguiente, `Escape` cierra panel/selección y `?`/`F1` abre la ayuda visual compartida (`showKeyboardShortcutsDialog`).
    - Menú contextual «Más opciones» en la barra de selección del lector EPUB clásico (copiar texto, añadir nota, cancelar selección) además de los 4 colores y «Nota»; los lectores PDF/CBZ/CBR/EPUB moderno ya compartían los menús de E3-T1 y siguen usando el panel adaptativo.
    - La barra lateral de escritorio / navegación inferior de `homeScreen.dart` y los diálogos de anotación/atajos ya eran adaptativos y se mantienen; tipografía y escalado revisados en la suite responsive (incluye 360 px con `TextScaler` 1.3).
    - `test/annotations_panel_test.dart`: pruebas a 360, 768, 1280 y 1920 px sin overflow y revisión de escalado de texto.
  - **Verificación:** `flutter test` 97/97 en Linux (Docker) y Windows; `flutter analyze lib` sin errores; `flutter build linux --release` OK en Docker `jellybris-linux-dev:3.50.3`; builds Windows release y Android debug OK. Runtime gráfico Linux pendiente de E5-T9.
- [x] **E5-T7 — Compilación Release y empaquetado Linux.**
  - `flutter build linux --release` en entorno limpio.
  - Resolver **D-09** (formato de distribución).
  - Generar paquete(s): `tar.gz` portable y/o `.deb`/AppImage, con `.desktop`, iconos, dependencias declaradas y scripts de instalación/desinstalación.
  - Publicar checksum SHA-256 del artefacto Linux.
  - Implementación:
    - **D-09 tomada (opción D):** distribución Linux en dos formatos complementarios: `tar.gz` portable + `.deb` (Ubuntu/Debian, referencia Ubuntu 24.04). Motivo: el `tar.gz` mantiene el actualizador in-app y funciona en cualquier distro x64; el `.deb` aporta integración de escritorio, iconos, documentación y dependencias declaradas. AppImage queda como formato futuro opcional.
    - `scripts/package_linux.sh`: compila (o reutiliza con `--skip-build`) el bundle release y genera en `dist/` (ignorado por Git):
      - `Jellybris-Linux-x64.tar.gz`: carpeta `Jellybris-Linux-x64/` con `jellybris`, `lib/`, `data/` (incluido `data/tools/7zz` ejecutable), `jellybris.desktop`, `jellybris.png`, `README.md`, `LICENSE`, `LICENSE.md`, `THIRD_PARTY_NOTICES.md`, `linux-platform.md`, `linux-packaging.md`, `VERSION`, `install.sh` y `uninstall.sh`.
      - `jellybris_<versión>_amd64.deb` (versión leída de `pubspec.yaml`, actualmente `jellybris_2.2.0+3_amd64.deb`): app en `/opt/jellybris`, enlace `/usr/bin/jellybris`, `.desktop` en `/usr/share/applications`, iconos 192/512 en `/usr/share/icons/hicolor/.../apps/jellybris.png`, docs en `/usr/share/doc/jellybris`, `DEBIAN/control` con `Depends` (`libc6`, `libgcc-s1`, `libstdc++6`, `libgtk-3-0`/`libgtk-3-0t64`, `libsecret-1-0`, `liblzma5`, `libjsoncpp25`/`libjsoncpp24`, `libcurl4t64`/`libcurl4`) y `Recommends` (GStreamer + ALSA), y `postinst`/`postrm` para permisos y cachés de escritorio/iconos. Construido con `dpkg-deb --root-owner-group`.
      - Checksums SHA-256 `<asset>.sha256` para ambos artefactos.
    - `scripts/Install-Jellybris.sh` (copiado como `install.sh`): instalación por usuario en `~/.local/opt/jellybris` (override `JELLYBRIS_PREFIX`), enlace en `~/.local/bin/jellybris` (override `JELLYBRIS_BIN_DIR`), `.desktop` con `Exec` absoluto en `${XDG_DATA_HOME:-~/.local/share}/applications`, iconos en `hicolor` y actualización de cachés si están disponibles; sin permisos de administrador.
    - `scripts/Uninstall-Jellybris.sh` (copiado como `uninstall.sh`): elimina lanzador, `.desktop`, iconos y carpeta instalada conservando biblioteca/datos; `--purge` borra también la BD/caché local.
    - `docs/linux-packaging.md`: documentación de D-09, contenido de ambos paquetes, compilación limpia en Docker, instalación/desinstalación portable y `.deb`, dependencias y verificación de checksums; `docs/linux-platform.md` actualizado con la referencia.
  - **Verificación:** build Linux release limpio en Docker (`jellybris-linux-dev:3.50.3`, copia limpia del repo, `flutter pub get` + `flutter test` 111/111 + `flutter build linux --release` + `bash scripts/package_linux.sh --skip-build`) OK; artefactos generados en `dist/`: `Jellybris-Linux-x64.tar.gz` (~20 MB) y `jellybris_2.2.0+3_amd64.deb` (~16 MB) con sus `.sha256`; `sha256sum -c` OK; `dpkg-deb -I/-c` y permisos correctos; instalación del `.deb` en contenedor limpio (`dpkg -i`, `/opt/jellybris/jellybris`, `7zz` ejecutable, enlace `/usr/bin/jellybris`, `.desktop` e iconos) OK; `install.sh` y `uninstall.sh` probados con `HOME` temporal (incluido `Exec` absoluto) OK. Builds Windows release y Android debug OK.
- [x] **E5-T8 — CI Linux.**
  - Job `ubuntu-latest` en CI con dependencias anteriores: `flutter test`, `flutter analyze lib` y `flutter build linux --release`.
  - Publicar el artefacto o al menos verificar que compila en cada push/PR.
  - Si es viable, smoke test con `xvfb-run`.
  - Implementación:
    - `.github/workflows/ci.yml` añade el job `linux` en `ubuntu-latest` con Flutter 3.50.3 y dependencias de compilación/runtime Linux (`clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`, `libsecret-1-dev`, `libwebkit2gtk-4.1-dev`, GStreamer dev, `libasound2-dev`, `libjsoncpp-dev`, `libcurl4-openssl-dev`, `xvfb`).
    - Pasos: `chmod +x linux/tools/7zz scripts/*.sh`, `flutter pub get`, `flutter analyze lib --no-fatal-infos --no-fatal-warnings`, `flutter test`, `flutter build linux --release`, `bash scripts/package_linux.sh --skip-build` (genera `Jellybris-Linux-x64.tar.gz` y `jellybris_2.2.0+3_amd64.deb` + `.sha256`), smoke test `xvfb-run -a timeout 10s ./build/linux/x64/release/bundle/jellybris` (éxito si permanece vivo hasta el timeout: código 124) y subida del artifact `Jellybris-Linux-x64` con `actions/upload-artifact@v4` (`if-no-files-found: error`).
  - **Verificación local:** simulación completa del job Linux en Docker `jellybris-linux-dev:3.50.3` con `xvfb`: `flutter analyze` OK, `flutter test` 124/124, `flutter build linux --release` OK, empaquetado `.tar.gz`+`.deb` con checksums OK, smoke Xvfb con código 124 (proceso vivo 10 s) OK. Avisos de entorno headless (EGL/DRI3 sin GPU, D-Bus ausente, `cnativeapi`/keyring) no impiden el arranque.
- [ ] **E5-T9 — Validación extremo a extremo en Linux.**
  - Login contra Jellyfin 12.x real, biblioteca, descarga, EPUB/PDF/CBZ/CBR/audio, anotaciones y sincronización con el plugin.
  - Verificar que no hay regresiones en Windows/Android.
  - Actualizar README con instalación Linux y estado de soporte.

### Criterio de cierre de Etapa 5

- `flutter build linux --release` funciona en Ubuntu LTS limpio (WSL/CI) y el paquete arranca.
- Paquete Linux instalable/portable generado y documentado (según D-09), con icono y `.desktop`.
- Lectura, descarga, anotaciones y sincronización funcionan en Linux.
- CI de Linux en verde y sin regresiones en Windows/Android.
- Dependencias, licencias y documentación actualizadas.

---

## 9. Etapa 6 — Progreso de lectura, blobs de cliente y estadísticas

**Objetivo:** ampliar el plugin propio y la app con sincronización de progreso de lectura multiformato, datos opacos de cliente y seguimiento/estadísticas de lectura, manteniendo el modelo local-first/offline-first, el aislamiento por usuario y la validación de acceso al `itemId`.

**Estado:** 🟡 Parcial (~95 %). E6-T1..E6-T6 completadas; E6-T7 parcial (empaquetado, documentación y releases hechos; validación E2E real con Jellyfin 12.4 pendiente).

**Prerrequisitos:** Etapas 1–5 completadas, incluidas las validaciones E2E **E4-T12** y **E5-T9**. Reutiliza la base del plugin Jellyfin 12.x (.NET 10, SQLite, migraciones, `AnnotationsController`/validadores, empaquetado y `manifest.json`) y el cliente Flutter (`AnnotationApi`/DTOs, cola local-first, `AnnotationSyncController`, `connectivity_plus`).

**Fuera de alcance de esta etapa:** Library Browsing, Book Downloads, Cover Extraction, Page Streaming y Adaptive Page Cache no se reimplementan en el plugin; se siguen usando las APIs de Jellyfin Core y la lectura local de JellyBris. Quedan en backlog solo si se decide una estrategia de lectura remota sin descarga.

### Tareas

- [x] **E6-T1 — Reading Progress Sync (3 niveles + conflicto 409).**
  - Modelo de progreso por usuario/libro:
    - **Tier 1 (universal):** `percentage`, `position` (token opaco CFI/offset), `isFinished`.
    - **Tier 2 (página):** `currentPage`, `totalPages`.
    - **Tier 3 (capítulo, EPUB/FB2):** `chapterIndex`, `chapterTitle`, `pageInChapter`, `totalPagesInChapter`.
    - Metadatos: `updatedAt`, `lastReadAt`, `revision` y dispositivo si aplica.
  - Endpoint REST autenticado para leer y actualizar el progreso de un libro (por ejemplo `GET/PUT /Jellybris/Progress/{itemId}`), con `UserId` desde la identidad autenticada y validación de acceso al `itemId`.
  - Sincronización offline: si el cliente envía un `lastReadAt` obsoleto, el servidor responde **`409 Conflict`** con el estado actual del servidor para que el cliente pueda fusionar sin perder progreso.
  - Persistencia SQLite con nueva migración versionada e índices por `(UserId, ItemId)` y `UpdatedAt`.
- [x] **E6-T2 — Batch Progress Sync (`PUT /progress/batch`).**
  - Actualización masiva de hasta **100 libros** en una sola petición para clientes offline-first que reconectan.
  - Reutiliza validación, control de acceso y detección de conflictos de E6-T1; los conflictos se reportan por elemento sin perder los cambios válidos.
  - Validación del límite de 100 entradas y de que no haya `itemId` duplicados o inválidos.
- [x] **E6-T3 — Client Data Blobs.**
  - Blob JSON opaco por usuario y libro para datos sin esquema fijo: ajustes del lector, marcas propias, citas, etc.
  - Almacenamiento literal y sin inspección semántica por parte del servidor, con validación de JSON, límite de tamaño documentado y prohibición de guardar secretos.
  - Endpoints por libro y variante batch para reconciliación offline, con el mismo control de acceso al `itemId` y detección de conflictos por `updatedAt` que el progreso.
- [x] **E6-T4 — Reading Sessions.**
  - Ciclo de vida `start` / `heartbeat` / `end` para sesiones de lectura activas.
  - Tarea programada de Jellyfin que cierra automáticamente sesiones inactivas; timeout configurable en la configuración del plugin, por defecto **30 minutos**.
  - Persistencia de sesiones por usuario/libro y validación de acceso al libro.
- [x] **E6-T5 — Reading Statistics.**
  - Estadísticas por usuario: tiempo total de lectura, número de sesiones, libros terminados, medias diarias, racha actual y racha más larga, desglose de los últimos 30 días y tiempo por libro.
  - Cálculo coherente a partir de sesiones y progreso, con endpoint autenticado de solo lectura y tests de agregación.
- [x] **E6-T6 — Integración offline-first en JellyBris (Flutter).**
  - Cliente/DTOs para progreso, batch, blobs, sesiones y estadísticas; persistencia local en Isar y cola de cambios pendientes.
  - Sincronización al iniciar sesión, al abrir el libro, al cambiar el progreso y al recuperar conectividad; manejo del `409 Conflict` con fusión y sin pérdida de datos.
  - Sesiones de lectura desde los lectores (heartbeat/end) y UI para mostrar progreso sincronizado y estadísticas; mantener el modo degradado si el plugin no está disponible.
- [~] **E6-T7 — Empaquetado, documentación y validación E2E.**
  - Hecho: migraciones SQLite v1-v4 y tests unitarios/de integración del plugin (132/132), tests Flutter (227/227 Windows+Linux), actualización de `plugin.xml`/`meta.json`/`manifest.json` y release `v0.2.0.0` del plugin; release `v2.4.0` (`2.4.0+6`) de la app con builds Windows/Android/Linux; README actualizado con funcionalidades e instalación Windows/Android/Linux y plugin; tests de integración con SQLite real simulando dos dispositivos, aislamiento entre usuarios y conflictos offline.
  - Pendiente: validación con Jellyfin 12.4 real/Docker (la etiqueta `jellyfin/jellyfin:12.4.0` no está disponible en el registro Docker; queda junto a E4-T12/E5-T9).

### Criterio de cierre de Etapa 6

- El progreso de lectura de un libro se sincroniza entre dispositivos con el mismo usuario en los tres niveles disponibles según el formato, resolviendo `409 Conflict` sin perder datos.
- Un lote de hasta 100 libros actualiza progreso offline al reconectar y reporta conflictos por elemento.
- Los blobs JSON por usuario/libro están aislados, validados, limitados en tamaño y sincronizados con detección de conflictos `updatedAt` (individual y batch).
- Las sesiones de lectura tienen `start`/`heartbeat`/`end` y las inactivas se cierran automáticamente con timeout configurable (30 min por defecto).
- Las estadísticas por usuario y el tiempo por libro son correctas y están cubiertas por tests.
- Tests del plugin y Flutter en verde, builds Windows/Android/Linux correctos y documentación/release actualizadas.

---

## 10. Etapa 7 — Madurez de sincronización, anotaciones y administración del plugin

**Objetivo:** cerrar la experiencia de sincronización de anotaciones con resolución de conflictos, búsqueda global, portabilidad/backup, diagnóstico claro, ajustes de lector sincronizados y administración del plugin en Jellyfin.

**Estado:** ✅ Completada (100 %). E7-T1..E7-T7 completadas.

**Prerrequisitos:** Etapas 1–6 completadas (E4-T12/E5-T9/E6-T7 incluidos). Reutiliza `BookAnnotationRepository`, copias de conflicto, `AnnotationSyncController`, `ClientDataBlobLocal`/E6-T3, SQLite del plugin y su sistema de migraciones/empaquetado.

### Tareas

- [x] **E7-T1 — Centro de conflictos de anotaciones.**
  - Pantalla dedicada (accesible desde panel de notas/ajustes) que liste anotaciones con `conflict` o copias de conflicto pendientes.
  - Comparación lado a lado de versión local vs remota con contexto del libro, tipo, fecha y estado de sincronización.
  - Acciones: conservar local, conservar remota, conservar ambas como anotaciones independientes, marcar resuelto y reintentar subida; nunca perder contenido.
  - Indicador del número de conflictos pendientes y tests de widget/resolución.
- [x] **E7-T2 — Búsqueda global de anotaciones y notas.**
  - Nueva vista global de todos los subrayados, notas y marcadores del usuario, independiente del libro abierto.
  - Búsqueda por `note`, `selectedText` y título del libro; filtros por tipo, color, formato, fecha y estado de sincronización; orden configurable.
  - Salto directo al libro/página/CFI, contador de resultados, carga eficiente/paginación y funcionamiento completamente offline con Isar; tests responsive.
- [x] **E7-T3 — Exportar/importar anotaciones y backup de usuario.**
  - Exportación de anotaciones seleccionadas o de toda la biblioteca en JSON versionado + Markdown/CSV legibles.
  - Importación con vista previa, estrategia de merge (añadir/actualizar) y manejo explícito de conflictos.
  - Backup/restore de biblioteca local y metadatos, opción de ZIP con portadas/notas y validación de integridad; tests de round-trip.
- [x] **E7-T4 — Diagnóstico avanzado de sincronización.**
  - Pantalla/sección de salud de sincronización: última sincronización correcta, cambios pendientes por libro, conflictos, errores recientes con detalle y estado del plugin/sesión.
  - Botones “Sincronizar ahora” y reintento por elemento; causas claras y accionables (sesión caducada, plugin ausente/desactualizado, sin red, conflicto, error de servidor).
  - Tests de mapeo de errores y estados; integración con `AnnotationSyncController` y `ReadingSyncController`.
- [x] **E7-T5 — Sincronizar ajustes del lector mediante Client Data Blobs.**
  - Guardar/leer preferencias globales y por libro en los blobs de E6-T3: fuente y tamaño, colores de lectura, vista de una/doble página, dirección de lectura, velocidad de audio y preferencias equivalentes de los lectores.
  - Resolución de conflictos por `updatedAt`, migración desde `SharedPreferences` locales y modo degradado si el plugin falta.
  - Tests de sincronización, conflicto y fallback; verificar que abrir un libro en otro dispositivo conserva los ajustes.
- [x] **E7-T6 — Panel de administración y diagnóstico del plugin en Jellyfin.**
  - Página de configuración del plugin en el dashboard de Jellyfin (solo administradores): estado/versión/ABI, activación de módulos, límites y timeout de sesiones.
  - Backup/restore de la base de datos del plugin, espacio usado, versión de esquema y estado de integridad.
  - Diagnóstico de compatibilidad/estado del plugin útil ante `NotSupported`/errores de carga; documentación y tests.
- [x] **E7-T7 — Integración, pruebas, documentación y release de Etapa 7.**
  - Tests unitarios/widget/integración de todas las tareas, `flutter analyze`/`flutter test` y tests del plugin en verde.
  - Actualizar docs de usuario/plugin, versiones/release y comprobar builds Windows, Android y Linux sin regresiones.

### Criterio de cierre de Etapa 7

- Los conflictos de anotaciones se resuelven desde la UI sin pérdida de datos y se puede reintentar la sincronización.
- La búsqueda global encuentra anotaciones por texto/filtros y salta al libro/página/CFI correctamente.
- Exportar/importar y backup/restore funcionan con round-trip verificado y manejo explícito de conflictos.
- El diagnóstico de sincronización muestra estado, pendientes, errores y causas claras, con reintento manual.
- Los ajustes del lector se sincronizan entre dispositivos mediante blobs con conflicto `updatedAt` y fallback local.
- El panel de administración del plugin permite consultar estado/configuración y gestionar backup/restore de forma segura.
- Tests y builds Windows/Android/Linux en verde; documentación y releases actualizadas.

---

## 11. Etapa 8 — Descargas y lectura aumentada

**Objetivo:** mejorar las descargas para redes inestables/bibliotecas grandes y añadir herramientas de apoyo a la lectura (TTS y diccionario/traducción) integradas en los lectores.

**Estado:** ✅ Completada (100 %) — cerrada el 2026-12-17.

**Prerrequisitos:** Etapas 1–7 completadas.

### Tareas

- [x] **E8-T1 — Descargas reanudables, cola y control real.**
  - Implementado `DownloadManager` (`lib/services/download_manager.dart`) con cola persistente (`<app data>/download_queue.json`), prioridad, límite de concurrencia (2 por defecto), pausa/reanudar/cancelar/reintentar y restauración al arrancar (`main.dart`).
  - Reanudación por `Range`/`If-Range` con temporal `.part`, manejo de `206`/`200`/`416`, validación de integridad (`verifyDownloadedFile`: tamaño, firma ZIP/RAR; SHA-256 en la tarea) y preparación compartida en `lib/services/download_preparer.dart`.
  - Reintentos automáticos con backoff exponencial para red/timeouts/408/429/5xx; errores de permisos/espacio con mensaje claro; conflictos de carpeta resueltos con sufijo; limpieza de temporales.
  - UI: `downloaderScreen.dart` con estados y botones pausar/reanudar/cancelar/reintentar; `downloadsScreen.dart` con sección de cola activa y pausa/reanudación global y por tarea.
  - Tests: `test/download_manager_test.dart` (12 pruebas: descarga+SHA-256, `Range`/`If-Range`, servidor sin Range, pausa/reanudación, cancelación, backoff, reintentos agotados, truncado, prioridad/concurrencia, persistencia, integridad).
- [x] **E8-T2 — Lectura en voz alta / TTS.**
  - Implementado `lib/services/tts_service.dart` (`TtsEngine`, `FlutterTtsEngine`, `UnsupportedTtsEngine`, `TtsController`, `splitTextForTts`) con `flutter_tts` 4.2.5 vendorizado en `third_party/flutter_tts`; preferencias `ttsSpeechRate`/`ttsLanguage`/`ttsVoice`.
  - UI compartida `lib/widgets/tts_panel.dart` (`TtsPanel` y `TtsMiniBar`): selección de capítulo (EPUB vía nuevo `getChapterText` en `reader.js`) o página (PDF vía `PdfPage.loadText()`), texto seleccionado, voz/idioma, velocidad 0,5x–2,0x, play/pausa/anterior/siguiente/detener y estado.
  - Acción «Leer en voz alta» en los menús de selección de EPUB y PDF; botón TTS en barras superiores; degradación clara en Linux/fallo de motor sin afectar al lector.
  - Tests: `test/tts_service_test.dart` (7 pruebas) y `test/tts_panel_test.dart` (3 pruebas de widget).
- [x] **E8-T3 — Diccionario y traducción al seleccionar texto.**
  - Implementado `lib/services/reading_lookup_service.dart` (`ReadingLookupService`, `LookupSettings`, `LookupResult`) con Definir (dictionaryapi.dev), Traducir (MyMemory), Wikipedia (MediaWiki + resumen REST), caché opcional en memoria/`SharedPreferences` (máx. 80), errores offline claros y bloqueo si los servicios externos están desactivados.
  - Acciones «Definir», «Traducir» y «Buscar en Wikipedia» en la hoja de selección EPUB, el menú contextual PDF y el menú del EPUB clásico; diálogo `lib/widgets/lookup_dialog.dart` con idiomas, resultados, reintento, aviso de privacidad y conmutadores de servicios externos/caché.
  - Configuración: tarjeta «Ayudas a la lectura» en `settingsScreen.dart` con interruptores de servicios externos/caché e idiomas por defecto.
  - Tests: `test/reading_lookup_service_test.dart` (13 pruebas), `test/lookup_dialog_test.dart` (6 pruebas) y `test/reading_aids_integration_test.dart` (4 pruebas).
- [x] **E8-T4 — Integración, pruebas, documentación y release de Etapa 8.**
  - `flutter test`: 342/342; `flutter analyze lib` sin errores; builds release Windows (ZIP + Setup EXE), Android (APK firmado) y Linux (Docker: `tar.gz` + `.deb`) correctas.
  - Documentación: `docs/downloads.md`, `docs/reading-aids.md`, README actualizado (funcionalidades, enlaces, versión `2.5.0+12`) y `third_party/README.md` con el parche de `flutter_tts`.
  - Versión `2.5.0+12`; release `v2.5.0` publicada en GitHub con los 10 assets y SHA-256. Los lectores y la sincronización de anotaciones/progreso siguen pasando toda la suite sin regresiones.

### Criterio de cierre de Etapa 8

- Una descarga interrumpida se puede pausar/cancelar y reanudar desde el byte correcto cuando el servidor soporta `Range`; la cola y los reintentos funcionan con backoff.
- TTS reproduce al menos un formato principal en las plataformas soportadas con controles de voz/velocidad y degradación clara donde no esté disponible.
- Diccionario/traducción/Wikipedia funcionan desde la selección de texto con manejo offline y privacidad documentada.
- Tests y builds Windows/Android/Linux en verde; documentación y releases actualizadas.

---

## 12. Etapa 9 — Estudio y perfiles multiusuario

**Objetivo:** añadir herramientas de estudio basadas en anotaciones y soporte real para varias cuentas en el mismo dispositivo con datos locales aislados.

**Estado:** ✅ Completada (100 %) — cerrada el 2026-12-17.

**Prerrequisitos:** Etapas 1–8 completadas.

### Tareas

- [x] **E9-T1 — Modo estudio / flashcards.**
  - Convertir subrayados/notas en mazos de tarjetas con repetición espaciada (algoritmo configurable/documented) y sesiones de repaso.
  - UI de repaso (mostrar pregunta/respuesta, valorar dificultad, saltar), edición de tarjetas y estadísticas de estudio; persistencia local offline y sincronización opcional.
  - Tests de programación de repasos, persistencia y UI; exportación opcional de mazos.
- [x] **E9-T2 — Perfiles multiusuario en el mismo dispositivo.**
  - Cambio rápido de cuenta sin cerrar sesión, con sesión/credenciales separadas y biblioteca, caché, descargas, progreso/anotaciones y ajustes aislados por usuario.
  - Separar datos locales por usuario en Isar (migración/namespace), carpetas de descargas y preferencias; evitar fugas de datos entre perfiles.
  - UI de gestión/selección de perfiles, migración de datos existentes de un solo usuario y tests de aislamiento/seguridad.
- [x] **E9-T3 — Integración, pruebas, documentación y validación E2E de Etapa 9.**
  - Tests completos, builds Windows/Android/Linux, documentación y releases.
  - Validación E2E de estudio y cambio de perfil con aislamiento de datos, incluyendo sincronización con Jellyfin 12.x cuando aplique.

### Criterio de cierre de Etapa 9

- El modo estudio crea mazos desde anotaciones, programa repasos, persiste offline y muestra estadísticas básicas.
- Se puede cambiar de perfil/usuario sin cerrar sesión y cada usuario ve solo su biblioteca, descargas, progreso, anotaciones y ajustes.
- La migración desde el perfil único existente no pierde datos.
- Tests y builds Windows/Android/Linux en verde; documentación y releases actualizadas.

### Descartado como prioridad de reimplementación en el plugin

- **Library Browsing, Book Downloads, Cover Extraction, Page Streaming y Adaptive Page Cache:** no se reimplementan en el plugin; se sigue usando Jellyfin Core para biblioteca/descargas/portadas y la lectura local de JellyBris. Solo se reconsiderarían si se decidiera una estrategia explícita de lectura remota sin descarga.

---

## 12A. Etapa 10 (planificada) — Sistema de logros

**Fecha de diseño:** 2026-12-20.
**Estado:** 🟡 Parcial (~90 %) — implementación cliente completa (E10-T1..E10-T4, E10-T6) y sincronización cliente (E10-T5 parcial); pendiente la whitelist de GUIDs en el plugin externo y builds/release (E10-T7). Ver `docs/achievements.md`.
**Fuentes:** `sistema-logros.txt` y las 13 imágenes de `D:\Personal-D\garcis\Proyects\JellyBookW\logros` (el txt también está en `C:\Users\null221\Downloads\sistema-logros.txt`).

**Objetivo:** sistema de logros por perfil, offline-first, con catálogo tipado, rarezas estáticas de 5 niveles, contador y barra de progreso por logro, logros con fases, desbloqueo retroactivo seguro, sincronización entre dispositivos mediante Client Data Blobs del plugin y pantalla dedicada en la app.

### 12A.1 Decisiones de diseño aprobadas (2026-12-20)

- **Catálogo:** 80 logros base del txt + 4 tarjetas nuevas = **84 tarjetas**. Corrección: el txt dice "80 logros" y el conteo real de sus secciones es 14+12+10+10+8+10+8+8 = **80** (la sección 8 tiene 8 logros, no 10).
- **Rarezas estáticas** según los umbrales del txt, sin depender de cuándo desbloqueó cada usuario (la app es local y no conoce tiempos globales):
  - `common` (Común): inicio, rachas 2–5 días, primeras acciones. Borde fino mate neutro, forma circular.
  - `uncommon` (Poco común): hábitos 7–14 días, géneros nuevos, acciones sencillas. Bisel suave/cinta discreta, forma hexagonal/redondeada.
  - `rare` (Raro): rachas 20–45 días, libros 600+ págs., maratones moderados, secretos. Marco metálico sutil + destello estático, forma octogonal.
  - `epic` (Épico): rachas 60–100 días, maratones, 25–50+ libros, hitos exigentes. Doble marco con gemas/esquinas + halo suave, forma de escudo angular.
  - `legendary` (Legendario): 180–365 días, 100+ libros, 50 000 págs., 1 000 h, 250 libros/completista. Filigrana/laurel + micro-brillo animado solo al abrir el detalle, forma circular con laurel.
- **Contador + barra por logro:** debajo de cada logro se muestra siempre un contador tipo `10 de 50` y una barra de progreso hacia el objetivo de la **fase activa** (o del logro si es de fase única). Al completar todas las fases, el contador queda lleno (`50 de 50`).
- **Logros multiphase:** un logro puede tener N fases (p. ej. 5). Mientras la primera fase está activa (contador/barra sobre la primera), las demás fases aparecen como **bloqueadas** (silueta en gris/baja opacidad + candado/contorno punteado). Al superar una fase, esa fase queda desbloqueada, la siguiente pasa a ser la activa con su propio contador/barra y las posteriores siguen bloqueadas. El logro completo se considera desbloqueado cuando se cumplen todas sus fases; las fases intermedias muestran aviso de "Fase X de Y desbloqueada" y cuentan como medallas de fase, pero **Completista** cuenta tarjetas de logro completadas (fase final).
- **Fases de los logros nuevos:**
  - `notas-creadas` — Notas creadas: fases **1, 5, 10, 25, 50** notas (5 fases; rarezas Común → Poco común → Raro → Épico → Legendario).
  - `diccionario-buscas` — Diccionario: fases **1, 5, 10, 25, 50** búsquedas exitosas (5 fases).
  - `wikipedia-buscas` — Wikipedia: fases **1, 5, 10, 25, 50** búsquedas exitosas (5 fases).
  - `critico-bolsillo` — Crítico de bolsillo (redefinido): fases **1, 5, 10** valoraciones de libros (3 fases; Común → Poco común → Raro).
  - `tts-uso` — Lectura en voz alta (TTS): 1 fase (1 uso de TTS; hook `ttsStarted`). **No** es dictado por voz/speech-to-text: se usa el TTS ya existente (D-16).
- **Textos:** español base; sin requisito de traducción ni de añadir claves ARB en esta etapa (D-15). El catálogo admite textos en cualquier idioma si se añaden después.
- **Iconos faltantes:** si un logro no tiene arte, `icon: ''`; la UI pinta un medallón placeholder con el marco de su rareza y un símbolo genérico (sin romper ni ocultar la tarjeta).
- **Valoración del usuario:** se reutiliza `Entry.rating` (campo "valoración" de `EditScreen`). Se sincroniza/comparte por blob global de valoraciones. Las valoraciones comunitarias importadas de Jellyfin (`communityRating`) **no** cuentan como acción del usuario.
- **Metadatos ampliados desde Jellyfin** (D-13): autor/es, país del autor, géneros, idioma, serie y año; ver 12A.6.
- **Sin estados nuevos** en la ficha (no se añade DNF ni "Por leer" ni campo de reseña): las redefiniciones usan datos existentes (ver 12A.4).
- **Sincronización:** logros y valoraciones por perfil vía Client Data Blobs del plugin (D-14); sin sesión/plugin/red se guarda todo local y queda pendiente.
- **Expositor de logros:** sección visible dentro de la pantalla de Estadísticas de lectura (`ReadingStatisticsScreen`), independiente del plugin/red, con los logros destacados (fijables) y acceso a la pantalla completa de logros (ver 12A.3.1).
- **Celebración al salir de la lectura:** al cerrar un lector, si se completó un logro o fase durante la sesión, aparece una ventanita con efecto estilo Reddit de "logro desbloqueado" (ver 12A.3.2).

### 12A.2 Assets e imágenes

Las 13 imágenes originales son PNG 1024×1024 con fondo gris texturado opaco y están intactas en `D:\Personal-D\garcis\Proyects\JellyBookW\logros`. Se convierten a **WebP con calidad 90** (`method=4`, sin redimensionar) en `assets/badges/` con nombres normalizados: pasan de **23,8 MB a 2,3 MB (−90,4 %)** manteniendo 1024×1024, y se recortan dentro de la forma del medallón (no hace falta recortar transparencia). El arte queda intacto; la capa de rareza se dibuja encima en Flutter (`CustomPainter`), nunca se generan 84 imágenes ni 84 marcos.

| Archivo origen | Nombre destino en `assets/badges/` | Familia / uso |
|---|---|---|
| `Marcapaginas con cinta dorada.png` | `streak-ribbon-flame.webp` | Rachas y constancia (llama) |
| `pila de libros y reloj de arena.png` | `time-hourglass-books.webp` | Páginas y tiempo acumulado |
| `pila de libros y lupa.png` | `volume-stack-magnifier.webp` | Volumen y libros terminados |
| `libro con laurel y un sello.png` | `events-laurel-seal.webp` | Completista / hitos emblemáticos |
| `libro abierto y ave fenix.png` | `events-phoenix-book.webp` | Eventos/resiliencia (Resurrección, aniversario) |
| `buho libro y luna.png` | `schedule-owl-moon.webp` | Horarios y ritmos |
| `libro con alas.png` | `speed-winged-book.webp` | Velocidad y maratones |
| `libro mapa mundo y brujula.png` | `explore-world-map.webp` | Exploración (países, idiomas, géneros) |
| `libro abierto y distintos formatos.png` | `explore-formats.webp` | Exploración — formatos |
| `libro abierto y auriculares.png` | `explore-headphones.webp` | Audiolibro |
| `comic abierto.png` | `explore-comic.webp` | Cómic/manga |
| `libro con tic y pluma.png` | `habits-check-quill.webp` | Hábitos — citas, notas, valoraciones |
| `libro con marcapaginas y un escudo.png` | `habits-bookmark-shield.webp` | Hábitos — colecciones, favoritos, saga |

Nuevos logros sin arte asignado: `tts-uso` (vacío; no hay logo de voz/auriculares con libro que se use para audiolibro), `diccionario-buscas` y `wikipedia-buscas` usan `/assets/badges/volume-stack-magnifier.webp` y `/assets/badges/explore-world-map.webp` respectivamente si se aprueba; si no, quedan vacíos. `notas-creadas` usa `habits-check-quill.webp`.

### 12A.3 Sistema visual, rarezas y tarjeta de logro

- **Formas por rareza (`frameVariant`):** `common` → `circle`; `uncommon` → `bevel` (hexagonal/bisel con cinta); `rare` → `octagon` (marco metálico + destello estático); `epic` → `shield` (doble marco + gemas/esquinas + halo); `legendary` → `laurel` (filigrana/laurel + brillo dorado; animación de micro-brillo solo en el detalle y desactivada con `MediaQuery.disableAnimations`).
- **Familia de marco aprobada (D-18, 2026-12-20):** Común → **Heráldico**; Poco común → **Radiante**; Raro → **Cristal**; Épico → **Arcano**; Legendario → **Radiante** (con rayos, aura fuerte, orbes y partículas legendarias). Efectos implementados en `RarityFramePainter` con un `AchievementFrameClock` compartido (~30 fps, se detiene sin badges animados) y respeto a `TickerMode`/`MediaQuery.disableAnimations`.
- **Bloqueado:** arte en escala de grises (`ColorFiltered` matriz de luminancia) + opacidad 0,35–0,45 + contorno punteado. **Desbloqueado:** arte a color + marco de su rareza. No se comunica el nivel solo por color: cambian forma geométrica, medallón, etiqueta textual y `Semantics`.
- **Tarjeta de logro (rejilla):**
  1. Medallón con arte y marco de rareza (o placeholder si `icon` vacío).
  2. Título y descripción breve.
  3. Chip de rareza (`RARO`, `ÉPICO`, `LEGENDARIO`…) + chip de categoría.
  4. **Fila de fases** (si `phases.length > 1`): slots ordenados; fases completadas con check/medalla mini, fase activa resaltada, fases futuras con candado + gris/baja opacidad.
  5. **Contador** `${current} de ${target}` de la fase activa (p. ej. `10 de 50`) y **barra de progreso** (`LinearProgressIndicator`/custom con valor `current/target`, colores de la rareza y `Semantics` con valor numérico).
  6. Estado: bloqueado / en progreso / desbloqueado (fecha local de desbloqueo en el detalle).
- **Detalle:** medallón grande, rareza, categoría, descripción, progreso total, lista de fases con su estado/rareza, fecha de desbloqueo y nota de sincronización. En legendario se permite la animación de brillo.
- **Aviso de desbloqueo dentro de la app:** las notificaciones completadas se encolan en `AchievementController.pendingCelebrations`; `notifiedAt`/`phaseNotifiedAt` evitan repetir. Durante una lectura no se interrumpe al lector: se difieren y se celebran al salir (12A.3.2). Las fases intermedias no cuentan para Completista.
- **Pantalla:** `AchievementsScreen` accesible principalmente desde **Estadísticas de lectura → Expositor de logros → «Ver todos los logros»** (y opcionalmente desde Configuración/menú); cabecera con resumen `X de 84`, filtros por categoría y estado (todos/bloqueados/en progreso/desbloqueados), rejilla adaptativa (2 columnas móvil, 3–4 escritorio) con `RepaintBoundary`, y estado de sincronización (pendiente/sincronizado/plugin no disponible) sin bloquear la vista local.
- **Accesibilidad:** `Semantics` por tarjeta con título, rareza, estado, contador `10 de 50`, fase `2 de 5`, y barras con `value`/`label`.

#### 12A.3.1 Expositor de logros (dentro de Estadísticas de lectura)

- **Ubicación:** sección/widget `AchievementsShowcase` dentro de `ReadingStatisticsScreen` (pantalla "Estadísticas de lectura"), **siempre visible y funcional en local** aunque falle la carga de estadísticas del plugin o no haya sesión/red (hoy la pantalla muestra una tarjeta de error si falla `GET /Jellybris/Statistics`; el expositor se carga aparte desde Isar y no queda tapado por ese error).
- **Contenido:**
  - Cabecera «Expositor de logros» + resumen `X de 84 logros` con barra de progreso global y chips de progreso por categoría (opcional/compacto).
  - **Vitrina de 6 ranuras** (2×3 en móvil, 6×1 o 3×2 en escritorio): por defecto muestra los últimos logros desbloqueados (ordenados por `unlockedAt` descendente; se rellena con los más recientes/relevantes). El usuario puede **fijar/desfijar** hasta 6 logros destacados (`pinned`/orden en `AchievementRecord` o preferencia de perfil, sincronizado en el blob de logros); las ranuras libres se dibujan como medallón vacío con contorno punteado («Vacío / fija un logro»). Cada ranura muestra medallón con marco de rareza, título corto, contador/fase si aplica; al pulsarla abre el detalle del logro.
  - Botón **«Ver todos los logros»** que abre `AchievementsScreen`; si aún no hay ninguno desbloqueado, el expositor muestra ranuras vacías con CTA para explorar el catálogo.
  - Estado de sincronización compacto (pendiente/sincronizado/plugin no disponible) y, si aplica, botón de reintento.
- **Componentes:** `AchievementsShowcase` reutiliza `AchievementBadge`/`RarityFramePainter` y se alimenta de `AchievementController` (mismo estado que la pantalla completa).

#### 12A.3.2 Popup de logro desbloqueado estilo Reddit al salir de la lectura

- **Disparo:** al cerrar cualquier lector (EPUB activo, EPUB clásico/Linux, PDF, CBZ/CBR y audiolibro) se finaliza la sesión local, se evalúan logros y se comprueba si durante esa sesión de lectura se completó alguna **fase** o **logro**. Las notificaciones generadas mientras hay un lector activo se marcan como diferidas (`deferredForReading`) y no se muestran hasta que el lector se cierra y la app vuelve a la pantalla anterior.
- **Presentación:** ventanita flotante superpuesta (overlay no modal, sin bloquear interacción) con animación de entrada tipo Reddit:
  - Tarjeta compacta redondeada con fondo del tema, borde/brillo de la rareza del logro, medallón que aparece con rebote/spring + destello radial y partículas/confeti (`CustomPainter`) en colores de la rareza; halo pulsante en legendario.
  - Texto: «¡Logro desbloqueado!» (o «¡Fase X de Y desbloqueada!» para fases intermedias), nombre del logro, descripción breve y chip de rareza; si hay varios pendientes, contador `1 de N` y se muestran en cola uno tras otro.
  - Auto-cierre a los ~3,5–4 s con salida suave; se puede cerrar tocando o deslizando; no roba foco ni interrumpe la lectura (se muestra solo tras salir).
  - Haptics suaves en móvil (si están disponibles); con `MediaQuery.disableAnimations` se sustituye el movimiento/confeti por fade estático; `Semantics(liveRegion: true)` anuncia el logro.
- **Arquitectura:** `AchievementCelebrationHost` global (en `MaterialApp.builder`/`Overlay` raíz) escucha `AchievementController.pendingCelebrations`; los lectores al hacer `dispose`/pop llaman a `ReadingSessionTracker.endSession()` + `AchievementController.onReadingSessionEnded()` y, tras el frame del pop, el host muestra la cola. Si la app se cierra antes de mostrar una celebración, queda persistida por `notifiedAt == null` y se muestra en el siguiente arranque sin duplicados. Los desbloqueos fuera de lectura (notas, búsquedas, valoraciones, expositor) pueden usar el mismo overlay o un snackbar discreto.
- **Archivos/componentes:** `lib/widgets/achievement_celebration_overlay.dart` (`AchievementCelebrationHost`, `AchievementUnlockedPopup`, `ConfettiBurstPainter`), integración en `lib/main.dart`, `AchievementController` y los 5 lectores.

### 12A.4 Catálogo: 80 logros base + 4 nuevos = 84 tarjetas

**Convención de IDs:** kebab-case sin acentos derivado del título (`racha-30-dias`, `libros-50`, `paginas-1000`, etc.); IDs fijos para los nuevos y casos especiales (`notas-creadas`, `diccionario-buscas`, `wikipedia-buscas`, `tts-uso`, `critico-bolsillo`, `sin-remordimientos`, `cazador-pendientes`, `tarde-lluvia`, `etiquetador`, `anio-nuevo-hoja-nueva`, `cierre-teleton`, `doble-formato`).

**Redefiniciones aprobadas (D-12):**

| Logro | Regla definitiva |
|---|---|
| Tarde de lluvia | Sesión de lectura entre 17:00 y 20:00 (sin clima) |
| Etiquetador | Crear 5 colecciones (`Folder`) en la biblioteca |
| Crítico de bolsillo | Valorar libros con `Entry.rating` (fases 1, 5, 10; solo valoraciones hechas por el usuario; se sincroniza el blob de valoraciones) |
| Año nuevo, hoja nueva | Iniciar una sesión de lectura el 1 de enero (hora local) |
| Cierre de telón | Terminar un libro el 31 de diciembre (hora local) |
| Doble formato | Leer el mismo libro en dos formatos distintos (mismo `itemId` con 2 formatos de anotación/archivo, o mismo título+autor normalizado en ebook/PDF/cómic/audiolibro) |
| Cazador de pendientes | Iniciar la lectura de un libro marcado como favorito |
| Sin remordimientos | Llevar un libro con progreso previo > 0 % de vuelta a 0 % (abandono implícito; sin estado DNF nuevo) |
| Ladrillo domado / Monstruo de tinta / Bocado rápido | Usar `totalPages` cuando se conozca (PDF/CBZ/CBR y EPUB con total estimado por ubicaciones/caracteres); si no se conoce, el logro no progresa |
| Minimalista | 0 libros "leyendo ahora" (`0 < progress < 100`) durante 7 días consecutivos (snapshot diario local) |
| Número capicúa | Total acumulado de páginas leídas o páginas de una sesión es un palíndromo ≥ 100 |
| Aniversario | 1 año desde `ProfileRecord.createdAt` (o fecha de primer arranque guardada por perfil) |
| Resurrección | Volver a leer tras ≥ 30 días sin actividad registrada |
| Caos controlado | 5 libros con `0 < progress < 100` simultáneamente |
| Fuera de zona | Leer un libro de un género que no aparecía en el historial de libros leídos (el primer género leído no cuenta como "nuevo") |
| Pasaporte literario / Vuelta al mundo | Leer libros de autores de 5 / 15 países distintos (país vía Jellyfin; si falta, no suma) |
| Políglota | Leer un libro con `language` distinto al idioma habitual de la app/perfil |
| No ficción al poder | Terminar 3 libros cuyos géneros correspondan a ensayo/ciencia/biografía (mapa de sinónimos configurable) |
| Fiel a la saga | Terminar 3 libros con el mismo `seriesName` no vacío |
| Cazador/Reencuentro | Reread detectado al terminar por segunda vez un libro ya terminado antes (historial local) |

**Catálogo base (80) con rareza propuesta (los umbrales del txt):**

- **1. Rachas y constancia (14):** Primera chispa — racha 2 días — Común; Calentando motores — 3 días — Común; Hábito en marcha — 5 días — Común; Semana de tinta — 7 días — Poco común; Dos semanas sin soltarlo — 10 días — Poco común; Quincena lectora — 14 días — Poco común; Veinte días de vértigo — 20 días — Raro; Mes de páginas — 30 días — Raro; Cuarentena literaria — 45 días — Raro; Dos meses de inercia — 60 días — Épico; Trimestre de papel — 90 días — Épico; Cien días de adicción — 100 días — Épico; Medio año entre líneas — 180 días — Legendario; Vuelta al sol lectora — 365 días — Legendario.
- **2. Volumen y libros terminados (12):** Punto y final — 1 libro — Común; Dúo dinámico — 2 — Común; La tercera es la vencida — 3 — Común; Mano llena — 5 — Poco común; Docena cubierta — 12 — Raro; Veinticinco en el estante — 25 — Raro; Medio centenar — 50 — Épico; Club de los cien — 100 — Legendario; Biblioteca propia — 250 — Legendario; Ladrillo domado — libro > 600 págs. — Raro; Monstruo de tinta — libro > 1000 págs. — Épico; Bocado rápido — libro < 120 págs. — Poco común.
- **3. Páginas y tiempo acumulado (10):** Primer millar — 1 000 págs. — Común; Cinco mil hojas — 5 000 — Poco común; Bosque talado — 10 000 — Raro; Océano de papel — 50 000 — Legendario; Hora punta — 1 h — Común; Jornada laboral — 8 h — Común; Fin de semana largo — 24 h — Poco común; Semana entera — 168 h — Raro; Mil horas de vuelo — 1 000 h — Legendario; Velocidad crucero — 50 págs. en un día — Poco común.
- **4. Horarios y ritmos (10):** Búho nocturno — 00:00–04:00 — Común; Madrugador de tinta — 05:00–07:00 — Común; Café y capítulos — 07:00–09:00 — Común; Pausa del mediodía — 13:00–15:00 — Común; Tarde de lluvia — 17:00–20:00 — Común; Desconexión total — leer después de 22:00 en 5 días — Raro; Domingo de manta — sesión un domingo — Común; Lunes sin drama — ≥ 15 min un lunes antes de 09:00 — Raro; Atracón de sábado — 3 h un mismo sábado — Raro; Relojero — 30 sesiones de ≥ 20 min — Raro.
- **5. Velocidad y maratones (8):** De una sentada — terminar libro en < 24 h — Raro; Fin de semana exprés — 2 libros el mismo fin de semana — Raro; Sprint literario — 100 págs. en un día — Raro; Sin pestañear — sesión continua de 2 h — Poco común; Maratoniano — sesión continua de 4 h — Épico; Mes relámpago — 5 libros en un mismo mes — Épico; Ráfaga corta — 3 días seguidos con ≥ 60 págs./día — Raro; Freno de mano — terminar libro empezado hace > 6 meses — Raro.
- **6. Exploración, géneros y formatos (10):** Fuera de zona — género nuevo — Poco común; Pasaporte literario — 5 países de autor — Raro; Vuelta al mundo — 15 países — Épico; Políglota — idioma distinto — Raro; Doble formato — 2 formatos mismo libro — Raro; Oído atento — 1.er audiolibro — Común; Viñeta a viñeta — cómic/manga — Común; Clásico desempolvado — libro > 50 años — Raro; Novedad fresca — libro del año actual — Común; No ficción al poder — 3 libros de no ficción — Raro.
- **7. Hábitos de librería y organización (8 base + 1 nueva):** Cazador de pendientes — empezar favorito — Común; Sin remordimientos — resetear progreso > 0 a 0 — Poco común; Reencuentro — releer — Raro; Coleccionista de citas — 25 subrayados/citas — Poco común; Archivero — 100 — Épico; Crítico de bolsillo — valorar 10 libros (fases 1/5/10) — [Común, Poco común, Raro]; Etiquetador — 5 colecciones — Común; Fiel a la saga — 3 libros de misma serie — Raro; **Notas creadas** (`notas-creadas`) — fases 1/5/10/25/50 notas — [Común, Poco común, Raro, Épico, Legendario].
- **8. Eventos, resiliencia y secretos (8):** Resurrección — volver tras ≥ 30 días — Raro; Año nuevo, hoja nueva — leer el 1 de enero — Raro; Cierre de telón — terminar el 31 de diciembre — Épico; Aniversario — 1 año con la app — Raro; Minimalista — 0 activos 1 semana — Raro; Caos controlado — 5 leyendo a la vez — Poco común; Número capicúa — palíndromo ≥ 100 — Raro; Completista — 50 logros completados — Legendario.
- **9. Herramientas de lectura (3 nuevas):** **Diccionario** (`diccionario-buscas`) — fases 1/5/10/25/50 búsquedas exitosas en diccionario — [Común, Poco común, Raro, Épico, Legendario]; **Wikipedia** (`wikipedia-buscas`) — fases 1/5/10/25/50 búsquedas exitosas en Wikipedia — [Común, Poco común, Raro, Épico, Legendario]; **Lectura en voz alta (TTS)** (`tts-uso`) — usa la lectura en voz alta al menos una vez (hook `ttsStarted`) — Común.

**Nota sobre la lectura en voz alta (TTS):** el usuario aclaró que se refería al TTS existente, no a dictado por voz. El logro se dispara con `ttsStarted` cuando `TtsController` inicia correctamente una reproducción (capítulo/página/selección/audiolibro TTS); el contador `ttsUses` incrementa una vez por reproducción iniciada (no por cada frase). En plataformas donde el TTS no está disponible (p. ej. Linux clásico) el logro permanece bloqueado. No se añade dependencia ni UI de speech-to-text.

**Definición de "nota" para el contador:** `BookAnnotation` activa (no borrada) con `kind == note` o `note` no vacío; crear/editar cuenta la anotación una vez; borrarla deja de contar. **Búsqueda exitosa:** `ReadingLookupService.lookup` devuelve resultado (online o caché) para `LookupAction.define` (diccionario) o `LookupAction.wikipedia` (Wikipedia); errores/offline/deshabilitado no cuentan.

### 12A.5 Modelo de datos y arquitectura

**Colecciones Isar nuevas (registradas en `profileSchemas` de `profile_manager.dart`, aisladas por perfil):**

- `AchievementRecord` (`achievement_records`): `id` (id de logro, único), `completedPhases` (int), `currentValue` (double/int), `unlockedAt` (DateTime?), `phaseUnlockedAt` (List<DateTime>), `notifiedAt` (DateTime?), `phaseNotifiedAt` (List<DateTime>), `pinned` (bool), `pinnedOrder` (int), `dirty` (bool), `updatedAt` (DateTime), `lastSyncedAt` (DateTime?). Solo se crean/actualizan logros tocados; el catálogo es estático en código.
- `ReadingSessionLocal` (`reading_sessions`): `id` (UUID), `itemId`, `startedAt`, `lastHeartbeatAt`, `endedAt`, `activeSeconds`, `pagesRead`, `maxContinuousSeconds`, `completedBook` (bool), `format` (epub/pdf/cbz/cbr/audiobook). Sustituye/amplía el tracking local de sesiones (hoy `ReadingSessionTracker` solo envía al plugin con sesión+red).
- `ReadingDailyStats` (`reading_daily_stats`): `dateKey` (`yyyy-MM-dd` local, único), `readingSeconds`, `pagesRead`, `sessionsCount`, `qualifiedSessions` (≥ 20 min), `finishedBooks`, `startedBooks`, `activeBooksAtEnd`, `readAfter22`, `hourSlots` (máscara/bitset de horas con lectura), `weekday`. Base para rachas locales, horarios, minimalista, capicúa y velocidad.
- `ReadingActivityLog`/`BookReadingHistory`: por `itemId` único: `firstStartedAt`, `lastReadAt`, `lastProgress`, `finishedCount`, `finishedAtList`, `formatsSeen` (Set/List<String>), `genresAtRead`, `language`, `authorCountries` (snapshot); `seenGenres` global en contadores. Permite De una sentada, Freno de mano, Reencuentro, Mes relámpago, Resurrección, Fuera de zona, Doble formato.
- `AchievementCounter` (`achievement_counters`): `key` único y `value` int monotónico (`pagesTotal`, `dictionaryLookups`, `wikipediaLookups`, `ttsUses`, `ratingsCount`, `bestStreak`, etc.), `updatedAt`, `dirty`.
- `AuthorMetadata` (opcional, o caché en `SharedPreferences`): `authorId`, `name`, `country`, `fetchedAt`; caché de país de autor desde Jellyfin.

**Evaluador `AchievementService` / `AchievementController` (ChangeNotifier):**

- Catálogo `lib/data/achievements_catalog.dart` (84 definiciones: id, título, descripción, categoría, icon, rareza(s), frameVariant, fases, tipo de regla, objetivo, evento fuente).
- `evaluate()` combina: `Entry` (progreso/finalizados/rating/favorito/tipo/año/serie/género/idioma/autores), `Folder`, `BookAnnotation` activas, `ReadingProgressLocal`, colecciones locales de actividad, `AchievementCounter`, estadísticas del plugin (`ReadingStatisticsDto`: tiempo total, sesiones, racha actual/máxima, libros terminados) solo como *seed*/refuerzo cuando esté online.
- **Primera pasada retroactiva segura** al abrir la app/actualizar: logros derivables del estado actual (libros terminados, citas/notas, colecciones, favoritos, valoraciones existentes, caos controlado, aniversario, viñeta/audiolibro, clásico/novedad si hay año, crítico, etc.). `unlockedAt` = ahora (no se inventan fechas). Rachas/tiempo usan `longestStreakDays`/`totalReadingSeconds` del plugin si está disponible; páginas/horas locales sin historial arrancan en 0 honestamente (solo avanzan desde la instalación de la función).
- **Idempotencia:** recalcular no re-desbloquea ni notifica; `completedPhases`/`unlockedAt` se conservan. Notificación de fases/logros pendiente en `AchievementController.notifications` hasta `notifiedAt`.
- **Eventos/hooks a instrumentar:** `ReadingSessionTracker` (inicio/heartbeat cada minuto/fin; registrar sesión local siempre, incluso sin Jellyfin), lectores al cambiar página/progreso (`onProgressChanged`: delta de páginas para PDF/CBZ/CBR; EPUB por delta de % × total estimado; audiolibro por tiempo), finalización (`isFinished`/progress ≥ 100), `BookAnnotationRepository.save/softDelete` (notas/citas), `ReadingLookupService`/`showLookupDialog` (resultado exitoso de dictionary/wikipedia), `EditScreen` al cambiar `rating` (valoración de usuario + blob), `Favorite` toggle, creación de `Folder`, reset de progreso > 0 → 0, arranque/reanudación de app y cambio de perfil, hook `ttsStarted` desde `TtsController` (inicio de reproducción TTS exitoso), y al completar un libro/abrir app se actualiza `ReadingDailyStats`. Al cerrar cada lector se llama a `AchievementController.onReadingSessionEnded()` para finalizar la sesión, evaluar y encolar/liberar las celebraciones diferidas.
- **Sesión local:** duración activa con tope de inactividad (p. ej. 5 min sin heartbeat/página cuenta como pausa; `maxContinuousSeconds` para Sin pestañear/Maratoniano). Zona horaria local para franjas/días; el plugin usa UTC pero solo se usa como seed de totales.

**Archivos previstos:**

- `lib/data/achievements_catalog.dart`
- `lib/models/achievement.dart` (modelo de catálogo/serialización JSON)
- `lib/models/achievement_record.dart` + `.g.dart`, `lib/models/reading_activity.dart` + `.g.dart`
- `lib/services/achievement_repository.dart`, `achievement_service.dart`, `achievement_controller.dart`, `achievement_sync_service.dart`
- `lib/services/reading_session_tracker.dart` (ampliar con registro local)
- `lib/widgets/achievement_badge.dart`, `rarity_frame_painter.dart`, `achievement_card.dart`, `achievement_showcase.dart`, `achievement_celebration_overlay.dart`
- `lib/screens/achievements_screen.dart`; ampliar `lib/screens/reading_statistics_screen.dart` con `AchievementsShowcase`
- `docs/achievements.md`; `workflow_state.md`/README actualizados.

### 12A.6 Captura de metadatos y valoración (D-13)

**Problema actual:** `Entry` solo guarda `tags` (no géneros), `releaseDate` (año de `productionYear`), `writer`/`publisher` (solo ComicInfo), `rating` importado de `communityRating` y `isFavorited`; `fetchBooks.dart` no pide ni persiste autor, géneros, idioma, serie ni país.

**Cambios:**

- Ampliar `Entry` con campos persistentes nuevos (compatibles con DB existente; valores por defecto vacíos): `authors` (`List<String>`), `authorIds` (`List<String>`), `authorCountries` (`List<String>`), `genres` (`List<String>`), `language` (`String`), `seriesName` (`String`). Mantener `releaseDate` como año/fecha y `tags`.
- En `fetchBooks.dart`: ampliar `fieldsList` de la petición a Jellyfin con `Genres`, `People`, `ProductionLocations`, `OriginalLanguage`, `SeriesName`, `Studios`, `PremiereDate`, `ProviderIds` (y los que falten) y mapear:
  - `authors`/`authorIds` desde `element.people` (roles Author/Writer; guardar id de persona).
  - `genres` desde `element.genres` (fallback `tags`).
  - `language` desde `element.originalLanguage` (o `dc:language` del EPUB al abrir/parsear).
  - `seriesName` desde `element.seriesName` (o metadato EPUB `calibre:series`).
  - `publicationYear`/fecha desde `productionYear`/`premiereDate` (reutilizar `releaseDate`).
- **País del autor:** para cada `authorId` (o nombre) consultar el ítem Person de Jellyfin (`/Users/{userId}/Items/{personId}` o API equivalente de Tentacle) y leer `productionLocations`/`premiereDate`/`overview`; guardar país en `AuthorMetadata`/caché local para no repetir peticiones. Si Jellyfin no devuelve país para ese autor, `authorCountries` queda vacío y ese autor no suma a Pasaporte/Vuelta al mundo (no inventar país).
- **Géneros de no ficción:** mapa de sinónimos/normalización configurable (ensayo, ciencia, biografía, memoria, divulgación, etc.) sobre `genres`/`tags`.
- **Valoración del usuario:** `EditScreen` ya edita `Entry.rating` (escala 0–10 en el modelo, mostrada /5). Al guardar cambio de valoración: conservar `Entry.rating`, registrar la valoración en el blob global de valoraciones (`ratings`) como `{itemId: {rating, updatedAt}}` y notificar al evaluador (fases de Crítico de bolsillo y contador de valoraciones). En `fetchBooks`, no pisar una valoración local del usuario con `communityRating` (si existe valoración local en blob/registro, conservarla; si no, comportamiento actual). No cuentan valoraciones comunitarias sin acción del usuario.
- **Doble formato / formatos:** usar `EntryType` + extensión del archivo/URL y `BookAnnotation.format`/sesiones locales; mismo `itemId` con dos formatos registrados o mismo `title+authors` normalizado en dos tipos (ebook/PDF/cómic/audiolibro).

### 12A.7 Sincronización por Client Data Blobs (D-14)

Se reutiliza la infraestructura E6/E7 (`ClientDataBlobLocal`, `ReadingSyncController.onBlobChanged`, `ReadingSyncEngine`, `ReadingSyncRepository`) y el patrón de `ReaderSettingsSyncService` (blob global reservado, merge por `updatedAt`/esquema, `dirty`, modo degradado). El servidor **no** interpreta el contenido (blob JSON opaco, límite 64 KiB UTF-8 por blob).

- **Blob global de logros:** GUID reservado nuevo en el plugin (p. ej. `BlobsController.AchievementsGlobalItemId`, junto a `GlobalSettingsItemId`; el plugin actual 0.2.4.0 solo permite el GUID de ajustes sin ítem de biblioteca → se requiere release del plugin, p. ej. 0.2.5.0, para whitelistear el/los GUIDs nuevos). Payload versionado:
  ```json
  {
    "schemaVersion": 1,
    "kind": "achievements",
    "scope": "global",
    "updatedAt": "2026-12-20T12:00:00Z",
    "achievements": {
      "racha-30-dias": { "completedPhases": 1, "unlockedAt": "2026-12-01T08:00:00Z", "phaseUnlockedAt": ["2026-12-01T08:00:00Z"], "value": 30 }
    },
    "counters": { "pagesTotal": 1234, "dictionaryLookups": 12, "wikipediaLookups": 3, "ttsUses": 1, "ratingsCount": 4, "bestStreak": 30 },
    "daily": { "2026-12-01": { "seconds": 1200, "pages": 45, "sessions": 1, "finished": 0, "active": 2, "flags": 1 } }
  }
  ```
  El histórico local completo (sesiones/logs) no se sube; se sincroniza el estado derivado (logros/fases/contadores, preferencia de `pinned`/orden del expositor y agregado diario compacto de los últimos 365 días para rachas/horarios/minimalista). Si el tamaño se acerca a 64 KiB, se recorta `daily` más antiguo conservando contadores/logros (los logros ya desbloqueados nunca se pierden).
- **Blob global de valoraciones:** segundo GUID reservado (`RatingsGlobalItemId`): `{schemaVersion:1, kind:"ratings", scope:"global", updatedAt, ratings: {itemId: {rating, updatedAt}}}`. Fusión por ítem: gana `updatedAt` más reciente; si empata, se conserva el valor local. Permite compartir/sincronizar las valoraciones del usuario entre dispositivos y alimenta Crítico de bolsillo.
- **Reglas de fusión de logros (monotónica):**
  - `completedPhases`: máximo; `unlockedAt`/`phaseUnlockedAt[i]`: el más temprano no nulo; `value`/contadores: máximo; `daily`: por fecha, máximo de campos o suma según campo (definir por campo: `seconds` máximo/suma con tope, `pages` máximo, `finished` máximo; documentado y testeado); nunca se pierde un desbloqueo. Ante empate gana el payload remoto y se aplica localmente; si hay `409` inesperado se re-fusiona.
  - Las valoraciones se fusionan por ítem como arriba.
- **Disparadores:** login/cambio de perfil (pull+push), arranque de app, cambios locales con debounce (~400 ms), `syncNow` manual desde Ajustes/diagnóstico, recuperación de conectividad. `AchievementController` expone estado (`idle/syncing/synced/pluginUnavailable/error`, pendientes, última sincronización) y botón "Sincronizar logros".
- **Modo degradado:** sin sesión Jellyfin, sin red, plugin ausente o versión antigua → todo funciona local; los blobs quedan `dirty` pendientes; la UI muestra aviso discreto y reintenta. No se requiere plugin para desbloquear logros.
- **Aislamiento:** los blobs se guardan por `userId` (claim del token en el plugin) y las colecciones Isar por perfil; al cambiar de perfil se cierra/abre la BD y se recarga el estado del perfil activo.
- **Plugin (repo externo):** añadir whitelist de los GUIDs reservados de logros/valoraciones en `BlobsController` (GET/PUT/batch sin ítem de biblioteca), tests de aislamiento entre usuarios y de límite 64 KiB, documentar payloads y publicar release. El cliente tolera plugin sin los GUIDs (trata como no disponible y reintenta más tarde).

### 12A.8 Tareas planificadas (Etapa 10)

- [x] **E10-T1 — Catálogo, modelos y assets de logros.**
  - Crear `achievements_catalog.dart` con las 84 tarjetas, fases, rarezas, iconos, categorías, reglas y helpers de serialización JSON (esquema del txt + `phases`/progreso).
  - Copiar/normalizar las 13 imágenes a `assets/badges/`, registrar en `pubspec.yaml`; soporte de `icon: ''` con placeholder.
  - Tests de catálogo: 84 ids únicos, categorías/rarezas válidas, fases ordenadas, iconos existentes o vacíos, JSON round-trip.
  - **Hecho:** `lib/models/achievement.dart`, `lib/data/achievements_catalog.dart`, 13 WebP en `assets/badges/` (registrados en `pubspec.yaml`), `test/achievements_test.dart`.
- [x] **E10-T2 — Captura de metadatos y valoración de usuario.**
  - Ampliar `Entry` y codegen; actualizar `fetchBooks.dart` (campos Jellyfin), parseo EPUB de idioma/serie, servicio/caché de país de autor vía persona de Jellyfin; migración compatible.
  - `EditScreen`: registrar valoración de usuario y blob de valoraciones; no pisar rating local en `fetchBooks`.
  - Tests de mapeo de metadatos, país de autor (con/sin datos), preservación de rating local y migración.
  - **Hecho:** campos `authors/authorIds/authorCountries/genres/language/seriesName` en `Entry` + codegen, `fetchBooks` solicita `Genres/People/ProductionLocations/Studios` y enriquece país de autor en segundo plano, `EditScreen.saveToDevice` registra la valoración tocada y `fetchBooks` preserva la valoración local.
- [x] **E10-T3 — Tracking local de actividad y eventos.**
  - Colecciones Isar de sesiones/día/historial/contadores; `ReadingSessionTracker` con registro local offline; hooks en lectores, anotaciones, lookups, TTS (`ttsStarted`), favoritos, colecciones y reset de progreso.
  - Reglas de notas/citas, diccionario, Wikipedia, TTS, valoraciones y páginas/tiempo; tests con reloj inyectable y BD Isar real/temporal.
  - **Hecho:** `lib/models/achievement_local.dart/.g.dart`, `lib/services/achievement_repository.dart`, hooks en `reading_session_tracker.dart`, `reading_sync_controller.dart`, `book_annotation_repository.dart`, `tts_service.dart`, `lookup_dialog.dart`, `infoScreen.dart`, `folderProvider.dart` y `EditScreen.dart`.
- [x] **E10-T4 — Evaluador, fases y persistencia por perfil.**
  - `AchievementRepository`/`AchievementService`/`AchievementController`; evaluación retroactiva segura, fases, idempotencia, notificaciones diferidas/cola de celebraciones, integración de estadísticas del plugin como seed; registro en `profileSchemas`.
  - Tests de cada regla, fases (5 fases con futuras bloqueadas), no duplicación, aislamiento entre perfiles, cambio de perfil, diferimiento de celebraciones durante lectura y liberación al salir.
  - **Hecho:** `lib/services/achievement_service.dart`, `achievement_controller.dart`, registro de las 5 colecciones en `profileSchemas`, evaluación silenciosa inicial y monotónica, aislamiento por perfil, `onProgressChanged` de `ReadingSyncController` desacoplado para funcionar online/offline.
- [~] **E10-T5 — Sincronización de logros y valoraciones por blobs + plugin.**
  - `AchievementSyncService` con blobs globales reservados, fusión monotónica, `dirty`, debounce, `409`, modo degradado, tamaño 64 KiB y disparadores.
  - Cambios en el repositorio del plugin (GUIDs reservados, tests, release) y tests de cliente (push/pull/conflicto/offline/plugin antiguo).
  - **Hecho (cliente):** `lib/services/achievement_sync_service.dart` con GUIDs `achievementsGlobalItemId` y `ratingsGlobalItemId`, fusión monotónica de logros/contadores/diario, fusión de valoraciones por `updatedAt`, comparación canónica, push/pull/conflicto, estado degradado en el controlador y tests de merge/sync.
  - **Pendiente (externo):** whitelist de los dos GUIDs reservados en `BlobsController` del repositorio `Jellyfin.Plugin.Jellybris`, tests de aislamiento/límite y release del plugin.
- [x] **E10-T6 — UI de logros, expositor y celebración estilo Reddit.**
  - `AchievementBadge`/`RarityFramePainter`/`AchievementCard`/`AchievementsScreen`: 5 marcos y geometrías, bloqueado/en progreso/desbloqueado, contador `X de Y`, barra de progreso por logro/fase activa, fila de fases con futuras bloqueadas, placeholder sin icono, filtros, resumen, estado de sync, `Semantics`.
  - `AchievementsShowcase` integrado en `ReadingStatisticsScreen` (visible offline aunque falle el plugin): resumen `X de 84`, 6 ranuras fijables/destacadas, medallón vacío, botón «Ver todos los logros», estado de sync.
  - `AchievementCelebrationHost`/`AchievementUnlockedPopup` (overlay raíz estilo Reddit: medallón con rebote, brillo/confeti, cola de pendientes, auto-cierre, cierre táctil, `disableAnimations`, `Semantics(liveRegion)`) mostrado al salir de cualquier lector si se completó logro/fase; integración en los 5 lectores y `main.dart`.
  - Tests de widgets: contador/barra, 5 fases con 1 activa y 4 bloqueadas, rarezas/geometría, estados bloqueado/desbloqueado, icono vacío, accesibilidad, responsive, sincronización visible, expositor en estadísticas (con y sin error de plugin) y popup/cola de celebración al salir de lectura.
  - **Hecho:** `lib/widgets/rarity_frame_painter.dart`, `achievement_badge.dart`, `achievement_card.dart`, `achievement_showcase.dart`, `achievement_celebration_overlay.dart`, `lib/screens/achievements_screen.dart`, integración en `reading_statistics_screen.dart`, `main.dart` y los 5 lectores vía `ReadingSessionTracker.endSession()`.
- [~] **E10-T7 — Integración, documentación, builds y release.**
  - `docs/achievements.md`; actualizar `workflow_state.md`, README y versión; `flutter analyze lib`, `flutter test`, builds Windows/Android/Linux (Docker), release con assets y SHA-256; prueba visual con datos reales/mock.
  - **Hecho:** `docs/achievements.md`, `workflow_state.md` actualizado, `flutter test` 428/428 y `flutter analyze lib` sin errores.
  - **Pendiente:** actualizar README/versión, builds de release Windows/Android/Linux y publicación de assets.

### Criterio de cierre de Etapa 10

- Existen las 84 tarjetas con rareza, icono o placeholder, contador `X de Y`, barra de progreso y fases correctas; los 80 logros base y 4 nuevos están definidos con sus reglas y rarezas (incluido `tts-uso` con `ttsStarted`).
- Cada logro desbloquea de forma idempotente y por perfil; los retroactivos seguros se desbloquean al actualizar sin inventar fechas; los que requieren historial avanzan desde el registro local.
- Metadatos ampliados desde Jellyfin y valoraciones del usuario funcionan; logros y valoraciones se sincronizan entre dispositivos por blobs del plugin con modo degradado offline y sin pérdida de desbloqueos.
- El **Expositor de logros** es visible y operativo dentro de Estadísticas de lectura incluso sin plugin/red, y al salir de un lector con logro/fase completado aparece el popup de celebración estilo Reddit (con cola, accesibilidad y respeto a `disableAnimations`).
- Tests de catálogo/reglas/fases/sync/UI en verde, `flutter analyze lib` sin errores, builds y releases actualizadas.

---

## 13. Backlog futuro (fuera del alcance de estas etapas)

- Exportar/importar anotaciones y compartirlas entre usuarios (diferido por D-04).
- Etiquetas avanzadas y carpetas de notas.
- Sincronización en tiempo real (WebSocket) más allá de la sincronización al abrir/guardar.
- Publicación oficial en stores (MSIX firmado, App Store, Play Store) y repositorios Linux (Flatpak, Snap, AUR).
- Firma de código Windows y CI/CD de releases automáticas.
- Soporte nativo macOS/iOS una vez exista entorno Xcode.
- Integrar `webview_cef` + Epub.js en Linux para paridad total con Windows (D-10, candidato futuro).

---

## 14. Registro de progreso

Añadir una fila por tarea completada. Formato sugerido:

| Fecha | Agente | Etapa | Tarea | Commit | Evidencia / notas |
| --- | --- | --- | --- | --- | --- |
| 2026-12-15 | Amaru221 + asistente | 1 | Línea base Windows/Jellybris v2.0.0 | `1642405` | Release v2.0.0 publicada; `flutter test` 11/11; build Windows OK |
| 2026-12-15 | Usuario + asistente | — | Decisiones D-01 a D-05 tomadas; añadida Etapa 5 Linux a la hoja de ruta | `e438f05` | `workflow_state.md` actualizado |
| 2026-12-15 | Asistente | 1 | E1-T5 — Toolchain Android completo y APK debug | — | `flutter doctor` sin avisos; `app-debug.apk` generado; AGP 9.1.1; `kotlin.incremental=false` |
| 2026-12-15 | Asistente | 5 | E5-T1 — Entorno Linux en Docker verificado | `da8421d` | `docker/linux-dev.Dockerfile`; imagen `jellybris-linux-dev:3.50.3`; `flutter doctor -v` Linux OK |
| 2026-12-15 | Asistente | 1 | E1-T6 — Auditoría de dependencias, D-06, servicios comunes y retirada de migración Android | — | 10 dependencias eliminadas; 3 servicios nuevos; `flutter analyze` OK; 11/11 tests; builds Windows y Android OK |
| 2026-12-15 | Asistente | 5 | E5-T2 — Ajustes de `linux/` y primer build Linux en Docker | `e585d2c` | `flutter build linux --release` OK; `.desktop` e icono añadidos; Docker con libcurl + JDK 21 |
| 2026-12-15 | Asistente | 1 | E1-T7 — CI GitHub Actions (Windows + Android) y smoke test de login | `5f58efa` / `c3781a6` | `.github/workflows/ci.yml`; `test/login_screen_smoke_test.dart`; 12/12 tests locales; CI en verde (run 49591887735) |
| 2026-12-15 | Asistente | 1 | E1-T8 — ADR 0001 de base técnica | `5f58efa` | `docs/adr/0001-base-tecnica.md`; Etapa 1 cerrada |
| 2026-12-15 | Asistente | 2 | E2-T1 — Colección Isar `BookAnnotation` + codegen + test | `7af49ea` | `book_annotation.dart/.g.dart`; `BookAnnotationSchema` en `main.dart`; test passes en Windows y Linux |
| 2026-12-15 | Asistente | 2 | E2-T2 — Lector EPUB Epub.js + `flutter_inappwebview` + puente de anotaciones | `df43c9c` | `epubReader.dart`, `legacyEpubReader.dart`, `assets/epub_reader/*`; builds Windows/Android/Linux OK; probe Chromium headless OK; CI `49618833178` verde (Windows + Android) |
| 2026-12-15 | Asistente | 5 | E5-T3 — Matriz de plugins Linux, 7-Zip `7zz` empaquetado, D-07/D-10 | — | `docs/linux-plugin-matrix.md`; tests Linux 13/13; build Linux OK; `7zz` + licencia |
| 2026-12-15 | Asistente | — | Extra — Actualizador in-app desde GitHub Releases (aviso al inicio + Ajustes) para Windows/Linux/Android/macOS/iOS | `a3a163d` | `update_service.dart`, `update_installer.dart`, `updateProvider.dart`, `updateDialog.dart`, sección Updates en Ajustes, `MainActivity.kt` (instalador APK), `docs/updates.md`; 37/37 tests; builds Windows/Android/Linux OK; CI `49631143418` verde (Windows + Android) |
| 2026-12-15 | Asistente | 2 | Corrección tipográfica de las rayas de diálogo `—` (U+2014) en EPUB: WORD JOINER para impedir el corte de línea tras la raya (UAX #14) en el lector Epub.js y en el lector clásico/Linux | `9848300` | `lib/utils/epub_text_fix.dart`, `assets/epub_reader/reader.js`, `third_party/jellybook_epub_view` (copia vendorizada parcheada), `test/epub_text_fix_test.dart`; 44/44 tests; probado con capítulo 4 de *La bailarina cuántica* en Chromium/Epub.js a 360–1320 px; builds Windows/Android/Linux OK; CI `49646054588` verde |
| 2026-12-15 | Asistente | 2 | Revisión de formato EPUB (títulos, imágenes, indentación/espaciado): imágenes centradas y ajustadas al ancho, títulos centrados en el lector clásico, imágenes de capítulos renderizadas offline en el lector clásico | `9087f56` | `assets/epub_reader/reader.js` (CSS base de imágenes + centrado de imágenes sueltas/flotantes), `third_party/jellybook_epub_view` (data URIs, títulos e imágenes centrados, margen entre párrafos, portada con `CoverImage`), `test/legacy_epub_formatting_test.dart`; probado con 9 EPUB (La bailarina cuántica, 4 de ejemplo del submódulo, Alicia ES, Frankenstein, Los miserables ES, Quijote) en Chromium/Epub.js; 45/45 tests; builds Windows/Android/Linux OK; CI `49654380640` verde |
| 2026-12-15 | Asistente | — | Release `v2.1.0` (`2.1.0+2`): APK Android release firmado, ZIP Windows x64 y bundle Linux x64 `.tar.gz`, con checksums SHA-256 | `d33db5f` | Publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.1.0 con `Jellybris-Android.apk` (42.4 MB), `Jellybris-Windows-x64.zip` (23.1 MB) y `Jellybris-Linux-x64.tar.gz` (17.9 MB) + `.sha256`; clave release en `D:\Personal-D\garcis\Proyects\Jellybris-signing`; `flutter test` 45/45; analyze sin errores; CI `49660897719` verde (Windows + Android) |
| 2026-12-16 | Asistente | 2 | E2-T3 — Lector PDF con `pdfrx`: zoom, paneo, salto de página, búsqueda, selección, resaltados y notas; `pdfx` como fallback | `61d26a4` | `pdfReader.dart`, `legacyPdfReader.dart`, `pdf_annotation_utils.dart`, `test/pdf_annotation_utils_test.dart`, `third_party/epubx` (vendored para `archive 4`/`image 4`); 51/51 tests; builds Windows/Android/Linux OK; prueba visual Windows con mock Jellyfin (zoom, búsqueda, salto, selección, nota y overlay); CI `49672554816` verde (Windows + Android) |
| 2026-12-16 | Asistente | 2 | E2-T4 — Anotaciones en CBZ/CBR: marcador, nota y zona/rectángulo por página en el visor propio, panel lateral y persistencia Isar | `01b6395` | `cbrCbzReader.dart`, `annotation_rect_utils.dart`, `test/annotation_rect_utils_test.dart`; 58/58 tests; builds Windows/Android/Linux OK; prueba visual Windows con `Quantum_Adventures.cbz` (marcador, nota, zona, panel, detalle y persistencia tras reiniciar); CI `49679042154` verde (Windows + Android) |
| 2026-12-16 | Asistente | 2 | E2-T5 — Repositorio offline-first `BookAnnotationRepository` sobre Isar, índice `updatedAt`, lectores refactorizados y tests de CRUD/filtros/tombstones | `18e4e7c` | `lib/services/book_annotation_repository.dart`, `book_annotation.dart/.g.dart`, `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `test/book_annotation_repository_test.dart`; 71/71 tests; builds Windows/Android/Linux OK |
| 2026-12-16 | Asistente | 2 | E2-T6 — UI mínima de anotación local: barra flotante de selección (EPUB/PDF), editor compartido con color/nota, editar/eliminar en EPUB/PDF/CBZ/CBR, marcador de página y panel de anotaciones en PDF | `40de597` | `annotation_editor_dialog.dart`, `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `test/annotation_editor_dialog_test.dart`; 75/75 tests; builds Windows/Android/Linux OK; prueba visual Windows del PDF (marcador, barra flotante, subrayado y panel); CI no esperada a petición del usuario |
| 2026-12-16 | Asistente | — | Release `v2.2.0` (`2.2.0+3`): Windows ZIP + EXE suelto, Android APK release firmado y Linux `.tar.gz`, con checksums SHA-256 | `40de597` | `dist/Jellybris-Windows-x64.zip` (25,1 MB), `dist/Jellybris-Windows-x64.exe` (179 KB), `dist/Jellybris-Android.apk` (54,4 MB), `dist/Jellybris-Linux-x64.tar.gz` (19,5 MB) y sus `.sha256`; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.2.0 |
| 2026-12-16 | Asistente | 2 | E2-T7 — Retirada de motores antiguos: `pdfx`/`legacyPdfReader` y submódulo `jellybook_epub_view` eliminados; `jellybook_epub_view` vendorizado justificado por D-10; avisos y ADR actualizados | `e395f2b` | `pdfReader.dart`, `pubspec.yaml/.lock`, `.gitmodules`, `THIRD_PARTY_NOTICES.md`, `README.md`, `docs/adr/0001-base-tecnica.md`; 82/82 tests; builds Windows/Android/Linux OK |
| 2026-12-16 | Asistente | 5 | E5-T4 — Servicios de plataforma Linux: rutas XDG con fallback, documentación de keyring/libsecret, diálogo GTK, audio GStreamer y `7zz`; `docs/linux-platform.md` | `e395f2b` | `lib/utils/xdg_paths.dart`, `app_paths.dart`, `test/xdg_paths_test.dart`, `docs/linux-platform.md`, `docs/linux-plugin-matrix.md`; 7 pruebas XDG; build Linux release OK en Docker |
| 2026-12-16 | Asistente | 2 | E2-T8 — Pruebas de persistencia y offline: reinicio de Isar, ediciones offline, tombstones, localizadores CFI/página/rects y operaciones sin red | — | `test/annotation_persistence_test.dart` (5 pruebas); 87/87 tests; builds Windows/Android/Linux OK |
| 2026-12-16 | Asistente | 5 | E5-T5 — Lectores y anotaciones en Linux: EPUB clásico con marcadores/notas/selección/panel, PDF pdfrx y CBZ/CBR con anotaciones; persistencia Isar | `f9547ae` | `legacyEpubReader.dart` (SelectionArea + BookAnnotationRepository + panel), `epub_reader_test.dart`/`legacy_epub_formatting_test.dart` actualizados con `BookAnnotationSchema`; 87/87 tests; build Linux release OK; runtime gráfico pendiente E5-T9 |
| 2026-12-16 | Asistente | 3 | E3-T1 — Teclado y menús contextuales: atajos EPUB vía WebView, menús de selección/anotación (color, nota, copiar, eliminar), zoom PDF con Ctrl+rueda, atajos de anotaciones y ayuda visual de atajos | — | `shortcuts_help_dialog.dart`, `epubReader.dart`, `reader.js`, `pdfReader.dart`, `cbrCbzReader.dart`, `test/shortcuts_help_dialog_test.dart`; 88/88 tests; JS check OK; builds Windows/Android/Linux OK; verificación visual interactiva pendiente E3-T4/E5-T9 |
| 2026-12-16 | Asistente | 3, 5 | E3-T2 — Panel de notas adaptativo + estados de sincronización; E5-T6 — UI/UX Linux (panel y atajos en EPUB clásico, menú de selección, pruebas responsive) | `98cd69f` | `annotations_panel.dart`, `annotation_sync_status.dart`, `book_annotation.dart/.g.dart` (`conflict`), repositorio, `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `legacyEpubReader.dart`, `test/annotations_panel_test.dart` (9 pruebas); 97/97 tests; builds Windows/Linux/Android OK |
| 2026-12-16 | Asistente | 3, 5 | E3-T3 — Pantallas heredadas adaptativas (`EditScreen`, `offlineBookReader`, `AudioPicker`) y ancho de línea EPUB 800 px; E5-T7 — Empaquetado Linux `tar.gz` + `.deb` (D-09), scripts de instalación/desinstalación, docs y checksums SHA-256 | `7118b13` | `EditScreen.dart`, `offlineBookReader.dart`, `AudioPicker.dart`, lectores con `showAudioPicker`, `reader.css`, `scripts/package_linux.sh`, `scripts/Install-Jellybris.sh`, `scripts/Uninstall-Jellybris.sh`, `docs/linux-packaging.md`, `test/legacy_screens_responsive_test.dart` (14 pruebas); 111/111 tests; builds Windows/Linux/Android OK; `dist/Jellybris-Linux-x64.tar.gz` y `dist/jellybris_2.2.0+3_amd64.deb` con `.sha256`; instalación `.deb` y scripts probados en Docker |
| 2026-12-16 | Asistente | 3, 5 | E3-T4 — Pruebas responsive 360/768/1280/1920 (Login, shell HomeScreen móvil/escritorio con navegación, panel de notas en hoja/lateral) y correcciones de overflow/navegación; E5-T8 — Job Linux en GitHub Actions con analyze, tests, build release, empaquetado tar.gz/.deb, smoke Xvfb y artifact | `b5457f1` | `test/responsive_layout_test.dart` (13 pruebas), `homeScreen.dart`, `loginScreen.dart`, `downloadsScreen.dart`, `continueReadingScreen.dart`, `.github/workflows/ci.yml`; 124/124 tests Windows+Linux; analyze sin errores; builds Windows/Linux/Android OK; simulación Docker del job Linux con smoke Xvfb código 124 OK |
| 2026-12-16 | Asistente | — | Fix imágenes en lectura EPUB: portada SVG (`width/height=100%`, `preserveAspectRatio="none"`) y `<img>` ya no se estiran a todo lo ancho; se renderizan a tamaño intrínseco, centradas y manteniendo proporción (máx. ancho de página/alto de ventana) | `b65ae50` | `assets/epub_reader/reader.js`, `test/epub_image_scaling_test.dart`; 126/126 tests; `node --check` OK; probado con *La bailarina cuántica* en Epub.js/Chromium: SVG de portada 481×751 centrado en lugar de ocupar el ancho completo |
| 2026-12-16 | Asistente | — | Cambio de formato de páginas en EPUB de escritorio: botón en la barra superior para alternar **vista de una página (horizontal)** y **vista de doble página** (spread), con preferencia persistente `epubPageLayout`; en doble página el visor amplía a 1200 px y Epub.js usa `spread: auto` (`minSpreadWidth: 600`) sin perder la posición CFI | `2cb8e5d` | `assets/epub_reader/reader.js` (`setDoublePage`), `assets/epub_reader/reader.css`, `epubReader.dart` (`epubPageLayoutButton`), `utils/epub_page_layout.dart`, `test/epub_page_layout_test.dart`; 130/130 tests; probado en Chromium/Epub.js con *La bailarina cuántica*: alterna 800 px/1 columna ↔ 1200 px/doble y conserva CFI; build Windows release OK; solo escritorio (botón oculto en móvil; Linux clásico D-10 sigue en scroll continuo) |
| 2026-12-16 | Asistente | — | Selección de fuente en EPUB: menú «Fuente» con **Fuente del libro** (respeta CSS/fuentes originales) + Georgia, Times New Roman, Arial, Verdana, Trebuchet MS y Courier New (pilas con fallbacks Windows/Linux/macOS); preferencia persistente `epubFontFamily`; se aplica en caliente en Epub.js (todas las vistas y capítulos nuevos, sin perder CFI) y en el lector clásico/Linux | `d5fd0c8` | `assets/epub_reader/reader.js` (`applyUserFontToDocument`/`setFontFamily`), `epubReader.dart`, `legacyEpubReader.dart`, `utils/epub_font_options.dart`, `widgets/epub_font_menu_button.dart`, `test/epub_font_options_test.dart`; 134/134 tests Windows+Linux; analyze sin errores; builds Windows release, Linux release y Android debug OK; probado en Chromium/Epub.js con *La bailarina cuántica*: Times New Roman del libro → Courier → restaurar Times New Roman |
| 2026-12-16 | Asistente | — | Barra de progreso de lectura a lo largo de toda la navbar en todos los lectores: widget compartido `ReaderProgressBar` en `AppBar.bottom` (EPUB activo con `_progress`, PDF por página, CBZ/CBR por página, audiolibros por tiempo y EPUB clásico/Linux con progreso aproximado capítulo+scroll) | `8e600ac` | `widgets/reader_progress_bar.dart`, `utils/reading_progress.dart`, `epubReader.dart`, `legacyEpubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `audiobookReader.dart`, `test/reader_progress_bar_test.dart`; 139/139 tests Windows+Linux; analyze sin errores; builds Windows release, Linux release y Android debug OK; barra verificada a ancho completo en 360/1280/1920 px |
| 2026-12-16 | Asistente | 4 | E4-T1 — Alcance congelado del MVP del plugin (subrayados, notas y marcadores; crear/editar/borrar lógico/listar/sync incremental; sin exportar/compartir/etiquetas/estadísticas) | `e295afd` | `docs/plugin-mvp.md` (repo externo); D-04 aplicada |
| 2026-12-16 | Asistente | 4 | E4-T2 — Proyecto de plugin Jellyfin 12.x en .NET 10: `BasePlugin`, DI, manifiestos `plugin.xml`/`meta.json` y proyecto de tests | `e295afd` | repo externo `plugin/`; `dotnet test` 6/6; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 4 | E4-T3 — Controlador REST autenticado `/Jellybris/Annotations` (`GET`, `POST` upsert, `PUT {id}`, `DELETE {id}`, `POST Sync`), `UserId` desde claim, validación de acceso al `itemId`, tombstones y sync incremental | `e38e876` | repo externo `Controllers/AnnotationsController.cs`, `Models/AnnotationDtos.cs`, `docs/plugin-api.md`, tests (10 pruebas); `dotnet test` 26/26 |
| 2026-12-16 | Asistente | 4 | E4-T4 — Almacenamiento SQLite en `<DataPath>/Jellybris/annotations.db` con migraciones `user_version`, índices, WAL, backups online e integrity check | `e38e876` | repo externo `Services/IAnnotationStore.cs`, `Services/SqliteAnnotationStore.cs`, `docs/plugin-storage.md`, tests (8 pruebas); `dotnet test` 26/26 |
| 2026-12-16 | Asistente | 4 | Extracción del plugin a repositorio propio: https://github.com/Amaru221/Jellyfin.Plugin.Jellybris (código, tests, docs y LICENSE); eliminado `plugin/` y `docs/plugin-*.md` de JellyBris; referencias actualizadas | `8ed1158` | Repositorio externo publicado (commit inicial `5671c81`); `dotnet test` 26/26 y build Release OK allí |
| 2026-12-16 | Asistente | 4 | E4-T5 — Validación/seguridad del plugin: `AnnotationValidator`, límites, errores estructurados `ApiErrorResponse`, normalización de UUIDs y pruebas unitarias/de integración con SQLite real | `d5612c1` (repo plugin) | repo externo `Validation/AnnotationValidator.cs`, `Models/ApiErrorResponse.cs`; 38/38 tests; build Release OK |
| 2026-12-16 | Asistente | 4 | E4-T11 — Empaquetado y publicación del plugin: ZIP instalable, `.sha256`, `manifest.json` de repositorio Jellyfin, guía de instalación y release `v0.1.0.0` | `6307823` (repo plugin) | repo externo `scripts/package_plugin.ps1`, `docs/plugin-installation.md`, `manifest.json`; release https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.1.0.0; 38/38 tests y build OK |
| 2026-12-16 | Asistente | 4 | E4-T6 — `AnnotationApi` en Flutter: cliente Dio con sesión Jellyfin, DTOs/mapping `BookAnnotation`, sync incremental y detección de plugin ausente | `f2d53f5` | `lib/models/annotation_dto.dart`, `lib/services/annotation_api.dart`, `docs/plugin-client.md`, `test/annotation_api_test.dart` (9 pruebas) |
| 2026-12-16 | Asistente | 4 | E4-T7/E4-T8 — Cola local-first, motor de sincronización pull-first/push-second, cursores incrementales, fusión por `updatedAt`+`revision`, copias de conflicto, tombstones, backoff y recuperación de conectividad | `ac6feb7` | `lib/services/book_annotation_repository.dart`, `annotation_sync_queue.dart`, `annotation_sync_engine.dart`, `annotation_sync_service.dart`, `docs/plugin-sync.md`; tests (4+6+6) |
| 2026-12-16 | Asistente | 4 | E4-T9/E4-T10 — Modo degradado e integración UI: controlador de estado, banner/snackbar con reintento, hooks login/libro/cambios locales y panel de notas conectado | `58e3853` | `lib/services/annotation_sync_controller.dart`, `lib/widgets/annotation_sync_banner.dart`, `annotations_panel.dart`, lectores y login; `docs/plugin-sync-ui.md`; 145/145 tests en rama |
| 2026-12-16 | Asistente | 4 | Integración de E4 en `main`: merge de la rama E4 con `origin/main`, resolución de conflictos y verificación conjunta en Windows | `e5a8535` / merge posterior | `flutter test` 168/168; `flutter analyze lib` sin errores; `flutter build windows --release` OK; sin cambios en el repo del plugin |
| 2026-12-16 | Asistente | - | Colores de lectura personalizables en EPUB: botón «Colores de lectura» con presets adaptados (Blanco, Sepia, Crema, Papel, Verde salvia, Azul nube, Gris nube, Noche, Sepia oscuro, Negro) y selección independiente de fondo/texto desde paletas curadas; opción «Tema de la app» para volver al comportamiento original; contraste automático de enlaces/check; preferencias persistentes `epubReaderBackgroundColor`/`epubReaderTextColor`; aplicado en caliente en Epub.js y en el lector clásico/Linux | `b164f74` | `assets/epub_reader/reader.js` (`applyReadingColorsToDocument`/`setReadingColors`), `epubReader.dart`, `legacyEpubReader.dart`, `utils/epub_reader_colors.dart`, `widgets/epub_reading_colors_dialog.dart`, `test/epub_reader_colors_test.dart`; 181/181 tests Windows+Linux; analyze sin errores; builds Windows release, Linux release y Android debug OK; probado en Chromium/Epub.js con *La bailarina cuántica*: Sepia/Noche aplican fondo y texto en contenido y margen exterior, y «Tema de la app» restaura el tema original |
| 2026-12-16 | Asistente | — | Release `v2.3.0` (`2.3.0+4`): Windows ZIP + instalador autónomo, Android APK release firmado, Linux `.tar.gz` + `.deb` y checksums SHA-256 | `89ddb01` | Publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.3.0 con 10 assets (`Jellybris-Windows-x64.zip` 26,4 MB, `Jellybris-Setup-Windows-x64.exe` 26,5 MB, `Jellybris-Android.apk` 54,7 MB, `Jellybris-Linux-x64.tar.gz` 20,0 MB, `jellybris_2.3.0+4_amd64.deb` 16,6 MB y sus `.sha256`); `flutter test` 181/181 en Windows y Linux; `flutter analyze lib` sin errores; builds release Windows/Android/Linux OK |
| 2026-12-16 | Asistente | — | Instalador autónomo de Windows: `scripts/JellybrisInstaller.cs` (WinForms .NET Framework 4.x) incrusta el ZIP y lo instala en `%LOCALAPPDATA%\Programs\Jellybris`, crea accesos directos y opcionalmente abre la app; `scripts/package_windows.ps1` genera `Jellybris-Setup-Windows-x64.exe` + `.sha256` y retira el antiguo `.exe` suelto; modo `/silent` para pruebas | `53b3505` | `scripts/JellybrisInstaller.cs`, `scripts/package_windows.ps1`, `README.md`, `docs/updates.md`; instalador de 26,5 MB compilado y probado en modo silencioso (extrae `jellybris.exe`, `audioplayers_windows_plugin.dll`, `data/tools/7z.exe` y scripts); asset actualizado en la release `v2.3.0` junto con el ZIP y sus `.sha256` |
| 2026-12-16 | Asistente | — | Fix lector EPUB móvil: swipe táctil para pasar página (eventos táctiles en el iframe y sin bloqueo nativo Android), progreso real generando `book.locations` y barra actualizada al pasar páginas, eliminados los botones de atajos de teclado de las navbars; navbar inferior en móvil/ventanas estrechas con navegación anterior/siguiente, tamaño de fuente +/- y resto de acciones, manteniendo arriba capítulo, volver, índice y barra de progreso; menús de texto/fuente/colores compactos y responsive | `31cd960` | `assets/epub_reader/reader.js`, `epubReader.dart`, lectores sin botón de atajos, `utils/epub_font_options.dart`, `utils/epub_page_layout.dart`, `widgets/epub_font_menu_button.dart`, `widgets/epub_reading_colors_dialog.dart`, `test/mobile_reader_fixes_test.dart`, `test/epub_mobile_layout_test.dart`; 193/193 tests Windows+Linux; analyze sin errores; builds Windows release, Linux release y Android debug OK; probado en Chromium/Epub.js: swipe izquierda/derecha cambia CFI, porcentaje avanza y escala de fuente 100→140→100 |
| 2026-12-16 | Asistente | — | Fix progreso al abrir un libro: eliminado el suelo artificial de 1 % en EPUB activo y clásico; el lector clásico/Linux ahora guarda el progreso real calculado por capítulo/scroll en lugar de marcar 1 % al entrar | `62b0b83` | `epubReader.dart` (`_saveProgress`), `legacyEpubReader.dart` (`_updateChapter` con `progressPercent`), `test/mobile_reader_fixes_test.dart`; 194/194 tests; analyze sin errores |
| 2026-12-16 | Asistente | — | Release `v2.3.1` (`2.3.1+5`): fixes móviles del lector EPUB (swipe táctil, progreso real, navbar inferior con navegación y tamaño de fuente, menús responsive), eliminación del 1 % read artificial, UUID válidos para anotaciones e instalador autónomo de Windows; Windows ZIP + Setup EXE, Android APK release firmado, Linux `.tar.gz` + `.deb` y checksums SHA-256 | `4d216b0` | Publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.3.1 con 10 assets (`Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.3.1+5_amd64.deb` y sus `.sha256`); `flutter test` 194/194 en Windows y Linux; `flutter analyze lib` sin errores; builds release Windows/Android/Linux OK |
| 2026-12-16 | Asistente | 6 | E6-T1 — Reading Progress Sync (3 niveles + conflicto 409): `GET/PUT /Jellybris/Progress/{itemId}` autenticado con `UserId` desde claims y control de acceso al `itemId`, DTOs de progreso (universal, página y capítulo), validación centralizada, `IReadingProgressStore` en SQLite con migración v2 e índices `(UserId, ItemId)`/`UpdatedAt`, conflicto `409` con el estado actual sin sobrescribir | `a8eb68a` (repo plugin) | repo externo `Controllers/ProgressController.cs`, `Models/ReadingProgressDtos.cs`, `Models/ReadingProgressRecord.cs`, `Services/IReadingProgressStore.cs`, `Services/SqliteAnnotationStore.cs`, `Validation/ReadingProgressValidator.cs`, `docs/plugin-progress.md`; 60/60 tests; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 6 | E6-T2 — Batch Progress Sync (`PUT /Jellybris/Progress/batch`): hasta 100 libros por petición, validación de límite/`itemId` inválidos o duplicados, control de acceso atómico, detección de conflictos `lastReadAt` por elemento sin perder cambios válidos y escritura transaccional (`UpsertProgressBatchAsync`) con respuesta `applied`/`conflicts`/`results` | `ee0afe4` (repo plugin) | repo externo `Controllers/ProgressController.cs`, `Models/ReadingProgressDtos.cs`, `Services/IReadingProgressStore.cs`, `Services/SqliteAnnotationStore.cs`, `Validation/ReadingProgressValidator.cs`, `docs/plugin-progress.md`, `docs/plugin-storage.md`; 70/70 tests; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 6 | E6-T3 — Client Data Blobs: blobs JSON opacos por usuario/libro (`GET/PUT /Jellybris/Blobs/{itemId}` y `PUT /Jellybris/Blobs/batch`), almacenamiento literal sin inspección semántica, límite 64 KiB UTF-8, prohibición de secretos documentada, validación de JSON/`data`/`deviceId`, conflicto `409` por `updatedAt` y conflictos por elemento en batch, migración SQLite v3 con `ClientDataBlobs` e índices | `3453b91` (repo plugin) | repo externo `Controllers/BlobsController.cs`, `Models/ClientDataBlobDtos.cs`, `Models/ClientDataBlobRecord.cs`, `Services/IClientDataBlobStore.cs`, `Services/SqliteAnnotationStore.cs`, `Validation/ClientDataBlobValidator.cs`, `docs/plugin-blobs.md`, `docs/plugin-storage.md`; 100/100 tests; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 6 | E6-T4 — Reading Sessions: `POST /Jellybris/Sessions/start`, `/{sessionId}/heartbeat` y `/{sessionId}/end` autenticados con `UserId` desde claims y control de acceso al libro, estados `active`/`ended`/`timed_out`, duración en segundos, heartbeat `409` sobre sesión cerrada, `end` idempotente, migración SQLite v4 con `ReadingSessions`, tarea programada de Jellyfin `CloseInactiveReadingSessionsTask` (trigger cada minuto) que cierra sesiones inactivas y `PluginConfiguration.InactiveSessionTimeoutMinutes` configurable (30 min por defecto, rango 1..10080) | `2321062` (repo plugin) | repo externo `Controllers/SessionsController.cs`, `Models/ReadingSessionDtos.cs`, `Models/ReadingSessionRecord.cs`, `Models/ReadingSessionStatus.cs`, `Services/IReadingSessionStore.cs`, `Services/ReadingSessionTimeoutProvider.cs`, `Services/SqliteAnnotationStore.cs`, `Configuration/PluginConfiguration.cs`, `Tasks/CloseInactiveReadingSessionsTask.cs`, `Validation/ReadingSessionValidator.cs`, `docs/plugin-sessions.md`, `docs/plugin-storage.md`; 121/121 tests; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 6 | E6-T5 — Reading Statistics: `GET /Jellybris/Statistics` autenticado de solo lectura por usuario; agregación de sesiones + progreso con duración efectiva (activas hasta `lastActivityAt`), tiempo total, número de sesiones, libros terminados, días activos, media diaria redondeada, racha actual (hoy/ayer) y racha más larga, desglose de los últimos 30 días UTC y tiempo por libro ordenado; `ReadingStatisticsService`/`ReadingStatisticsCalculator` y consultas `ListSessionsAsync`/`CountFinishedBooksAsync` | `119536e` (repo plugin) | repo externo `Controllers/StatisticsController.cs`, `Models/ReadingStatisticsDtos.cs`, `Services/ReadingStatisticsService.cs`, `Services/ReadingStatisticsCalculator.cs`, `Services/IReadingProgressStore.cs`, `Services/IReadingSessionStore.cs`, `Services/SqliteAnnotationStore.cs`, `docs/plugin-statistics.md`, `docs/plugin-storage.md`; 130/130 tests; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 6 | E6-T6 — Integración offline-first en Flutter: `ReadingSyncApi` (progreso individual/batch, blobs individual/batch, sesiones `start`/`heartbeat`/`end`, estadísticas) con mapeo de `409` y plugin ausente; DTOs; persistencia Isar (`ReadingProgressLocal`, `ClientDataBlobLocal`) y cola de pendientes; motor de sincronización en login/apertura de libro/cambios/conectividad con fusión sin pérdida de progreso y blobs JSON; lectura de progreso remoto aplicada a `Entry` al abrir; tracking de sesiones en EPUB activo/clásico, PDF, CBZ/CBR y audiolibros; banner de estado y pantalla «Progreso y estadísticas de lectura» en Ajustes con modo degradado | `9c771be` | `lib/models/reading_sync_dto.dart`, `lib/models/reading_sync_local.dart/.g.dart`, `lib/services/reading_sync_{api,repository,merge,engine,service,controller}.dart`, `lib/services/reading_session_tracker.dart`, `lib/widgets/reading_sync_status_banner.dart`, `lib/screens/reading_statistics_screen.dart`, hooks en `lib/main.dart`, `loginScreen.dart`, `readingScreen.dart`, lectores y `settingsScreen.dart`, `docs/plugin-reading-sync.md`; `flutter test` 227/227; `flutter analyze lib` sin errores |
| 2026-12-16 | Asistente | 6 | E6-T7 (parcial) — Empaquetado, documentación y releases: plugin `0.2.0.0` (versión/descripciones en csproj/`Plugin.cs`/`plugin.xml`/`meta.json`/`manifest.json`/script de empaquetado), test de integración real SQLite con dos dispositivos/aislamiento/conflictos offline (`132/132` tests), ZIP + SHA-256 y release `v0.2.0.0` del plugin; app `v2.4.0` (`2.4.0+6`) con README actualizado (funcionalidades, instalación Windows/Android/Linux, plugin y sincronización), `docs/linux-packaging.md` y 10 assets publicados (Windows ZIP/Setup EXE, Android APK, Linux tar.gz/.deb y `.sha256`); `flutter test` 227/227 en Windows y Linux; builds release Windows/Android/Linux OK | `a6d3049` (repo plugin) / `50ac499` (app) | releases https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.2.0.0 y https://github.com/Amaru221/Jellybris/releases/tag/v2.4.0; pendiente validación E2E contra Jellyfin 12.4 real/Docker (sin imagen `12.4.0` disponible) |
| 2026-12-16 | Asistente | 7 | E7-T1 — Centro de conflictos de anotaciones: colección Isar `AnnotationConflict` con snapshots local/remoto, registro desde `AnnotationSyncEngine`, pantalla lado a lado responsive (libro, tipo, fecha, estado), acciones conservar local / conservar remota / conservar ambas / marcar resuelto con cola y reintento de subida, indicador de conflictos en Configuración y badge en panel de anotaciones | `fab2313` | `lib/models/annotation_conflict.dart/.g.dart`, `lib/services/annotation_conflict_repository.dart`, `lib/screens/annotation_conflicts_screen.dart`, `lib/services/annotation_sync_{engine,queue,controller}.dart`, `lib/services/book_annotation_repository.dart`, `lib/main.dart`, `settingsScreen.dart`, `annotations_panel.dart`, `docs/annotation-conflicts.md`; `flutter test` 239/239; `flutter analyze lib` sin errores |
| 2026-12-16 | Asistente | 7 | E7-T2 — Búsqueda global de anotaciones: consulta offline en Isar con búsqueda por nota/texto seleccionado/título del libro, filtros por tipo/color/formato/fecha/estado de sincronización, orden configurable, paginación con total/hasMore, contador, pantalla responsive accesible desde Configuración y panel de anotaciones, y salto directo a `ReadingScreen` con `initialPage`/`initialCfi` soportado por EPUB activo/clásico, PDF y CBZ/CBR | `a0f8624` | `lib/services/annotation_search.dart`, `lib/services/book_annotation_repository.dart`, `lib/screens/annotations_search_screen.dart`, `lib/screens/readingScreen.dart`, lectores, `settingsScreen.dart`, `annotations_panel.dart`, `docs/annotation-search.md`; `flutter test` 245/245; `flutter analyze lib` sin errores |
| 2026-12-16 | Asistente | 7 | E7-T3 — Exportar/importar anotaciones y backup de usuario: exportación de todas o seleccionadas en JSON versionado, Markdown y CSV; importación con vista previa (nuevas/existentes/conflictos), estrategias addNewOnly/updateExisting/keepBothOnConflict y reintento de sincronización; backup/restore JSON y ZIP opcional con portadas, notas e integridad SHA-256 obligatoria por archivo/portada; pantalla accesible desde Configuración con selectores de archivo/portada | `15d5f99` | `lib/services/annotation_transfer_service.dart`, `lib/services/library_backup_service.dart`, `lib/utils/annotation_codec.dart`, `lib/screens/annotation_backup_screen.dart`, `settingsScreen.dart`, `docs/annotation-transfer-backup.md`; `flutter test` 255/255; `flutter analyze lib` sin errores |
| 2026-12-16 | Asistente | 7 | E7-T4 — Diagnóstico avanzado de sincronización: informe de salud con última sincronización, pendientes por libro (anotaciones/progreso/blobs), conflictos, errores recientes con código y fecha, estado de sesión (servidor/usuario/sesión de lectura) y plugin, causas accionables mapeadas desde fases/códigos de error, botones Sincronizar ahora y reintento por libro, acceso desde Configuración y pruebas de servicio/pantalla/controladores | `66aa896` | `lib/models/sync_error_record.dart`, `lib/services/sync_diagnostics_service.dart`, `lib/screens/sync_diagnostics_screen.dart`, `annotation_sync_controller.dart`, `reading_sync_controller.dart`, `settingsScreen.dart`, `docs/sync-diagnostics.md`; `flutter test` 270/270; `flutter analyze lib` sin errores |
| 2026-12-16 | Asistente | 7 | E7-T5 — Sincronizar ajustes del lector mediante Client Data Blobs: modelo `ReaderSettings` (dirección, fuente/tamaño, colores, vista simple/doble, velocidad de audio), servicio y controlador con blob global reservado y blobs por libro, migración desde SharedPreferences, resolución de conflictos por `updatedAt`, fallback local y modo degradado, integración en lectores EPUB activo/clásico, PDF, CBZ/CBR, audiolibros y Configuración; plugin `0.2.1.0` con `GlobalSettingsItemId` accesible sin ítem de biblioteca y release v0.2.1.0 | `6b9861b` | `lib/models/reader_settings.dart`, `lib/services/reader_settings_{sync_service,controller}.dart`, lectores, `AudioPlayerWidget.dart`, `loginScreen.dart`, `settingsScreen.dart`, `sync_diagnostics_screen.dart`, `test/reader_settings_sync_test.dart`, `docs/reader-settings-sync.md`; plugin `BlobsController.cs`, tests y release; `flutter test` 284/284; `flutter analyze lib` sin errores; plugin 133/133 |
| 2026-12-16 | Asistente | 7 | E7-T6 - Panel de administración y diagnóstico del plugin: página embebida en dashboard (`IHasWebPages` + `configPage.html`), API `/Jellybris/Admin` con `RequiresElevation` (Status/Configuration/Backup/Restore), estado/versión/ABI y runtime .NET, toggles de módulos con `503 module_disabled`, límites configurables aplicados en anotaciones/progreso/blobs, timeout de sesiones, diagnóstico SQLite (tamaño BD+WAL/SHM, esquema, integridad y recuentos), backup consistente base64+SHA-256 y restore validado con migración; release plugin v0.2.2.0 | `46d716d` (repo plugin) | repo plugin: `AdminController.cs`, `AdminDtos.cs`, `IAdminStore.cs`, `PluginConfigurationStore.cs`, `PluginConfiguration.cs`, `Plugin.cs` (`IHasWebPages`), `Configuration/configPage.html`, `SqliteAnnotationStore.cs`, controladores/validadores con módulos y límites, `PluginInfoService.cs`, DI, `docs/plugin-admin.md`; plugin 142/142 tests; release https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.2.2.0 |

| 2026-12-16 | Asistente | - | Release `v2.4.3` (`2.4.3+9`): fixes de fondo EPUB al cambiar de capítulo, títulos reales en estadísticas, actualizador Windows y sincronización pendiente por IDs canónicos | - | `assets/epub_reader/{reader.js,reader.css}`, `lib/utils/item_id.dart`, `reading_sync_repository/engine/controller.dart`, `annotation_sync_engine/controller.dart`, `book_annotation_repository.dart`, `update_installer.dart`, `reading_statistics_screen.dart`; tests nuevos de IDs canónicos, migración y estadísticas; `flutter test` 292/292; `flutter analyze lib` sin errores; release `v2.4.3` publicada con Windows ZIP/Setup y Linux `.tar.gz`/`.deb` + SHA-256; build Linux Docker OK; app `2.4.3+9` instalada y migración/sincronización verificadas contra los datos de prueba (1 fila canónica, `dirty=0`); APK Android no publicado (el build release agotó el tiempo) |

| 2026-12-16 | Asistente | 7 | E7-T7 - Integración, pruebas, documentación y release de Etapa 7: prueba de integración sobre Isar real (conflicto + keepBoth, búsqueda global, exportación/importación JSON/MD/CSV y backup/restore con integridad), README actualizado con novedades Etapa 7/panel admin/docs y versión `2.4.4+10`, `docs/linux-packaging.md` y plugin de referencia `0.2.2.0`; suite Flutter 293/293, `flutter analyze lib` sin errores, plugin 142/142; builds release Windows (ZIP+Setup), Android (APK firmado) y Linux (tar.gz+.deb) con Docker; release `v2.4.4` publicada con 10 assets y SHA-256 | `514b2c8` | `test/etapa7_integration_test.dart`, `README.md`, `docs/linux-packaging.md`, `docs/sync-diagnostics.md`, `pubspec.yaml`; release https://github.com/Amaru221/Jellybris/releases/tag/v2.4.4 |
| 2026-12-17 | Asistente | 8 | E8-T1 — Descargas reanudables, cola persistente con prioridad/concurrencia, pausa/reanudar/cancelar, `Range`/`If-Range`, reintentos con backoff, integridad (tamaño/firma/SHA-256), preparación compartida y UI en Descarga/Descargas | `bdbdc9c` | `lib/services/download_manager.dart`, `download_preparer.dart`, `downloaderScreen.dart`, `downloadsScreen.dart`, `main.dart`, `docs/downloads.md`, `test/download_manager_test.dart` (12 pruebas) |
| 2026-12-17 | Asistente | 8 | E8-T2 — TTS para EPUB/PDF: `TtsEngine`/`TtsController`, `flutter_tts` 4.2.5 vendorizado para AGP 9, panel con capítulo/página/selección, voz/idioma/velocidad, controles y mini barra, acción en menús EPUB/PDF, degradación clara en Linux | `bdbdc9c` | `lib/services/tts_service.dart`, `lib/widgets/tts_panel.dart`, `epubReader.dart`, `pdfReader.dart`, `assets/epub_reader/reader.js` (`getChapterText`), `third_party/flutter_tts`, `docs/reading-aids.md`, `test/tts_service_test.dart`, `test/tts_panel_test.dart` |
| 2026-12-17 | Asistente | 8 | E8-T3 — Diccionario/traducción/Wikipedia al seleccionar texto: servicio con caché opcional, errores offline, privacidad, diálogo con idiomas y conmutadores, acciones en EPUB/PDF/EPUB clásico y tarjeta en Configuración | `bdbdc9c` | `lib/services/reading_lookup_service.dart`, `lib/widgets/lookup_dialog.dart`, lectores, `settingsScreen.dart`, `docs/reading-aids.md`, `test/reading_lookup_service_test.dart`, `test/lookup_dialog_test.dart`, `test/reading_aids_integration_test.dart` |
| 2026-12-17 | Asistente | — | Release `v2.5.0` (`2.5.0+12`): Windows ZIP + Setup EXE, Android APK release firmado, Linux `.tar.gz` + `.deb` y checksums SHA-256; README actualizado en inglés con novedades de Etapa 8 y versión | `bdbdc9c` (+ commit de documentación de Etapa 8) | 10 assets en https://github.com/Amaru221/Jellybris/releases/tag/v2.5.0; `flutter test` 342/342; `flutter analyze lib` sin errores; builds release Windows/Android/Linux (Docker) correctas |
| 2026-12-17 | Asistente | 8 | E8-T4 — Integración, pruebas, documentación y release de Etapa 8: docs `downloads.md`/`reading-aids.md`, README EN actualizado, versión `2.5.0+12`, `third_party/README.md`, workflow_state actualizado y release `v2.5.0` | `bdbdc9c` | `flutter test` 342/342; `flutter analyze lib` sin errores; `Jellybris-Windows-x64.zip` (25,8 MB), `Jellybris-Setup-Windows-x64.exe` (25,9 MB), `Jellybris-Android.apk` (53,8 MB), `Jellybris-Linux-x64.tar.gz` (20 MB) y `jellybris_2.5.0+12_amd64.deb` (17 MB) + `.sha256`; package Windows y Linux (Docker) correctos |
| 2026-12-17 | Asistente | 8 | Fix TTS v2.5.1 — Extracción de capítulos EPUB por callback (`requestChapterText`/`onChapterText` + `Completer`, caché y fallback síncrono `getCurrentChapterText`) para evitar `"{}"`; modo audiolibro con `sanitizeTextForSpeech` y `splitTextForTts` por párrafos/frases (sin puntuación, comillas, símbolos, URLs; números y abreviaturas normalizados); aviso de modo audiolibro en el panel; versión `2.5.1+13` y release `v2.5.1` con 10 assets | `0b42d0e` | `assets/epub_reader/reader.js`, `lib/screens/readingScreens/epubReader.dart`, `lib/services/tts_service.dart`, `lib/widgets/tts_panel.dart`, `docs/reading-aids.md`, `test/tts_service_test.dart`, `test/tts_panel_test.dart`, `test/reading_aids_integration_test.dart`; `flutter test` 351/351; `flutter analyze lib` sin errores; builds release Windows/Android/Linux (Docker) correctas; release https://github.com/Amaru221/Jellybris/releases/tag/v2.5.1 |
| 2026-12-17 | Asistente | 8 | UX lectura v2.5.2 — `TtsUtterance` con pausas de coma/punto y coma/frase/párrafo y espera en `TtsController`; resaltado de la frase actual y avance automático de páginas en EPUB (`jb-tts-highlight`, `ttsHighlightSentence`, `makeTtsHighlightVisible`) y PDF (`tts_text_highlight.dart`, overlay ámbar, `onActivate`); barra de progreso como loader indeterminado en los 5 lectores; eliminado el bloqueo del progreso al 99 % (`math.max` en EPUB y `clampedProgress >`) permitiendo bajar al volver al inicio; títulos reales en conflictos de anotaciones resolviendo GUID compacto/canónico; traducciones ES en Continuar leyendo, ficha y edición (ARB en/es/es_US + gen-l10n); `download_manager` sin carrera de borrado en Windows; versión `2.5.2+14` y release `v2.5.2` con 10 assets | `544863c` | `lib/services/tts_service.dart`, `lib/utils/tts_text_highlight.dart`, `assets/epub_reader/reader.js`, lectores, `reader_progress_bar.dart`, `annotation_conflicts_screen.dart`, `continueReadingScreen.dart`, `infoScreen.dart`, `EditScreen.dart`, ARB, `docs/reading-aids.md`, README, tests; `flutter test` 367/367; `flutter analyze lib` sin errores; builds release Windows/Android/Linux (Docker) correctas; release https://github.com/Amaru221/Jellybris/releases/tag/v2.5.2 |
| 2026-12-20 | Asistente | 10 | E10-T1..E10-T6 (cliente) — Sistema de logros: 84 tarjetas (80 base + 4 nuevas), rarezas y marcos geométricos, contador/barra y fases bloqueadas, catálogo/JSON, modelos Isar por perfil, servicio de métricas/eventos, hooks en lectores/TTS/diccionario/Wikipedia/valoraciones/anotaciones/favoritos/colecciones, metadatos Jellyfin ampliados, expositor en Estadísticas, pantalla de logros, popup de celebración estilo Reddit y sincronización cliente por blobs (logros + valoraciones) con fusión monotónica. Assets WebP en `assets/badges/` (23,8 MB → 2,3 MB) | — | `lib/data/achievements_catalog.dart`, `lib/models/achievement*.dart`, `lib/services/achievement_*.dart`, `lib/widgets/achievement_*.dart`, `rarity_frame_painter.dart`, `lib/screens/achievements_screen.dart`, `docs/achievements.md`, `test/achievements_test.dart`; `flutter test` 428/428; `flutter analyze lib` sin errores; pendientes: whitelist de GUIDs en plugin externo y builds/release (E10-T7) |
| 2026-12-20 | Asistente | 10 | Marcos definitivos (D-18), 13 iconos nuevos (D-19) y plugin 0.2.5.0 (D-20): `RarityFramePainter` con Heráldico/Radiante/Cristal/Arcano y efectos animados con reloj compartido; 13 PNG nuevos convertidos a WebP en `assets/badges/` y asignados en catálogo/preview; plugin externo actualizado con GUIDs reservados de logros/valoraciones, 150/150 tests y release `v0.2.5.0` | — (plugin `0bbb35b` / tag `v0.2.5.0`) | `lib/widgets/rarity_frame_painter.dart`, `lib/widgets/achievement_badge.dart`, `lib/data/achievements_catalog.dart`, `assets/badges/*.webp`, `tool/achievements_preview/*`; `flutter test` 428/428; plugin release https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.2.5.0 |

### Próxima tarea recomendada al retomar

✅ Etapa 8 completada (app `v2.5.2` / `2.5.2+14` y plugin `0.2.3.0`). Pendientes externos: E4-T12/E5-T9 (validación E2E contra Jellyfin 12.4 real; la imagen Docker `12.4.0` no está disponible) y E3-T5 (compilación macOS/iOS con Xcode). Etapa 9 completada: app v2.6.0 (2.6.0+16) y plugin 0.2.4.0; pendientes externos E4-T12/E5-T9 y E3-T5.

🛠️ **Etapa 10 — Sistema de logros:** implementación cliente completada (E10-T1..E10-T4, E10-T6). Pendientes: whitelist de GUIDs de logros/valoraciones en el plugin externo `Jellyfin.Plugin.Jellybris` (E10-T5) y builds/release (E10-T7). Ver `docs/achievements.md`.

---

## 15. Plantilla de actualización para el agente

Al completar una tarea:

1. Marcar `[x]` la tarea (o `[~]` si queda parcial, explicando qué falta).
2. Si se tomó una decisión: actualizar su fila en `Decisiones pendientes` (Estado: `Tomada`) y añadir fila en `Registro de decisiones`.
3. Añadir fila en `Registro de progreso`.
4. Actualizar el estado de la etapa en `Veredicto por etapa` si cambia el porcentaje.
5. Ejecutar `flutter analyze lib` y `flutter test`; en cambios comunes, comprobar también `flutter build windows --release` y `flutter build linux --release` (en WSL/CI). Anotar cualquier fallo conocido.
6. Commit con mensaje `[Etapa X] <descripción> (Tarea E...-T...)` y push a `origin/main` si el usuario lo indica.

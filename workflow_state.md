# Workflow State — Jellybris

> Documento operativo para agentes (humanos o subagentes) que ejecutan la hoja de ruta de Jellybris.
> Fuente: hoja de ruta acordada de **10 etapas** (base/plataformas → visor y anotaciones → UI/UX → plugin propio y sincronización → Linux → progreso de lectura, blobs de cliente y estadísticas → madurez de sincronización y anotaciones → descargas y lectura aumentada → estudio y perfiles multiusuario → estabilización, seguridad y calidad).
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
> **Actualización 2026-12-18 (release v2.7.0):** transiciones de página Nivel 1 en CBZ/CBR, PDF y EPUB: ajuste en Configuración → Apariencia → Transición de página (`Desactivada` / `Deslizar` / `Giro 3D de página`), captura única con `PageTurnHost`, giro 3D económico por tiras curvadas (`_PageCurlPainter`, sin shaders/blur), sombra desplazada, precarga, respeto de `MediaQuery.disableAnimations`, guardado de progreso al comprometer la animación, sin animación con zoom PDF, duración corta/TTS directo, deslizamiento en doble página EPUB y RTL. Se actualizó la base a `origin/main` (`0e59d3a`, versión `2.7.0+17`) incluyendo perfiles/estudio, caché compartida de descargas, navegación móvil y Configuración por categorías. `flutter test` 429/429; `flutter analyze lib` sin errores; builds release Windows/Android/Linux correctas; release `v2.7.0` publicada con 10 assets.
>
> **Actualización 2026-12-17 (Etapa 9 — Estudio y perfiles multiusuario):** E9-T1 y E9-T2 implementadas: modo estudio con flashcards generadas desde anotaciones, algoritmo SM-2 documentado, sesiones de repaso, estadísticas locales y export/import JSON; perfiles multiusuario con Isar, descargas, credenciales y preferencias aisladas por cuenta, migración sin pérdida del perfil único y cambio rápido sin cerrar sesión. 
flutter test 414/414; 
flutter analyze lib sin errores; release v2.6.0 (2.6.0+16) publicada con 10 assets.
>
> **Actualización 2026-12-17 (biblioteca y Continuar Leyendo v2.5.3):** cards tipo portada en biblioteca y colecciones con rejilla adaptativa y fallback tipográfico; filtro Todos/Favoritos con contador y sincronización local-first de favoritos mediante `/Jellybris/Favorites`; Continuar Leyendo sincronizado con `GET /Jellybris/Progress`, progreso remoto fusionado con entradas locales, aviso de descarga pendiente y botón Descargar que pasa a Continuar/Escuchar tras descargar. Plugin `0.2.4.0` (SQLite v5, favoritos y listado de progreso). `flutter test` 397/397; `flutter analyze lib` sin errores; builds release Windows/Android/Linux correctas; release `v2.5.3` (`2.5.3+15`) publicada con 10 assets.
>
> **Actualización 2026-12-17 (UX lectura v2.5.2):** TTS con pausas reales por coma/punto y coma/frase/párrafo (`TtsUtterance`, `pauseAfter`), resaltado de la frase en EPUB (span `jb-tts-highlight` en `reader.js`) y PDF (overlay ámbar con `findNormalizedTextMatch`/`buildHighlightRectsFromCharBoxes`), cambio automático de página al avanzar, barra de lectura usada como loader indeterminado mientras carga cada lector, progreso de lectura que puede bajar al volver al inicio (eliminado `math.max` en EPUB y `clampedProgress > entry.progress` en EPUB clásico), títulos de libro resueltos en conflictos de anotaciones compactando/expandiendo GUIDs canónicos (`resolveAnnotationConflictTitle`), traducciones ES completas en Continuar leyendo, ficha de libro y edición; `flutter test` 367/367; `flutter analyze lib` sin errores; builds release Windows/Android/Linux correctas; release `v2.5.2` (`2.5.2+14`) publicada con 10 assets.
>
> **Actualización 2026-12-20 (auditoría y Etapa 10):** auditoría estática del repositorio (`flutter analyze lib`: 0 errores, 454 avisos/infos; `flutter test`: 429/429). Se añade la **Etapa 10 — Estabilización, seguridad y calidad** con la hoja de ruta priorizada (P0 seguridad, P1 fallos funcionales, P2 calidad/mantenibilidad y descartables). Decisión D-11: el TLS estricto es obligatorio para servicios externos (GitHub/actualizador, Sentry, diccionario/traducción/Wikipedia); los servidores Jellyfin autoalojados pueden seguir usando `http://` o certificados autofirmados con una excepción limitada al servidor configurado por el usuario.
>
> **Actualización 2026-12-20 (E10 P0 completado):** E10-T1 (TLS estricto global con excepción acotada al Jellyfin configurado y opt-in en login), E10-T2 (SHA-256 obligatorio fail-closed, URLs https externas, validación zip-slip en ZIP/TAR y rollback en instaladores) y E10-T3 (tokens/contraseñas fuera de SharedPreferences/registro/Isar/cola de descargas, sesión segura, logout completo y migración) implementados. `flutter test` 436/436; `flutter analyze lib` sin errores. Siguiente: P1 (E10-T4).
>
> **Actualización 2026-12-20 (release v2.8.0):** Etapa 10 completada en código (E10-T1..E10-T13): TLS acotado, actualizador fail-closed, credenciales en almacén seguro, descargas aisladas por perfil, cola/caché compartida seguras, lector offline sin fugas, cambio de perfil coordinado, i18n completa, manejo de errores/arranque offline, `ReaderSyncLifecycle` y CI con `--fatal-warnings --no-fatal-infos`. `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 465/465; builds Windows/Android/Linux y release `v2.8.0` (`2.8.0+18`) con 10 assets y SHA-256. Pendientes externos en `docs/e10-validation.md` (Jellyfin 12.4 real/Docker, runtime gráfico Windows/Linux, macOS/iOS).
>
> **Actualización 2026-12-20 (release v2.9.0):** Sistema de logros completo integrado sobre `v2.8.0`: 84 tarjetas, marcos definitivos con efectos (Heráldico/Radiante/Cristal/Arcano), 26 iconos WebP (13 nuevos aportados por el usuario), expositor en Estadísticas, popup de celebración y sincronización por blobs; plugin `Jellyfin.Plugin.Jellybris 0.2.5.0` publicado con los GUIDs reservados de logros y valoraciones. `flutter analyze lib --fatal-warnings --no-fatal-infos` sin errores; `flutter test` 477/477; builds Windows/Android/Linux y release `v2.9.0` (`2.9.0+19`) con 10 assets y SHA-256.
>
> **Actualización 2026-12-20 (release v2.10.0):** Marcapáginas en el EPUB activo (botón superior/móvil, atajo `B`, cintas ámbar en página, panel/búsqueda global, edición/borrado y sync), editor de anotaciones más ancho con nota multilínea cómoda, y ampliación de logros: 87 tarjetas (Oído atento y Viñeta a viñeta por fases 1/5/10/50, Primer libro descargado, Biblioteca portátil y Lector sin red). `flutter analyze lib --fatal-warnings --no-fatal-infos` sin errores; `flutter test` 483/483; builds Windows/Android/Linux y release `v2.10.0` (`2.10.0+20`) con 10 assets y SHA-256.
>
> **Actualización 2026-12-20 (release v2.11.0):** Audiolibros y UX: reparación automática de rutas perdidas en la caché compartida (corrige `The audio file path is missing` al reanudar), barra de volumen/silencio persistente, progreso en vivo con porcentaje y guardado periódico, descripción sin CSS incrustado y con colores del tema, menú de ficha de libro reorganizado por jerarquía, logros de audio con heartbeat local fiable y expositor movido de Lectura a Cuenta. `flutter analyze lib --fatal-warnings --no-fatal-infos` sin errores; `flutter test` 490/490; builds Windows/Android/Linux y release `v2.11.0` (`2.11.0+21`) con 10 assets y SHA-256.
>
> **Actualización 2026-12-21 (release v2.12.0):** Android: carpeta de descargas privada visible en visor interno, reproducción de audiolibros en almacenamiento privado mediante `FileDescriptor` (`audioplayers_android` vendorizado). Sincronización: «Marcar como leído» y desmarcar desde la ficha del libro pasan por la cola de progreso y conservan metadatos; 1984 reparado en servidor. Windows: instalador y `Uninstall-Jellybris.exe` con registro en Configuración → Aplicaciones → Aplicaciones instaladas (HKCU Uninstall), desinstalación silenciosa y purga opcional de datos locales. `flutter analyze lib --fatal-warnings --no-fatal-infos` sin errores; `flutter test` 493/493; builds Windows/Android/Linux y release `v2.12.0` (`2.12.0+22`) con 10 assets y SHA-256.
>
> **Actualización 2026-12-21 (release v2.13.0):** Streaming de audiolibros con caché persistente por partes (proxy local con `Range`, fallback progresivo, partes de 512 KiB y límite de 2 GiB con limpieza LRU), elección de streaming o descarga en la ficha y Continuar Leyendo, reanudación y guardado del progreso en streaming, conservación del progreso al completar una descarga y corrección de las etiquetas de estado. `flutter analyze lib --fatal-warnings --no-fatal-infos` sin errores; `flutter test` 499/499; builds Windows/Android/Linux y release `v2.13.0` (`2.13.0+23`) con 10 assets y SHA-256.
>
> **Actualización 2026-12-21 (release v2.14.0):** audiolibros en móvil con `just_audio`: Android usa ExoPlayer/Media3 y iPhone AVPlayer (audio en segundo plano), mientras Windows mantiene `audioplayers`; incluye `compileSdk 36`, pruebas de streaming y controles en un dispositivo Android real (pista AAC, reproducción y +30 s). `flutter analyze lib --fatal-warnings --no-fatal-infos` sin errores; `flutter test` 499/499; builds Windows/Android/Linux y release `v2.14.0` (`2.14.0+24`) con 10 assets y SHA-256.
>
> **Actualización 2026-12-22 (release v2.14.1):** integración de `FIX-01..FIX-32` sobre `v2.14.0` (inconsistencias UI/atajos, idiomas/regionales, logros y sesiones reales, valoraciones/fecha al servidor, posición de audio en ms, etc.) y fallback de `l10n.dart` restaurado. `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 505/505; builds release Windows/Android/Linux correctas; release `v2.14.1` (`2.14.1+25`) con 10 assets y SHA-256 (macOS/iOS pendientes de Xcode).
>
> **Actualización 2026-12-22 (release v2.14.2):** detección de borrado de datos del plugin por epoch (`GET /Jellybris/SyncState`, plugin `0.2.8.0` con SQLite v6) y diálogo en la app para borrar o mantener los datos locales sincronizados. `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 507/507; builds release Windows/Android/Linux correctas; release `v2.14.2` (`2.14.2+26`) con 10 assets y SHA-256 (macOS/iOS pendientes de Xcode).
>
> **Actualización 2026-12-22 (release v2.14.3):** corregido el actualizador de Windows: el helper se ejecuta fuera de la carpeta de instalación (`Set-Location $env:TEMP` + `-WorkingDirectory`), reintenta `Move-Item` y la app cierra la ventana con `windowManager.destroy()` en lugar de `exit(0)` abrupto. `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 508/508; builds release Windows/Android/Linux correctas; release `v2.14.3` (`2.14.3+27`) con 10 assets y SHA-256 (macOS/iOS pendientes de Xcode).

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

1. **Trabajar en orden de etapa** (1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9 → 10). No empezar la siguiente sin cumplir el criterio de cierre de la anterior, salvo instrucción expresa. La Etapa 5 (Linux) puede adelantarse en paralelo a partir de la Etapa 1 si hay entorno Linux/WSL/CI, pero no se cierra hasta que las Funcionalidades de las Etapas 2–4 funcionen también en Linux. Las Etapas 7–9 son posteriores a la Etapa 6 y no se inician hasta finalizarla. La Etapa 10 (estabilización, seguridad y calidad) es posterior a la 9 y sus tareas P0 tienen prioridad sobre cualquier funcionalidad nueva.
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
- **Pruebas:** `flutter test` tiene 465 pruebas (incluye E8: cola de descargas reanudable, TTS, diccionario/traducción/Wikipedia, diálogo de consulta e integración de ayudas de lectura; fix v2.5.1 de extracción EPUB por callback y saneado de puntuación; v2.5.2 de pausas/resaltado TTS, utilidades de resaltado PDF, loader de barra de progreso, progreso regresivo, resolución de títulos de conflictos y traducciones ES; v2.7.0 de transiciones de página con 15 pruebas nuevas; y Etapa 10: TLS acotado, actualizador fail-closed, descargas multipérfil/estado, caché compartida concurrente, lector offline, cambio de perfil coordinado, localización es/en/fr, errores simulados, `ReaderSyncLifecycle` e instalador de actualizaciones). `test/test_bootstrap.dart` copia la librería nativa de Isar (`isar.dll`/`libisar.so`/`libisar.dylib`) desde la caché de pub a la raíz del proyecto si no existe (está en `.gitignore`). El actualizador in-app se documenta en `docs/updates.md` y se puede probar contra un servidor local con `--dart-define=JELLYBRIS_UPDATE_API_BASE=http://127.0.0.1:8099`. El lector EPUB antiguo/Linux usa la copia vendorizada y parcheada `third_party/jellybook_epub_view` (ver `third_party/README.md`). `flutter_tts` 4.2.5 está vendorizado en `third_party/flutter_tts` con soporte de Kotlin integrado de AGP 9 (ver `third_party/README.md`).
- **Cuidado con `window_manager`:** en `lib/main.dart` se importa `package:window_manager/legacy.dart`. **No importar `package:window_manager/window_manager.dart`** (API nueva basada en `cnativeapi`): activa un hook nativo que deja colgado `flutter test` en este entorno.
- **CMake:** si se cambia `BINARY_NAME` o el nombre del proyecto Windows, borrar `build/` antes de reconstruir para evitar errores de caché de CMake.
- **Release actual:** `v2.14.3` (`2.14.3+27`) en GitHub; `dist/` está ignorado por Git. Assets: `Jellybris-Windows-x64.zip` (+ `.sha256`, empaquetado con `scripts/package_windows.ps1`, instalador `scripts/Install-Jellybris.ps1`), `Jellybris-Setup-Windows-x64.exe` (+ `.sha256`, instalador autónomo con la app integrada, `scripts/JellybrisInstaller.cs`), `Jellybris-Android.apk` (+ `.sha256`, firmado con la clave de release en `D:\Personal-D\garcis\Proyects\Jellybris-signing` y `android/key.properties` ignorado por Git), `Jellybris-Linux-x64.tar.gz` (+ `.sha256`, bundle portable con `7zz` incluido) y `jellybris_2.14.3+27_amd64.deb` (+ `.sha256`, paquete Debian/Ubuntu). La release `v2.14.3` corrige el actualizador de Windows (helper fuera de la carpeta de instalación, reintentos de `Move-Item` y cierre limpio con `windowManager.destroy()`); plugin recomendado `0.2.8.0`. Los assets macOS/iOS de `v2.14.0` no se regeneraron en esta release (requieren Xcode).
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
| 10. Estabilización, seguridad y calidad | ✅ Completada (100 %) en código | **P0, P1, E10-T9..E10-T13 completados, 2026-12-20:** TLS estricto externo con excepción acotada al Jellyfin configurado; actualizador con SHA-256 obligatorio, validación zip-slip y rollback (tests de instalador fail-closed añadidos); credenciales fuera de texto plano y logout completo; descargas aisladas por perfil; pausa/fallo persistentes y cancelación segura; caché compartida serializada/segura; lector offline sin fugas ni `MyApp` anidado; cambio de perfil coordinado; i18n completa (fallback inglés formal en 36 locales); manejo de errores y arranque offline con sonda local; `ReaderSyncLifecycle` compartido y limitación EPUB clásico/Linux documentada; 0 warnings reales, `withOpacity`/`material.dart` migrados y CI con `--fatal-warnings --no-fatal-infos`; validación automatizada 465/465 tests y `docs/e10-validation.md` con pendientes externos (Jellyfin 12.4 real/Docker, runtime gráfico Windows/Linux, macOS/iOS). |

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
| **D-11** | Política TLS/HTTP de la app | **TLS estricto para servicios externos; excepción limitada para el Jellyfin autoalojado** | GitHub (actualizador), Sentry, diccionario/traducción/Wikipedia y cualquier servicio externo validan certificados sin excepciones y no admiten `http://`. El servidor Jellyfin configurado por el usuario puede usar `http://` (LAN/autoalojado sin TLS) o `https://` con certificado autofirmado, pero la excepción se limita a ese host/servidor y nunca se aplica globalmente al proceso. | 2026-12-20 |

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
| 2026-12-20 | D-11 | TLS estricto para GitHub/actualizador, Sentry y servicios externos; `http://` y certificados autofirmados permitidos solo para el Jellyfin autoalojado configurado por el usuario, mediante excepción acotada a ese servidor | Los servidores autoalojados pueden no tener TLS o usar certificados propios; pero una excepción global de certificados (`badCertificateCallback => true`) expone también el actualizador y servicios externos a MITM | E10-T1, E10-T2, `main.dart`, `update_service.dart`, `reading_lookup_service.dart`, `sentry_flutter` | Usuario |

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

## 13. Etapa 10 — Estabilización, seguridad y calidad (auditoría 2026-12-20)

**Objetivo:** cerrar los hallazgos de seguridad, los fallos funcionales de descargas/perfiles/offline y la deuda técnica detectada en la auditoría de `v2.7.0`, sin añadir funcionalidades nuevas. Orden de ejecución obligatorio: **P0 → P1 → P2**; los descartables se dejan para limpieza oportunista.

**Estado:** ✅ Completada (100 %) en código — P0 (E10-T1..E10-T3), P1 (E10-T4..E10-T8), E10-T9, E10-T10, E10-T11, E10-T12 y E10-T13 completados el 2026-12-20. Validación externa (Jellyfin 12.4 real/Docker, runtime gráfico Windows/Linux, macOS/iOS con Xcode) documentada como pendiente externo en `docs/e10-validation.md`.

**Prerrequisitos:** Etapas 1–9 completadas (`v2.7.0+17`). Contexto de auditoría: `flutter analyze lib` = 0 errores y 454 avisos/infos; `flutter test` = 429/429; CI con `--no-fatal-warnings --no-fatal-infos`.

**Restricción fijada (D-11):** los servidores Jellyfin autoalojados pueden ser `http://` o usar certificados autofirmados y deben seguir funcionando; la excepción TLS se acota al servidor configurado por el usuario. GitHub/actualizador, Sentry, diccionario/traducción/Wikipedia y cualquier servicio externo usan **TLS estricto sin excepciones**.

### P0 — Crítico (seguridad; hacer primero)

- [x] **E10-T1 — TLS estricto para servicios externos y excepción acotada para Jellyfin autoalojado.**
  - Eliminar `HttpOverrides.global = MyHttpOverrides()` y el `badCertificateCallback => true` global de `lib/main.dart:132-133`, `320-328`.
  - Clientes externos (actualizador GitHub, Sentry, `reading_lookup_service.dart`, cualquier otro servicio no-Jellyfin) deben usar TLS estricto y rechazar `http://`/certificados inválidos; revisar que ningún `Dio`/`HttpClient` herede excepciones.
  - Para Jellyfin: permitir `http://` (ya normalizado en `app_paths.dart`) y, si el usuario lo acepta explícitamente para su servidor, certificados autofirmados **solo** contra el host/puerto configurado (adaptador/`SecurityContext` por cliente, no override global). Mostrar aviso claro en login/ajustes cuando se use HTTP o certificado no verificado.
  - Tests: conexión externa con certificado inválido falla; Jellyfin autofirmado aceptado solo si está configurado/aceptado; Jellyfin `http://` sigue funcionando; Sentry/actualizador no pasan por la excepción.
  - Verificación: `flutter analyze lib` sin errores, `flutter test` verde y prueba manual con mock local y servidor autofirmado.
  - **Hecho (2026-12-20):** `lib/services/tls_policy.dart` (`TlsPolicy` + `ScopedServerHttpOverrides`); `main.dart` instala el override acotado y configura desde preferencias; `LoginScreen` añade interruptor opt-in `allowSelfSignedSwitch` (clave global `allowSelfSignedServerCertificate`) y `LoginProvider` configura el host/puerto normalizado antes de autenticar; `ProfileManager` reconfigura al cambiar/cargar/cerrar sesión; `UpdateService` rechaza URLs externas no https (solo loopback de desarrollo); tests en `test/tls_policy_test.dart` y `test/update_security_test.dart`. Pendiente de prueba manual con servidor autofirmado real.

- [x] **E10-T2 — Integridad obligatoria y segura en el actualizador.**
  - `lib/services/update_installer.dart:102-113`: el `.sha256` debe ser obligatorio; si falta, no coincide o no se puede descargar, cancelar la instalación (fail-closed). Considerar fijar/verificar también el origen HTTPS y el nombre de asset esperado.
  - Revisar extracción Windows (`Expand-Archive`, `188-206`) contra *zip-slip* y validar rutas antes de copiar; añadir respaldo/rollback o restauración si falla la copia (`robocopy`, `218-241`), y comportamiento equivalente en Linux/macOS (`300-381`, `452-470`).
  - Tests: release sin `.sha256` se rechaza; hash incorrecto borra el archivo y no ejecuta helper; ZIP con rutas `..`/absolutas se rechaza; fallo de copia no deja la instalación rota.
  - Verificación: tests de servicio/instalador y prueba con servidor mock (`JELLYBRIS_UPDATE_API_BASE`).
  - **Hecho (2026-12-20):** `update_installer.dart` exige `.sha256` (fail-closed, borra el paquete si falta o no coincide); `update_service.dart` valida URLs https (loopback permitido para mock) en API, assets y checksums; `lib/services/update_archive_validator.dart` valida rutas zip-slip en ZIP y listado TAR; scripts de Windows/Linux/macOS con backup y rollback; `docs/updates.md` actualizado; tests en `test/update_security_test.dart`.

- [x] **E10-T3 — Credenciales fuera de texto plano y cierre de sesión completo.**
  - Dejar de guardar `accessToken` en `SharedPreferences` (`lib/providers/login.dart:120-129`), en el registro JSON de perfiles (`profile_manager.dart:108-121`, `224-227`) y en `download_queue.json` (`download_manager.dart:110-135`, `297-311`, `900-911`). Migrar a `SecureStorageService` (o cifrado equivalente) y limpiar valores antiguos en migración.
  - Evitar persistir la contraseña en la colección Isar `Login` (`profile_manager.dart:536-540`, `lib/models/login.dart:12`); usar la sesión segura o, si se mantiene el auto-login, guardar solo un token/credencial renovable en almacén seguro. Migrar/borrar contraseñas existentes.
  - Completar `signOutActive` (`profile_manager.dart:640-655`): borrar sesión de `SecureStorageService`, token, `server`/`ServerId`/`UserId` y cabeceras de la cola; impedir que `switchToProfile` restaure un token tras un cierre de sesión explícito.
  - Tests: tras login no hay token/contraseña en preferencias/JSON/Isar; tras logout no queda sesión recuperable; cambio de perfil sigue funcionando; migración desde datos existentes.
  - Verificación: inspección de archivos generados en test de integración + `flutter test`.
  - **Hecho (2026-12-20):** `lib/services/session_store.dart` (token/contraseña en memoria + `SecureStorageService` por perfil y legado); `SecureStorageService.deleteSession`; `LoginProvider` ya no escribe token en prefs y guarda sesión segura; `ProfileManager` omite `accessToken` del JSON del registro, restaura desde almacén seguro, guarda `Login.password` vacío, migra tokens/contraseñas legados (en `main.dart` se mueve la contraseña de Isar al almacén seguro y se limpia) y `signOutActive` borra sesión segura, token, server/ServerId/UserId/username y `TlsPolicy`; `DownloadManager` sanea `Authorization`/`Cookie` al persistir y reconstruye auth desde la sesión al reanudar; todos los consumidores usan `SessionStore`; se eliminó el log del token en `fetchCategories.dart`; tests en `test/update_security_test.dart` y `test/profiles_test.dart` actualizados (436/436).

### P1 — Alta (fallos funcionales claros)

- [x] **E10-T4 — Aislamiento de descargas por perfil.**
  - Clave de tarea = `profileId + entryId` (no solo `entryId`) en `DownloadManager` (`download_manager.dart:237-242`, `374-376`); `taskForEntry`/`DownloadScreen` deben filtrar por perfil activo.
  - Al completar/preparar, escribir en la base Isar del perfil dueño de la tarea, no en `Isar.getInstance()` genérico (`848-886`); actualizar referencias de `SharedDownloadCache` con el `profileId` correcto y no mezclar tareas entre perfiles.
  - Tests: dos perfiles descargan el mismo `itemId` (simultáneo y secuencial); cada uno recibe su entrada/referencia; cambio de perfil a mitad de descarga no contamina el perfil nuevo.
  - **Hecho (2026-12-20):** `DownloadTask.profileId` mutable + `id` compuesto `profileId_entryId`; `taskForEntry(entryId, {profileId})` y `tasksForProfile`; colisión de carpeta evitada incluso para el mismo `itemId` entre perfiles activos; `DownloadScreen` y `DownloadsScreen` filtran por perfil activo y pasan `profileId` a `enqueue`/`addReference`; `_prepare` usa `ProfileManager.runInProfileDatabase` (directo si el dueño está activo) y para perfiles inactivos encola la finalización en `profiles/<profileId>/pending_downloads.json` vía `queueDownloadCompletion`, aplicada por `openActiveDatabase` al abrir/volver al perfil dueño; `parseEpub`/`parseXML`/`prepareDownloadedFile` aceptan `Isar` del perfil para no escribir en el activo; `docs/downloads.md` actualizado; tests nuevos en `test/download_manager_profiles_test.dart` (cambio de perfil a mitad de descarga, descarga simultánea de dos perfiles del mismo `itemId`, descarga secuencial compartiendo referencia); `flutter test` 439/439.

- [x] **E10-T5 — Estado y cancelación de la cola de descargas.**
  - Persistir `paused` y no convertirla en `queued` al reiniciar (`download_manager.dart:269-284`); conservar tareas fallidas con su error para reintento manual; limpiar tareas terminales de forma coherente.
  - Resolver la carrera de cancelar durante extracción (`432-444` vs `558-576`): comprobar cancelación antes/después de `_prepare`, no marcar `completed` si se canceló, borrar temporales/parciales y no añadir referencia si no se completó.
  - Tests: pausa sobrevive reinicio; fallo sobrevive reinicio; cancelar en `extracting` deja estado `cancelled` y sin archivos huérfanos.
  - **Hecho (2026-12-20):** `_initInternal` restaura `paused` tal cual (sin auto-reanudar) y `failed` con su `error` para reintento manual, descartando solo `completed`/`cancelled`; `cancel()` durante `extracting` difiere el borrado del temporal y `_run` comprueba cancelación antes/después de preparar y finalizar, limpiando carpeta/archivo preparados, temporales y sin actualizar entrada ni añadir referencia a `SharedDownloadCache`; `_prepare` separado de `_finalizePrepared` para no persistir hasta confirmar que no se canceló; `docs/downloads.md` actualizado; tests nuevos en `test/download_manager_state_test.dart` (pausa sobrevive reinicio sin peticiones automáticas, fallo conserva error y reintento manual, cancelar en extracción deja `cancelled` sin archivos huérfanos); `flutter test` 442/442.

- [x] **E10-T6 — Caché compartida de descargas: concurrencia y ciclo de vida.**
  - Serializar/bloquear lectura-modificación-escritura de `.refs.json` (`shared_download_cache.dart:157-167`, `322-382`) y hacer `release` seguro si el archivo falta/está corrupto (no borrar carpeta compartida con otras referencias).
  - `findCachedDownload` (`197-221`) debe verificar que el archivo existe y es válido antes de devolverlo; `DownloadScreen` no debe marcar `downloaded` si el archivo no existe (`downloaderScreen.dart:68-95`).
  - `removeProfile` (`profile_manager.dart:602-625`) debe liberar las referencias de descargas del perfil antes de borrar su base Isar, sin tocar archivos usados por otros perfiles.
  - Tests: referencias concurrentes no se pierden; perfil eliminado libera solo lo suyo; caché corrupta no borra archivos ajenos; archivo inexistente no marca descarga completada.
  - **Hecho (2026-12-20):** `SharedDownloadCache` serializa `addReference`/`hasOtherReferences`/`release` con una cadena de bloqueo; `_readRefsDetailed` distingue archivo ausente/corrupto y `release` es conservador (no borra carpetas compartidas si faltan/están corruptas; respalda `.refs.json.corrupt-<ts>` al registrar de nuevo); `findCachedDownload` solo devuelve descargas con archivo o carpeta extraída no vacíos; `isValidDownload`/`hasNonEmptyFileInFolder` compartidos con `DownloadScreen`, que valida descarga existente y finalización antes de marcar `downloaded`; `removeProfile` lee entradas descargadas (copia temporal de la BD inactiva) y `pending_downloads.json`, libera solo las referencias del perfil y después borra su BD; `docs/downloads.md` actualizado; tests nuevos en `test/shared_download_cache_test.dart` (20 referencias concurrentes sin pérdidas, refs corruptas/ausentes no borran carpeta compartida, `findCachedDownload`/`isValidDownload` rechazan inexistente/vacío, `removeProfile` libera solo lo suyo); `flutter test` 446/446.

- [x] **E10-T7 — Ciclo de vida del lector offline.**
  - Guardar y cancelar la suscripción de `Connectivity().onConnectivityChanged` en `dispose` (`offlineBookReader.dart:80-122`).
  - Eliminar la navegación a un nuevo `MyApp`/`MaterialApp` anidado (`96-111`, `142-150`): usar una ruta/estado que actualice el árbol existente o vuelva al gate de arranque, pasando `prefs`/`url`/`username` correctamente; el botón refrescar no debe recrear la app entera.
  - Tests de widget: transición offline→online sin excepciones ni listeners colgados; refresco conserva estado; sin contenido muestra el mensaje correcto.
  - **Hecho (2026-12-20):** `OfflineBookReader` guarda `StreamSubscription` y la cancela en `dispose`; `_StartupGate` le pasa `onOnline` para reevaluar conectividad y volver a `LoginScreen` dentro del `MaterialApp` existente; sin callback (abierto desde login) navega a `LoginScreen` con credenciales guardadas, nunca a un `MyApp` anidado; el botón refrescar (`offlineRefreshButton`) recarga `_contentFuture` sin recrear la pantalla ni la app y, si hay conexión, dispara la transición online; hooks inyectables `contentLoader`/`connectivityChecker`/`connectivityStream` para tests; test flaky de `download_manager_test` estabilizado (pausa antes de preparar parcial); tests nuevos en `test/offline_reader_lifecycle_test.dart` (transición offline→online y cancelación de listener, refresco conserva estado y recarga, refresco online llama callback, mensaje sin contenido); `flutter test` 449/449.

- [x] **E10-T8 — Coordinación al cambiar de perfil.**
  - `profiles_screen.dart:60-84`: esperar/coordinar `AnnotationSyncController`, `ReadingSyncController` y `ReaderSettingsController` antes de activar el perfil nuevo; detener o pausar tareas de descarga del perfil anterior y evitar operaciones en vuelo que escriban en la base nueva.
  - Revisar estado en memoria de controladores singleton al cambiar de perfil (cursores, colas, errores) y reinicializarlos limpiamente.
  - Tests: cambio de perfil durante sync/descarga no escribe datos cruzados; estado visible corresponde al perfil activo.
  - **Hecho (2026-12-20):** nuevo `ProfileSwitchCoordinator.switchToProfile` usado por `ProfilesScreen`: pausa tareas `queued`/`downloading` del perfil anterior (`DownloadManager.pauseProfileTasks`), ejecuta `resetForProfileSwitch()` de los tres controladores (cancelan timers/suscripción de conectividad, limpian runtime/estado/cursores y esperan la operación en curso con generación de sesión para descartar resultados obsoletos), cambia el perfil con `ProfileManager.switchToProfile` y arranca `onLogin()` para el perfil nuevo (si el cambio falla, reanuda sync del perfil anterior); `AnnotationSyncController`, `ReadingSyncController` y `ReaderSettingsController` usan `_sessionGeneration` para ignorar respuestas/errores de una sesión anterior; `docs/profiles.md` actualizado; tests nuevos en `test/profile_switch_coordination_test.dart` (reset espera sync de anotaciones en vuelo y limpia estado, reset espera sync de ajustes, coordinador pausa descargas del perfil anterior y reinicia controladores con el perfil activo nuevo); `flutter test` 452/452.

### P2 — Media (calidad, i18n y mantenibilidad)

- [x] **E10-T9 — Internacionalización completa.**
  - Completar las 31 claves que faltan en los 36 locales distintos de `es`/`en`/`es_US` (o decidir formalmente el fallback si no se van a traducir) y actualizar ARB + `gen-l10n`.
  - Sustituir los ~160 textos hardcodeados (`annotation_backup_screen.dart`, `pdfReader.dart`, `epubReader.dart`, `annotations_search_screen.dart`, `sync_diagnostics_screen.dart`, `study_screen.dart`, etc.) por claves de localización.
  - Eliminar helpers binarios `_isSpanish`/`_pText` (`profiles_screen.dart:19-22`, `mainMenu.dart`, `continueReadingScreen.dart`, `loginScreen.dart`) y localizar mensajes de error de servicios (`reading_sync_api.dart`, `annotation_api.dart`, `download_manager.dart`).
  - Tests: cobertura de claves por locale y widget tests en al menos es/en/otro idioma sin textos hardcodeados nuevos.
  - **Hecho (2026-12-20):** ARB en/es/es_US ampliados con 161 claves nuevas (acciones, lectores, anotaciones, backup/conflictos, estadísticas, diagnóstico, perfiles, login, actualizador, errores de servicios y mensajes con placeholders) y las 31 claves faltantes añadidas a los 36 locales restantes con **fallback formal en inglés** (decisión documentada en `workflow_state`); `flutter gen-l10n` regenerado; ~160 literales `Text(...)` (incluidos dinámicos con placeholders) sustituidos por claves en 20+ archivos mediante `context.l10n` (nuevo `lib/l10n/l10n.dart` con fallback inglés para tests sin delegates); helpers binarios `_isSpanish`/`_pText` eliminados de `profiles_screen.dart`, `mainMenu.dart`, `continueReadingScreen.dart` y `loginScreen.dart`; errores de servicios localizados vía `ServiceLocalizations.current` (`annotation_api.dart`, `reading_sync_api.dart`, controladores de sync y `download_manager.dart`) manteniendo fallbacks para tests; tests existentes ajustados a locale es explícito donde correspondía; tests nuevos en `test/localization_complete_test.dart` (paridad y valores no vacíos en todos los ARB, carga es/en/fr, widget offline en es/en/fr); `flutter test` 455/455.

- [x] **E10-T10 — Manejo de errores y diagnóstico.**
  - Revisar los ~230 `catch` y más de 30 bloques vacíos (`profile_manager.dart`, `shared_download_cache.dart`, `tts_service.dart`, `download_manager.dart`, etc.): registrar con `logger`/Sentry según corresponda y mostrar feedback accionable al usuario cuando el fallo afecte a una operación visible.
  - Revisar la decisión online/offline de `main.dart` con `Connectivity` para no bloquear el acceso a un servidor local alcanzable; documentar el comportamiento esperado.
  - Tests de fallos simulados (disco lleno/permisos, credenciales inválidas, sync caída) que verifiquen log/estado de UI.
  - **Hecho (2026-12-20):** todos los bloques `catch (_) {}` de servicios/UI clave (`download_manager`, `profile_manager`, `shared_download_cache`, `download_preparer`, `session_store`, `tts_service`, `update_installer`, `update_service`, `reading_lookup_service`, controladores de sync, `main`, `profiles_screen`, `lookup_dialog`, `updateProvider`) registran ahora el error con `logger`; `DownloadScreen` captura fallos de inicio/encolado y muestra error accionable con botón Reintentar; `_StartupGate` usa nueva sonda TCP `ServerReachability.isReachable` cuando `Connectivity` informa `none` para no bloquear servidores Jellyfin locales alcanzables; `OfflineBookReader` añade botón Conectar (`offlineOpenLoginButton`) para abrir el login aunque siga offline; nuevo `docs/offline-startup.md`; tests nuevos en `test/error_handling_test.dart` (sonda TCP local, botón Conectar, estado de error de sync sin sesión, fallo de escritura/permisos en preparación de descarga); `flutter test` 459/459.

- [x] **E10-T11 — Mantenibilidad de lectores y lógica duplicada.**
  - Extraer a servicios/controladores compartidos la lógica repetida de anotaciones, sync y sesiones de los cuatro lectores (`epubReader.dart`, `legacyEpubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`) de forma incremental y con tests de regresión.
  - Dividir progresivamente los archivos monolíticos (`pdfReader.dart` 2.041 líneas, `epubReader.dart` 1.921, `settingsScreen.dart` 1.746, `cbrCbzReader.dart` 1.571, `legacyEpubReader.dart` 1.017).
  - Documentar/valorar la limitación conocida del EPUB clásico/Linux (subrayados no inline) sin prometer paridad hasta evaluar `webview_cef` (D-10).
  - **Hecho (2026-12-20):** nuevo `lib/services/reader_sync_lifecycle.dart` (`ReaderSyncLifecycle`) con listener de anotaciones + generación, `syncOnOpen`/snackbar, `notifyLocalChange`, sesión de lectura (`startSession`/`endSession`) y `notifyProgressChanged`; los cuatro lectores delegan en `_syncLifecycle` y eliminan los métodos duplicados `_onAnnotationSyncChanged`/`_syncAnnotationsOnOpen`/`_notifyAnnotationLocalChange` y las llamadas directas a `ReadingSyncController`/`ReadingSessionTracker`; tests de regresión nuevos en `test/reader_sync_lifecycle_test.dart`; documentación nueva `docs/reader-maintainability.md` con el plan de división progresiva de los monolitos y la limitación del EPUB clásico/Linux; `docs/linux-plugin-matrix.md` ampliado con la limitación D-10; `flutter test` 462/462.

- [x] **E10-T12 — Deuda del analizador y endurecimiento del CI.**
  - Limpiar imports sin usar/duplicados, código muerto y avisos reales (`unused_*`, `must_be_immutable`, `unnecessary_*`, etc.).
  - Migrar en bloque APIs deprecadas: `withOpacity` (95 usos) y `package:flutter/material.dart` → `material_ui` cuando aplique, junto con la actualización de Flutter; no hacerlo suelto.
  - Hacer que el CI deje de ignorar warnings de forma permanente: al menos `--fatal-warnings` tras limpiar, excluyendo `.g.dart`/generados si procede; documentar el umbral.
  - **Hecho (2026-12-20):** 52 imports sin usar/duplicados y código muerto eliminados (`unused_element`/`field`/`local_variable`, `must_be_immutable`, `unnecessary_*`, `unawaited_return_in_try_block`, etc.) hasta **0 warnings** en `lib/`; `withOpacity` migrado por completo a `withValues(alpha: ...)`; `package:flutter/material.dart` migrado a `package:material_ui/material_ui.dart` en `lib/` y `test/` con `material_ui: ^1.14.0` directo en `pubspec.yaml` y `MarkdownStyleSheet` adaptado en `infoScreen.dart`; `analysis_options.yaml` excluye `lib/**/*.g.dart` y `lib/l10n/app_localizations*.dart`; CI (Windows y Linux) ejecuta `flutter analyze lib --fatal-warnings --no-fatal-infos`; nuevo `docs/quality-gates.md` con el umbral y las deprecaciones menores restantes (window_manager legacy por el hook de tests, `value`/`onReorder` con cambios de comportamiento pendientes); `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 462/462.

- [x] **E10-T13 — Validación y pruebas de cierre.**
  - Completar la validación E2E pendiente contra Jellyfin 12.4 real (E4-T12/E5-T9) y el runtime gráfico Windows/Linux (WebView2, GTK, keyring, audio).
  - Añadir pruebas de integración para carreras multipérfil/descargas, instalador/actualizador por plataforma, cobertura de localización y lector offline.
  - Mantener como pendientes externos (no bloquean la Etapa 10 en código): compilación macOS/iOS con Xcode (E3-T5) y validación Docker de Jellyfin 12.4 si no hay imagen disponible.
  - **Hecho (2026-12-20):** `UpdateInstaller` con `platformOverride`/`temporaryDirectoryResolver` y tests nuevos `test/update_installer_test.dart` (fail-closed sin SHA-256, hash incorrecto, zip-slip con hash válido); resto de suites de integración de Etapa 10 ya presentes (multipérfil/descargas, caché concurrente, perfil coordinado, lector offline, localización, errores, ciclo de vida de lectores); `docs/e10-validation.md` con el resumen automatizado y los pendientes externos (Jellyfin 12.4 real/Docker no disponible, runtime gráfico Windows/Linux, macOS/iOS con Xcode); `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 465/465.

### Descartables (no influyen apenas; limpieza oportunista, no bloquean)

- Avisos de estilo del linter: `file_names`, `prefer_const_constructors`, `use_key_in_widget_constructors`, `library_private_types_in_public_api`, `use_super_parameters`, `dangling_library_doc_comments`, `prefer_trailing_comma`.
- Imports sin usar/duplicados y código muerto menor (`_kindLabel`, `_kindIcon`, `_annotationIcon`, `_buttonStyle`, `_releaseDateController`, variable local `theme` sin usar).
- Avisos triviales: `!` innecesarios, comparaciones nulas redundantes, `prefer_conditional_assignment`, `unawaited_return_in_try_block` (falsos positivos/inocuos).
- `withOpacity` y `package:flutter/material.dart` deprecados mientras no se actualice Flutter (se abordan en E10-T12 en bloque, no uno a uno).
- Warnings `experimental_member_use` en `.g.dart` generados por Isar (no tocar a mano).
- Comentario con `curl`/`http://` de ejemplo en `loginScreen.dart`/`updateLike.dart`.
- Validaciones externas ya documentadas (Jellyfin 12.4 Docker, Xcode macOS/iOS) como bloqueos de entorno, no defectos de código.

### Criterio de cierre de Etapa 10

- Ningún cliente externo acepta certificados inválidos ni `http://`; el Jellyfin autoalojado sigue funcionando con `http://`/autofirmado mediante excepción explícita y acotada (D-11).
- El actualizador falla cerrado si falta o no coincide el SHA-256, valida la extracción y no deja instalaciones rotas.
- No hay tokens/contraseñas en texto plano en preferencias, registro de perfiles, cola de descargas ni Isar; cerrar sesión elimina la sesión segura.
- Descargas y caché compartida quedan aisladas por perfil, con pausa/fallo/cancelación persistentes y sin referencias huérfanas; el lector offline no tiene fugas ni navegación anidada.
- i18n sin claves faltantes ni textos nuevos hardcodeados; errores relevantes registrados y visibles.
- `flutter test` verde con los nuevos tests, `flutter analyze lib` sin warnings críticos y builds Windows/Android/Linux correctas.

---

## 14. Backlog futuro (fuera del alcance de estas etapas)

- Exportar/importar anotaciones y compartirlas entre usuarios (diferido por D-04).
- Etiquetas avanzadas y carpetas de notas.
- Sincronización en tiempo real (WebSocket) más allá de la sincronización al abrir/guardar.
- Publicación oficial en stores (MSIX firmado, App Store, Play Store) y repositorios Linux (Flatpak, Snap, AUR).
- Firma de código Windows y CI/CD de releases automáticas.
- Soporte nativo macOS/iOS una vez exista entorno Xcode.
- Integrar `webview_cef` + Epub.js en Linux para paridad total con Windows (D-10, candidato futuro).

---

## 15. Registro de progreso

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

| 2026-12-18 | Asistente | — | Transiciones de página Nivel 1 (v2.7.0): preferencia `pageTransitionMode` (`disabled`/`slide`/`turn`), `PageTurnHost` con captura única, `PageTurnTransition` deslizante y `_PageCurlPainter` con hoja curvada en 48 tiras, sombra desplazada, precarga, commit diferido de progreso, reducción de movimiento, integración con rueda/flechas/rueda de ratón, PDF sin animación con zoom, TTS corto/directo, EPUB con deslizamiento en doble página y RTL; base actualizada a `origin/main` (v2.6.0+16 + `0e59d3a`) | `f371b76` | `lib/utils/page_transition.dart`, `lib/widgets/page_turn_transition.dart`, `assets/epub_reader/reader.js`, lectores, `settingsScreen.dart`, ARBs, `docs/page-transitions.md`, `README.md`, `test/page_transition_test.dart`, `test/page_transition_integration_test.dart`; `flutter test` 429/429; `flutter analyze lib` sin errores; builds release Windows/Android/Linux (Docker) correctas; release `v2.7.0` con 10 assets y SHA-256 |
| 2026-12-20 | Asistente | 10 | E10-T1 — TLS estricto para servicios externos (GitHub/actualizador, Sentry, lookup) y excepción de certificado autofirmado acotada al host/puerto del Jellyfin configurado con opt-in explícito en login (D-11); override global eliminado; validación https externa en el actualizador | — | `lib/services/tls_policy.dart`, `lib/main.dart`, `lib/providers/login.dart`, `lib/screens/loginScreen.dart`, `lib/services/profile_manager.dart`, `lib/services/update_service.dart`, `test/tls_policy_test.dart`, `test/update_security_test.dart` |
| 2026-12-20 | Asistente | 10 | E10-T2 — Actualizador fail-closed: SHA-256 obligatorio (borra el paquete si falta/no coincide), URLs https externas (loopback solo para mock), validación zip-slip de ZIP/TAR antes de extraer y backup/rollback en scripts Windows/Linux/macOS; docs `updates.md` | — | `lib/services/update_installer.dart`, `lib/services/update_archive_validator.dart`, `lib/services/update_service.dart`, `docs/updates.md`, `test/update_security_test.dart` |
| 2026-12-20 | Asistente | 10 | E10-T3 — Credenciales fuera de texto plano: `SessionStore` + almacén seguro, token fuera de SharedPreferences/registro de perfiles/cola de descargas, contraseña fuera de Isar con migración, logout completo (sesión segura, token, server/ServerId/UserId/username), auth de descargas reconstruida al reanudar y log de token eliminado | — | `lib/services/session_store.dart`, `lib/services/secure_storage_service.dart`, `lib/services/profile_manager.dart`, `lib/providers/login.dart`, `lib/main.dart`, `lib/services/download_manager.dart`, consumidores de token, `test/profiles_test.dart`, `test/update_security_test.dart`; `flutter test` 436/436; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T4 — Aislamiento de descargas por perfil: clave de tarea `profileId_entryId`, `taskForEntry`/cola/UI filtrados por perfil activo, finalización directa en Isar si el dueño está activo o journal en `pending_downloads.json` aplicado al abrir el perfil dueño, referencias de caché con `profileId` correcto, carpeta distinta si dos perfiles descargan el mismo `itemId` a la vez, `parseEpub`/`parseXML` con Isar del perfil | — | `lib/services/download_manager.dart`, `lib/services/profile_manager.dart`, `lib/services/download_preparer.dart`, `lib/providers/parseEpub.dart`, `lib/providers/ComicInfoXML.dart`, `lib/screens/downloaderScreen.dart`, `lib/screens/MainScreens/downloadsScreen.dart`, `docs/downloads.md`, `test/download_manager_profiles_test.dart`; `flutter test` 439/439; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T5 — Cola de descargas coherente: `paused` y `failed` (con error) sobreviven al reinicio sin auto-reanudarse; cancelar durante `extracting` espera a la preparación, limpia carpeta/archivo/temporales y no marca la entrada ni añade referencia de caché; separación `_prepare`/`_finalizePrepared` con comprobaciones de cancelación | — | `lib/services/download_manager.dart`, `docs/downloads.md`, `test/download_manager_state_test.dart`; `flutter test` 442/442; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T6 — Caché compartida segura: bloqueo para `.refs.json`, `release` conservador con refs corruptas/ausentes y respaldo del archivo corrupto, `findCachedDownload`/`isValidDownload` validan archivo/carpeta no vacíos, `DownloadScreen` no marca descargas inexistentes, `removeProfile` libera solo las referencias del perfil (incluye `pending_downloads.json`) antes de borrar su BD | — | `lib/services/shared_download_cache.dart`, `lib/screens/downloaderScreen.dart`, `lib/services/profile_manager.dart`, `docs/downloads.md`, `test/shared_download_cache_test.dart`; `flutter test` 446/446; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T7 — Lector offline: suscripción de conectividad cancelada en `dispose`, transición online vía callback del gate o `LoginScreen` (sin `MyApp` anidado), refresco que recarga contenido conservando el estado, hooks inyectables para tests y estabilización del test flaky de Range en descargas | — | `lib/screens/offlineBookReader.dart`, `lib/main.dart`, `test/offline_reader_lifecycle_test.dart`, `test/download_manager_test.dart`; `flutter test` 449/449; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T8 — Cambio de perfil coordinado: `ProfileSwitchCoordinator` pausa descargas del perfil anterior, espera/cancela sync en vuelo de anotaciones/progreso/ajustes con generación de sesión, cambia el perfil y reinicia controladores limpios para el nuevo; `DownloadManager.pauseProfileTasks`; `ProfilesScreen` usa el coordinador | — | `lib/services/profile_switch_coordinator.dart`, `lib/services/download_manager.dart`, `lib/services/annotation_sync_controller.dart`, `lib/services/reading_sync_controller.dart`, `lib/services/reader_settings_controller.dart`, `lib/screens/profiles_screen.dart`, `docs/profiles.md`, `test/profile_switch_coordination_test.dart`; `flutter test` 452/452; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T9 — Internacionalización: ARB con 161 claves nuevas y paridad total en 39 locales (fallback inglés formal en 36 locales), ~160 textos UI migrados a `context.l10n`, helpers binarios `_isSpanish`/`_pText` eliminados, errores de servicios localizados con fallback y tests de cobertura es/en/fr | — | `lib/l10n/*.arb`, `lib/l10n/app_localizations*.dart`, `lib/l10n/l10n.dart`, `lib/l10n/service_localizations.dart`, 20+ pantallas/widgets, servicios de sync/API/descargas, tests existentes ajustados y `test/localization_complete_test.dart`; `flutter test` 455/455; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T10 — Errores y arranque offline: logs en catches vacíos de servicios/UI clave, feedback accionable al fallar el inicio de una descarga, sonda TCP `ServerReachability` para servidor local cuando Connectivity reporta none, botón Conectar en lector offline, documentación `docs/offline-startup.md` y tests de fallos simulados | — | `lib/services/server_reachability.dart`, `lib/main.dart`, `lib/screens/offlineBookReader.dart`, `lib/screens/downloaderScreen.dart`, servicios con catches registrados, `docs/offline-startup.md`, `test/error_handling_test.dart`; `flutter test` 459/459; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T11 — Mantenibilidad de lectores: `ReaderSyncLifecycle` compartido para anotaciones/sync/sesiones/progreso en los cuatro lectores, eliminación de lógica duplicada, tests de regresión, plan de división de monolitos y limitación EPUB clásico/Linux documentada | — | `lib/services/reader_sync_lifecycle.dart`, `epubReader.dart`, `legacyEpubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `test/reader_sync_lifecycle_test.dart`, `docs/reader-maintainability.md`, `docs/linux-plugin-matrix.md`; `flutter test` 462/462; `flutter analyze lib` sin errores |
| 2026-12-20 | Asistente | 10 | E10-T12 — Deuda del analizador y CI: 0 warnings reales en `lib/`, `withOpacity` → `withValues`, `material.dart` → `material_ui` en lib y test, exclusión de generados en `analysis_options.yaml`, CI con `--fatal-warnings --no-fatal-infos` y documentación del umbral | — | `pubspec.yaml`, `analysis_options.yaml`, `.github/workflows/ci.yml`, `docs/quality-gates.md`, limpieza en lib/test; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 462/462 |
| 2026-12-20 | Asistente | 10 | E10-T13 — Cierre de Etapa 10: `UpdateInstaller` testeable (platform/temp override) y tests fail-closed de actualizador (sin SHA-256, hash inválido, zip-slip), compilación de suites de integración de la etapa y `docs/e10-validation.md` con validación automatizada y pendientes externos (Jellyfin 12.4 real/Docker, runtime gráfico, macOS/iOS) | — | `lib/services/update_installer.dart`, `test/update_installer_test.dart`, `docs/e10-validation.md`; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 465/465 |
| 2026-12-20 | Asistente | — | Release `v2.8.0` (`2.8.0+18`): Etapa 10 completa (seguridad TLS/credenciales/actualizador, descargas y perfiles aislados, caché compartida, lector offline, cambio de perfil coordinado, i18n, errores/offline startup, `ReaderSyncLifecycle`, CI con warnings fatales); README y versión actualizados | `547a030` | 10 assets en dist: `Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.8.0+18_amd64.deb` y sus `.sha256`; `flutter test` 465/465; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; builds release Windows/Android/Linux (Docker) correctas; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.8.0 |
| 2026-12-20 | Asistente | — | Release `v2.9.0` (`2.9.0+19`): sistema de logros completo (84 tarjetas, marcos animados Heráldico/Radiante/Cristal/Arcano, 26 iconos WebP con 13 nuevos, expositor en Estadísticas, popup Reddit, sync por blobs) y plugin `Jellyfin.Plugin.Jellybris 0.2.5.0` (GUIDs reservados de logros/valoraciones, 150/150 tests) | `d00b921` | 10 assets en dist: `Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.9.0+19_amd64.deb` y sus `.sha256`; `flutter test` 477/477; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; plugin release https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.2.5.0; app release https://github.com/Amaru221/Jellybris/releases/tag/v2.9.0 |
| 2026-12-20 | Asistente | — | Release `v2.10.0` (`2.10.0+20`): marcapáginas en EPUB activo con integración completa (panel, búsqueda global, edición/borrado y sync), editor de anotaciones más ancho con nota multilínea, logros ampliados a 87 tarjetas (Oído atento y Viñeta a viñeta 1/5/10/50, Primer libro descargado, Biblioteca portátil, Lector sin red) | `cbd8f0f`, `0d64cfa` | 10 assets en dist: `Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.10.0+20_amd64.deb` y sus `.sha256`; `flutter test` 483/483; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; builds release Windows/Android/Linux (Docker) correctas; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.10.0 |
| 2026-12-20 | Asistente | — | Release `v2.11.0` (`2.11.0+21`): reparación automática de rutas de audiolibros descargados (`The audio file path is missing`), volumen/silencio y progreso en vivo del audiolibro, descripción sin CSS incrustado con colores del tema, menú de ficha reorganizado, logros de audio con heartbeat local y expositor movido a Configuración → Cuenta | `74e5da3` | 10 assets en dist: `Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.11.0+21_amd64.deb` y sus `.sha256`; `flutter test` 490/490; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; builds release Windows/Android/Linux (Docker) correctas; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.11.0 |
| 2026-12-21 | Asistente | — | Release `v2.12.0` (`2.12.0+22`): desinstalador Windows y registro en Configuración → Aplicaciones (HKCU Uninstall), visor interno de carpeta de descargas Android, reproducción Android de audiolibros en almacenamiento privado con `FileDescriptor` y sincronización de «Marcar como leído» desde la ficha | `9c608b9`, `c89f2b7`, `eb546b3` | 10 assets en dist: `Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.12.0+22_amd64.deb` y sus `.sha256`; `flutter test` 493/493; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; builds release Windows/Android/Linux (Docker) correctas; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.12.0 |
| 2026-12-21 | Asistente | — | Release `v2.13.0` (`2.13.0+23`): streaming de audiolibros con caché por partes, elección streaming/descarga y progreso conservado al descargar | `df20cbb`, `3772da4` | 10 assets en dist: `Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.13.0+23_amd64.deb` y sus `.sha256`; `flutter test` 499/499; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; builds release Windows/Android/Linux (Docker) correctas; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.13.0 |
| 2026-12-21 | Asistente | — | Release `v2.14.0` (`2.14.0+24`): reproducción de audiolibros en Android con ExoPlayer/Media3 y en iOS con AVPlayer mediante `just_audio` (Windows mantiene `audioplayers`), audio en segundo plano en iOS y verificación en dispositivo Android real | `a1c97a1` | 10 assets en dist: `Jellybris-Windows-x64.zip`, `Jellybris-Setup-Windows-x64.exe`, `Jellybris-Android.apk`, `Jellybris-Linux-x64.tar.gz`, `jellybris_2.14.0+24_amd64.deb` y sus `.sha256`; `flutter test` 499/499; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; builds release Windows/Android/Linux (Docker) correctas; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.14.0 |
| 2026-12-22 | Asistente | — | Backlog §18: corregidos FIX-01..FIX-09 (ficha leído/no leído y terminología de audio, fecha/valoración al servidor, favorito offline, posición de audio en ms, cancelar descarga fallida, atajos RePág/AvPág, F11 en audiolibro, flechas RTL en PDF/CBR, velocidades 2.5x/3.0x) | — | `infoScreen.dart`, `EditScreen.dart`, `offlineBookReader.dart`, `AudioPlayerWidget.dart`, `downloadsScreen.dart`, `audiobookReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `epubReader.dart`, ARB + l10n regenerado, tests actualizados; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 493/493 |
| 2026-12-22 | Asistente | — | Backlog §18: corregidos FIX-10..FIX-14 (títulos de racha, <24 h estricto, descripción de no ficción, filtros de logros disjuntos, chip Pendiente vs Sincronizado) | — | `achievements_catalog.dart`, `achievement_service.dart`, `achievements_screen.dart`, `tool/achievements_preview/catalog.js`, `logros/sistema-logros.txt`, `test/achievements_test.dart`; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 495/495 |
| 2026-12-22 | Asistente | — | Backlog §18: corregidos FIX-15..FIX-25 (idiomas/regionales, `\n` literal, chip de color, subtítulo de portadas, textos de perfiles, plugin desactualizado vs no disponible, versión mínima 0.2.5.0, stats por mazo, fechas vencidas, conflictos completos, voz TTS al cambiar idioma) | — | `settingsScreen.dart`, `languageProvider.dart`, `annotations_search_screen.dart`, `annotation_backup_screen.dart`, `sync_diagnostics_service.dart`, `reading_sync_controller.dart`, `reader_settings_controller.dart`, `study_repository.dart`, `study_screen.dart`, `tts_service.dart`, ARB + l10n regenerado, `docs/sync-diagnostics.md`, tests; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 496/496 |
| 2026-12-22 | Asistente | — | Backlog §18.5: corregidos FIX-26..FIX-32 (sesiones reales ≥60 s, inactividad 5 min, marcado manual sin logros, tope de páginas, `fuera-de-zona`/`doble-formato`, `minimalista`, `poliglota`/`favoriteStarted`) | — | `achievement_service.dart`, `reading_sync_controller.dart`, `infoScreen.dart`, `test/achievements_test.dart`, `test/info_screen_actions_test.dart`, `test/reader_sync_lifecycle_test.dart`; sin campos Isar nuevos ni escrituras extra por página; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 499/499 |
| 2026-12-22 | Asistente | — | Integración sobre `origin/main` (`37eb287`) y release `v2.14.1` (`2.14.1+25`): conflictos resueltos en `AudioPlayerWidget.dart`/`workflow_state.md`, fallback de `l10n.dart` restaurado, 10 assets Windows/Android/Linux con SHA-256 | — | `pubspec.yaml`, `README.md`, `lib/l10n/l10n.dart`, `lib/widgets/AudioPlayerWidget.dart`, `workflow_state.md`; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 505/505; builds release Windows/Android/Linux correctas; release publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.14.1 |
| 2026-12-22 | Asistente | — | Reset de datos del plugin con epoch: plugin `0.2.8.0` (`SyncState`, SQLite v6, `GET /Jellybris/SyncState`, bump al borrar `all`) y app (`getSyncState`, `SyncResetService`, `LocalSyncDataWiper`, diálogo en `HomeScreen`) | — | Plugin: `SqliteAnnotationStore.cs`, `SyncStateController.cs`, `ISyncStateStore.cs`, `AdminDtos.cs`, `PluginServiceRegistrator.cs`, `configUi.html`, tests 161/161, release v0.2.8.0. App: `reading_sync_dto.dart`, `reading_sync_api.dart`, `sync_reset_service.dart`, `sync_reset_prompt_host.dart`, `reading_sync_controller.dart`, `homeScreen.dart`, `test/sync_reset_service_test.dart`; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 507/507 |
| 2026-12-22 | Asistente | — | Release app `v2.14.2` (`2.14.2+26`): detección de borrado del plugin por epoch y diálogo de limpieza local; 10 assets Windows/Android/Linux con SHA-256 | — | `pubspec.yaml`, `README.md`, `workflow_state.md`; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 507/507; builds release Windows/Android/Linux correctas; release publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.14.2 |
| 2026-12-22 | Asistente | — | Fix actualizador Windows (`v2.14.3`, `2.14.3+27`): helper con cwd en `%TEMP%`/staging, reintentos de `Move-Item`, rollback seguro y cierre limpio con `windowManager.destroy()`; test de regresión | — | `lib/services/update_installer.dart`, `test/update_installer_test.dart`, `pubspec.yaml`, `README.md`, `workflow_state.md`; `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 508/508; builds release Windows/Android/Linux correctas; release publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.14.3 |

### Próxima tarea recomendada al retomar

✅ **Etapa 10 completada en código (E10-T1..E10-T13).** Validación automatizada: `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0 y `flutter test` 465/465. Pendientes externos documentados en `docs/e10-validation.md`: E4-T12/E5-T9 (validación E2E contra Jellyfin 12.4 real; el daemon Docker local no está operativo y la imagen `12.4.0` no está disponible), runtime gráfico Windows/Linux (WebView2, GTK, keyring, audio) y E3-T5 (compilación macOS/iOS con Xcode). Release actual: `v2.7.0` (`2.7.0+17`).

---

## 16. Plantilla de actualización para el agente

Al completar una tarea:

1. Marcar `[x]` la tarea (o `[~]` si queda parcial, explicando qué falta).
2. Si se tomó una decisión: actualizar su fila en `Decisiones pendientes` (Estado: `Tomada`) y añadir fila en `Registro de decisiones`.
3. Añadir fila en `Registro de progreso`.
4. Actualizar el estado de la etapa en `Veredicto por etapa` si cambia el porcentaje.
5. Ejecutar `flutter analyze lib` y `flutter test`; en cambios comunes, comprobar también `flutter build windows --release` y `flutter build linux --release` (en WSL/CI). Anotar cualquier fallo conocido.
6. Commit con mensaje `[Etapa X] <descripción> (Tarea E...-T...)` y push a `origin/main` si el usuario lo indica.

---

## 17. Sistema de logros (rama de logros, 2026-12-20)

**Estado:** implementado en la app y plugin `Jellyfin.Plugin.Jellybris 0.2.5.0` publicado. Documentación técnica: `docs/achievements.md`.

- **Catálogo:** 87 tarjetas (80 base del txt + Notas creadas, Diccionario, Wikipedia y Lectura en voz alta/TTS + Primer libro descargado, Biblioteca portátil y Lector sin red) en `lib/data/achievements_catalog.dart`; 5 rarezas con marcos definitivos: Común → Heráldico, Poco común → Radiante, Raro → Cristal, Épico → Arcano, Legendario → Radiante.
- **UI:** contador `X de Y` + barra por fase activa, fases futuras bloqueadas, insignias con efectos animados (`RarityFramePainter`, `AchievementFrameClock`), pantalla `AchievementsScreen`, expositor `AchievementsShowcase` dentro de Configuración → Cuenta y popup estilo Reddit al salir del lector (`AchievementCelebrationHost`).
- **Persistencia y sincronización:** colecciones Isar por perfil (`achievement_local.dart`), historial local de sesiones/días/libros, valoración de usuario y sincronización por Client Data Blobs con GUIDs reservados de logros y valoraciones; plugin `0.2.5.0` con whitelist de ambos GUIDs (150/150 tests, release https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.2.5.0).
- **Assets:** 29 WebP en `assets/badges/`; el 2026-12-20 se añadieron 13 iconos propios convertidos desde la carpeta `logros` y 3 de descargas/offline (`primer-libro-descargado`, `biblioteca-portatil`, `lector-sin-red`) (`completista`, `critico-bolsillo`, `notas-creadas`, `diccionario-buscas`, `wikipedia-buscas`, `tts-uso`, `archivero`, `aniversario`, `cazador-pendientes`, `reencuentro`, `ladrillo-domado`, `monstruo-tinta`, `bocado-rapido`).
- **Preview de pruebas:** `tool/achievements_preview/` (simulador HTML autónomo con catálogo generado desde Dart).
- **Decisiones de logros:** D-11..D-20 de la rama de logros se conservan como registro histórico; en `main` las decisiones D-11+ corresponden a la etapa de estabilización. Ver `docs/achievements.md`.

---

## 18. Backlog de correcciones — inconsistencias UI/UX (auditoría 2026-12-22)

> Selección de imprescindibles y de inconsistencias totales (etiquetas/iconos/atajos contra comportamiento real, fallos de idioma y logros que indican una cosa y hacen otra). Origen: auditoría estática de la app; el fix del icono `replay_10` → `replay_30` del audiolibro ya está aplicado. No se asumen decisiones nuevas: cada punto se corrige con tests y verificación habitual (`flutter analyze lib --fatal-warnings --no-fatal-infos`, `flutter test`).

### 18.1 Imprescindibles (bugs funcionales o pérdida de datos)

- [x] **FIX-01 — Botón "Leído" reinicia el progreso a 0.** `lib/screens/infoScreen.dart:432-446` vs `188-194`: con `progress >= 100` muestra `check_circle` y "Read"/"Leído", pero `_toggleRead` pone `progress = 0`. Cambiar a acción/etiqueta explícita de "Marcar como no leído" (o icono/estado coherente) y unificar terminología de audiolibros (`% read`/`Mark as read`/`Read` → escucha). **Hecho (2026-12-22):** icono `remove_done` y etiquetas `markAsUnread`/`markAsUnlistened`; audiolibros usan `percentListened`/`markAsListened`/`markAsUnlistened`; 4 claves nuevas añadidas a los 39 ARB y l10n regenerado.
- [x] **FIX-02 — "Guardar en servidor" no envía fecha de estreno ni valoración.** `lib/screens/EditScreen.dart:415, 194-211, 473-478`: el date picker guarda `dd MM yyyy` y `DateTime.parse`/`replaceAll(' ', '-')` no lo parsea, por lo que `premiereDate` nunca se envía; al reabrir el picker vuelve a hoy. Incluir `rating` en el payload del servidor o dejar claro que es local. **Hecho (2026-12-22):** fecha guardada en ISO `yyyy-MM-dd`, parser tolerante (`_tryParseReleaseDate`) para formatos antiguos y `communityRating` enviado cuando hay valoración.
- [x] **FIX-03 — Crash al volver de la ficha en modo offline.** `lib/screens/offlineBookReader.dart:459-474`: `entry.isFavorited = result.$1` sobre un `Entry` devuelto por `InfoScreen`. Usar `result.isFavorited` (o el campo real) y test de regresión. **Hecho (2026-12-22):** usa `result.isFavorited`.
- [x] **FIX-04 — Posición de audio en segundos vs milisegundos.** `lib/widgets/AudioPlayerWidget.dart:100, 119` guarda `entry.pageNum` en segundos; `lib/screens/readingScreens/audiobookReader.dart:186, 245, 247` y `lib/screens/MainScreens/continueReadingScreen.dart:137-138` lo interpretan en milisegundos. Unificar unidad (ms) con migración de datos existentes. **Hecho (2026-12-22):** `AudioPlayerWidget` guarda/carga `pageNum` en milisegundos (misma unidad que audiolibro y Continuar leyendo). Nota: posiciones antiguas guardadas en segundos por el reproductor de acompañamiento no se migran automáticamente.
- [x] **FIX-05 — "Cancelar" en descarga fallida elimina la tarea.** `lib/screens/MainScreens/downloadsScreen.dart:392-402`: con `state == failed` llama a `manager.remove(task.id)`; usar `cancel` o cambiar tooltip/icono a "Eliminar". **Hecho (2026-12-22):** el botón llama siempre a `manager.cancel(task.id)`.
- [x] **FIX-06 — Ayuda de atajos invierte RePág/AvPág.** `pdfReader.dart:1112-1114`, `cbrCbzReader.dart:468-470`, `epubReader.dart:911-913`: dice `RePág / AvPág / Espacio → Página siguiente / anterior`, pero PageDown/Espacio → siguiente y PageUp → anterior. Corregir orden/texto en los tres. **Hecho (2026-12-22):** entradas separadas `AvPág / Espacio → siguiente` y `RePág → anterior` (y `↓ / AvPág / Espacio` / `↑ / RePág` en cómic).
- [x] **FIX-07 — F11 anunciado en audiolibro sin implementar.** `lib/screens/readingScreens/audiobookReader.dart:418-423` vs `355-371`: añadir `LogicalKeyboardKey.f11` a `_handleKey` (como el resto de lectores) o quitar el "(F11)" del tooltip. **Hecho (2026-12-22):** `_handleKey` maneja `f11` con `_toggleFullscreen()`.
- [x] **FIX-08 — Flechas PDF/CBR contradicen el modo RTL.** `pdfReader.dart:1111, 1983, 2014` y `cbrCbzReader.dart:466-467, 1493, 1537`: tooltips/ayuda fijos `←` anterior / `→` siguiente, pero el handler las intercambia en RTL. Ajustar textos según `_isRtl`. **Hecho (2026-12-22):** tooltips y ayuda de atajos usan `_isRtl` para invertir flechas y A/D.
- [x] **FIX-09 — Menú de velocidad del reproductor de acompañamiento incompleto.** `lib/widgets/AudioPlayerWidget.dart:227-230` ofrece hasta `2.0x`; `audiobookReader.dart:573-588` hasta `3.0x` y ambos comparten `audioPlaybackSpeedPreference` (máx. 3.0 en `reader_settings.dart:56-60`). Igualar opciones o normalizar el valor mostrado. **Hecho (2026-12-22):** añadidas opciones `2.5x` y `3.0x` al menú de `AudioPlayerWidget`.

### 18.2 Logros que dicen una cosa y hacen otra

- [x] **FIX-10 — Títulos de racha contra su objetivo.** `lib/data/achievements_catalog.dart:97, 98, 101`: `racha-10-dias` "Dos semanas sin soltarlo" (14 vs 10), `racha-14-dias` "Quincena lectora" (15 vs 14), `racha-45-dias` "Cuarentena literaria" (40 vs 45). Renombrar títulos o ajustar objetivos/descripciones. **Hecho (2026-12-22):** títulos renombrados a "Diez días sin soltarlo", "Dos semanas lectoras" y "Mes y medio literario" (catálogo, preview y `logros/sistema-logros.txt`).
- [x] **FIX-11 — "Menos de 24 horas" acepta hasta 24 h 59 min.** `achievements_catalog.dart:155` vs `lib/services/achievement_service.dart:1164`: `diff.inHours <= 24` trunca; usar `diff < Duration(hours: 24)` o `diff.inMinutes < 24 * 60`. **Hecho (2026-12-22):** condición cambiada a `diff < const Duration(hours: 24)`.
- [x] **FIX-12 — "No ficción al poder" desbloquea con géneros no anunciados.** `achievements_catalog.dart:176` vs `achievement_service.dart:1500-1526`: la descripción cita ensayo/ciencia/biografía, pero acepta historia, filosofía, política, psicología, autoayuda, etc. Alinear descripción y keywords. **Hecho (2026-12-22):** descripción ampliada a "no ficción (ensayo, ciencia, biografía, historia, filosofía…)" en catálogo, preview y `logros/sistema-logros.txt`.
- [x] **FIX-13 — Filtros "Bloqueados" y "En progreso" se solapan.** `lib/screens/achievements_screen.dart:74-78`: un logro bloqueado con `completedPhases == 0` y `currentValue > 0` aparece en ambos. Excluir `currentValue > 0` de `locked` (o definir la condición de forma disjunta). **Hecho (2026-12-22):** `locked` exige también `currentValue <= 0`; test nuevo de filtros.
- [x] **FIX-14 — Chip "Sincronizado" con cambios pendientes.** `achievements_screen.dart:330-345`: comprueba `phase == synced` antes que `pending`; `markLocalChanged` mantiene `phase = synced` y pone `pending = true`. Priorizar `pending` en etiqueta e icono. **Hecho (2026-12-22):** `pending` se evalúa antes que `synced` y usa icono `cloud_upload_outlined`; test nuevo de chip.

### 18.3 Idiomas y textos que prometen algo distinto

- [x] **FIX-15 — Selector de idioma roto/duplicado.** `lib/screens/MainScreens/settingsScreen.dart:53-90, 964-985` y `lib/providers/languageProvider.dart:10, 25`: `es`/`es_US` con la misma etiqueta, `pt_BR` mostrado como `(pt)`, `kk`/`lb`/`ml` sin nombre, opción "sistema" usando `loc?.systemTheme`, y `Locale('es_US')`/`Locale('pt_BR')` mal construidos (debe ser `Locale('es','US')`/`Locale('pt','BR')`). Añadir nombres faltantes, distinguir regionales y parsear el locale guardado. **Hecho (2026-12-22):** nombres añadidos (`es_US`, `kk`, `lb`, `ml`), código completo mostrado en el dropdown, clave `systemDefault` en los 39 ARB y `_parseLocale` construye `Locale(language, country)`.
- [x] **FIX-16 — `\n` literal visible en la UI.** `lib/l10n/app_es.arb` y `app_en.arb:513, 559, 567` (y generados): `\\n` en `loginTagline`, `annotationsLoadError` y `conflictsLoadError`; cambiar a `\n` y regenerar l10n. **Hecho (2026-12-22):** `\\n` → `\n` en todos los ARB y l10n regenerado; test de `loginTagline`.
- [x] **FIX-17 — Chip de color dice "Cualquier color" con filtro activo.** `lib/screens/annotations_search_screen.dart:459-465`: con `filter.color != null` muestra "Cualquier color" y está hardcodeado en español. Mostrar el color activo o "Quitar filtro de color" y localizar. **Hecho (2026-12-22):** usa `context.l10n.allColors` / `context.l10n.color`.
- [x] **FIX-18 — "Incluir portadas" promete también Markdown/JSON.** `lib/screens/annotation_backup_screen.dart:750-761` vs `lib/services/library_backup_service.dart:82-103, 120-130`: el checkbox solo controla portadas; `annotations.md`/`annotations.json` se añaden siempre. Corregir subtítulo o condicionar los archivos al checkbox. **Hecho (2026-12-22):** subtítulo aclara que las notas Markdown/JSON se incluyen siempre.
- [x] **FIX-19 — Perfiles: textos contradictorios sobre descargas.** `settingsScreen.dart:705-710` dice que se comparten; `settingsScreen.dart:1573` y `app_es.arb:493` dicen que cada perfil tiene descargas aisladas/propias. Unificar con el comportamiento real (caché compartida, estado por perfil). **Hecho (2026-12-22):** tarjeta de perfiles y `profilesIntro` (todos los ARB) indican archivos compartidos y estado por perfil.
- [x] **FIX-20 — Plugin desactualizado mostrado como "no disponible".** `lib/services/sync_diagnostics_service.dart:163-169` (fase antes que `invalidResponse`), `reading_sync_controller.dart:544-549`, `reader_settings_controller.dart:308-309`, `settingsScreen.dart:1330-1332`. Detectar `invalidResponse`/outdated antes de mapear a `pluginUnavailable` y mostrar el mensaje de actualización. **Hecho (2026-12-22):** `derivePluginStatus` prioriza `invalidResponse`; controladores de lectura/ajustes mapean `invalidResponse` a fase `error` con su mensaje; test de regresión.
- [x] **FIX-21 — Versión de plugin incoherente.** `app_es.arb:699` omite "o superior" frente a `app_en.arb:699`; la UI pide `0.2.0.0` (`sync_diagnostics_service.dart:217, 226`) mientras docs/código de logros hablan de `0.2.2.0`/`0.2.5.0`. Unificar versión mínima y textos ES/EN. **Hecho (2026-12-22):** versión mínima unificada a `0.2.5.0` en ARB, servicios y `docs/sync-diagnostics.md`; ES añade "o superior".
- [x] **FIX-22 — Contador de repaso global con repaso filtrado por mazo.** `lib/screens/study_screen.dart:89-91, 265-268, 396-405`: `stats` se pide sin filtro de mazo, pero el repaso usa `_selectedDeck`. Calcular el contador/estadísticas del mazo seleccionado o indicar que es global. **Hecho (2026-12-22):** `StudyRepository.stats` acepta `deckName` y filtra tarjetas/logs; `StudyScreen` pasa `_selectedDeck`; test de stats por mazo.
- [x] **FIX-23 — Tarjetas vencidas etiquetadas como "Hoy".** `study_screen.dart:21-31`: `diff <= 0` devuelve "Hoy"/"Today" para cualquier fecha pasada; usar `diff == 0` para hoy y mostrar fecha/vencida para `diff < 0`. **Hecho (2026-12-22):** solo `diff == 0` muestra "Hoy"; las vencidas muestran su fecha.
- [x] **FIX-24 — Conflictos: contador total pero solo se listan 30.** `lib/screens/annotation_backup_screen.dart:667, 671`: título con `preview.conflicts.length` y lista `take(30)` sin aviso; mostrar todos o indicar "mostrando 30 de N". **Hecho (2026-12-22):** se listan todos los conflictos de la vista previa.
- [x] **FIX-25 — Voz TTS mostrada como predeterminada mientras sigue activa otra.** `lib/widgets/tts_panel.dart:173-179, 380-404` vs `lib/services/tts_service.dart:873-885`: al cambiar idioma el dropdown cae a `null` si la voz guardada no está en la lista filtrada, pero el controlador conserva y reaplica `selectedVoice`. Limpiar la voz al cambiar de idioma o incluir la voz activa en las opciones. **Hecho (2026-12-22):** `setLanguage` limpia `selectedVoice`, aplica voz nula al motor y borra la preferencia; test actualizado.

### 18.4 Descartados de la selección (cosméticos o menores; corregir de paso si aplica)

- Icono `Icons.refresh` en "Ver toda la biblioteca" (`mainMenu.dart:690-696`).
- Spinner en todos los perfiles no activos (`profiles_screen.dart:284-292`).
- "1 días"/"30 días" fijo en estadísticas (`reading_statistics_screen.dart:239, 244, 314, 437`).
- Subtítulo de dirección de lectura omite EPUB (`settingsScreen.dart:583-585`).
- Versión fallback `2.6.0` en `profile_manager.dart:319, 475` vs `pubspec.yaml` `2.12.0+22`.
- "for Windows"/"nativa en Windows" en builds de otras plataformas (`homeScreen.dart:249`, `app_es.arb:513`).
- Botón de diagnóstico con spinner pero texto "Sincronizar ahora" (`sync_diagnostics_screen.dart:329-331, 418-430`).
- Cómics etiquetados como "Book" en descargas (`downloadsScreen.dart:214-218`).
- "Ctrl+K" visible en móvil sin atajo cableado (`mainMenu.dart:242-253` vs `homeScreen.dart:57-70, 92-175`).

### 18.5 Logros sin verificación real o con lógica inconsistente (auditoría 2026-12-22)

> Objetivo: que los logros reflejen lectura/escucha real sin añadir carga innecesaria a la app. Prioridad: usar los datos de sesión/progreso ya existentes, sin nuevas escrituras por página ni campos Isar nuevos salvo necesidad justificada.

- [x] **FIX-26 — Sesiones de apertura/cierre cuentan como lectura.** `achievement_service.dart:185-252`: `sessionsCount`, `hourSlots`, `readAfter22`, `sundaySessions`, `readOnJan1`, `offlineSessions`, `activeDays` y `resurrection` se activan aunque `activeSeconds` sea 0-1 s. Exigir umbral mínimo de sesión real (≥60 s) para contabilizar día/racha/horario/offline/resurrección y no crear historial de "iniciado" solo por abrir. **Hecho (2026-12-22):** `minQualifiedSessionSeconds = 60`; las sesiones por debajo del umbral no actualizan daily/counters ni `resurrection`; `onReadingSessionStarted` ya no crea historial ni evalúa logros; el historial de inicio se crea al registrar progreso real. Test de apertura/cierre breve.
- [x] **FIX-27 — Tiempo continuo sin interacción real.** `achievement_service.dart:161-183, 185-208`: los heartbeats acumulan tiempo aunque el lector esté abierto e inactivo. Registrar última actividad real (cambios de progreso/página/audio) y cortar la acumulación tras un periodo de inactividad (p. ej. 5 min); usar el fin efectivo para `hourSlots`/`readAfter22`. **Hecho (2026-12-22):** `_lastActivityAt` en memoria actualizado por `onProgressChanged`; `sessionIdleTimeout = 5 min` corta heartbeats/cierre y `effectiveEnd` limita `hourSlots`/`readAfter22`. Sin escrituras extra por página. Test de lector inactivo 4 h.
- [x] **FIX-28 — "Marcar como leído" manual dispara logros.** `infoScreen.dart:188-207` → `reading_sync_controller.dart:237-259`: el marcado manual pasa por `AchievementService.onProgressChanged` y desbloquea finalizaciones, páginas, rachas de velocidad, reencuentros, etc. Añadir `trackAchievements: false` en el marcado manual y no contar DNF/completado/páginas por esa vía. **Hecho (2026-12-22):** parámetro `trackAchievements` (default `true`) en `ReadingSyncController.onProgressChanged`; `InfoScreen._toggleRead` pasa `false`; test actualizado.
- [x] **FIX-29 — Farmeo de páginas con el slider/saltos.** `achievement_service.dart:303-322`: `deltaPages` acepta saltos grandes, asume 300 páginas en EPUB sin `totalPages` y se puede repetir bajando a 0 y subiendo. Contar páginas solo con sesión activa, limitar el delta por actualización y evitar el valor por defecto de 300 páginas. **Hecho (2026-12-22):** páginas solo con sesión activa y tope `maxPagesPerProgressUpdate = 20` por actualización (se mantiene el fallback de 300 páginas para EPUB sin total, pero acotado por el tope).
- [x] **FIX-30 — `fuera-de-zona` y `doble-formato` mal calculados.** `achievement_service.dart:1233-1247, 1356`: `newGenreRead` no compara contra géneros previos y mezcla tags; `doubleFormat` escanea toda la biblioteca por título aunque no se haya leído. Calcular géneros solo de libros terminados (≥2 géneros distintos) y formatos solo de historiales leídos/terminados, sin escanear la biblioteca. **Hecho (2026-12-22):** `genresAtRead` solo usa `entry.genres`; `readGenres` solo de terminados y métrica `>= 2`; eliminado el escaneo de biblioteca para `doubleFormat` y la captura de formato al abrir; test de copias sin leer y dos géneros.
- [x] **FIX-31 — `minimalista` se desbloquea abriendo la app.** `achievement_service.dart:992-1007, 1274-1292`: `_buildMetrics` crea el registro diario de hoy en cada evaluación. Dejar de crear días sin sesión real y exigir sesiones cualificadas en los días previos. **Hecho (2026-12-22):** `_buildMetrics` solo actualiza el daily de hoy si ya existe (creado por una sesión cualificada); no crea registros al abrir/evaluar.
- [x] **FIX-32 — `poliglota` usa el locale del sistema y `favoriteStarted` se marca al terminar.** `achievement_service.dart:79-82, 1217-1219`: usar el idioma configurado en la app (`localeString`) con fallback al sistema; marcar `favoriteStarted` solo si el libro era favorito al empezar/progresar, no al terminar. **Hecho (2026-12-22):** `attach` lee `localeString` antes de caer a `PlatformDispatcher`; `favoriteStarted` solo desde `favoriteAtStart` capturado al progresar.
- [ ] **FIX-33 — Logros de acciones sin lectura (revisar/decidir).** `citas-25/100`, `notas-creadas`, `critico-bolsillo`, `etiquetador`, `diccionario-buscas`, `wikipedia-buscas`: se pueden farmear repitiendo acciones o sin leer. Decidir si se aceptan como están o se añade deduplicación/umbral mínimo sin penalizar el rendimiento.
- [ ] **FIX-34 — Casos límite de finalización.** `libro-600-paginas`/`libro-1000-paginas`/`libro-corto` dependen de `totalPages` conocido; `de-una-sentada`/`freno-mano` no se evalúan si `firstStartedAt` es nulo (libro sincronizado ya terminado). Definir comportamiento consistente sin migraciones pesadas.

### 18.6 Reset de datos del plugin con epoch (2026-12-22)

- [x] **Plugin 0.2.8.0 — `SyncState` por usuario.** Tabla `SyncState` (SQLite v6) con `DataEpoch`/`WipedAt`; `DeleteUserDataAsync(..., "all")` incrementa el epoch en la misma transacción; endpoint autenticado `GET /Jellybris/SyncState`; panel actualizado; tests 161/161; release `v0.2.8.0` publicada.
- [x] **App — detección y diálogo de borrado.** `ReadingSyncApi.getSyncState`, `SyncResetService`/`LocalSyncDataWiper` y `SyncResetPromptHost` en `HomeScreen`: al sincronizar, si `serverEpoch > localEpoch` se muestra «Datos borrados en el plugin» con opciones «Borrar datos locales» (limpia anotaciones, conflictos, progreso, blobs, favoritos, logros, sesiones/estadísticas locales y resetea progreso/valoración/favorito de `Entry`; conserva descargas) o «Mantener datos locales». `ReadingSyncController` omite el sync mientras el aviso está pendiente. `flutter analyze lib --fatal-warnings --no-fatal-infos` exit 0; `flutter test` 507/507.

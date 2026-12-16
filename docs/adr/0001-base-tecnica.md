# ADR 0001 — Base técnica de Jellybris

- **Estado:** Aceptado
- **Fecha:** 2026-12-15
- **Alcance:** Etapas 1–5 de `workflow_state.md`
- **Decisores:** Amaru221 (decisiones de producto) + asistente (propuesta técnica)

## Contexto

Jellybris es una adaptación para Windows de JellyBook (MIT) que debe mantener el
soporte móvil (Android/iOS) y incorporar Linux. Sobre la base existente hay que
añadir lectores con anotaciones (subrayados, notas y marcadores) y sincronizarlas
por usuario mediante un plugin propio de Jellyfin. Este ADR deja registradas las
decisiones que condicionan el resto del desarrollo.

## Decisiones

### 1. Plataformas y base

- Se parte del código MIT de JellyBookOrg/JellyBook conservando su aviso de
  copyright original en `LICENSE.md` y `THIRD_PARTY_NOTICES.md`.
- Windows es la plataforma principal; Android se mantiene y Linux se compila y
  empaqueta en la Etapa 5. iOS/macOS quedan preparados para cuando exista Xcode.
- La interfaz se adapta por tamaño: barra lateral en escritorio y navegación
  inferior en móvil.

### 2. Base de datos local — Isar (D-01)

- Se mantiene **Isar** con `isar_flutter_libs`. No se introduce
  `sqflite_common_ffi` ni se migran `Entry`, `Folder` o `Login`.
- Las anotaciones se modelarán como una colección Isar `BookAnnotation` con
  índices por `itemId`, `userId` y `updatedAt`.
- Motivo: Isar ya funciona en Windows y evita una migración sin beneficio claro.

### 3. Motor EPUB — Epub.js + WebView (D-02)

- EPUB se renderiza con **Epub.js** dentro de `flutter_inappwebview`:
  - WebView2 en Windows.
  - WebView nativo en Android/iOS/macOS.
  - WebKitGTK u otra alternativa que resuelva **D-10** en Linux.
- Se añade un puente JS↔Dart para selección, rangos CFI, resaltados, notas,
  índice, navegación y restauración de posición.
- `jellybook_epub_view` se mantiene como lector EPUB de Linux (D-10) y *fallback* en escritorio; el submódulo original se retiró en E2-T7 y se usa la copia vendorizada `third_party/jellybook_epub_view`.
- Implementación (E2-T2): `assets/epub_reader/` contiene `reader.html`, `reader.css`, `reader.js`, `epub.min.js` (Epub.js 0.3.93) y `jszip.min.js` (JSZip 3.10.1). El lector está en `lib/screens/readingScreens/epubReader.dart` y el *fallback* en `legacyEpubReader.dart`.
- En Windows `flutter_inappwebview_windows` necesita `nuget` en el `PATH` (descarga WebView2, Windows Implementation Library y nlohmann.json) y MSVC moderno exige definir `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS`.
- En Android se usa una copia parcheada de `flutter_inappwebview_android` 1.1.3 en `third_party/` porque AGP 9 rechaza `proguard-android.txt`.

### 4. Motor PDF — pdfrx (D-03)

- Se sustituye `pdfx` por **pdfrx** para tener zoom, selección de texto,
  resaltados, notas, búsqueda y localizadores por página/rectángulos.
- Implementación (E2-T3): `lib/screens/readingScreens/pdfReader.dart` usa `pdfrx` 3.7.0 (`PdfViewer.file`, `PdfViewerController`, `PdfTextSearcher`) con zoom, paneo, salto de página, búsqueda, selección de texto y anotaciones `BookAnnotation` (`format='pdf'`, `page`, `rects` normalizados 0..1).
- E2-T7: `pdfx` y `legacyPdfReader.dart` se retiraron; `pdfrx` es el único motor PDF (con reintento de carga en caso de error). `jellybook_epub_view` se conserva justificado por D-10 para Linux y como *fallback* de escritorio.
- `pdfrx` 3.7 requiere `archive ^4.7.1` e `image ^4.13.1` vía `dependency_overrides`; `epubx` 4.0.0 se vendoriza en `third_party/epubx` con `decodeImage(Uint8List)` adaptado a `image 4.x`.

### 5. Anotaciones y plugin propio (D-04, D-05)

- El MVP de anotaciones incluye **subrayados, notas y marcadores**. Exportar,
  importar, compartir, etiquetas avanzadas y estadísticas pasan al backlog.
- La sincronización se hace con un **plugin propio de Jellybris** en C#/.NET,
  no con `jellyfin-plugin-bookreader`.
- El plugin soporta **Jellyfin 12.x como mínimo** (referencia probada: 12.4.0),
  sobre **.NET 10** (`net10.0`, paquetes `Jellyfin.Controller`/`Jellyfin.Model`
  12.4.0; fijado en E4-T2), con `[ApiController]` + `[Authorize]`, `UserId`
  tomado del token y almacenamiento SQLite en la carpeta de datos del plugin
  (`<DataPath>/Jellybris/annotations.db`, `Microsoft.Data.Sqlite` 10.0.16;
  implementado en E4-T4).
- El plugin se desarrolla, prueba y documenta en su propio repositorio:
  **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris** (extraído de
  JellyBris el 2026-12-16; contiene el proyecto .NET, los tests y la
  documentación del alcance, API, almacenamiento y desarrollo del plugin).
- El cliente Flutter es local-first: Isar primero, cola de cambios pendientes,
  fusión por `updatedAt`/`Revision`, *tombstones* y modo degradado si el plugin
  no está instalado. El cliente HTTP `AnnotationApi` y los DTOs de mapeo con
  `BookAnnotation` están en `lib/services/annotation_api.dart` y
  `lib/models/annotation_dto.dart` (E4-T6, ver `docs/plugin-client.md`). La
  cola local-first y el motor de sincronización están en
  `lib/services/annotation_sync_queue.dart`, `annotation_sync_engine.dart` y
  `annotation_sync_service.dart` (E4-T7/E4-T8, ver `docs/plugin-sync.md`). El
  estado de UI, modo degradado, reintento manual y hooks de login/lectores
  están en `lib/services/annotation_sync_controller.dart` y
  `lib/widgets/annotation_sync_banner.dart` (E4-T9/E4-T10, ver
  `docs/plugin-sync-ui.md`).

### 6. Extracción de archivos por plataforma

- **ZIP/CBZ:** extracción en Dart con `archive`, con protección *zip-slip* y
  orden natural de páginas.
- **RAR/CBR:**
  - Android/iOS: `unrar_file`, encapsulado en `ArchiveExtractor` (D-06).
  - Windows: 7-Zip empaquetado (`data/tools/7z.exe` + `7z.dll`, LGPL/unRAR).
  - Linux/macOS: pendiente de **D-07** (7-Zip del sistema/empaquetado u otra
    alternativa).

### 7. Servicios de plataforma

Las diferencias entre sistemas se concentran en servicios:

| Servicio | Archivo | Responsabilidad |
| --- | --- | --- |
| Rutas y nombres | `lib/utils/app_paths.dart` | Directorios de datos/biblioteca, nombres seguros, URL, *zip-slip*, orden natural |
| Dispositivo | `lib/services/device_info_service.dart` | Nombre e ID de dispositivo para Jellyfin (Android, iOS, Windows, Linux, macOS) |
| Almacenamiento seguro | `lib/services/secure_storage_service.dart` | Credenciales y sesión en el almacén seguro del sistema |
| Imagen de portada | `lib/services/image_picker_service.dart` | Selección de imagen para editar metadatos |
| Audio en segundo plano | `lib/utils/background_service_compat.dart` | `flutter_background_service` solo en Android/iOS |
| Archivos comprimidos | `lib/services/archive_extractor.dart` | ZIP en Dart; RAR con `unrar_file` (móvil) o 7-Zip (escritorio) |
| Arrastre con ratón | `lib/utils/scroll_behavior.dart` | Habilita arrastre con ratón en escritorio |

- `unrar_file` y `flutter_background_service` se mantienen encapsulados como
  plugins solo-móviles (D-06).
- La migración Android antigua (`migrateToNewVersion`) se retiró: esta es la
  primera publicación de Jellybris y no hay usuarios previos que migrar.

### 8. Ventana de escritorio

- **Windows:** tamaño inicial adaptado al monitor primario, centrado explícito
  con `GetSystemMetrics` (FFI de `user32.dll`) y `window_manager` (API legacy).
- **Linux:** tamaño inicial 1320×860, mínimo 960×640, centrado con
  `windowManager.center()` (sin FFI de Windows).
- **macOS:** pendiente de validar cuando exista entorno Xcode.
- Se evita importar `package:window_manager/window_manager.dart` (API nueva con
  `cnativeapi`) porque su hook nativo bloquea `flutter test` en este entorno.

### 9. Integración continua — GitHub Actions (D-08)

- Workflow `.github/workflows/ci.yml` con dos jobs en cada push/PR a `main`:
  - **Windows (`windows-latest`):** `nuget/setup-nuget@v2` (requerido por
    `flutter_inappwebview_windows`), `flutter pub get`, `flutter analyze lib`,
    `flutter test`, `flutter build windows --release`.
  - **Android (`ubuntu-latest`):** Java 21, Flutter 3.50.3, SDK Android 36 y
    Build Tools 36/37, `flutter build apk --debug`.
- El job de **Linux (`ubuntu-latest`)** se añadirá en **E5-T8** reutilizando la
  lista de dependencias de `docker/linux-dev.Dockerfile`.
- Se fija Flutter **3.50.3** en CI para reproducibilidad.
- El workflow Android heredado de JellyBook y los scripts de firma iOS se
  eliminaron por no aplicar a Jellybris.

### 10. Entorno Linux

- La compilación Linux se valida en **Docker Ubuntu 24.04** con Flutter 3.50.3
  (`docker/linux-dev.Dockerfile`, imagen `jellybris-linux-dev:3.50.3`).
- Dependencias relevantes añadidas tras el primer build: `libcurl4-openssl-dev`
  (sentry-native) y `openjdk-21-jdk-headless` + `JAVA_HOME` (plugin FFI `jni`).
- `flutter build linux --release` ya genera el bundle correctamente en el
  contenedor; el empaquetado (`tar.gz`/`.deb`/AppImage) se decidirá en D-09.

## Consecuencias

- **Positivas:** decisiones de motores y plugin cerradas; base multiplataforma
  con servicios comunes; CI detecta regresiones en Windows y Android desde ya.
- **Costes/riesgos:**
  - Epub.js + WebView2 y pdfrx implican un puente nativo/Dart y pruebas de
    paridad antes de retirar los motores antiguos (E2-T7: `pdfx` retirado; `jellybook_epub_view` se mantiene justificado por D-10 para Linux).
  - El plugin propio exige mantener compatibilidad con Jellyfin 12.x y pruebas
    con servidor real/Docker.
  - Linux tiene decisiones abiertas (D-07 extracción RAR, D-09 empaquetado,
    D-10 WebView) que se resolverán en sus tareas.
- **Seguimiento:** `workflow_state.md` es la fuente de verdad del progreso y de
  las decisiones pendientes.

## Referencias

- `workflow_state.md`
- `LICENSE.md`, `LICENSE` y `THIRD_PARTY_NOTICES.md`
- `docker/linux-dev.Dockerfile`
- `.github/workflows/ci.yml`
- `test/app_paths_test.dart`, `test/epub_reader_test.dart`,
  `test/login_screen_smoke_test.dart`

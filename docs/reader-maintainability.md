# Mantenibilidad de lectores (E10-T11)

Los lectores EPUB activo, EPUB clásico/Linux, PDF y CBZ/CBR comparten ahora el
ciclo de vida de sincronización y sesiones en
`lib/services/reader_sync_lifecycle.dart` (`ReaderSyncLifecycle`):

- alta/baja del listener de `AnnotationSyncController` con control de
  generación para recargar anotaciones cuando cambia la sincronización;
- `onBookOpened` + snackbar de modo degradado al abrir el libro;
- notificación de cambios locales (`onLocalChange`);
- inicio/fin de sesión de lectura (`ReadingSessionTracker`);
- envío de progreso a `ReadingSyncController.onProgressChanged`.

Cada lector conserva únicamente su lógica específica de formato (render,
selección, anotaciones propias) y delega en `_syncLifecycle.start()`,
`syncOnOpen()`, `notifyLocalChange()`, `notifyProgressChanged()` y
`dispose()`. El caso Linux del lector EPUB activo llama a
`start(startSession: false)` porque deriva al lector clásico.

## Próximos pasos de división progresiva (no bloquean la Etapa 10)

Los archivos siguen siendo grandes; se dividirán por partes con tests de
regresión en tareas posteriores:

- `pdfReader.dart`: separar barra de herramientas/menús, búsqueda y capa de
  anotaciones del widget principal.
- `epubReader.dart`: separar puente JS/WebView, TTS y barra de herramientas.
- `settingsScreen.dart`: extraer secciones (Cuenta, Lectura, Anotaciones,
  Apariencia, Sistema, Actualizaciones) a widgets independientes.
- `cbrCbzReader.dart` y `legacyEpubReader.dart`: extraer menús contextuales y
  controles de navegación/zoom.

## Limitación conocida del EPUB clásico/Linux (D-10)

En Linux (y como *fallback* de escritorio) se usa `jellybook_epub_view`
(`legacyEpubReader.dart`). Los subrayados se guardan y gestionan en el panel
lateral, pero **no se pintan inline sobre el texto** en ese lector. No se
promete paridad visual completa con Epub.js hasta evaluar la integración de
`webview_cef` (D-10), que añade CEF (~330 MB) y C++20; mientras tanto la
limitación queda documentada y el resto de funciones (notas, marcadores,
sincronización y ajustes) siguen operativas.

# Modo degradado e integración de la UI de sincronización (E4-T9 / E4-T10)

- **Fecha:** 2026-12-16
- **Tareas:** E4-T9 (modo degradado) y E4-T10 (conectar la UI de notas con el
  repositorio y los estados de sincronización)
- **Archivos principales:**
  - `lib/services/annotation_sync_controller.dart`
  - `lib/widgets/annotation_sync_banner.dart`
  - `lib/widgets/annotations_panel.dart`
  - `lib/screens/loginScreen.dart`
  - `lib/screens/readingScreens/{epubReader,pdfReader,cbrCbzReader,legacyEpubReader}.dart`

## Controlador de sincronización

`AnnotationSyncController` (`ChangeNotifier`, instancia global
`AnnotationSyncController.instance`) mantiene el estado de la UI:

`AnnotationSyncUiState`:

- `phase`: `idle`, `syncing`, `synced`, `pluginUnavailable` o `error`.
- `pendingCount`: cambios locales pendientes del ámbito activo (global o libro).
- `lastSyncedAt`: último `serverTime` confirmado por el plugin.
- `errorMessage`: mensaje claro en español para el usuario.
  - `isSyncing`, `isPluginUnavailable`, `isDegraded` como helpers.

Métodos:

- `onLogin()`: hook tras login correcto; sincroniza todas las anotaciones del
  usuario y arranca la escucha de recuperación de conectividad. Nunca lanza
  error al login.
- `onBookOpened(itemId)`: hook al abrir un libro; sincroniza ese libro de forma
  incremental y actualiza `activeItemId`.
- `retry()`: reintento manual desde la UI sobre el ámbito activo (libro abierto
  o global).
- `onLocalChange(itemId)`: se llama tras crear/editar/borrar localmente; refresca
  el contador de pendientes y programa una subida con debounce (400 ms por
  defecto).
- `startConnectivityRecovery(...)`: al recuperar conectividad ejecuta el sync
  con backoff y actualiza el estado del controlador.
- `syncGeneration`: se incrementa tras cada sincronización/error; los lectores
  lo usan para recargar sus anotaciones locales desde Isar.

La fábrica por defecto crea `AnnotationSyncQueue`, `AnnotationSyncEngine` y
`AnnotationSyncService` a partir de `SharedPreferences` (`server`,
`accessToken`, `UserId`) e `Isar` (`BookAnnotationSchema`). En tests se inyecta
un `AnnotationSyncRuntime` falso o real mediante `runtimeFactory`.

## Modo degradado (E4-T9)

Si el plugin no está instalado o no está disponible
(`AnnotationApiErrorKind.pluginUnavailable`), o falla la sincronización:

- La lectura y las anotaciones locales siguen funcionando sin bloqueo.
- El estado pasa a `pluginUnavailable` o `error` con un mensaje claro; no se
  pierde ningún cambio local (`dirty` permanece en Isar).
- `AnnotationSyncBanner` en `AnnotationsPanel` muestra:
  - **Sincronización no disponible** (amarillo) con explicación de que las
    anotaciones siguen en local y botón de reintento.
  - **No se pudo sincronizar** (error) con el mensaje concreto y botón de
    reintento.
  - **Sincronizando anotaciones…**, **Anotaciones sincronizadas** o
    **Cambios pendientes en local** según el estado.
- Al abrir un libro, si el estado queda degradado, el lector muestra un
  `SnackBar` con el mensaje y acción **Reintentar**
  (`maybeShowAnnotationSyncSnackBar`), sin impedir la lectura ni el panel de
  notas.

## Integración de UI y repositorio (E4-T10)

- **Login** (`loginScreen.dart`): tras `LoginProvider.loginStatic` correcto se
  dispara `AnnotationSyncController.instance.onLogin()` en segundo plano.
- **Apertura de libro** (EPUB moderno, PDF, CBZ/CBR y EPUB clásico/Linux):
  - escuchan `AnnotationSyncController.instance` y recargan `_annotations`
    desde `BookAnnotationRepository` cuando cambia `syncGeneration`;
  - llaman a `onBookOpened` después de cargar el libro;
  - muestran el aviso/snackbar de modo degradado si procede.
- **Crear/editar/borrar anotación**: todos los lectores notifican
  `onLocalChange(itemId)` tras persistir en Isar, de modo que la cola local se
  sube al plugin (con debounce) sin bloquear la acción.
- **Panel de notas** (`AnnotationsPanel` / `showAnnotationsBottomSheet`):
  - renderiza `AnnotationSyncBanner` con el estado global y el botón
    **Reintentar sincronización** (`annotationSyncRetryButton`);
  - conserva los indicadores por anotación (`Local`, `Pendiente`,
    `Sincronizada`, `Conflicto`) y las acciones de saltar/editar/eliminar.

## Pruebas

- `test/annotation_sync_controller_test.dart` (6 pruebas): login/biblioteca,
  apertura de libro con contador de pendientes, modo degradado sin excepción,
  reintento manual que limpia el error, `onLocalChange` con debounce y
  recuperación de conectividad actualizando el estado.
- `test/annotations_panel_test.dart`: pruebas existentes de responsive/filtros
  más 3 nuevas: banner degradado a 360 px con reintento y notas visibles,
  estados de error/sincronizado y snackbar degradado con acción Reintentar.
- Suite completa: `flutter test` **145/145**.

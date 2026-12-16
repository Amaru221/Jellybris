# Sincronización de ajustes del lector mediante Client Data Blobs (E7-T5)

- **Fecha:** 2026-12-16
- **Tarea:** E7-T5 — Sincronizar ajustes del lector mediante Client Data Blobs
- **Modelo:** `lib/models/reader_settings.dart`
- **Servicio:** `lib/services/reader_settings_sync_service.dart`
- **Controlador:** `lib/services/reader_settings_controller.dart`
- **Plugin requerido:** Jellyfin.Plugin.Jellybris `0.2.1.0` o superior.

## Ajustes sincronizados

- Dirección de lectura (`readingDirection`: `LTR`, `RTL`, `VERTICAL`).
- Fuente EPUB (`epubFontFamily`) y tamaño (`epubFontScale`, 70–200 %).
- Vista de una/doble página (`epubPageLayout`).
- Colores de lectura (`epubReaderBackgroundColor`, `epubReaderTextColor`).
- Velocidad de audio (`audioPlaybackSpeed`, 0.5–3.0x).

Los ajustes se leen y aplican en los lectores EPUB activo y clásico, PDF,
CBZ/CBR y en el reproductor de audiolibros, además de la dirección de lectura
en Configuración.

## Blobs y migración

- **Global:** blob del usuario en `/Jellybris/Blobs/6a8a7f1e-4b1c-4c3c-9a3a-6a8a7f1e4b1c`
  (GUID reservado `BlobsController.GlobalSettingsItemId`, accesible sin ítem de
  biblioteca). Payload versionado:
  `{ schemaVersion: 1, kind: "reader-settings", scope: "global", updatedAt, settings }`.
- **Por libro:** blob bajo el `itemId` real del libro con `scope: "book"` y
  `bookId`. Se guarda un snapshot local por libro en
  `readerBookSettings:<itemId>`; al abrir un libro se intenta sincronizar su
  blob y se aplican los ajustes del libro si existen, manteniendo los globales
  intactos.
- **Migración:** si existen claves de lector en `SharedPreferences` sin
  `readerSettingsUpdatedAt`, se marcan como `dirty` con la marca de tiempo
  actual y se suben en el primer sync. Sin sesión o sin plugin no se pierde
  nada: los ajustes locales siguen siendo la fuente y quedan pendientes.

## Conflictos por `updatedAt`

- El blob viaja con el `updatedAt` local. El servidor devuelve `409` si su
  copia es más reciente.
- Si el remoto es más reciente (o empata), gana el remoto y se aplican sus
  valores en `SharedPreferences`/snapshot local.
- Si el local `dirty` es estrictamente más reciente, se empuja al servidor.
  Ante un `409` inesperado se compara de nuevo por `updatedAt` y se aplica el
  remoto si corresponde; si el payload remoto es inválido se conservan los
  ajustes locales.
- Al guardar cambios locales se marca `dirty` y se programa un sync con
  debounce de 400 ms; Configuración y el diagnóstico permiten sincronizar
  manualmente.

## Modo degradado

- Sin sesión Jellyfin: los lectores usan los ajustes locales; el estado del
  controlador informa de que hace falta iniciar sesión.
- Sin plugin / plugin antiguo / sin red / error de servidor: se conservan los
  ajustes locales y el estado (`ReaderSettingsController.uiState`) expone
  `pluginUnavailable` o `error` con mensaje y código; al reintentar se suben
  los cambios pendientes.
- En Configuración → **Ajustes del lector** se muestra el estado y el botón
  **Sincronizar ajustes**; **Sincronizar ahora** del diagnóstico también
  sincroniza los ajustes globales.

## Pruebas

- `test/reader_settings_sync_test.dart`: normalización del modelo, migración
  desde `SharedPreferences`, push/pull remoto, conflictos por `updatedAt`,
  `409` del servidor, payload remoto corrupto, ajustes por libro (pull en otro
  dispositivo, push local más reciente, conflicto), modo degradado y
  recuperación, ausencia de sesión y `resolveSettingsForBook`.
- Plugin: `ClientDataBlobControllerTests.GlobalSettingsBlob_IsAccessibleWithoutLibraryItem`
  (GET/PUT/batch del GUID global sin ítem de biblioteca y aislamiento entre
  usuarios).

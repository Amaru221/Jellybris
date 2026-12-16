# Diagnóstico avanzado de sincronización (E7-T4)

- **Fecha:** 2026-12-16
- **Tarea:** E7-T4 — Diagnóstico avanzado de sincronización
- **Servicio:** `lib/services/sync_diagnostics_service.dart`
- **Pantalla:** `lib/screens/sync_diagnostics_screen.dart`
- **Modelo de errores recientes:** `lib/models/sync_error_record.dart`
- **Acceso:** Configuración → **Diagnóstico de sincronización**.

## Qué muestra

- **Estado general** (`Saludable`, `Requiere atención` o `Con problemas`) con
  última sincronización, total de pendientes, conflictos, estado del plugin y
  de la sesión.
- **Sesión y plugin:** sesión de Jellyfin configurada/autenticada, servidor,
  usuario, sesión de lectura activa (`ReadingSessionTracker`), estado del
  plugin derivado de los estados de sincronización y fase/error actual de
  anotaciones y de progreso/ajustes.
- **Pendientes por libro:** agrupa cambios locales `dirty` de anotaciones,
  progreso de lectura y blobs de ajustes por `itemId`, con título del libro,
  desglose (`Progreso`, `Ajustes`, `Anotaciones`, `Total`) y último cambio.
- **Conflictos:** contador desde `AnnotationConflictRepository` y acceso al
  centro de conflictos.
- **Errores recientes:** historial acotado (20) de errores de anotaciones y de
  progreso con origen, código, mensaje y fecha; se conserva tras recuperarse la
  sincronización.
- **Causas y acciones:** lista accionable generada a partir de la sesión, el
  estado del plugin, los códigos de error y los pendientes/conflictos.

## Acciones

- **Sincronizar ahora:** ejecuta `AnnotationSyncController.syncNow()` y
  `ReadingSyncController.syncNow()` (ámbito global) y recarga el diagnóstico.
- **Reintentar este libro:** ejecuta `retryItem(itemId)` en ambos
  controladores y recarga el diagnóstico.
- **Revisar conflictos:** abre `AnnotationConflictsScreen` y recarga al volver.
- **Actualizar diagnóstico / pull-to-refresh:** reconstruye el informe local.

## Mapeo de estados y errores

- `derivePluginStatus`: `pluginUnavailable` → no disponible; `invalidResponse`
  → desactualizado; cualquier fase `synced` sin bloqueo → disponible; en otro
  caso → sin comprobar.
- `buildSyncIssues` traduce:
  - Sin sesión / sesión caducada → acciones de inicio de sesión.
  - Plugin no disponible / desactualizado → instalar o actualizar a `0.2.2.0`.
  - `networkError` → sin conexión, reintento y subida al reconectar.
  - `forbidden`, `serverError`, `validationError`, `unexpected` → causa y
    acción específicas.
  - Conflictos pendientes → revisar conflictos.
  - Cambios pendientes → sincronizar ahora.

## Pruebas

- `test/sync_diagnostics_service_test.dart`: mapeo puro de estados/errores y
  agregación real en Isar (pendientes por libro, títulos, conflictos, historial
  de errores ordenado, última sincronización, sesión/plugin y nivel de salud).
- `test/sync_diagnostics_screen_test.dart`: contenido completo, acciones de
  sincronizar/reintentar/conflictos, estado de error con recuperación y
  renderizado sin overflow en 360/768/1280/1920 px.
- `test/annotation_sync_controller_test.dart` y
  `test/reading_sync_controller_test.dart`: código de error, historial de
  errores tras recuperación, `syncNow` global y `retryItem` por libro.

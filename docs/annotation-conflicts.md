# Centro de conflictos de anotaciones (E7-T1)

- **Fecha:** 2026-12-16
- **Tarea:** E7-T1 — Centro de conflictos de anotaciones
- **Modelo Isar:** `lib/models/annotation_conflict.dart` (+ `.g.dart`)
- **Repositorio/resolución:** `lib/services/annotation_conflict_repository.dart`
- **Pantalla:** `lib/screens/annotation_conflicts_screen.dart`
- **Motor/integración:** `lib/services/annotation_sync_engine.dart`,
  `lib/services/annotation_sync_controller.dart`, `lib/main.dart`
- **Accesos:** tarjeta en **Configuración** y botón con badge en la cabecera del
  panel de anotaciones.

## Persistencia

Cada conflicto detectado por `AnnotationSyncEngine` se guarda en la colección
Isar `AnnotationConflict` con:

- `id`, `userId`, `itemId`, `annotationId` y `conflictCopyId`.
- `localJson` y `remoteJson`: snapshots completos de ambas versiones.
- `detectedAt`.

La copia de conflicto del motor se conserva; ninguna versión se pierde antes
de que el usuario decida. El contador de conflictos pendientes se muestra en
Configuración, en el panel de anotaciones (badge) y en la cabecera de la
pantalla.

## Pantalla y acciones

`AnnotationConflictsScreen` muestra contexto del libro (título desde `Entry` o
UUID), tipo, formato, fecha y estado de cada versión. En pantallas anchas las
versiones se muestran lado a lado; en estrechas se apilan. Acciones:

- **Conservar local:** deja la versión local como anotación canónica, la marca
  pendiente para subir y elimina la copia de conflicto (tombstone).
- **Conservar remota:** deja la versión del servidor como canónica, la marca
  pendiente para actualizar el servidor y elimina la copia.
- **Conservar ambas:** mantiene las dos como anotaciones independientes y
  pendientes de subir; crea una copia nueva si no existía `conflictCopyId`.
- **Marcar resuelto:** limpia los indicadores `conflict` sin descartar filas
  pendientes.

Tras cada acción se elimina el registro de conflicto y se llama a
`AnnotationSyncController.instance.retry()` para reintentar la subida; si la
red falla, los cambios quedan en local.

## Pruebas

- `test/annotation_conflict_repository_test.dart`: snapshots/codificación,
  keepLocal, keepRemote, keepBoth (con y sin copia), markResolved.
- `test/annotation_conflicts_screen_test.dart`: render lado a lado en 1280 px,
  sin overflow en 360 px, contador, acciones y snapshot eliminado.
- `test/annotation_sync_engine_test.dart`: el motor persiste el conflicto con
  ambas versiones al detectar ediciones concurrentes.

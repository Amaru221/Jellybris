# Cola local-first y motor de sincronización de anotaciones (E4-T7 / E4-T8)

- **Fecha:** 2026-12-16
- **Tareas:** E4-T7 (repositorio local-first + cola) y E4-T8 (motor de sincronización)
- **Archivos:**
  - `lib/services/book_annotation_repository.dart`
  - `lib/services/annotation_sync_queue.dart`
  - `lib/services/annotation_sync_engine.dart`
  - `lib/services/annotation_sync_service.dart`
- **Depende de:** `AnnotationApi` / `AnnotationDto` (E4-T6, ver
  `docs/plugin-client.md`)

## E4-T7 — Cola local-first

Todas las lecturas y escrituras de la UI pasan por Isar
(`BookAnnotationRepository`); la red nunca es necesaria para leer o editar:

- `save` / `enqueueUpsert`: guarda en Isar, refresca `updatedAt` y marca
  `dirty = true`.
- `softDelete` / `enqueueDelete`: crea un tombstone local (`deletedAt`,
  `updatedAt`, `dirty = true`).
- `restore`: recupera un tombstone como cambio pendiente.
- `pendingChanges({userId, itemId?, limit?})`: cola de subida ordenada por
  `updatedAt`; incluye altas/ediciones y tombstones. `pendingUpserts` y
  `pendingTombstones` permiten separar ambos tipos. `itemId` opcional filtra la
  cola de un libro.
- `markSynced`: confirma una fila con `serverRevision` y `syncedAt`, dejando
  `dirty = false` y `conflict = false`.
- `applyRemote` / `applyServerVersion`: aplica la versión devuelta por el
  servidor (incluidos tombstones), conserva el `isarId` local si existía, deja
  la fila limpia y guarda `serverRevision`, `lastSyncedAt` y `dirty = false`.

`AnnotationSyncQueue` expone esa cola con:
`enqueueUpsert`, `enqueueDelete`, `pending`, `snapshot` (total, upserts,
tombstones), `pendingCount`, `markSynced`, `applyServerVersion` y `getById`.

Campos de estado usados: `dirty`, `lastSyncedAt`, `serverRevision`,
`deletedAt` y `conflict`.

## E4-T8 — Motor de sincronización

### Flujo incremental (pull-first, push-second)

`AnnotationSyncEngine.sync({userId, itemId?, push = true, sinceOverride?})`:

1. **Pull:** llama a `POST /Jellybris/Annotations/Sync` con `changes: []`,
   `since` del cursor persistido (por servidor + usuario + libro/global) y
   `itemId` opcional.
2. **Merge:** aplica las anotaciones remotas al store local (ver reglas de
   fusión abajo).
3. **Push:** si quedan cambios pendientes (`dirty = true`, incluidos los
   tombstones y las copias de conflicto), llama de nuevo a `Sync` con esos
   cambios y `since = serverTime` del pull. Aplica la respuesta (eco de las
   subidas + cambios concurrentes).
4. **Cursor:** guarda el `serverTime` final en
   `SharedPreferencesAnnotationSyncCursorStore` con clave
   `annotationSyncSince:<serverUrl>|<userId>|<itemId|*>`.
   `InMemoryAnnotationSyncCursorStore` existe para tests.

Hacer el pull antes del push permite detectar cambios remotos de otros
dispositivos usando `serverRevision` antes de sobrescribirlos.

### Fusión por `updatedAt` + `revision`

Para cada anotación remota:

- No existe en local o local está limpia (`dirty = false`): se aplica la
  versión remota.
- Local está pendiente (`dirty = true`) y el contenido es igual al remoto
  (eco de nuestra subida u otro dispositivo con el mismo cambio): se aplica la
  versión remota y queda limpia/sincronizada.
- `remote.revision <= local.serverRevision`: el remoto no es más nuevo que la
  base local; se mantiene el cambio local pendiente para subirlo.
- Conflicto real (`remote.revision > local.serverRevision` y contenido
  distinto):
  - Gana el lado con `updatedAt` más reciente (empate: remoto).
  - El perdedor se conserva como **copia de conflicto**: nueva anotación local
    con UUID nuevo, mismos campos de contenido, `dirty = true`,
    `serverRevision = 0`, que se sube como anotación nueva en el push.
  - Si los perdedores son tombstones no se crea copia (no hay contenido que
    preservar).
  - `AnnotationSyncSummary.conflicts` devuelve
    `AnnotationSyncConflict(annotationId, conflictCopyId, winner)`.

### Tombstones

- Los borrados locales se envían como cambios con `deletedAt` y se confirman
  como tombstones limpios (`dirty = false`, `deletedAt` conservado).
- Un tombstone remoto más reciente sustituye a la versión local y evita que la
  anotación «resucite» al sincronizar otro dispositivo.
- Un tombstone local pendiente más reciente que el remoto se mantiene y se
  sube.

### Reintentos, backoff y conectividad

`AnnotationSyncService`:

- `syncOnLogin({userId})`: sincronización completa del usuario (todas las
  anotaciones, cursor global).
- `syncOnBookOpened({userId, itemId})`: sincronización incremental limitada a
  un libro al abrirlo.
- `syncWithRetry(...)`: reintenta con backoff exponencial
  (`initialBackoff * backoffMultiplier^intento`, por defecto 3 intentos, 1 s y
  factor 2) solo para errores transitorios (`networkError` y `serverError`).
  Errores de validación, permisos, autenticación, `notFound`,
  `pluginUnavailable` o `notConfigured` no se reintentan.
- `startConnectivityRecovery(onlineStream, userIdProvider, itemId?, onError?)`:
  escucha una transición offline → online y dispara `syncWithRetry`; eventos
  online consecutivos no relanzan la sincronización.
- `onlineConnectivityStream([Connectivity?])` y
  `hasOnlineConnectivity(results)` envuelven `connectivity_plus` para producir
  el stream booleano de conectividad.

La integración en pantallas (avisos de modo degradado, indicadores de estado,
reintento manual y hook de login/libro) corresponde a E4-T9/E4-T10.

## Pruebas

- `test/annotation_sync_queue_test.dart` (4 pruebas): cola de upserts y
  tombstones, snapshot/filtros/limit, aislamiento por usuario, `markSynced` y
  `applyServerVersion` con conservación de `isarId`.
- `test/annotation_sync_engine_test.dart` (6 pruebas con API Jellyfin falsa en
  memoria + Isar real): pull incremental y cursor, push de upsert y tombstone,
  conflicto con victoria remota/local y copia de conflicto, tombstone remoto y
  sync limitado a un libro.
- `test/annotation_sync_service_test.dart` (6 pruebas): delegación login/libro,
  backoff exponencial, no reintento de errores no transitorios, agotamiento de
  intentos, disparo solo en offline → online y helper de conectividad.

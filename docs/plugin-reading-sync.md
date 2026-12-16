# Jellybris - integración offline-first de lectura en Flutter (E6-T6)

- **Fecha:** 2026-12-16
- **Tarea:** E6-T6 - Integración offline-first en JellyBris (Flutter)
- **Modelos/DTOs:** `lib/models/reading_sync_dto.dart`
- **Persistencia local Isar:** `lib/models/reading_sync_local.dart` (+ `.g.dart`)
- **API cliente:** `lib/services/reading_sync_api.dart`
- **Repositorio local:** `lib/services/reading_sync_repository.dart`
- **Motor de sincronización:** `lib/services/reading_sync_engine.dart`
- **Servicio con reintentos/conectividad:** `lib/services/reading_sync_service.dart`
- **Controlador de estado:** `lib/services/reading_sync_controller.dart`
- **Seguimiento de sesiones:** `lib/services/reading_session_tracker.dart`
- **UI:** `lib/widgets/reading_sync_status_banner.dart`,
  `lib/screens/reading_statistics_screen.dart`

## Cliente REST (`ReadingSyncApi`)

Reutiliza la sesión autenticada de Jellyfin y los tipos de error de
`AnnotationApi` (`AnnotationApiSession`, `AnnotationApiException`), con las
mismas reglas de detección de plugin ausente (`404` sin `not_found`, `405`,
`501`) y mapeo de `401/403/400/5xx/red`.

| Método | Endpoint | Comportamiento cliente |
| --- | --- | --- |
| `GET` | `/Jellybris/Progress/{itemId}` | `null` si `404 not_found`; el resto de errores se propagan. |
| `PUT` | `/Jellybris/Progress/{itemId}` | `409` devuelve `ReadingProgressWriteResult(conflict: true, progress: estadoServidor)`; `200` devuelve el progreso guardado. |
| `PUT` | `/Jellybris/Progress/batch` | Cambios por lotes (hasta 100); conflictos por elemento en `results`. |
| `GET/PUT` | `/Jellybris/Blobs/{itemId}` | Blob opaco literal; `404 not_found` → `null`; `409` devuelve el blob actual del servidor. |
| `PUT` | `/Jellybris/Blobs/batch` | Blobs por lotes con conflictos por elemento. |
| `POST` | `/Jellybris/Sessions/start` | Inicia una sesión de lectura. |
| `POST` | `/Jellybris/Sessions/{sessionId}/heartbeat` | `409` se traduce a `ReadingSessionHeartbeatResult(closed: true, session: estadoActual)` sin lanzar error. |
| `POST` | `/Jellybris/Sessions/{sessionId}/end` | Cierre idempotente. |
| `GET` | `/Jellybris/Statistics` | Estadísticas del usuario autenticado. |

DTOs (`reading_sync_dto.dart`): `ReadingProgressDto`,
`ReadingProgressWriteResult`, `ReadingProgressBatchResponse/Result`,
`ClientDataBlobDto`, `ClientDataBlobWriteResult`,
`ClientDataBlobBatchResponse/Result`, `ReadingSessionDto`,
`ReadingSessionHeartbeatResult`, `ReadingStatisticsDto`,
`DailyReadingStatisticsDto` y `BookReadingTimeDto`. El progreso enviado nunca
incluye `userId`; los blobs conservan el JSON como valor opaco.

## Persistencia local en Isar

Dos colecciones nuevas (registradas en `main.dart`):

### `ReadingProgressLocal`

- Clave única `localKey = "<userId>|<itemId>"`; índices por `userId`, `itemId`,
  `dirty` y fechas.
- Campos de los 3 niveles (`percentage`, `position`, `isFinished`,
  `currentPage`, `totalPages`, `chapterIndex`, `chapterTitle`,
  `pageInChapter`, `totalPagesInChapter`), `deviceId`, `lastReadAt` (vector de
  conflicto), `updatedAt`, `revision`, `dirty`, `lastSyncedAt` y `conflict`.
- `saveLocalProgress` guarda/actualiza y marca `dirty = true`;
  `markProgressSynced` guarda el estado del servidor con `dirty = false`;
  `pendingProgress` devuelve la cola local ordenada por `updatedAt`.

### `ClientDataBlobLocal`

- Clave única `localKey = "<userId>|<itemId>"`; índices por `userId`, `itemId`
  y `dirty`.
- Guarda `dataJson` (JSON literal), `deviceId`, `updatedAt` (vector de
  conflicto), `serverUpdatedAt`, `revision`, `dirty`, `lastSyncedAt` y
  `conflict`.
- `saveLocalBlob` / `markBlobSynced` / `pendingBlobs` forman la cola de blobs.

### Cola de cambios pendientes

`ReadingSyncRepository.pendingCount(userId, itemId?)` suma los registros sucios
de ambas colecciones. No se pierde nada si la app se cierra sin conexión: las
siguientes ejecuciones retoman los pendientes desde Isar.

## Resolución de conflictos (`409 Conflict`)

`reading_sync_merge.dart` implementa la fusión determinista:

- **Progreso:** gana el estado con mayor `percentage` para `position` y datos
  de página/capítulo (con fallback a los campos no vacíos del otro estado),
  `isFinished = local || server`, `totalPages`/`totalPagesInChapter` se
  conservan si el ganador no los trae, `lastReadAt` pasa a ser el más reciente
  entre cliente, servidor y reloj local, y `revision` es la del servidor. Si el
  resultado difiere del servidor se guarda `dirty` y se reintenta la subida; si
  coincide, se marca limpio. No se pierde progreso más avanzado ni el estado
  terminado.
- **Blobs opacos:** `mergeBlobJson` fusiona objetos JSON recursivamente
  (conflictos escalares: gana el servidor por ser más reciente; claves
  exclusivas locales se conservan) y une arrays conservando primero el orden
  del servidor y añadiendo elementos locales únicos. Si el resultado difiere
  del servidor se guarda `dirty` y se reintenta; si es igual, queda limpio.

En lotes (`syncPending`), los conflictos se fusionan por elemento, los cambios
válidos se confirman y solo los fusionados que difieren del servidor se
reenvían en un lote de reintento.

## Disparadores de sincronización

`ReadingSyncController` (singleton `instance`):

- **Al iniciar sesión:** `LoginScreen._connect` llama a `onLogin()`, que sube
  todos los pendientes (progreso y blobs en lotes de hasta 100) y arranca la
  escucha de recuperación de conectividad.
- **Al abrir un libro:** `ReadingScreen._open` llama a `onBookOpened(itemId)`
  (con timeout de 3 s para no bloquear la apertura). El motor descarga el
  progreso y el blob remotos, empuja pendientes locales si existen y, tras
  confirmar, aplica el progreso remoto al `Entry` local (`progress`, `epubCfi`,
  `pageNum`) para reanudar en el lector.
- **Al cambiar el progreso:** los lectores EPUB activo, EPUB clásico/Linux,
  PDF, CBZ/CBR y audiolibros llaman a `onProgressChanged(...)` tras guardar en
  `Entry`; se persiste en `ReadingProgressLocal` como pendiente y se programa
  una sincronización con debounce de 400 ms.
- **Cambios de blobs:** `onBlobChanged(itemId, data)` persiste el blob local y
  programa la sincronización.
- **Al recuperar conectividad:** `startConnectivityRecovery()` escucha la
  transición offline → online con `connectivity_plus` y ejecuta la subida con
  reintentos.
- **Reintento manual:** `retry()` repite el ámbito activo (libro o global).

`ReadingSyncService` aplica hasta 3 intentos con backoff exponencial para
errores de red o `5xx`; los errores no reintentables (`pluginUnavailable`,
`forbidden`, validación, auth) se propagan inmediatamente al controlador.

## Sesiones de lectura desde los lectores

`ReadingSessionTracker` (singleton `instance`):

- Los lectores llaman a `startSession(itemId)` al iniciar (si no hay sesión
  Jellyfin activa o falla la red/plugin, no hace nada) y a `endSession()` en
  `dispose`.
- Envía `heartbeat` cada minuto mientras la sesión está activa; un `409`
  (sesión cerrada por `end` o por la tarea programada de Jellyfin) detiene el
  temporizador local sin errores.
- `endSession()` cancela el temporizador y envía `end` en modo best-effort; si
  falla, el servidor cerrará la sesión inactiva por timeout.

## UI y modo degradado

- **Ajustes → «Progreso y estadísticas de lectura»** (tarjeta
  `readingStatisticsEntry`): muestra el estado de sincronización (pendientes,
  sincronizado o plugin no disponible) y abre la pantalla de estadísticas.
- **`ReadingStatisticsScreen`:** banner de estado
  (`ReadingSyncStatusBanner`) con reintento manual, tarjetas de tiempo total,
  sesiones, libros terminados, media diaria y rachas actual/más larga, gráfico
  de barras de los últimos 30 días y lista de tiempo por libro. Si la carga
  falla, muestra una tarjeta de error con mensaje claro y botón de reintento.
- **Modo degradado:** si el plugin no está instalado o el servidor no responde,
  el estado pasa a `pluginUnavailable`/`error`, el banner indica que se sigue
  trabajando en local, el lector continúa guardando progreso en Isar y la cola
  de pendientes se conserva para el siguiente `retry` o reconexión.

## Pruebas

- `test/reading_sync_api_test.dart`: cliente HTTP con adaptador Dio falso
  (GET/PUT progreso, `404 not_found` vs plugin ausente, `409` individual y
  batch, blobs, sesiones `start`/`heartbeat`/`end`, estadísticas, mapeo de
  errores de red/HTTP).
- `test/reading_sync_repository_test.dart`: persistencia Isar, cola pendiente,
  marcar sincronizado, fusión de progreso y blobs, `applyProgressToEntry`.
- `test/reading_sync_engine_test.dart`: descarga al abrir libro, subida de
  pendientes individuales/en lote, `409` con fusión y reintento sin pérdida de
  datos, plugin ausente conservando pendientes.
- `test/reading_sync_controller_test.dart`: `onLogin`, `onProgressChanged`,
  `onBlobChanged`, `onBookOpened`, modo degradado y recuperación con reintento,
  sin sesión Jellyfin y recuperación por conectividad.
- `test/reading_session_tracker_test.dart`: inicio/heartbeat/fin, `409` que
  detiene el seguimiento y degradación silenciosa sin sesión/plugin.
- `test/reading_statistics_screen_test.dart`: render de estadísticas y banner,
  estado degradado con reintento en 360 px y formato de duraciones.

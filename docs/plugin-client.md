# Cliente del plugin Jellybris — `AnnotationApi` (E4-T6)

- **Fecha:** 2026-12-16
- **Tarea:** E4-T6 — `AnnotationApi`
- **Implementación:** `lib/services/annotation_api.dart`
- **DTOs y mapeo:** `lib/models/annotation_dto.dart`
- **Tests:** `test/annotation_api_test.dart`
- **Contrato del plugin:** repositorio externo
  https://github.com/Amaru221/Jellyfin.Plugin.Jellybris (`docs/plugin-api.md`)

## Sesión y cabecera `Authorization`

`AnnotationApiSession` contiene la sesión activa de Jellyfin:

- `serverUrl` (se normaliza quitando `/` finales),
- `accessToken`,
- `client`, `device`, `deviceId`, `version`.

`AnnotationApiSession.fromPreferences(SharedPreferences)` los lee de las claves
que guarda el login de Jellybris (`server`, `accessToken`, `client`, `device`,
`deviceId`, `version`). Si faltan `server` o `accessToken` lanza
`AnnotationApiException` con `kind = notConfigured`.

Cada petición envía:

```text
Authorization: MediaBrowser Client="<client>", Device="<device>", DeviceId="<deviceId>", Version="<version>", Token="<accessToken>"
```

También se puede construir el cliente directamente:

```dart
final api = await AnnotationApi.fromPreferences();
// o
final api = AnnotationApi(
  session: AnnotationApiSession(serverUrl: server, accessToken: token),
);
```

## Operaciones

Base: `<serverUrl>/Jellybris/Annotations` (Dio, timeouts configurables).

| Método Dart | HTTP | Uso |
| --- | --- | --- |
| `listAnnotations(itemId: ..., includeDeleted: false)` | `GET /Jellybris/Annotations` | Lista las anotaciones del usuario para un libro. |
| `upsertAnnotation(BookAnnotation)` | `POST /Jellybris/Annotations` | Crea o actualiza (*upsert*) una anotación. |
| `updateAnnotation(BookAnnotation)` | `PUT /Jellybris/Annotations/{id}` | Edita una anotación existente. |
| `deleteAnnotation(id)` | `DELETE /Jellybris/Annotations/{id}` | Borrado lógico; devuelve el tombstone del servidor. |
| `syncAnnotations(changes: [...], since: ..., itemId: ...)` | `POST /Jellybris/Annotations/Sync` | Lote de cambios + descarga incremental desde `since`. |
| `isPluginAvailable(itemId: ...)` | `GET /Jellybris/Annotations` | Devuelve `true` o `false` si el plugin no está instalado. |

Todas aceptan un `CancelToken` opcional.

## DTOs y mapeo local ↔ remoto

`AnnotationDto` refleja el JSON camelCase del plugin:

- `id`, `userId`, `itemId`, `kind`, `format`, `cfiStart`, `cfiEnd`, `page`,
  `rects`, `selectedText`, `note`, `color`, `createdAt`, `updatedAt`,
  `deletedAt`, `revision`.
- `kind` se serializa como `highlight` / `note` / `bookmark`.
- `AnnotationDto.fromLocal(BookAnnotation)` convierte la entidad Isar local;
  `toRequestJson()` omite `userId` (el plugin lo obtiene del token) y envía
  fechas UTC ISO-8601 y `deletedAt` si existe.
- `AnnotationDto.fromJson(json)` parsea la respuesta del plugin.
- `AnnotationDto.toLocal({syncedAt})` devuelve un `BookAnnotation` con
  `dirty = false`, `conflict = false`, `serverRevision = revision` y
  `lastSyncedAt = syncedAt ?? ahora UTC`.
- `AnnotationSyncResult` contiene `serverTime`, `applied` y la lista de
  `AnnotationDto` devuelta por `Sync` (incluidos tombstones).

## Errores y detección de plugin ausente

Los errores de Dio se traducen a `AnnotationApiException` con `kind`:

| `AnnotationApiErrorKind` | Situación |
| --- | --- |
| `pluginUnavailable` | `404` sin cuerpo `{"code":"not_found"}` del plugin (ruta inexistente), `405` o `501`. `isPluginUnavailable` es `true`. |
| `notConfigured` | No hay sesión Jellyfin en preferencias. |
| `notAuthenticated` | `401`. |
| `forbidden` | `403` (sin acceso al `itemId`). |
| `notFound` | `404` con `code = not_found` (la anotación no existe para el usuario). |
| `validationError` | `400` con `code = validation_error` y mensaje del plugin. |
| `serverError` | `5xx`. |
| `networkError` | Error de conexión/timeout/transporte. |
| `invalidResponse` | Respuesta JSON con forma inesperada. |

`isPluginAvailable(itemId: ...)` captura únicamente `pluginUnavailable` y
devuelve `false`; el resto de errores se propagan para que las capas
superiores distingan plugin ausente, sesión caducada, permisos o red.

## Alcance

E4-T6 entrega el cliente HTTP y el mapeo. La cola local-first y el motor de
sincronización están en `docs/plugin-sync.md` (E4-T7/E4-T8). El modo degradado
en UI y la integración con el panel de notas corresponden a E4-T9/E4-T10.

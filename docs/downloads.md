# Descargas reanudables y cola (E8-T1)

Jellybris descarga los libros con `DownloadManager`
(`lib/services/download_manager.dart`), una cola independiente de las
pantallas que permite pausar, reanudar, cancelar y reintentar sin perder lo
ya descargado.

## Flujo

1. `DownloadScreen` encola la entrada con la URL
   `<servidor>/Items/<id>/Download` y las cabeceras de autenticación de
   Jellyfin (o reutiliza la tarea existente si ya está en cola).
2. `DownloadManager` escribe el flujo directamente a disco en un archivo
   temporal `.<id>.<timestamp>.part` dentro de la biblioteca local, sin
   cargar el archivo completo en memoria.
3. Al terminar se valida la integridad y se prepara el archivo con
   `prepareDownloadedFile` (`lib/services/download_preparer.dart`):
   - PDF, EPUB y audio se mueven a su carpeta definitiva y se leen sus
     metadatos.
   - CBZ/ZIP y CBR/RAR se extraen con `ArchiveExtractor` (Dart para ZIP,
     7-Zip empaquetado en escritorio o `unrar_file` en móvil) y se procesa
     `ComicInfo.xml` si existe.
4. La entrada se marca como `downloaded` en Isar y se actualiza su
   `folderPath`/`filePath`.

## Reanudación (`Range` / `If-Range`)

- Si existe un archivo temporal con bytes recibidos, la siguiente petición
  envía `Range: bytes=<recibidos>-` y, cuando el servidor lo permite,
  `If-Range: <ETag o Last-Modified>`.
- Si el servidor responde `206 Partial Content` se continúa desde ese byte y
  se toma el tamaño total de `Content-Range`.
- Si el servidor ignora el rango (`200 OK`) o el validador ya no coincide, se
  descarta el archivo temporal y se empieza de cero; el usuario nunca obtiene
  un archivo corrupto por una reanudación inválida.
- Un `416 Range Not Satisfiable` con el archivo ya completo finaliza la tarea;
  en otro caso se reintenta desde cero.

## Cola, prioridad y concurrencia

- La cola vive en `<directorio de datos de la app>/download_queue.json` y se
  guarda en cada cambio de estado relevante; al arrancar la app
  (`lib/main.dart`) se llama a `DownloadManager.instance.init()`, que
  restaura las tareas pendientes, ajusta los bytes recibidos al tamaño real
  del temporal y las vuelve a encolar. Las cabeceras sensibles
  (`Authorization`, `Cookie`) no se persisten: se reconstruyen desde la
  sesión segura al reanudar.
- **Caché compartida (E10-T6):** las referencias de `.refs.json` se
  serializan con un bloqueo en proceso para que descargas/liberaciones
  concurrentes no pierdan perfiles; si `.refs.json` falta o está corrupto,
  `release` no borra carpetas compartidas (se conserva el archivo corrupto
  como `.corrupt-<timestamp>` al volver a registrar referencias).
  `findCachedDownload` y `DownloadScreen` solo aceptan descargas cuyo archivo
  (o carpeta extraída) existe y tiene contenido no vacío. Al eliminar un
  perfil inactivo se leen sus entradas descargadas y finalizaciones
  pendientes y se liberan solo sus referencias, conservando los archivos que
  siguen usando otros perfiles.
- **Persistencia de estados (E10-T5):** las tareas `paused` se restauran
  pausadas (no se reanudan solas al reiniciar) y las `failed` conservan su
  error para reintento manual; las `completed`/`cancelled` no se restauran.
  Cancelar durante la extracción espera a que termine la preparación en
  curso, elimina carpeta/archivo parciales y temporales, y no actualiza la
  entrada ni escribe referencias en la caché compartida.
- **Aislamiento por perfil (E10-T4):** cada tarea se identifica por
  `profileId + entryId` y pertenece al perfil que la creó. La UI de
  Descargas y `DownloadScreen` filtran por el perfil activo; dos perfiles
  pueden descargar el mismo `itemId` sin compartir tarea ni sobrescribirse
  (si coinciden en el tiempo se usa un sufijo de carpeta para cada uno).
  - Si el perfil dueño sigue activo, la entrada se actualiza directamente en
    su Isar.
  - Si el usuario cambió de perfil mientras descargaba, la finalización se
    registra en `profiles/<profileId>/pending_downloads.json` y se aplica a
    la base Isar del dueño al volver a abrir ese perfil, nunca a la base del
    perfil activo.
- Prioridad: mayor `priority` primero; a igual prioridad, la tarea más
  antigua.
- Concurrencia máxima por defecto: 2 descargas simultáneas
  (`maxConcurrency`).
- Los nombres de carpeta son deterministas (`<título saneado>_<8 primeros
  caracteres del id>`); si dos tareas activas colisionaran se añade un sufijo
  numérico. Los caracteres inválidos de Windows y los nombres reservados se
  sanean con `sanitizeFileName`.
- Los archivos temporales se eliminan al completar, cancelar o fallar por
  integridad.

## Reintentos y errores

- Errores de red, timeouts, `408`, `429` y `5xx` se reintentan
  automáticamente con backoff exponencial (`retryBaseDelay * 2^(intento-1)`,
  con 3 reintentos y base de 2 s por defecto).
- Errores `401/403` u otros `4xx` no se reintentan; se muestra un mensaje
  claro (por ejemplo, volver a iniciar sesión).
- Los errores de escritura (`FileSystemException`) muestran un mensaje
  específico de la carpeta de biblioteca.

## Integridad

Antes de preparar el archivo se comprueba:

- que el archivo existe y no está vacío;
- que el tamaño coincide con `Content-Length`/`Content-Range` cuando el
  servidor lo declara (detecta descargas truncadas);
- la firma de contenedores ZIP/CBZ (`PK`) y RAR/CBR (`Rar!`) para rechazar
  archivos que no corresponden al formato;
- se calcula el SHA-256 del archivo descargado y se guarda en la tarea
  (`DownloadTask.sha256`); la extracción posterior valida el contenido del
  archivo.

## Interfaz

- **Pantalla de descarga** (`lib/screens/downloaderScreen.dart`): muestra el
  estado (en cola, descargando, en pausa, extrayendo, completado, error),
  progreso y botones de pausar/reanudar/cancelar/reintentar.
- **Descargas** (`lib/screens/MainScreens/downloadsScreen.dart`): muestra la
  cola activa encima de la biblioteca local con pausa/reanudación/cancelación
  por tarea y botones para pausar o reanudar todas.
- La descarga continúa mientras la app sigue abierta aunque se cierre la
  pantalla de descarga; si el proceso se cierra, se reanuda al volver a abrir
  la app. El servicio en segundo plano del sistema operativo móvil no está
  registrado todavía: en Android/iOS una descarga muy larga con la app en
  segundo plano puede pausarse por el sistema y se reanudará al volver.

## Pruebas

`test/download_manager_test.dart` cubre descarga completa con SHA-256,
reanudación con `Range`/`If-Range`, servidor que ignora `Range`, pausa y
reanudación, cancelación con limpieza de temporales, reintentos con backoff,
agotamiento de reintentos, descargas truncadas, prioridad/concurrencia,
persistencia/recuperación de la cola y validación de archivos vacíos o con
firma incorrecta.

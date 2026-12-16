# Exportar/importar anotaciones y backup de usuario (E7-T3)

- **Fecha:** 2026-12-16
- **Tarea:** E7-T3 — Exportar/importar anotaciones y backup de usuario
- **Transferencia de anotaciones:** `lib/services/annotation_transfer_service.dart`
- **Backup/restore:** `lib/services/library_backup_service.dart`
- **Pantalla:** `lib/screens/annotation_backup_screen.dart`
- **Acceso:** Configuración → **Exportar, importar y backup**.

## Exportación

- Selección de **todas las anotaciones** del usuario o de un subconjunto
  elegido en un diálogo con búsqueda.
- Formatos:
  - **JSON versionado** (`format: "jellybris-annotations"`, `version: 1`) con
    todos los campos de cada anotación y `bookTitle`.
  - **Markdown** legible con libro, tipo, formato, ubicación, color, fecha,
    texto seleccionado citado y nota.
  - **CSV** con cabecera y escape correcto de comillas, comas y saltos de línea.
- Tombsones excluidos por defecto.

## Importación

- Al elegir un JSON se valida formato/versión/UUIDs/ids duplicados y se muestra
  una **vista previa**: total, nuevas, existentes y conflictos (con detalle
  local vs importada).
- Estrategias de fusión:
  - **Añadir solo nuevas:** añade ids nuevos y omite existentes (los conflictos
    se reportan y no se sobrescriben).
  - **Añadir nuevas y actualizar existentes:** actualiza el contenido de las
    existentes conservando su `isarId` y metadatos de sincronización.
  - **Añadir nuevas y conservar ambas en conflictos:** mantiene la anotación
    local y añade la importada como copia independiente con UUID nuevo.
- Las anotaciones importadas quedan `dirty` para subirse al plugin al
  reintentar la sincronización; `userId` se fuerza al usuario autenticado.
- Al finalizar se llama a `AnnotationSyncController.instance.retry()`.

## Backup y restore de biblioteca local

- **Backup JSON** y **ZIP** con:
  - `entries` (metadatos de libros/descargas locales, progreso, etiquetas,
    créditos ComicInfo, etc.).
  - `folders` (colecciones).
  - `annotations` del usuario y `conflicts` pendientes.
  - **Integridad SHA-256** obligatoria: el checksum cubre todo el payload; un
    archivo alterado o con formato/versión inválida se rechaza con
    `FormatException` antes de escribir.
- **ZIP opcional con portadas y notas:** incluye `backup.json`,
  `annotations.md`, `annotations.json` y las portadas locales existentes en
  `covers/` con su SHA-256 individual; al restaurar se validan ambos checksums
  y las portadas se extraen a `restored_covers/` actualizando `imagePath`.
- El restore es aditivo/actualizador por id: conserva los elementos locales que
  no están en el backup y devuelve el recuento (`entriesRestored`,
  `foldersRestored`, `annotationsRestored`, `conflictsRestored`,
  `coversRestored`, `integrityVerified`).

## Pruebas

- `test/annotation_transfer_service_test.dart`: exportación JSON/Markdown/CSV
  (todas/seleccionadas), vista previa, estrategias addNewOnly,
  updateExisting y keepBothOnConflict, validación de archivos inválidos.
- `test/library_backup_service_test.dart`: round-trip JSON completo, rechazo
  de checksum/formatos inválidos, ZIP con portadas y notas, validación de
  portadas y rechazo de ZIP sin `backup.json`.

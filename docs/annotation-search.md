# Búsqueda global de anotaciones (E7-T2)

- **Fecha:** 2026-12-16
- **Tarea:** E7-T2 — Búsqueda global de anotaciones y notas
- **Modelos de consulta:** `lib/services/annotation_search.dart`
- **Consulta offline:** `BookAnnotationRepository.searchAnnotations` en
  `lib/services/book_annotation_repository.dart`
- **Pantalla:** `lib/screens/annotations_search_screen.dart`
- **Accesos:** tarjeta **Configuración → Búsqueda global de anotaciones** y
  botón de lupa en la cabecera del panel de anotaciones.

## Funcionalidad

- Vista global de todos los subrayados, notas y marcadores del usuario en
  todos los libros (excluye tombstones), completamente offline sobre Isar.
- Búsqueda por `note`, `selectedText` y **título del libro** (desde `Entry`),
  sin distinguir mayúsculas/minúsculas.
- Filtros combinables:
  - **Tipo:** subrayado, nota, marcador.
  - **Color:** paleta de anotaciones.
  - **Formato:** EPUB, PDF, CBZ, CBR.
  - **Fecha:** rango de última modificación (`updatedAt`) con selector de
    fechas local.
  - **Estado de sincronización:** local, pendiente, sincronizada, conflicto.
- **Orden configurable:** recientes primero, más antiguos primero, creados
  recientemente/primero, título del libro (A-Z) y página.
- Contador de resultados (`N resultados`), estado vacío y limpieza de filtros.
- **Paginación/carga eficiente:** `searchAnnotations(offset, limit)` devuelve
  página, total y `hasMore`; la pantalla carga más resultados al acercarse al
  final del scroll.
- **Salto directo:** al pulsar un resultado se abre `ReadingScreen` con
  `initialPage` (PDF/CBZ/CBR) o `initialCfi` (EPUB activo y clásico) para ir a
  la página/CFI de la anotación; los lectores respetan estos destinos sobre la
  posición guardada.

## Pruebas

- `test/annotation_search_repository_test.dart`: búsqueda por nota/texto
  seleccionado/título, todos los filtros, todos los órdenes, paginación
  (`offset`, `limit`, `total`, `hasMore`) y exclusión de borrados.
- `test/annotations_search_screen_test.dart`: listado, contador, búsqueda con
  debounce, apertura con libro/página/CFI, filtros, limpieza y render sin
  overflow a 360 px y 1280 px.

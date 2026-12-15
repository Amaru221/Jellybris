# Workflow State — Jellybris

> Documento operativo para agentes (humanos o subagentes) que ejecutan la hoja de ruta de Jellybris.
> Fuente: hoja de ruta acordada de 4 etapas (base/plataformas → visor y anotaciones → UI/UX → plugin propio y sincronización).
>
> **Regla de oro:** las decisiones marcadas como `DECISIÓN PENDIENTE` **no se asumen ni se implementan por adelantado**. Cuando una tarea llegue a una de ellas, se detiene esa parte, se elige una opción, se documenta en el Registro de decisiones y después se implementa.

---

## 1. Convenciones de trabajo

### Estados

| Marca | Significado |
| --- | --- |
| `[x]` | Hecho y verificado en el estado actual del repositorio. |
| `[ ]` | Pendiente. |
| `[~]` | Parcial: hay base, pero falta lo indicado en la tarea. |
| `⛔` | Bloqueada por una decisión pendiente. |

### Reglas para el agente

1. **Trabajar en orden de etapa** (1 → 2 → 3 → 4). No empezar la siguiente sin cumplir el criterio de cierre de la anterior, salvo instrucción expresa.
2. **Antes de tocar una tarea:** leerla completa, revisar sus referencias y comprobar si tiene una decisión pendiente asociada.
3. **Al terminar una tarea:** marcar la casilla, añadir una línea en `Registro de progreso` (fecha, agente, tarea, commit, evidencia) y actualizar el estado de la etapa si aplica.
4. **Al tomar una decisión:** rellenar la fila correspondiente en `Registro de decisiones` con fecha, opción elegida, motivo e impacto. Cambiar el estado de la decisión de `Pendiente` a `Tomada`.
5. **No romper Windows.** Toda tarea de código debe dejar `flutter analyze lib` sin errores y `flutter test` en verde antes de hacer commit.
6. **No romper Android.** Cuando la tarea afecte a código común o a `pubspec.yaml`, validar también la build Android si el entorno lo permite; si no, dejarlo anotado como riesgo.
7. **No eliminar avisos legales.** Mantener `LICENSE`, `LICENSE.md` y `THIRD_PARTY_NOTICES.md`; la marca es Jellybris y el autor de la adaptación es Amaru221. No reintroducir logos antiguos.
8. **No usar la vía rápida de la Etapa 4.** El plugin será propio de Jellybris (C#/.NET); no se instalará `jellyfin-plugin-bookreader` como solución final.
9. **Commits pequeños y descriptivos.** Un commit por tarea o por bloque lógico; indicar en el mensaje el ID de tarea (`E2-T5`, etc.) cuando aplique.
10. **No hacer force-push a `main`** ni reescribir historial salvo petición explícita del usuario.

### Entorno conocido (esta máquina)

- **Proyecto:** raíz del repositorio Jellybris (paquete Dart `jellybris`).
- **Flutter:** 3.50.3 (Dart 3.14.3). Puede no estar en el PATH global; añadir la carpeta `bin` del SDK de Flutter al inicio de cada shell:
  ```powershell
  $env:Path = '<ruta-del-sdk>\flutter\bin;' + $env:Path
  ```
- **Visual Studio:** 2026 Community con escritorio C++ (`flutter doctor` Windows OK).
- **Android:** SDK 34 presente, pero `flutter doctor` marca `[!]`: faltan `cmdline-tools` y aceptar licencias. No hay APK compilado todavía.
- **Submódulos ya clonados:** `submodules/jellybook_epub_view` y `submodules/tentacle`.
- **Pruebas:** `flutter test` tiene 11 pruebas. La prueba de EPUB copia `isar.dll` desde la caché de pub a la raíz del proyecto si no existe (está en `.gitignore`).
- **Cuidado con `window_manager`:** en `lib/main.dart` se importa `package:window_manager/legacy.dart`. **No importar `package:window_manager/window_manager.dart`** (API nueva basada en `cnativeapi`): activa un hook nativo que deja colgado `flutter test` en este entorno.
- **CMake:** si se cambia `BINARY_NAME` o el nombre del proyecto Windows, borrar `build/` antes de reconstruir para evitar errores de caché de CMake.
- **Release actual:** `v2.0.0` en GitHub; `dist/` está ignorado por Git. El empaquetado se hace con `scripts/package_windows.ps1` y el instalador con `scripts/Install-Jellybris.ps1`.

### Comandos de verificación habituales

```powershell
# Añadir primero la carpeta bin del SDK de Flutter al PATH de la shell
flutter analyze lib
flutter test
flutter build windows --release
powershell -ExecutionPolicy Bypass -File .\scripts\package_windows.ps1
```

---

## 2. Estado actual del repositorio

- **Repositorio:** `https://github.com/Amaru221/Jellybris` (remoto `origin`); `upstream` apunta a JellyBookOrg/JellyBook.
- **Release pública:** `v2.0.0`.
- **Licencia:** MIT para Jellybris (Amaru221) conservando avisos originales de JellyBook y submódulos.
- **Workflow de CI:** eliminado el workflow Android heredado; no hay CI activa actualmente.

### Veredicto por etapa

| Etapa | Estado | Resumen |
| --- | --- | --- |
| 1. Base y plataformas | 🟡 Parcial (~80 %) | Windows compila y funciona; Android preservado sin toolchain completo verificado; aislamiento de plataforma avanzado pero no total. |
| 2. Paquetes y visor con anotaciones | 🟡 Parcial (~35 %) | Plugins problemáticos resueltos/encapsulados y BD local operativa en Windows; faltan motor con anotaciones y modelo `BookAnnotation`. |
| 3. UI/UX escritorio + móvil | 🟡 Parcial (~60 %) | Buena base adaptativa y atajos en varios lectores; faltan menús contextuales, anotaciones, teclado EPUB, zoom PDF y pantallas heredadas. |
| 4. Plugin propio y sincronización | 🔴 No iniciado (0 %) | No existe plugin, endpoints de anotaciones ni cliente de sincronización. |

### Decisiones ya fijadas (no reabrir sin petición del usuario)

- Nombre: **Jellybris**; autor de la adaptación: **Amaru221**; iconos de cristal propios.
- El aviso de copyright original de JellyBook se conserva por MIT.
- La Etapa 4 se resolverá con **plugin propio** en C#/.NET, no con `jellyfin-plugin-bookreader`.
- Primer objetivo: **Windows**; Android se mantiene; iOS/macOS quedan preparados para cuando haya hardware/entorno.

---

## 3. Decisiones pendientes (puertas)

> No implementar la parte afectada hasta que la decisión esté tomada y registrada abajo.

| ID | Decisión | Opciones | Recomendación inicial | Se necesita en | Estado |
| --- | --- | --- | --- | --- | --- |
| **D-01** | Base de datos local | A) Mantener **Isar** (ya operativo en Windows). B) Migrar a **sqflite_common_ffi**/SQLite como pide literalmente la hoja de ruta. | **A)** si no hay obligación externa: ahorra migrar `Entry`, `Folder`, `Login` y acelera la Etapa 2. Si se elige B, planificar migración de datos y nuevas tablas. | E2-T1 | Pendiente |
| **D-02** | Motor EPUB con anotaciones | A) **Epub.js en WebView2** (Windows) / WebView (Android, iOS, macOS) con `flutter_inappwebview` y puente JS↔Dart para CFI. B) Extender `jellybook_epub_view`/`epubx`. | **A)** para tener selección, CFI y resaltados nativos; mantener el lector actual como *fallback* hasta alcanzar paridad. | E2-T2 | Pendiente |
| **D-03** | Motor PDF con anotaciones | A) **pdfrx**. B) **Syncfusion Flutter PDF Viewer**. C) Mantener `pdfx` y añadir capa propia. | **A)** por licencia abierta y funciones; revisar licencia de Syncfusion antes de considerar B. | E2-T3 | Pendiente |
| **D-04** | Alcance del MVP de la Etapa 4 | A) Subrayados + notas + marcadores. B) Añadir también exportar/importar, compartir o varios colores/etiquetas avanzadas. | **A)** primero; el resto pasa a backlog futuro. | E4-T1 | Pendiente |
| **D-05** | Compatibilidad del plugin Jellyfin | Versión mínima de Jellyfin y API C#/.NET objetivo (el servidor real validado es 12.4.0). | Soportar **12.4.0** como objetivo principal y documentar el mínimo soportado. | E4-T2 | Pendiente |

### Decisiones operativas derivadas (se tomarán al llegar a su tarea)

| ID | Decisión | Se necesita en | Estado |
| --- | --- | --- | --- |
| **D-06** | Futuro de `unrar_file` y `flutter_background_service`: mantener encapsulados o sustituirlos por alternativas multiplataforma. | E1-T5 | Pendiente |
| **D-07** | Estrategia de extracción RAR en macOS (7-Zip no está empaquetado allí; `unrar_file` es móvil). | E3-T5 | Pendiente |
| **D-08** | Plataforma de CI (GitHub Actions u otra) y matriz Windows + Android. | E1-T7 | Pendiente |

### Registro de decisiones

| Fecha | ID | Decisión tomada | Motivo | Impacto / tareas afectadas | Agente |
| --- | --- | --- | --- | --- | --- |
| 2026-12-15 | — | Plugin propio de Jellybris en C#/.NET (fijada por el usuario) | Requisito explícito | Etapa 4 completa | Usuario |
|  |  |  |  |  |  |

---

## 4. Etapa 1 — Cerrar la base y habilitar plataformas

**Objetivo:** proyecto compilable en Windows y Android, con llamadas específicas de plataforma encapsuladas en servicios.
**Estado:** 🟡 Parcial (~80 %).

### Tareas

- [x] **E1-T1 — Verificar entorno Windows.** Flutter 3.50.3 y Visual Studio 2026 con C++ de escritorio operativos; `flutter doctor` Windows OK.
- [x] **E1-T2 — Windows habilitado.** Existe `windows/` con runner C++/CMake, icono, metadatos, recursos y `data/tools/7z.exe`; la build Release compila y arranca.
- [x] **E1-T3 — Android preservado.** Existe `android/` con identificadores `com.amaru221.jellybris`; también se mantiene `ios/`.
- [x] **E1-T4 — Servicios de aislamiento base creados.**
  - `lib/utils/app_paths.dart`: rutas de datos y biblioteca, nombres seguros, URL, *zip-slip*.
  - `lib/utils/background_service_compat.dart`: no invoca `flutter_background_service` fuera de Android/iOS.
  - `lib/services/archive_extractor.dart`: `unrar_file` en móvil, 7-Zip en escritorio.
  - `lib/utils/scroll_behavior.dart`: arrastre con ratón en escritorio.
  - `lib/main.dart`: ventana y `SystemChrome` condicionados por plataforma.
  - `lib/providers/login.dart`: nombre/dispositivo según plataforma.
- [ ] **E1-T5 — Completar toolchain Android.**
  - Instalar `cmdline-tools` del Android SDK.
  - Aceptar licencias (`flutter doctor --android-licenses`).
  - Conseguir `flutter doctor` sin avisos en Android y Windows.
  - Ejecutar `flutter build apk --debug` y anotar el resultado.
- [ ] **E1-T6 — Auditar dependencias y servicios pendientes.**
  - Eliminar dependencias no usadas (`open_filex`, `flutter_settings_screens`, `turn_page_transition`, `palette_generator_master`, revisar el resto).
  - Resolver **D-06** (futuro de `unrar_file` y `flutter_background_service`).
  - Extraer a servicios comunes: información de dispositivo, almacenamiento seguro, audio en segundo plano y selección de imagen.
  - Revisar la lógica de migración Android antigua de `main.dart` y retirarla o actualizarla si ya no aplica.
- [ ] **E1-T7 — Pruebas de matriz y CI.**
  - Resolver **D-08** (plataforma de CI).
  - Automatizar build Windows + build Android debug y `flutter test`.
  - Smoke test de arranque y login (como mínimo manual documentado; idealmente test de integración).
- [ ] **E1-T8 — Documentar decisiones de base (ADR breve).**
  - Recoger **D-01** (Isar vs sqflite) cuando se aborde en Etapa 2.
  - Recoger la estrategia de extracción de archivos por plataforma (7-Zip en Windows, `unrar_file` en móvil, pendiente macOS).

### Criterio de cierre de Etapa 1

- `flutter doctor` sin avisos en Windows y Android.
- Build Release de Windows correcta.
- Build APK debug de Android correcta.
- Dependencias no usadas eliminadas y servicios de plataforma encapsulados.
- CI (o script equivalente) ejecutando tests + builds de ambas plataformas.
- `workflow_state.md` actualizado.

---

## 5. Etapa 2 — Visor con anotaciones y modelo local

**Objetivo:** lectores EPUB/PDF con selección y anotaciones, y anotaciones guardadas localmente de forma offline-first.
**Estado:** 🟡 Parcial (~35 %).

### Lo que ya existe (no rehacer)

- [x] **Base de plugins:** `permission_handler` eliminado; RAR/CBR en Windows con 7-Zip empaquetado; `file_selector`, `path_provider` y `flutter_secure_storage` operativos en Windows.
- [x] **BD local en escritorio:** Isar con `isar.dll` de Windows abre en `%APPDATA%\...\Jellybris`.
- [x] **Lectores funcionales:** `pdfx` para PDF, `jellybook_epub_view` para EPUB, visor propio para CBZ/CBR y `audioplayers` para audio.
- [x] **Modelos actuales:** `Entry`, `Folder`, `Login` (Isar) en `lib/models/`.

### Tareas

- [ ] **E2-T1 — ⛔ Resolver D-01 (base de datos) e implementar la decisión.**
  - Si se mantiene Isar: documentar la decisión y preparar la colección de anotaciones en Isar.
  - Si se migra a `sqflite_common_ffi`: plan de migración de `Entry`, `Folder`, `Login`, capa de acceso y tests.
- [ ] **E2-T2 — ⛔ Resolver D-02 (motor EPUB) e integrarlo.**
  - Implementar el motor elegido (por ejemplo Epub.js + WebView2/WebView con `flutter_inappwebview`).
  - Puente JS↔Dart para: selección de texto, rangos CFI, resaltados, notas, navegación y restauración de posición.
  - Mantener `jellybook_epub_view` como *fallback* hasta alcanzar paridad funcional.
- [ ] **E2-T3 — ⛔ Resolver D-03 (motor PDF) e integrarlo.**
  - Implementar el motor elegido con soporte de zoom, selección de texto, resaltados, notas y búsqueda.
  - Puente para localizadores por página/rectángulos de selección.
  - Mantener `pdfx` como *fallback* hasta alcanzar paridad.
- [ ] **E2-T4 — Anotaciones en CBZ/CBR.**
  - Conservar el visor propio.
  - Añadir anotaciones por página (marcador, nota y, si aplica, zona/rectángulo).
- [ ] **E2-T5 — Modelo local `BookAnnotation` y repositorio offline-first.**
  - Campos mínimos: `id`, `itemId`, `userId`, `kind` (`highlight`/`note`/`bookmark`), `format`, `cfiStart`, `cfiEnd`, `page`, `rects`, `selectedText`, `note`, `color`, `createdAt`, `updatedAt`, `deletedAt`, `dirty`, `lastSyncedAt`, `serverRevision`.
  - Persistencia según D-01 (colección Isar con *codegen* o tabla SQL).
  - Repositorio con CRUD local, consultas por `itemId`/`userId`, marcado de cambios pendientes y *tombstones*.
  - Tests unitarios de serialización, CRUD y filtros.
- [ ] **E2-T6 — UI mínima de anotación local.**
  - Seleccionar texto → barra flotante → elegir color / añadir nota → guardar.
  - Editar y borrar anotaciones localmente.
  - Sin servidor ni plugin todavía; todo debe funcionar sin conexión.
- [ ] **E2-T7 — Limpieza de dependencias heredadas de la etapa.**
  - Retirar las dependencias que hayan quedado obsoletas tras elegir motores (por ejemplo `pdfx` o `jellybook_epub_view` si ya no se usan como *fallback*).
- [ ] **E2-T8 — Pruebas de persistencia y offline.**
  - Las anotaciones sobreviven al reinicio de la app.
  - Funcionan en EPUB y PDF, con la app sin red.
  - Los localizadores (CFI/página) restauran la anotación correctamente tras reabrir el libro.

### Criterio de cierre de Etapa 2

- Subrayar y añadir notas funciona en EPUB y PDF sin servidor.
- Las anotaciones persisten tras reiniciar y son recuperables por `itemId`.
- `BookAnnotation` y su repositorio tienen tests.
- Decisiones D-01, D-02 y D-03 registradas y aplicadas.
- Windows sigue compilando y los tests pasan.

---

## 6. Etapa 3 — UI/UX completa escritorio y móvil

**Objetivo:** misma app cómoda en móvil, tablet y escritorio, con anotaciones utilizables con ratón, teclado y táctil.
**Estado:** 🟡 Parcial (~60 %).

### Lo que ya existe (no rehacer)

- [x] **Atajos de teclado:** app (`Ctrl+K`, `Ctrl+1..4`, `F11`), cómics (flechas, `A/D`, espacio, RePág/AvPág, Inicio/Fin, `+/-/0`, `F11`), PDF (flechas, RePág/AvPág, espacio, Inicio/Fin, `F11`), audiolibros (espacio, flechas, `F11`).
- [x] **Diseño adaptativo base:** barra lateral en escritorio / navegación inferior en móvil (`homeScreen.dart`); login a dos columnas desde 900 px; rejilla responsive en biblioteca; ficha a dos columnas desde 760 px; Descargas, Continuar, Búsqueda, Colección y Configuración con anchos máximos.
- [x] **Límites de ancho:** EPUB 980 px, PDF/audiolibro con restricciones, tema e idioma del sistema.
- [x] **Lógica mayoritariamente Dart**, con código nativo limitado al runner de Windows y lectura del tamaño de pantalla.

### Tareas

- [ ] **E3-T1 — Teclado y menús contextuales en lectores.**
  - Añadir atajos de teclado al lector EPUB (equivalente a PDF/cómics).
  - Menú contextual al seleccionar texto: resaltar, color, añadir/editar nota, copiar, eliminar.
  - Añadir zoom al lector PDF si el motor elegido lo permite.
  - Atajos de anotaciones (por ejemplo crear nota, siguiente/anterior anotación) y ayuda visual de atajos.
- [ ] **E3-T2 — Panel de notas.**
  - Escritorio: panel lateral dentro del lector.
  - Móvil: hoja inferior o pantalla dedicada.
  - Lista, filtros por tipo/color, saltar a la anotación y estado de sincronización (local/pendiente/sincronizada/conflicto).
- [ ] **E3-T3 — Refactor adaptativo de pantallas heredadas.**
  - `lib/screens/EditScreen.dart`: eliminar anchos fijos basados en `MediaQuery`, sustituir el selector de fecha Cupertino en hoja inferior por un diálogo adaptativo.
  - `lib/screens/offlineBookReader.dart`: sustituir medidas fijas de móvil por layout responsive.
  - `lib/screens/AudioPicker.dart`: adaptar lista/hoja para escritorio y móvil.
  - Ajustar el ancho de línea del lector EPUB a ~700–800 px (valor recomendado: 800).
- [ ] **E3-T4 — Pruebas visuales/responsive.**
  - Verificar y, si es viable, cubrir con tests/widget tests en 360, 768, 1280 y 1920 px.
  - Revisar overflow, navegación y paneles de notas en cada tamaño.
- [ ] **E3-T5 — Preparación iOS/macOS.**
  - Crear `macos/` cuando exista un Mac con Xcode.
  - Probar plugins en iOS/macOS (lectores, almacenamiento seguro, audio, anotaciones).
  - Resolver **D-07** (extracción RAR en macOS).
  - Evitar dependencias Windows en la lógica común; mantener `Platform.isWindows`/`isDesktopPlatform` encapsulados.

### Criterio de cierre de Etapa 3

- La app es usable en móvil, tablet y escritorio.
- Anotaciones cómodas con ratón, teclado y táctil (incluido menú contextual).
- Panel de notas operativo en escritorio y móvil.
- Tests responsive/tests de widget representativos pasando.
- Lógica común sin dependencias Windows obligatorias.

---

## 7. Etapa 4 — Plugin propio de Jellybris y sincronización

**Objetivo:** anotaciones por usuario sincronizadas entre dispositivos mediante un plugin propio de Jellyfin.
**Estado:** 🔴 No iniciado (0 %).

> **Fijado:** se crea un plugin propio en C#/.NET. **No** se usa `jellyfin-plugin-bookreader` como solución final.

### 4.1 Plugin Jellyfin en C#/.NET

- [ ] **E4-T1 — ⛔ Resolver D-04 (alcance del MVP).**
  - Confirmar que el MVP incluye subrayados, notas y marcadores; el resto (exportar/importar, compartir, etiquetas avanzadas) queda para backlog.
- [ ] **E4-T2 — ⛔ Resolver D-05 (versión de Jellyfin y .NET) y crear el proyecto.**
  - Manifiesto `plugin.xml` con nombre, GUID, versión y rango de compatibilidad.
  - Registrar el plugin con `BasePlugin` e inyección de dependencias.
  - Estructura de carpetas del plugin y proyecto de tests.
- [ ] **E4-T3 — Controlador REST autenticado.**
  - `[ApiController]` con `[Authorize]`.
  - Obtener el `UserId` desde la identidad autenticada por Jellyfin; **nunca** confiar en un `userId` enviado por el cliente.
  - Validar que el usuario tiene acceso al `itemId` antes de leer/escribir.
  - Endpoints:
    - `GET /Jellybris/Annotations?itemId=...` — lista las anotaciones del usuario.
    - `POST /Jellybris/Annotations` — crear/upsert.
    - `PUT /Jellybris/Annotations/{id}` — editar.
    - `DELETE /Jellybris/Annotations/{id}` — borrado lógico (*tombstone*).
    - `POST /Jellybris/Annotations/Sync` — lote de cambios + `since` para sincronización incremental.
- [ ] **E4-T4 — Almacenamiento persistente.**
  - **Recomendado:** SQLite en la carpeta de datos del plugin (concurrencia, índices, migraciones); JSON por `{userId}_{itemId}` solo como alternativa MVP si se justifica.
  - Tabla/campos: `Id`, `UserId`, `ItemId`, `Kind`, `Format`, `CfiStart`, `CfiEnd`, `Page`, `Rects`, `SelectedText`, `Note`, `Color`, `CreatedAt`, `UpdatedAt`, `DeletedAt`, `Revision`.
  - Índices por `(UserId, ItemId)` y `UpdatedAt`; migraciones versionadas; copias/recuperación.
- [ ] **E4-T5 — Validación, seguridad y pruebas del plugin.**
  - Límites de tamaño de notas/texto seleccionado, validación de DTOs, control de errores y códigos HTTP coherentes.
  - Tests unitarios y de integración; aislamiento estricto entre usuarios.

### 4.2 Cliente Flutter

- [ ] **E4-T6 — `AnnotationApi`.**
  - Cliente Dio/Tentacle con cabecera `Authorization` y token de sesión de Jellyfin.
  - DTOs y mapeo entre `BookAnnotation` local y el contrato del plugin.
  - Detección de plugin ausente/no disponible.
- [ ] **E4-T7 — Repositorio local-first y cola de sincronización.**
  - Leer siempre desde local; encolar altas/ediciones/borrados para subir.
  - Campos de estado: `dirty`, `lastSyncedAt`, `serverRevision`, `deletedAt`.
- [ ] **E4-T8 — Motor de sincronización.**
  - Descargar al abrir el libro y al iniciar sesión.
  - Subir cambios al crear/editar/borrar (o en lote).
  - Reintentos con *backoff* y disparo al recuperar conectividad.
  - Fusión por `updatedAt` + `Revision`; resolución de conflictos y copia de conflicto si dos dispositivos editan la misma nota.
  - Borrados con *tombstones* para que no resuciten.
- [ ] **E4-T9 — Modo degradado.**
  - Si el plugin no está instalado, la app sigue funcionando en local y muestra un aviso claro de “sincronización no disponible”, sin bloquear la lectura ni las anotaciones.

### 4.3 Integración y publicación

- [ ] **E4-T10 — Conectar la UI de notas con el repositorio y los estados de sincronización.**
  - Indicadores de estado, reintento manual y mensajes de error claros.
- [ ] **E4-T11 — Empaquetar y documentar el plugin.**
  - Generar DLL/ZIP instalable, documentar instalación en Jellyfin y publicar manifiesto de repositorio si se decide.
- [ ] **E4-T12 — Validación extremo a extremo.**
  - Probar contra Jellyfin 12.4 real y contenedor Docker.
  - Verificar dos dispositivos con el mismo usuario y el aislamiento entre usuarios distintos.
  - Verificar cambios offline que se sincronizan al reconectar.

### Criterio de cierre de Etapa 4

- Una anotación creada en Windows aparece en Android/macOS/iOS con el mismo usuario.
- Los cambios offline se sincronizan al reconectar.
- Un usuario no puede ver ni modificar anotaciones de otro.
- La app funciona en modo local si el plugin no está instalado.
- Plugin empaquetado, documentado y probado contra Jellyfin 12.4.

---

## 8. Backlog futuro (fuera del alcance de estas 4 etapas)

- Exportar/importar anotaciones y compartirlas entre usuarios.
- Etiquetas avanzadas, carpetas de notas y estadísticas de lectura.
- Sincronización en tiempo real (WebSocket) más allá de la sincronización al abrir/guardar.
- Publicación oficial en stores (MSIX firmado, App Store, Play Store).
- Sustitución completa de `jellybook_epub_view`/`pdfx` una vez validados los nuevos motores.
- CI/CD de releases automáticas y firma de código Windows.

---

## 9. Registro de progreso

Añadir una fila por tarea completada. Formato sugerido:

| Fecha | Agente | Etapa | Tarea | Commit | Evidencia / notas |
| --- | --- | --- | --- | --- | --- |
| 2026-12-15 | Amaru221 + asistente | 1 | Línea base Windows/Jellybris v2.0.0 | `1642405` | Release v2.0.0 publicada; `flutter test` 11/11; build Windows OK |
|  |  |  |  |  |  |

### Próxima tarea recomendada al retomar

**E1-T5 — Completar toolchain Android** (instalar `cmdline-tools`, aceptar licencias y compilar APK debug). Después continuar con E1-T6 y E1-T7.

---

## 10. Plantilla de actualización para el agente

Al completar una tarea:

1. Marcar `[x]` la tarea (o `[~]` si queda parcial, explicando qué falta).
2. Si se tomó una decisión: actualizar su fila en `Decisiones pendientes` (Estado: `Tomada`) y añadir fila en `Registro de decisiones`.
3. Añadir fila en `Registro de progreso`.
4. Actualizar el estado de la etapa en `Veredicto por etapa` si cambia el porcentaje.
5. Ejecutar `flutter analyze lib` y `flutter test`; anotar cualquier fallo conocido.
6. Commit con mensaje `[Etapa X] <descripción> (Tarea E...-T...)` y push a `origin/main` si el usuario lo indica.

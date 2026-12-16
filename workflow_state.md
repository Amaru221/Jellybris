# Workflow State â€” Jellybris

> Documento operativo para agentes (humanos o subagentes) que ejecutan la hoja de ruta de Jellybris.
> Fuente: hoja de ruta acordada de **5 etapas** (base/plataformas â†’ visor y anotaciones â†’ UI/UX â†’ plugin propio y sincronizaciÃ³n â†’ Linux).
>
> **Regla de oro:** las decisiones marcadas como `Pendiente` **no se asumen ni se implementan por adelantado**. Cuando una tarea llegue a una de ellas, se detiene esa parte, se elige una opciÃ³n, se documenta en el Registro de decisiones y despuÃ©s se implementa.
>
> **ActualizaciÃ³n 2026-12-15:** D-01 a D-05 han sido decididas por el usuario y se incorporan como base fija del desarrollo. Se aÃ±ade la Etapa 5 (Linux).
>
> **ActualizaciÃ³n 2026-12-16:** por instrucciÃ³n expresa del usuario se adelanta el inicio de la Etapa 4 tras E3-T3. E4-T1 (alcance del MVP congelado), E4-T2 (proyecto de plugin Jellyfin 12.x en .NET 10 con `BasePlugin`, DI, manifiestos y tests), E4-T3 (controlador REST autenticado), E4-T4 (almacenamiento SQLite con migraciones/backups), E4-T5 (validaciÃ³n, lÃ­mites, errores estructurados y pruebas de integraciÃ³n), E4-T6 (`AnnotationApi` y DTOs en Flutter), E4-T7 (cola local-first y sincronizaciÃ³n en el repositorio Isar), E4-T8 (motor de sincronizaciÃ³n incremental con fusiÃ³n, conflictos, backoff y conectividad), E4-T9 (modo degradado y aviso claro sin bloquear lectura/anotaciones), E4-T10 (integraciÃ³n de UI/lectores/login con el repositorio, estados de sincronizaciÃ³n, reintento manual y mensajes de error) y E4-T11 (empaquetado ZIP, manifiesto de repositorio Jellyfin y guÃ­a de instalaciÃ³n) quedan completadas. El cÃ³digo, los tests y la documentaciÃ³n del plugin viven en su propio repositorio: **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris** (suite del plugin: 38/38 tests allÃ­; release `v0.1.0.0` publicada con `manifest.json`).

---

## 1. Convenciones de trabajo

### Estados

| Marca | Significado |
| --- | --- |
| `[x]` | Hecho y verificado en el estado actual del repositorio. |
| `[ ]` | Pendiente. |
| `[~]` | Parcial: hay base, pero falta lo indicado en la tarea. |
| `â›”` | Bloqueada por una decisiÃ³n pendiente. |

### Reglas para el agente

1. **Trabajar en orden de etapa** (1 â†’ 2 â†’ 3 â†’ 4 â†’ 5). No empezar la siguiente sin cumplir el criterio de cierre de la anterior, salvo instrucciÃ³n expresa. La Etapa 5 (Linux) puede adelantarse en paralelo a partir de la Etapa 1 si hay entorno Linux/WSL/CI, pero no se cierra hasta que las Funcionalidades de las Etapas 2â€“4 funcionen tambiÃ©n en Linux.
2. **Antes de tocar una tarea:** leerla completa, revisar sus referencias y comprobar si tiene una decisiÃ³n pendiente asociada.
3. **Al terminar una tarea:** marcar la casilla, aÃ±adir una lÃ­nea en `Registro de progreso` (fecha, agente, tarea, commit, evidencia) y actualizar el estado de la etapa si aplica.
4. **Al tomar una decisiÃ³n:** rellenar la fila correspondiente en `Registro de decisiones` con fecha, opciÃ³n elegida, motivo e impacto. Cambiar el estado de la decisiÃ³n de `Pendiente` a `Tomada`.
5. **No romper Windows.** Toda tarea de cÃ³digo debe dejar `flutter analyze lib` sin errores y `flutter test` en verde antes de hacer commit.
6. **No romper Android.** Cuando la tarea afecte a cÃ³digo comÃºn o a `pubspec.yaml`, validar tambiÃ©n la build Android si el entorno lo permite; si no, dejarlo anotado como riesgo.
7. **No romper Linux.** A partir de la Etapa 5, todo cambio en cÃ³digo comÃºn debe comprobar `flutter build linux --release` (en WSL/Ubuntu/CI) antes de considerarse terminado.
8. **No eliminar avisos legales.** Mantener `LICENSE`, `LICENSE.md` y `THIRD_PARTY_NOTICES.md`; la marca es Jellybris y el autor de la adaptaciÃ³n es Amaru221. No reintroducir logos antiguos.
9. **No usar la vÃ­a rÃ¡pida de la Etapa 4.** El plugin serÃ¡ propio de Jellybris (C#/.NET); no se instalarÃ¡ `jellyfin-plugin-bookreader` como soluciÃ³n final.
10. **Commits pequeÃ±os y descriptivos.** Un commit por tarea o por bloque lÃ³gico; indicar en el mensaje el ID de tarea (`E2-T5`, `E5-T1`, etc.) cuando aplique.
11. **No hacer force-push a `main`** ni reescribir historial salvo peticiÃ³n explÃ­cita del usuario.

### Entorno conocido (esta mÃ¡quina)

- **Proyecto:** raÃ­z del repositorio Jellybris (paquete Dart `jellybris`).
- **Flutter:** 3.50.3 (Dart 3.14.3). Puede no estar en el PATH global; aÃ±adir la carpeta `bin` del SDK de Flutter al inicio de cada shell:
  ```powershell
  $env:Path = '<ruta-del-sdk>\flutter\bin;' + $env:Path
  ```
- **Visual Studio:** 2026 Community con escritorio C++ (`flutter doctor` Windows OK).
- **Android:** toolchain completo (E1-T5): `cmdline-tools` 13114758, licencias aceptadas, Android SDK 36 y Build Tools 36.0.0; `flutter doctor` sin avisos; APK debug compilado correctamente.
- **Linux:** estrategia E5-T1 = **Docker Ubuntu 24.04 + Flutter 3.50.3** (`docker/linux-dev.Dockerfile`, imagen `jellybris-linux-dev:3.50.3`); Docker Desktop 29.7.2 operativo. La imagen incluye `libcurl4-openssl-dev` (sentry) y `openjdk-21-jdk-headless` + `JAVA_HOME` (plugin FFI `jni`). **`flutter build linux --release` y `flutter test` (13/13) funcionan dentro del contenedor (E5-T2/E5-T3).** La app Linux empaqueta su propio 7-Zip 26.06 (`linux/tools/7zz` â†’ `data/tools/7zz`).
- **SubmÃ³dulos:** solo `submodules/tentacle`. `jellybook_epub_view` se retirÃ³ como submÃ³dulo en E2-T7 y se usa la copia vendorizada `third_party/jellybook_epub_view`; `epubx` estÃ¡ vendorizado en `third_party/epubx`.
- **NuGet (Windows):** `flutter_inappwebview_windows` necesita `nuget` en el `PATH` para descargar WebView2/WIL/nlohmann.json. En Windows, `nuget.exe` 8.0.1 estÃ¡ en `D:\Personal-D\tools\nuget`; anteponerlo al `PATH` al compilar. En CI lo instala `nuget/setup-nuget@v2`. `windows/CMakeLists.txt` define `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` para MSVC 2026.
- **Plugin Jellyfin (.NET):** la Etapa 4 usa **.NET 10** (`net10.0`) con `Jellyfin.Controller` / `Jellyfin.Model` 12.4.0 y `Microsoft.Data.Sqlite` 10.0.16 (SQLitePCLRaw 2.1.14). El SDK 10.0.405 estÃ¡ instalado localmente en `C:\Users\null221\.dotnet10` (no estÃ¡ en el `PATH` global; anteponerlo en cada shell). El proyecto, los tests y la documentaciÃ³n del plugin viven en el repositorio externo **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris**; allÃ­ `dotnet test Jellyfin.Plugin.Jellybris.sln` pasa 38/38 y el build Release es correcto. Release `v0.1.0.0` publicada con el ZIP empaquetado y el manifiesto de repositorio Jellyfin en `https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json`. Cliente Flutter E4-T6 en `lib/services/annotation_api.dart` y `lib/models/annotation_dto.dart` (ver `docs/plugin-client.md`). Cola local-first y motor de sincronizaciÃ³n E4-T7/E4-T8 en `lib/services/annotation_sync_queue.dart`, `annotation_sync_engine.dart` y `annotation_sync_service.dart` (ver `docs/plugin-sync.md`). Controlador/UI de sincronizaciÃ³n E4-T9/E4-T10 en `lib/services/annotation_sync_controller.dart`, `lib/widgets/annotation_sync_banner.dart` y `lib/widgets/annotations_panel.dart`, con hooks en login y lectores (ver `docs/plugin-sync-ui.md`).
- **Pruebas:** `flutter test` tiene 145 pruebas. `test/test_bootstrap.dart` copia la librerÃ­a nativa de Isar (`isar.dll`/`libisar.so`/`libisar.dylib`) desde la cachÃ© de pub a la raÃ­z del proyecto si no existe (estÃ¡ en `.gitignore`). El actualizador in-app se documenta en `docs/updates.md` y se puede probar contra un servidor local con `--dart-define=JELLYBRIS_UPDATE_API_BASE=http://127.0.0.1:8099`. El lector EPUB antiguo/Linux usa la copia vendorizada y parcheada `third_party/jellybook_epub_view` (ver `third_party/README.md`).
- **Cuidado con `window_manager`:** en `lib/main.dart` se importa `package:window_manager/legacy.dart`. **No importar `package:window_manager/window_manager.dart`** (API nueva basada en `cnativeapi`): activa un hook nativo que deja colgado `flutter test` en este entorno.
- **CMake:** si se cambia `BINARY_NAME` o el nombre del proyecto Windows, borrar `build/` antes de reconstruir para evitar errores de cachÃ© de CMake.
- **Release actual:** `v2.2.0` (`2.2.0+3`) en GitHub; `dist/` estÃ¡ ignorado por Git. Assets: `Jellybris-Windows-x64.zip` (+ `.sha256`, empaquetado con `scripts/package_windows.ps1`, instalador `scripts/Install-Jellybris.ps1`), `Jellybris-Windows-x64.exe` (+ `.sha256`, ejecutable suelto), `Jellybris-Android.apk` (+ `.sha256`, firmado con la clave de release en `D:\Personal-D\garcis\Proyects\Jellybris-signing` y `android/key.properties` ignorado por Git) y `Jellybris-Linux-x64.tar.gz` (+ `.sha256`, bundle portable con `7zz` incluido).
- **CI:** `.github/workflows/ci.yml` (D-08) con jobs Windows, Android y Linux en push/PR a `main`; el job Linux (E5-T8) ejecuta analyze, tests, build release, empaquetado `.tar.gz`/`.deb` con SHA-256, smoke Xvfb y publica el artifact `Jellybris-Linux-x64`.

### Comandos de verificaciÃ³n habituales

```powershell
# AÃ±adir primero la carpeta bin del SDK de Flutter al PATH de la shell
flutter analyze lib
flutter test
flutter build windows --release
powershell -ExecutionPolicy Bypass -File .\scripts\package_windows.ps1
```

```bash
# En Linux / WSL2 / CI Ubuntu
flutter pub get
flutter analyze lib
flutter test
flutter build linux --release
```

```powershell
# Entorno Linux en Docker (Windows)
docker build -f docker\linux-dev.Dockerfile -t jellybris-linux-dev:3.50.3 docker
docker run --rm jellybris-linux-dev:3.50.3 flutter doctor -v
docker run --rm -v "${PWD}:/workspace" -w /workspace jellybris-linux-dev:3.50.3 bash -lc "flutter pub get && flutter build linux --release"
```

---

## 2. Estado actual del repositorio

- **Repositorio:** `https://github.com/Amaru221/Jellybris` (remoto `origin`); `upstream` apunta a JellyBookOrg/JellyBook.
- **Release pÃºblica:** `v2.0.0`.
- **Licencia:** MIT para Jellybris (Amaru221) conservando avisos originales de JellyBook y submÃ³dulos.
- **Workflow de CI:** eliminado el workflow Android heredado; no hay CI activa actualmente.

### Veredicto por etapa

| Etapa | Estado | Resumen |
| --- | --- | --- |
| 1. Base y plataformas | âœ… Completada (100 %) | Windows y Android compilan; `flutter doctor` limpio; dependencias auditadas y servicios extraÃ­dos; CI en GitHub Actions (Windows + Android) y ADR 0001 escritos. |
| 2. Paquetes y visor con anotaciones | âœ… Completada (100 %) | Isar con `BookAnnotation` y repositorio offline-first (E2-T1/E2-T5), lector EPUB Epub.js (E2-T2), lector PDF pdfrx Ãºnico (E2-T3/E2-T7), visor CBZ/CBR con marcadores/notas/zonas (E2-T4), UI de anotaciÃ³n local (E2-T6), motores antiguos retirados/justificados (E2-T7) y pruebas de persistencia/offline (E2-T8). |
| 3. UI/UX escritorio + mÃ³vil | ðŸŸ¡ Parcial (~95 %) | Base adaptativa y atajos; E3-T1 (teclado, menÃºs contextuales, zoom PDF con Ctrl+rueda, ayuda de atajos), E3-T2 (panel de notas adaptativo con filtros y estado de sincronizaciÃ³n), E3-T3 (pantallas heredadas adaptativas y ancho de lÃ­nea EPUB 800 px) y E3-T4 (pruebas responsive 360/768/1280/1920, navegaciÃ³n y panel de notas, overflow corregido) completadas; falta preparaciÃ³n iOS/macOS (E3-T5, requiere Mac/Xcode). |
| 4. Plugin propio y sincronizaciÃ³n | ðŸŸ¡ Parcial (~90 %) | CÃ³digo, tests y documentaciÃ³n del plugin en el repositorio externo **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris**: E4-T1 (alcance MVP congelado), E4-T2 (proyecto en C#/.NET 10 con Jellyfin 12.4.0, `BasePlugin`, DI y manifiestos), E4-T3 (controlador REST autenticado `/Jellybris/Annotations` con aislamiento por usuario, validaciÃ³n de acceso al `itemId`, tombstones y `Sync` incremental), E4-T4 (SQLite `DataPath/Jellybris/annotations.db` con migraciones `user_version`, Ã­ndices, WAL, backups online e integrity check), E4-T5 (lÃ­mites/validaciÃ³n centralizada, errores estructurados y pruebas de integraciÃ³n/aislamiento) y E4-T11 (ZIP + `manifest.json` + guÃ­a de instalaciÃ³n, release `v0.1.0.0`) completadas en el repo del plugin; E4-T6 (`AnnotationApi` + `AnnotationDto` en Flutter, detecciÃ³n de plugin ausente), E4-T7 (cola local-first con filtros por Ã­tem, tombstones, `applyRemote`/`markSynced`), E4-T8 (motor pull-first/push-second, cursores incrementales, fusiÃ³n por `updatedAt`+`revision`, copias de conflicto, tombstones, backoff y recuperaciÃ³n de conectividad), E4-T9 (modo degradado con banner/snackbar y bloqueo nulo de lectura/anotaciones) y E4-T10 (panel con estados/errores/reintento, hooks de login/libro y subida tras cambios locales) completadas en JellyBris. Falta solo E4-T12 (validaciÃ³n E2E contra Jellyfin 12.4 real). |
| 5. Linux (desarrollo y compilaciÃ³n) | ðŸŸ¡ Parcial (~95 %) | Entorno Docker, build Linux, matriz de plugins, 7-Zip empaquetado, tests Linux, servicios de plataforma XDG/keyring/diÃ¡logos/audio (E5-T1..E5-T4), lectores/anotaciones (E5-T5), UI/UX Linux (E5-T6), empaquetado Linux tar.gz + .deb con checksums (E5-T7, D-09) y CI Linux con smoke Xvfb y artifact (E5-T8) completados; falta validaciÃ³n E2E (E5-T9). |

### Decisiones ya fijadas (no reabrir sin peticiÃ³n del usuario)

- **D-01:** base de datos local = **Isar**.
- **D-02:** motor EPUB con anotaciones = **Epub.js + WebView2** mediante `flutter_inappwebview`.
- **D-03:** motor PDF con anotaciones = **pdfrx**.
- **D-04:** MVP de la Etapa 4 = **subrayados, notas y marcadores**; exportar/importar/compartir quedan para despuÃ©s.
- **D-05:** el plugin soportarÃ¡ **Jellyfin 12.x** como mÃ­nimo.
- **Etapa 4:** plugin propio de Jellybris en C#/.NET (no `jellyfin-plugin-bookreader`).
- Nombre: **Jellybris**; autor de la adaptaciÃ³n: **Amaru221**; iconos de cristal propios; se conserva el aviso de copyright original de JellyBook por MIT.
- Objetivo multiplataforma: Windows, Android y Linux; iOS/macOS quedan preparados para cuando haya hardware/entorno.

---

## 3. Decisiones

### 3.1 Decisiones tomadas

| ID | DecisiÃ³n | ElecciÃ³n | Implicaciones | Fecha |
| --- | --- | --- | --- | --- |
| **D-01** | Base de datos local | **Isar** | No se migra a `sqflite_common_ffi`. `BookAnnotation` serÃ¡ una colecciÃ³n Isar con *codegen*. Se mantienen `Entry`, `Folder` y `Login`. | 2026-12-15 |
| **D-02** | Motor EPUB con anotaciones | **Epub.js + WebView2** con `flutter_inappwebview` | Puente JSâ†”Dart para selecciÃ³n, CFI, resaltados, notas y posiciÃ³n. En Windows se usa WebView2; en Android/iOS/macOS el WebView nativo; en Linux se usarÃ¡ el WebView disponible (ver D-10). `jellybook_epub_view` queda como *fallback* hasta alcanzar paridad. | 2026-12-15 |
| **D-03** | Motor PDF con anotaciones | **pdfrx** | Sustituye a `pdfx`. Debe cubrir zoom, selecciÃ³n de texto, resaltados, notas, bÃºsqueda y localizadores por pÃ¡gina/rectÃ¡ngulos. `pdfx` queda como *fallback* hasta alcanzar paridad. | 2026-12-15 |
| **D-04** | Alcance del MVP de la Etapa 4 | **Subrayados + notas + marcadores** | Exportar/importar, compartir, etiquetas avanzadas y estadÃ­sticas pasan al backlog futuro. | 2026-12-15 |
| **D-05** | Compatibilidad del plugin Jellyfin | **Jellyfin 12.x mÃ­nimo** | El manifiesto del plugin declara compatibilidad con 12.x (`TargetAbi`/`MinServerVersion` 12.0.0.0, `MaxServerVersion` 12.99.99.99); la versiÃ³n validada de referencia es 12.4.0. `TargetFramework` fijado en E4-T2 a **net10.0** con paquetes `Jellyfin.Controller`/`Jellyfin.Model` 12.4.0. | 2026-12-15 |
| **D-06** | Futuro de `unrar_file` y `flutter_background_service` | **Mantener encapsulados** | `unrar_file` se usa solo en Android/iOS; en escritorio se usa 7-Zip (Windows/Linux) o la estrategia que resuelva D-07 en macOS. `flutter_background_service` se usa solo en Android/iOS a travÃ©s de `BackgroundServiceCompat`; en escritorio no se necesita. No se sustituyen por ahora. | 2026-12-15 |
| **D-08** | Plataforma de CI y matriz | **GitHub Actions**: Windows (`windows-latest`) + Android (`ubuntu-latest`) + Linux (`ubuntu-latest`) | Flutter 3.50.3 fijado; Windows ejecuta analyze + tests + build release; Android ejecuta build APK debug con Java 21 y SDK 36/Build Tools 36-37; Linux (aÃ±adido en E5-T8) ejecuta analyze + tests + build release + empaquetado `tar.gz`/`.deb` con SHA-256 + smoke Xvfb y publica el artifact. | 2026-12-15 (Linux 2026-12-16) |
| **D-07** | ExtracciÃ³n RAR en Linux y macOS | **Linux: empaquetar 7-Zip 26.06 (`7zz`)**; macOS se decidirÃ¡ en E3-T5 | `7zz` oficial x64 + licencia en `linux/tools/`, instalado en `data/tools/7zz`; `ArchiveExtractor` lo busca junto al ejecutable y luego en PATH. Motivo: el `7zip` 23.01 de Ubuntu 24.04 no soporta RAR5 de WinRAR 7.x. | 2026-12-15 |
| **D-10** | Motor WebView para Epub.js en Linux | **C: mantener `jellybook_epub_view` como lector EPUB temporal en Linux** | `flutter_inappwebview` 6.1.5 no soporta Linux; `flutter_inappwebview_linux` es beta y depende de WPE WebKit (ausente en Ubuntu 24.04); `webview_cef` queda como candidato futuro para paridad Epub.js. | 2026-12-15 |
| **D-09** | Formato de distribuciÃ³n Linux | **D: combinaciÃ³n `tar.gz` portable + `.deb`** | El `tar.gz` mantiene el actualizador in-app y funciona en cualquier distro x64; el `.deb` integra escritorio/iconos/dependencias en Ubuntu/Debian (referencia Ubuntu 24.04). AppImage queda como formato futuro opcional. | 2026-12-16 |

### 3.2 Decisiones pendientes (puertas)

> No implementar la parte afectada hasta que la decisiÃ³n estÃ© tomada y registrada en el Registro de decisiones.

| ID | DecisiÃ³n | Opciones | RecomendaciÃ³n inicial | Se necesita en | Estado |
| --- | --- | --- | --- | --- | --- |
| **D-09** | Formato de distribuciÃ³n Linux | A) `tar.gz` portable. B) `.deb`. C) AppImage. D) CombinaciÃ³n. | Empezar por `tar.gz` + `.deb` (o AppImage si se prioriza portabilidad); decidir al empaquetar. | E5-T7 | Tomada â€” opciÃ³n D (`tar.gz` + `.deb`) |

### 3.3 Registro de decisiones

| Fecha | ID | DecisiÃ³n tomada | Motivo | Impacto / tareas afectadas | Agente |
| --- | --- | --- | --- | --- | --- |
| 2026-12-15 | â€” | Plugin propio de Jellybris en C#/.NET | Requisito explÃ­cito | Etapa 4 completa | Usuario |
| 2026-12-15 | D-01 | Mantener Isar | DecisiÃ³n del usuario | E2-T1, E2-T5, E5-T5 | Usuario |
| 2026-12-15 | D-02 | Epub.js + WebView2 (`flutter_inappwebview`) | DecisiÃ³n del usuario | E2-T2, E2-T7, E3-T1, E5-T3, E5-T5 | Usuario |
| 2026-12-15 | D-03 | pdfrx | DecisiÃ³n del usuario | E2-T3, E2-T7, E3-T1, E5-T3, E5-T5 | Usuario |
| 2026-12-15 | D-04 | MVP: subrayados, notas y marcadores | DecisiÃ³n del usuario | E4-T1, E4-T10, backlog | Usuario |
| 2026-12-15 | D-05 | Jellyfin 12.x mÃ­nimo (referencia 12.4.0) | DecisiÃ³n del usuario | E4-T2, E4-T4, E4-T12 | Usuario |
| 2026-12-15 | D-06 | Mantener `unrar_file` y `flutter_background_service` encapsulados como plugins solo-mÃ³viles | No bloquean Windows/Linux y evitan una sustituciÃ³n innecesaria ahora | E1-T6, E5-T3 | Asistente |
| 2026-12-15 | D-08 | GitHub Actions con jobs Windows y Android (Flutter 3.50.3) | DecisiÃ³n del usuario; cubre la matriz de la Etapa 1 y deja Linux para E5-T8 | E1-T7, E5-T8 | Usuario |
| 2026-12-15 | D-07 | Empaquetar 7-Zip 26.06 `7zz` en Linux; macOS pendiente en E3-T5 | El 7-Zip de Ubuntu 24.04 no extrae RAR5 de WinRAR 7.x; empaquetar garantiza paridad con Windows | E5-T3, E5-T4, E5-T7, E3-T5 | Asistente |
| 2026-12-15 | D-10 | Mantener `jellybook_epub_view` como lector EPUB temporal en Linux | `flutter_inappwebview` no soporta Linux; la implementaciÃ³n Linux es beta y depende de WPE WebKit no disponible en Ubuntu 24.04; CEF queda como candidato futuro | E2-T2, E5-T3, E5-T5, backlog | Asistente |
| 2026-12-16 | D-09 | DistribuciÃ³n Linux en dos formatos: `tar.gz` portable + `.deb` | Mantiene compatibilidad con el actualizador in-app y cubre Ubuntu/Debian con integraciÃ³n de escritorio, iconos, docs y dependencias declaradas sin aÃ±adir AppImage por ahora | E5-T7, E5-T8, docs/linux-packaging.md | Asistente |
| 2026-12-16 | D-05 | `TargetFramework` del plugin fijado a `net10.0`; paquetes Jellyfin 12.4.0; ABI mÃ­nimo 12.0.0.0 y referencia probada 12.4.0 | Los paquetes `Jellyfin.Controller`/`Jellyfin.Model` 12.4.0 declaran `net10.0`, que es el framework del SDK de plugins de Jellyfin 12.x | E4-T2..E4-T5, E4-T11, E4-T12, repo del plugin | Asistente |
| 2026-12-16 | â€” | Almacenamiento del plugin en SQLite (`Microsoft.Data.Sqlite` 10.0.16) en `<DataPath>/Jellybris/annotations.db`, con `PRAGMA user_version`, WAL, clave `(UserId, Id)`, Ã­ndices por `(UserId, ItemId)` y `UpdatedAt`, backups online e integrity check | OpciÃ³n recomendada en E4-T4 por concurrencia, Ã­ndices, migraciones y copias; `Microsoft.Data.Sqlite` 10.0.16 evita la vulnerabilidad conocida de SQLitePCLRaw 2.1.11 y fija 2.1.14 | E4-T4, E4-T5, E4-T11, E4-T12, docs del repo del plugin | Asistente |

---

## 4. Etapa 1 â€” Cerrar la base y habilitar plataformas

**Objetivo:** proyecto compilable en Windows y Android, con llamadas especÃ­ficas de plataforma encapsuladas en servicios.
**Estado:** âœ… Completada (100 %) â€” cerrada el 2026-12-15.

### Tareas

- [x] **E1-T1 â€” Verificar entorno Windows.** Flutter 3.50.3 y Visual Studio 2026 con C++ de escritorio operativos; `flutter doctor` Windows OK.
- [x] **E1-T2 â€” Windows habilitado.** Existe `windows/` con runner C++/CMake, icono, metadatos, recursos y `data/tools/7z.exe`; la build Release compila y arranca.
- [x] **E1-T3 â€” Android preservado.** Existe `android/` con identificadores `com.amaru221.jellybris`; tambiÃ©n se mantiene `ios/`.
- [x] **E1-T4 â€” Servicios de aislamiento base creados.**
  - `lib/utils/app_paths.dart`: rutas de datos y biblioteca, nombres seguros, URL, *zip-slip*.
  - `lib/utils/background_service_compat.dart`: no invoca `flutter_background_service` fuera de Android/iOS.
  - `lib/services/archive_extractor.dart`: `unrar_file` en mÃ³vil, 7-Zip en escritorio.
  - `lib/utils/scroll_behavior.dart`: arrastre con ratÃ³n en escritorio.
  - `lib/main.dart`: ventana y `SystemChrome` condicionados por plataforma.
  - `lib/providers/login.dart`: nombre/dispositivo segÃºn plataforma.
- [x] **E1-T5 â€” Completar toolchain Android.**
  - Instalado `cmdline-tools` 13114758 y aceptadas las licencias del SDK.
  - Instalados `platforms;android-36` y `build-tools;36.0.0`; `flutter doctor` sin avisos (Android SDK 36.0.0).
  - APK debug compilado: `build/app/outputs/flutter-apk/app-debug.apk` (~109 MB).
  - Ajustes necesarios: AGP 9.1.0 â†’ 9.1.1 en `android/settings.gradle`, BOM eliminado de `android/app/build.gradle`, `kotlin.incremental=false` en `android/gradle.properties` (evita el fallo de cierre de cachÃ©s incrementales de Kotlin en Windows).
- [x] **E1-T6 â€” Auditar dependencias y servicios pendientes.**
  - Eliminadas dependencias no usadas: `cupertino_icons`, `drop_cap_text`, `like_button`, `turn_page_transition`, `flutter_settings_screens`, `open_filex`, `cached_network_image`, `palette_generator_master`, `flutter_html` y el dev dependency `flutter_gen_runner`.
  - **D-06 tomada:** se mantienen `unrar_file` y `flutter_background_service` encapsulados como plugins solo-mÃ³viles.
  - Nuevos servicios comunes:
    - `lib/services/device_info_service.dart` (usado por `login.dart`).
    - `lib/services/secure_storage_service.dart` (usado por `login.dart`).
    - `lib/services/image_picker_service.dart` (usado por `EditScreen.dart`).
    - Se mantienen `lib/utils/background_service_compat.dart` y `lib/services/archive_extractor.dart` como encapsulaciÃ³n de plugins de plataforma.
  - Retirada la migraciÃ³n Android antigua (`migrateToNewVersion`, `moveFilesRecursive`, `_localPath`) de `lib/main.dart`; ahora usa `resolveLibraryDirectory()` directamente.
  - Verificado: `flutter analyze lib` sin errores, `flutter test` 11/11, `flutter build windows --release` OK y `flutter build apk --debug` OK.
- [x] **E1-T7 â€” Pruebas de matriz y CI.**
  - **D-08 tomada:** GitHub Actions con jobs Windows y Android en `.github/workflows/ci.yml` (push/PR a `main` y `workflow_dispatch`), Flutter 3.50.3 fijado.
  - Job **Windows** (`windows-latest`): `flutter pub get`, `flutter analyze lib`, `flutter test`, `flutter build windows --release`.
  - Job **Android** (`ubuntu-latest`): Java 21, SDK Android 36 y Build Tools 36.0.0/37.0.0, `flutter pub get`, `flutter build apk --debug`.
  - Smoke test de arranque/login aÃ±adido en `test/login_screen_smoke_test.dart` (marca Jellybris y controles de login); suite local: **12/12 tests**.
  - Pruebas manuales de login real contra Jellyfin registradas en el historial de la Release v2.0.0.
  - **CI en verde en GitHub Actions** (run `49591887735`): Windows (analyze + tests + build release) âœ“ y Android (build APK debug) âœ“. El paso de analyze usa `--no-fatal-infos --no-fatal-warnings` para no fallar por avisos heredados de JellyBook; los errores sÃ­ hacen fallar el job.
- [x] **E1-T8 â€” Documentar la base tÃ©cnica (ADR breve).**
  - Creado `docs/adr/0001-base-tecnica.md` con plataformas, Isar (D-01), Epub.js/WebView (D-02), pdfrx (D-03), plugin Jellyfin 12.x (D-04/D-05), extracciÃ³n de archivos, servicios de plataforma, ventana de escritorio, CI (D-08) y entorno Linux.
  - `README.md` y `workflow_state.md` sincronizados con la realidad.

### Criterio de cierre de Etapa 1

- `flutter doctor` sin avisos en Windows y Android.
- Build Release de Windows correcta.
- Build APK debug de Android correcta.
- Dependencias no usadas eliminadas y servicios de plataforma encapsulados.
- CI (o script equivalente) ejecutando tests + builds de ambas plataformas.
- `workflow_state.md` actualizado.

---

## 5. Etapa 2 â€” Visor con anotaciones y modelo local

**Objetivo:** lectores EPUB/PDF con selecciÃ³n y anotaciones, y anotaciones guardadas localmente de forma offline-first.
**Estado:** âœ… Completada (100 %).

### Lo que ya existe (no rehacer)

- [x] **Base de plugins:** `permission_handler` eliminado; RAR/CBR en Windows con 7-Zip empaquetado; `file_selector`, `path_provider` y `flutter_secure_storage` operativos en Windows.
- [x] **BD local en escritorio:** Isar con `isar.dll` de Windows abre en `%APPDATA%\...\Jellybris`. **Se mantiene Isar (D-01).**
- [x] **Lectores funcionales actuales:** `pdfx` para PDF, `jellybook_epub_view` para EPUB, visor propio para CBZ/CBR y `audioplayers` para audio. Son la base temporal/*fallback* hasta sustituirlos.
- [x] **Modelos actuales:** `Entry`, `Folder`, `Login` (Isar) en `lib/models/`.

### Tareas

- [x] **E2-T1 â€” Preparar Isar para anotaciones (D-01 tomada).**
  - Se mantiene Isar + `isar_flutter_libs`; no se aÃ±ade `sqflite_common_ffi` ni se migran `Entry`, `Folder` o `Login`.
  - Creada la colecciÃ³n `BookAnnotation` en `lib/models/book_annotation.dart` con enum `AnnotationKind` (`highlight`, `note`, `bookmark`).
  - Campos: `id` (UUID cliente, Ã­ndice Ãºnico), `itemId`, `userId`, `kind`, `format`, `cfiStart`, `cfiEnd`, `page`, `rects`, `selectedText`, `note`, `color`, `createdAt`, `updatedAt`, `deletedAt`, `dirty`, `lastSyncedAt`, `serverRevision`; Ã­ndices en `id`, `itemId`, `userId`, `dirty`.
  - *Codegen* con `dart run build_runner build --delete-conflicting-outputs` â†’ `lib/models/book_annotation.g.dart`; `BookAnnotationSchema` registrado en `Isar.open(...)` de `main.dart`.
  - Test `test/book_annotation_model_test.dart`: alta de subrayado/nota/marcador, filtro por `itemId` + `userId`, estado `dirty`, ediciÃ³n y borrado lÃ³gico (*tombstone*).
  - **Verificado en Windows y Linux (Docker):** Isar con `libisar.so` pasa el test dentro del contenedor (ver E5-T3).
- [x] **E2-T2 â€” Integrar Epub.js + WebView2 con `flutter_inappwebview` (D-02 tomada).**
  - Nuevo lector `lib/screens/readingScreens/epubReader.dart` basado en `InAppWebView` + Epub.js; el lector clÃ¡sico se conserva en `legacyEpubReader.dart` como *fallback* y como lector de Linux (D-10).
  - Recursos web en `assets/epub_reader/`: `reader.html`, `reader.css`, `reader.js`, `epub.min.js` (Epub.js 0.3.93) y `jszip.min.js` (JSZip 3.10.1).
  - Puente JSâ†”Dart:
    - `getBook` (Dartâ†’JS: EPUB en base64, CFI inicial, tema, anotaciones), `onReady`, `onToc`, `onRelocated`, `onSelected`, `onAnnotationClicked`, `onExternalLink`, `onError`.
    - API JS `JellybrisReader.{next, prev, goTo, addAnnotation, removeAnnotation, clearSelection, setTheme}`.
  - Funciones integradas: apertura del EPUB, paginaciÃ³n, Ã­ndice lateral (`endDrawer`), capÃ­tulo actual en la barra, barra de progreso, guardado/restauraciÃ³n de CFI y progreso en `Entry`, enlaces externos, atajos de teclado (flechas/RePÃ¡g/AvPÃ¡g/espacio/Inicio/F11), audio de acompaÃ±amiento y pantalla completa.
  - Anotaciones EPUB: al seleccionar texto se abre un diÃ¡logo para color + nota; se guarda en Isar (`BookAnnotation`, `dirty=true`) y se pinta el resaltado en Epub.js; al pulsar un resaltado se muestra la nota y se permite eliminar (*tombstone* + `removeAnnotation`). El repositorio formal y la UI completa llegan en E2-T5/E2-T6.
  - Windows: `flutter_inappwebview_windows` requiere `nuget` en PATH y `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` en `windows/CMakeLists.txt`; CI aÃ±ade `nuget/setup-nuget@v2`.
  - Android: copia parcheada de `flutter_inappwebview_android` 1.1.3 en `third_party/` (AGP 9 rechaza `proguard-android.txt`).
  - **VerificaciÃ³n:** `flutter analyze lib` sin errores; 13/13 tests en Windows y Linux; `flutter build windows --release` OK; `flutter build apk --debug` OK; `flutter build linux --release` OK (con *fallback*). LÃ³gica de `reader.js` + Epub.js probada en Chromium headless con un EPUB real: `getBook`, `onToc`, `onReady`, `onRelocated` y resaltado correctos. Queda la comprobaciÃ³n visual dentro de la ventana WebView2 real para E2-T6/E5-T9.
- [x] **E2-T3 â€” Integrar pdfrx (D-03 tomada).**
  - Sustituir `pdfx` por `pdfrx` en el lector PDF.
  - Soportar zoom, desplazamiento, salto de pÃ¡gina, bÃºsqueda, selecciÃ³n de texto, resaltados y notas.
  - Guardar localizadores por pÃ¡gina/rectÃ¡ngulos de selecciÃ³n para las anotaciones.
  - Mantener `pdfx` como *fallback* hasta alcanzar paridad.
  - Verificar soporte de `pdfrx` en Windows, Android y Linux (y macOS/iOS cuando se aborde).
  - ImplementaciÃ³n: `lib/screens/readingScreens/pdfReader.dart` usa `pdfrx` 3.7.0 (`PdfViewer.file`, `PdfViewerController`, `PdfTextSearcher`) y el lector anterior queda en `legacyPdfReader.dart` (`pdfx`) como *fallback* desde el aviso de error.
  - Funciones: zoom con botones/atajos (`+`, `-`, `0`, ajustar pÃ¡gina), paneo/pinch, salto de pÃ¡gina con diÃ¡logo y slider, bÃºsqueda con resaltado de coincidencias y navegaciÃ³n anterior/siguiente, selecciÃ³n de texto con menÃº contextual (Â«Resaltar o aÃ±adir notaÂ») y acciÃ³n en la barra superior, resaltados con color y notas guardados en Isar (`BookAnnotation.format='pdf'`, `page`, `rects` normalizados 0..1 por pÃ¡gina, `selectedText`, `note`, `color`, `dirty=true`), borrado lÃ³gico al pulsar un resaltado (overlay `pageOverlaysBuilder` + `PdfOverlayInteractionRegion`).
  - `lib/utils/pdf_annotation_utils.dart`: conversiÃ³n PDFâ†’rectÃ¡ngulos normalizados y vuelta a la pÃ¡gina renderizada (probada en `test/pdf_annotation_utils_test.dart`).
  - Dependencias: `pdfrx 3.7.0` y `pdfx 2.11.0` (fallback) requieren `archive ^4.7.1` e `image ^4.13.1` mediante `dependency_overrides`; `epubx 4.0.0` se vendoriza en `third_party/epubx` con `decodeImage(Uint8List)` parcheado para `image 4.x` (ver `third_party/README.md`).
  - **VerificaciÃ³n:** `flutter test` 51/51 en Windows y Linux; `flutter analyze lib` sin errores; `flutter build windows --release`, `flutter build linux --release` y `flutter build apk --debug` OK; prueba visual en Windows con el mock de Jellyfin: apertura del PDF de 3 pÃ¡ginas, zoom 100%â†’400%â†’ajuste, bÃºsqueda de Â«WindowsÂ» (1/3 con resaltado), salto a pÃ¡gina 3, selecciÃ³n de texto, creaciÃ³n de nota, overlay del resaltado y reapertura de la nota; Inicio vuelve a la pÃ¡gina 1. En Linux/Android queda la comprobaciÃ³n visual (build y tests verdes).
- [x] **E2-T4 â€” Anotaciones en CBZ/CBR.**
  - Conservar el visor propio.
  - AÃ±adir anotaciones por pÃ¡gina (marcador, nota y, si aplica, zona/rectÃ¡ngulo).
  - ImplementaciÃ³n en `lib/screens/readingScreens/cbrCbzReader.dart` (visor propio con `PageView`/`InteractiveViewer`, sin librerÃ­a externa de lectura):
    - **Marcador**: botÃ³n en la barra superior (indicador relleno si la pÃ¡gina actual tiene marcador); aÃ±ade/elimina `BookAnnotation(kind: bookmark, format: cbz|cbr, page)` y muestra insignia en la pÃ¡gina.
    - **Nota**: botÃ³n de nota â†’ diÃ¡logo con validaciÃ³n de texto; `BookAnnotation(kind: note, page, note)`; insignia en la pÃ¡gina y listado en el panel lateral.
    - **Zona/rectÃ¡ngulo**: botÃ³n de zona (o cancelar con `Esc`) â†’ banner de modo selecciÃ³n â†’ arrastrar sobre la pÃ¡gina â†’ diÃ¡logo de color + nota opcional â†’ `BookAnnotation(kind: highlight|note, page, rects normalizados [l,t,r,b] 0..1, note, color)`. Overlay dibujado sobre la imagen con zoom/paneo y rejilla de pÃ¡gina (`InteractiveViewer` + `LayoutBuilder` + `fittedImageRect`); insensible a cambios de tamaÃ±o/zoom.
    - **Panel de anotaciones** (`endDrawer`): lista ordenada por pÃ¡gina con tipo, nota y eliminaciÃ³n (*tombstone* con `deletedAt`, `dirty=true`); al pulsar una entrada salta a su pÃ¡gina en modo paginado. Al pulsar una zona/insignia se abre el detalle con nota y opciÃ³n de eliminar.
    - Persistencia en Isar (`BookAnnotation`), filtrada por `itemId` + `userId` + `deletedAtIsNull` y formatos `cbz`/`cbr`; funciona igual para CBZ (ZIP) y CBR (RAR extraÃ­do con 7-Zip/`unrar_file`).
  - `lib/utils/annotation_rect_utils.dart`: `fittedImageRect`, `normalizeRectWithin`, `normalizedRectAt` con tests en `test/annotation_rect_utils_test.dart`.
  - **VerificaciÃ³n:** `flutter test` 58/58 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows/Android/Linux OK; prueba visual Windows con el mock de Jellyfin y `Quantum_Adventures.cbz`: marcador (insignia + snackbar), nota, zona arrastrada sobre la pÃ¡gina (rectÃ¡ngulo amarillo), panel con las 3 anotaciones, detalle de la zona con nota y persistencia tras reiniciar la app.
- [x] **E2-T5 â€” Modelo local `BookAnnotation` y repositorio offline-first (Isar).**
  - Campos mÃ­nimos: `id`, `itemId`, `userId`, `kind` (`highlight`/`note`/`bookmark`), `format`, `cfiStart`, `cfiEnd`, `page`, `rects`, `selectedText`, `note`, `color`, `createdAt`, `updatedAt`, `deletedAt`, `dirty`, `lastSyncedAt`, `serverRevision`.
  - ColecciÃ³n Isar `BookAnnotation` con Ã­ndices por `itemId` y `userId` (y `updatedAt` para sincronizaciÃ³n) y `*.g.dart` generado.
  - Repositorio con CRUD local, consultas por `itemId`/`userId`, marcado de cambios pendientes y *tombstones*.
  - Tests unitarios de serializaciÃ³n, CRUD y filtros.
  - ImplementaciÃ³n: `lib/services/book_annotation_repository.dart` (`BookAnnotationRepository`) como Ãºnica capa de acceso a `BookAnnotation`:
    - Consultas: `getById`, `listForBook(itemId, userId, formats, kind, includeDeleted, updatedSince, sort)`, `watchForBook` (stream Isar), `pendingChanges` (orden por `updatedAt`, lÃ­mite), `pendingUpserts`, `pendingTombstones`, `tombstones(olderThan)`, `changesSince(since)`.
    - Mutaciones locales/offline: `save`/`saveAll` (upsert por `id`, refresca `updatedAt`, marca `dirty=true` y conserva `isarId`/`createdAt`), `softDelete` (tombstone con `deletedAt`, `updatedAt`, `dirty=true`), `restore`, `deletePermanently`, `markSynced(serverRevision)` (`dirty=false`, `lastSyncedAt`, `serverRevision`), `purgeSyncedTombstones(olderThan)`.
    - Reloj inyectable (`clock`) para tests deterministas; sin red ni dependencias del servidor.
  - Modelo: `@Index()` aÃ±adido a `updatedAt` (codegen regenerado con `build_runner`); Ã­ndices `itemId`, `userId`, `updatedAt`, `dirty` y `deletedAt`/`id` Ãºnicos.
  - Lectores refactorizados para usar el repositorio en lugar de escribir Isar directamente: `epubReader.dart` (formato `epub`), `pdfReader.dart` (formato `pdf`) y `cbrCbzReader.dart` (formatos `cbz`/`cbr`).
  - Tests: `test/book_annotation_repository_test.dart` (13 pruebas: save/upsert, saveAll, filtros por libro/usuario/formato/tipo/borrado, softDelete/restore, pendingChanges orden/lÃ­mite, changesSince, markSynced, purga de tombstones, deletePermanently y watchForBook).
  - **VerificaciÃ³n:** `flutter test` 71/71 en Windows y Linux; `flutter analyze lib` sin errores; `flutter build windows --release`, `flutter build linux --release` y `flutter build apk --debug` OK.
- [x] **E2-T6 â€” UI mÃ­nima de anotaciÃ³n local.**
  - Seleccionar texto â†’ barra flotante â†’ elegir color / aÃ±adir nota â†’ guardar.
  - Editar y borrar anotaciones localmente.
  - Marcadores de pÃ¡gina en PDF y CBZ/CBR.
  - Sin servidor ni plugin todavÃ­a; todo debe funcionar sin conexiÃ³n.
  - ImplementaciÃ³n:
    - `lib/widgets/annotation_editor_dialog.dart`: diÃ¡logo compartido (`showAnnotationEditorDialog`, `AnnotationDraft`, `kAnnotationColors`) para crear/editar anotaciones con color, nota, vista previa del texto y validaciÃ³n de nota obligatoria; usado por EPUB, PDF y CBZ/CBR.
    - **EPUB** (`epubReader.dart`): al seleccionar texto en el WebView aparece una **barra flotante** inferior con 4 colores, botÃ³n Â«NotaÂ» y cancelar. Tocar un color guarda el subrayado al instante; Â«NotaÂ» abre el editor; se limpia la selecciÃ³n en JS tras guardar/cancelar y al cambiar de pÃ¡gina. Al pulsar un resaltado se abre el detalle con **Editar**, **Eliminar** y Cerrar; editar actualiza color/nota/tipo y repinta el resaltado en Epub.js.
    - **PDF** (`pdfReader.dart`): barra flotante de selecciÃ³n con colores/Nota/cancelar (mÃ¡s acciÃ³n en menÃº contextual); **marcador de pÃ¡gina** en la barra superior con insignia en la pÃ¡gina, botÃ³n en la barra y listado; nuevo **panel lateral de anotaciones** con salto a pÃ¡gina, editar y eliminar; detalle con Editar/Eliminar/Cerrar; ediciÃ³n de color/nota/tipo en `BookAnnotation` y `BookAnnotationRepository`.
    - **CBZ/CBR** (`cbrCbzReader.dart`): detalle con **Editar** ademÃ¡s de Eliminar; ediciÃ³n de color/nota/tipo reutilizando el diÃ¡logo compartido; botÃ³n de editar tambiÃ©n en el panel lateral; marcadores, notas y zonas siguen funcionando offline.
  - Tests: `test/annotation_editor_dialog_test.dart` (4 pruebas de creaciÃ³n, nota obligatoria, ediciÃ³n precargada y cancelaciÃ³n). Total `flutter test`: 75/75.
  - **VerificaciÃ³n:** `flutter test` 75/75 en Windows y Linux; `flutter analyze lib` sin errores; builds release Windows/Android/Linux OK; prueba visual Windows (mock Jellyfin): PDF con marcador + insignia, barra flotante de selecciÃ³n, subrayado guardado con un toque y panel lateral con Editar/Eliminar; CBZ/CBR verificado en E2-T4 y editor compartido cubierto por tests.
- [x] **E2-T7 â€” Retirar motores antiguos cuando los nuevos alcancen paridad.**
  - Eliminar `pdfx` y `jellybook_epub_view` del `pubspec.yaml` (y el submÃ³dulo si deja de usarse) solo cuando los nuevos lectores cubran todas las funciones y estÃ©n probados en Windows, Android y Linux.
  - Actualizar `THIRD_PARTY_NOTICES.md` y `LICENSE.md` con los nuevos paquetes (Epub.js, `flutter_inappwebview`, `pdfrx`/PDFium) y retirar avisos de dependencias eliminadas.
  - ImplementaciÃ³n:
    - `pdfx` eliminado de `pubspec.yaml`/`pubspec.lock`, `legacyPdfReader.dart` borrado y el aviso de error de `pdfReader.dart` ahora solo ofrece **Reintentar** (recarga `PdfViewer.file` con una nueva `ValueKey`); `pdfrx` es el Ãºnico motor PDF.
    - SubmÃ³dulo `submodules/jellybook_epub_view` retirado de `.gitmodules`/Git; la copia vendorizada `third_party/jellybook_epub_view` (parcheada) sigue siendo el lector EPUB de Linux (D-10) y *fallback* de escritorio. **JustificaciÃ³n:** `flutter_inappwebview` no tiene soporte Linux viable en Ubuntu 24.04 y E5-T5 aÃºn no ha integrado un lector EPUB alternativo; el criterio de cierre de Etapa 2 permite motores antiguos justificados como *fallback*.
    - `THIRD_PARTY_NOTICES.md`, `README.md` y `docs/adr/0001-base-tecnica.md` actualizados: `pdfx` retirado, `jellybook_epub_view` vendorizado justificado por D-10, Epub.js/`flutter_inappwebview`/`pdfrx`/PDFium documentados.
  - **VerificaciÃ³n:** `flutter test` 82/82 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows/Android/Linux OK sin `pdfx`.
- [x] **E2-T8 â€” Pruebas de persistencia y offline.**
  - Las anotaciones sobreviven al reinicio de la app.
  - Funcionan en EPUB y PDF, con la app sin red.
  - Los localizadores (CFI/pÃ¡gina/rectÃ¡ngulos) restauran la anotaciÃ³n correctamente tras reabrir el libro.
  - ImplementaciÃ³n: `test/annotation_persistence_test.dart` (5 pruebas):
    - cierre y reapertura real de Isar sobre el mismo directorio conservando EPUB (CFI + texto + nota + color), PDF (pÃ¡gina + rects) y CBZ (pÃ¡gina + rects), todos `dirty`;
    - ediciÃ³n offline que sigue `dirty` y sobrevive al reinicio con `updatedAt` actualizado y `createdAt` original;
    - *tombstones* persistentes tras reinicio: excluidos por defecto, visibles con `includeDeleted`, en `pendingTombstones` y restaurables;
    - localizadores normalizados que vuelven a producir los rectÃ¡ngulos renderizados de PDF/CBZ y round-trip de geometrÃ­a; CFI EPUB exacto;
    - operaciones de anotaciÃ³n con `HttpOverrides` que prohÃ­ben cualquier conexiÃ³n de red (save/list/watch/softDelete/restore/markSynced) sin tocar la red.
  - **VerificaciÃ³n:** `flutter test` 87/87 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows/Android/Linux OK.

### Criterio de cierre de Etapa 2

- Subrayar, aÃ±adir notas y marcar pÃ¡ginas funciona en EPUB y PDF sin servidor.
- Las anotaciones persisten en Isar tras reiniciar y son recuperables por `itemId`.
- `BookAnnotation` y su repositorio tienen tests.
- Epub.js + WebView2 y pdfrx integrados y verificados en Windows; `jellybook_epub_view`/`pdfx` retirados o justificados como *fallback*.
- Windows sigue compilando y los tests pasan.

---

## 6. Etapa 3 â€” UI/UX completa escritorio y mÃ³vil

**Objetivo:** misma app cÃ³moda en mÃ³vil, tablet y escritorio, con anotaciones utilizables con ratÃ³n, teclado y tÃ¡ctil.
**Estado:** ðŸŸ¡ Parcial (~95 %). E3-T1..E3-T4 completadas; pendiente preparaciÃ³n iOS/macOS (E3-T5, requiere Mac/Xcode).

### Lo que ya existe (no rehacer)

- [x] **Atajos de teclado:** app (`Ctrl+K`, `Ctrl+1..4`, `F11`), cÃ³mics (flechas, `A/D`, espacio, RePÃ¡g/AvPÃ¡g, Inicio/Fin, `+/-/0`, `F11`), PDF (flechas, RePÃ¡g/AvPÃ¡g, espacio, Inicio/Fin, `F11`), audiolibros (espacio, flechas, `F11`).
- [x] **DiseÃ±o adaptativo base:** barra lateral en escritorio / navegaciÃ³n inferior en mÃ³vil (`homeScreen.dart`); login a dos columnas desde 900 px; rejilla responsive en biblioteca; ficha a dos columnas desde 760 px; Descargas, Continuar, BÃºsqueda, ColecciÃ³n y ConfiguraciÃ³n con anchos mÃ¡ximos.
- [x] **LÃ­mites de ancho:** EPUB 980 px, PDF/audiolibro con restricciones, tema e idioma del sistema.
- [x] **LÃ³gica mayoritariamente Dart**, con cÃ³digo nativo limitado al runner de Windows y lectura del tamaÃ±o de pantalla.

### Tareas

- [x] **E3-T1 â€” Teclado y menÃºs contextuales en lectores.**
  - AÃ±adir atajos de teclado al lector EPUB (equivalente a PDF/cÃ³mics) a travÃ©s del WebView/Epub.js.
  - MenÃº contextual al seleccionar texto: resaltar, color, aÃ±adir/editar nota, copiar, eliminar.
  - AÃ±adir zoom al lector PDF con `pdfrx` (pinch, rueda/`Ctrl+rueda`, botones y atajos).
  - Atajos de anotaciones (por ejemplo crear nota, siguiente/anterior anotaciÃ³n) y ayuda visual de atajos.
  - ImplementaciÃ³n:
    - **DiÃ¡logo de ayuda visual** compartido: `lib/widgets/shortcuts_help_dialog.dart` (`showKeyboardShortcutsDialog`, `ShortcutHelpEntry`) y test `test/shortcuts_help_dialog_test.dart`; accesible desde el botÃ³n de teclado de la barra superior y con `?`/`F1` en EPUB/PDF/CBZ/CBR.
    - **EPUB** (`epubReader.dart` + `assets/epub_reader/reader.js`):
      - `onKeyShortcut` desde el iframe (F11, `?`, `N`, `[`, `]`, `Escape`) y atajos en el `Focus` de Flutter; flechas/RePÃ¡g/AvPÃ¡g/espacio/Inicio siguen gestionados en JS.
      - MenÃº contextual al seleccionar (clic derecho en el WebView o botÃ³n Â«MÃ¡s opcionesÂ» de la barra flotante): colores para resaltar/cambiar color, Â«AÃ±adir/Editar notaÂ», Â«CopiarÂ», Â«EliminarÂ» y Â«CancelarÂ»; se apoya en `onSelectionMenu` y `_showSelectionContextMenu`.
      - MenÃº contextual al pulsar un resaltado/nota: selector de color, Editar nota, Copiar texto, Eliminar y Cerrar.
      - `N` crea una nota sobre la selecciÃ³n o en la posiciÃ³n actual; `[`/`]` saltan a la anotaciÃ³n anterior/siguiente (goTo CFI + aviso).
    - **PDF** (`pdfReader.dart`):
      - MenÃº contextual de selecciÃ³n de pdfrx ampliado con Â«Resaltar (amarillo/verde/azul/rosa)Â», Â«AÃ±adir notaÂ» y Copiar nativo; botÃ³n `Copiar` aÃ±adido al detalle.
      - MenÃº contextual de anotaciÃ³n (clic secundario sobre un resaltado o marcador): color, Editar, Copiar texto, Eliminar, Cerrar.
      - **Zoom con `Ctrl+rueda`** alrededor del puntero mediante `Listener` + `PointerSignalResolver` (sin bloquear el scroll normal de pdfrx), ademÃ¡s de pinch, botones y atajos `+`/`-`/`0` existentes.
      - Atajos nuevos: `B` marcador, `N` nota de pÃ¡gina (nuevo botÃ³n/acciÃ³n y `BookAnnotation(kind: note)`), `[`/`]` anterior/siguiente anotaciÃ³n, `?`/`F1` ayuda.
    - **CBZ/CBR** (`cbrCbzReader.dart`): atajos `B` marcador, `N` nota, `Z` zona, `[`/`]` anterior/siguiente anotaciÃ³n, `?`/`F1` ayuda, `Escape` cierra panel; botÃ³n de ayuda en barra y panel; botÃ³n Â«CopiarÂ» de nota en el detalle.
    - **VerificaciÃ³n:** `flutter test` 88/88 en Windows y Linux; `flutter analyze lib` sin errores; `node --check assets/epub_reader/reader.js` OK; builds Windows/Android/Linux OK. Prueba visual interactiva de los nuevos menÃºs contextuales/atajos y del zoom `Ctrl+rueda` queda pendiente para E3-T4/E5-T9.
- [x] **E3-T2 â€” Panel de notas.**
  - Escritorio: panel lateral dentro del lector.
  - MÃ³vil: hoja inferior o pantalla dedicada.
  - Lista, filtros por tipo/color, saltar a la anotaciÃ³n y estado de sincronizaciÃ³n (local/pendiente/sincronizada/conflicto).
  - ImplementaciÃ³n:
    - `lib/widgets/annotations_panel.dart`: panel compartido `AnnotationsPanel` con cabecera, contador, filtros por tipo (`Todos`/`Marcadores`/`Notas`/`Resaltados`) y por color, ordenaciÃ³n por pÃ¡gina o fecha de creaciÃ³n, acciones de saltar/editar/eliminar y etiqueta de estado de sincronizaciÃ³n por anotaciÃ³n.
    - Adaptativo con `wideAnnotationsLayoutBreakpoint = 840` (`isWideAnnotationsLayout`): en escritorio/tablet ancha se muestra como panel lateral fijo dentro del lector; en mÃ³vil se abre como hoja inferior (`showAnnotationsBottomSheet`, `showModalBottomSheet` con 82 % de altura y cierre seguro). En `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart` y `legacyEpubReader.dart` el botÃ³n Â«AnotacionesÂ» de la barra superior alterna el panel lateral (escritorio) o abre la hoja inferior (mÃ³vil); `Escape` cierra el panel lateral; el salto desde el panel lleva al CFI/pÃ¡gina de la anotaciÃ³n.
    - `lib/utils/annotation_sync_status.dart`: `AnnotationSyncStatus` (`local`, `pending`, `synced`, `conflict`) derivado de `dirty`, `lastSyncedAt`/`serverRevision` y el nuevo campo `conflict` de `BookAnnotation`; etiquetas `Local`/`Pendiente`/`Sincronizada`/`Conflicto`. `BookAnnotation` + codegen regenerado; `BookAnnotationRepository.markSynced` limpia `conflict`.
    - `test/annotations_panel_test.dart` (9 pruebas): clasificaciÃ³n de estados de sincronizaciÃ³n, renderizado sin overflow en 360/768/1280/1920 px, escalado de texto 1.3x a 360 px, filtros por tipo/color, callbacks de saltar/editar/eliminar y umbral del layout adaptativo.
  - **VerificaciÃ³n:** `flutter test` 97/97 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows release, Linux release y Android debug OK.
- [x] **E3-T3 â€” Refactor adaptativo de pantallas heredadas.**
  - `lib/screens/EditScreen.dart`: eliminar anchos fijos basados en `MediaQuery`, sustituir el selector de fecha Cupertino en hoja inferior por un diÃ¡logo adaptativo.
  - `lib/screens/offlineBookReader.dart`: sustituir medidas fijas de mÃ³vil por layout responsive.
  - `lib/screens/AudioPicker.dart`: adaptar lista/hoja para escritorio y mÃ³vil.
  - Ajustar el ancho de lÃ­nea del lector EPUB a ~700â€“800 px (valor recomendado: 800).
  - ImplementaciÃ³n:
    - `EditScreen.dart`: layout con `LayoutBuilder` + `ConstrainedBox(maxWidth: 1100)`; portada y campos en fila a partir de 720 px y apilados en mÃ³vil; sin anchos fijos basados en `MediaQuery`; cubierta a tamaÃ±o acotado, valoraciÃ³n con `Wrap`, toolbar Markdown con `Wrap`, etiquetas en `Wrap`, y botones de guardado en `Wrap` (claves para tests).
    - Selector de fecha: se sustituye el `CupertinoDatePicker` en `showModalBottomSheet` por `showDatePicker` (diÃ¡logo adaptable con `DatePickerDialog`), con parseo seguro de la fecha inicial y actualizaciÃ³n de `entry.releaseDate` al aceptar.
    - `offlineBookReader.dart`: mÃ©tricas puras `OfflineBookLayout`/`offlineBookLayout(maxWidth)` (breakpoint 600 px, ancho mÃ¡ximo 1280 px, portadas de colecciÃ³n 132/176 px, altura proporcional, `gridMaxExtent` 170/220 px); colecciones en lista horizontal y biblioteca en `GridView.builder` con `SliverGridDelegateWithMaxCrossAxisExtent`, portada con `Expanded`/`AspectRatio`, estado vacÃ­o/carga sin alturas fijas de `MediaQuery`.
    - `AudioPicker.dart`: `showAudioPicker(context)` adaptativo (`audioPickerDialogBreakpoint = 720`): diÃ¡logo centrado con lista acotada en escritorio y hoja inferior modal (`showModalBottomSheet`) en mÃ³vil; `AudioPicker(embedded: ...)` reutilizable con cabecera/cierre, estado vacÃ­o sin `AlertDialog` dentro de lista y tolerancia a Isar no inicializado; los cuatro lectores usan `showAudioPicker`.
    - Ancho de lÃ­nea EPUB: `assets/epub_reader/reader.css` limita `#viewer` a `max-width: 800px` centrado; el lector EPUB clÃ¡sico/Linux reduce su `ConstrainedBox` de 980 a 800 px y `test/legacy_epub_formatting_test.dart` comprueba el nuevo lÃ­mite.
    - `test/legacy_screens_responsive_test.dart` (14 pruebas): `EditScreen` en ediciÃ³n/preview a 360/768/1280/1920 px, diÃ¡logo de fecha adaptativo (cancelar/aceptar), `AudioPicker` embebido a los 4 anchos, `showAudioPicker` como diÃ¡logo en escritorio y hoja inferior en mÃ³vil, mÃ©tricas de `offlineBookReader` y ancho de lÃ­nea CSS de 800 px.
  - **VerificaciÃ³n:** `flutter test` 111/111 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows release, Linux release y Android debug OK.
- [x] **E3-T4 â€” Pruebas visuales/responsive.**
  - Verificar y, si es viable, cubrir con tests/widget tests en 360, 768, 1280 y 1920 px.
  - Revisar overflow, navegaciÃ³n y paneles de notas en cada tamaÃ±o.
  - ImplementaciÃ³n:
    - `test/responsive_layout_test.dart` (13 pruebas):
      - `LoginScreen` a 360/768/1280/1920 px y a 360 px con escalado de texto 1.3x, sin overflow y con todos los campos/botones.
      - `HomeScreen` con navegaciÃ³n real por las 4 pestaÃ±as: shell mÃ³vil (hoja inferior GNav) a 360/768 px y shell de escritorio (barra lateral) a 1280/1920 px, verificando `DownloadsScreen`, `ContinueReadingScreen` y `SettingsScreen` sin excepciones.
      - Panel de notas: `showAnnotationsBottomSheet` abre, salta y cierra en 360/768 px; panel lateral de 340 px junto al lector cabe sin overflow en 1280/1920 px. (La suite de E3-T2 ya cubre el panel directo en los 4 anchos y el escalado 1.3x.)
    - AÃ±adido `HomeScreen.desktopOverride` opcional (solo para tests) para poder validar ambos shells en el host de pruebas.
    - Correcciones reales detectadas por los tests:
      - `loginScreen.dart`: textos de los botones Â«ConectarÂ»/Â«Lector offlineÂ» con `Flexible` para evitar overflow a 360 px y escalado 1.3x.
      - `homeScreen.dart`: GNav compacto por debajo de 420 px (padding, gap, icono y `textSize` 12) para evitar overflow del `Row` de la barra inferior a 360 px.
      - `downloadsScreen.dart`: acciÃ³n Â«Open library folderÂ» como `IconButton` con tooltip por debajo de 560 px en lugar de `TextButton.icon` para que quepa en la AppBar.
      - `continueReadingScreen.dart`: `_reload()` usa bloque en `setState` (devolvÃ­a un `Future` y provocaba assertion).
  - **VerificaciÃ³n:** `flutter test` 124/124 en Windows y Linux; `flutter analyze lib` sin errores; builds Windows release, Linux release y Android debug OK. La verificaciÃ³n visual interactiva manual queda cubierta por widget tests + smoke Linux; el runtime grÃ¡fico completo se valida en E5-T9.

- [ ] **E3-T5 â€” PreparaciÃ³n iOS/macOS.**
  - Crear `macos/` cuando exista un Mac con Xcode.
  - Probar plugins en iOS/macOS (lectores, almacenamiento seguro, audio, anotaciones).
  - Resolver **D-07** para macOS (extracciÃ³n RAR).
  - Evitar dependencias Windows en la lÃ³gica comÃºn; mantener `Platform.isWindows`/`isDesktopPlatform` encapsulados.

### Criterio de cierre de Etapa 3

- La app es usable en mÃ³vil, tablet y escritorio.
- Anotaciones cÃ³modas con ratÃ³n, teclado y tÃ¡ctil (incluido menÃº contextual).
- Panel de notas operativo en escritorio y mÃ³vil.
- Tests responsive/tests de widget representativos pasando.
- LÃ³gica comÃºn sin dependencias Windows obligatorias (compatible con Linux y macOS).

---

## 7. Etapa 4 â€” Plugin propio de Jellybris y sincronizaciÃ³n

**Objetivo:** anotaciones por usuario sincronizadas entre dispositivos mediante un plugin propio de Jellyfin.
**Estado:** ðŸŸ¡ Parcial (~90 %). E4-T1..E4-T11 completadas (adelantadas por instrucciÃ³n expresa del usuario); falta E4-T12 (validaciÃ³n E2E contra Jellyfin 12.4 real y dos dispositivos/usuarios). El cÃ³digo, los tests y la documentaciÃ³n del plugin viven en su repositorio propio: **https://github.com/Amaru221/Jellyfin.Plugin.Jellybris** (extraÃ­do de este repositorio el 2026-12-16; release `v0.1.0.0` publicada). Las menciones a `docs/plugin-*.md`, `plugin/` o ficheros del plugin en el histÃ³rico de esta secciÃ³n y del Registro de progreso corresponden a ese repositorio externo.

> **Fijado:** plugin propio en C#/.NET, Jellyfin **12.x mÃ­nimo** (D-05) y MVP de **subrayados, notas y marcadores** (D-04). **No** se usa `jellyfin-plugin-bookreader` como soluciÃ³n final.

### 4.1 Plugin Jellyfin en C#/.NET

- [x] **E4-T1 â€” Congelar el alcance del MVP (D-04 tomada).**
  - Incluye: subrayados, notas y marcadores; crear, editar, borrar y listar.
  - No incluye (backlog): exportar/importar, compartir, etiquetas avanzadas, estadÃ­sticas.
  - ImplementaciÃ³n: `docs/plugin-mvp.md` con objetivo, tipos de anotaciÃ³n incluidos (subrayados/notas/marcadores), operaciones (crear, editar, borrado lÃ³gico, listar y sincronizaciÃ³n incremental), reglas de seguridad (UserId desde identidad autenticada, acceso al itemId, aislamiento entre usuarios), modo degradado, fuera de alcance/backlog, relaciÃ³n con E4-T1..E4-T12 y criterios de aceptaciÃ³n del MVP.
- [x] **E4-T2 â€” Crear el proyecto de plugin para Jellyfin 12.x (D-05 tomada).**
  - Manifiesto `plugin.xml` con nombre, GUID, versiÃ³n y rango de compatibilidad con **Jellyfin 12.x** (referencia probada: 12.4.0).
  - Fijar `TargetFramework` .NET al que use el SDK de plugins de Jellyfin 12.x.
  - Registrar el plugin con `BasePlugin` e inyecciÃ³n de dependencias.
  - Estructura de carpetas del plugin y proyecto de tests.
  - ImplementaciÃ³n:
    - Estructura en `plugin/`: `global.json` (SDK .NET 10 con roll-forward), soluciÃ³n `Jellyfin.Plugin.Jellybris.sln`, proyecto `Jellyfin.Plugin.Jellybris/` y proyecto de tests `Jellyfin.Plugin.Jellybris.Tests/`.
    - `Jellyfin.Plugin.Jellybris.csproj`: `TargetFramework` **net10.0**, `Version` `0.1.0.0`, `Nullable`/`TreatWarningsAsErrors` activados, referencias `Jellyfin.Controller` 12.4.0 y `Jellyfin.Model` 12.4.0 con `ExcludeAssets="runtime"` (la salida Release no arrastra ensamblados del servidor).
    - Identidad del plugin: nombre **Jellybris**, GUID estable `e3c8cfac-dbf7-450c-a4e4-224c8911a638`, versiÃ³n `0.1.0.0`, autor Amaru221.
    - `Plugin.cs`: `Plugin : BasePlugin<PluginConfiguration>` con `Name`, `Id`, `Description` e `Instance`; `Configuration/PluginConfiguration.cs` hereda de `BasePluginConfiguration`.
    - `PluginServiceRegistrator.cs`: implementa `IPluginServiceRegistrator` y registra `Services/PluginInfoService` como singleton en el contenedor DI de Jellyfin.
    - Manifiestos: `plugin.xml` (`TargetAbi`/`MinServerVersion` `12.0.0.0`, `MaxServerVersion` `12.99.99.99`, `TestedServerVersion` `12.4.0.0`) y `meta.json` para instalaciÃ³n Jellyfin; los tests validan que ambos coinciden con la identidad y versiÃ³n del ensamblado.
    - Tests (`PluginTests`, `PluginServiceRegistratorTests`, `PluginManifestTests`): 6 pruebas que cubren constructor/identidad, configuraciÃ³n, registro DI singleton y coherencia de `plugin.xml`, `meta.json` y versiÃ³n del ensamblado.
    - DocumentaciÃ³n: `docs/plugin-development.md` (requisitos, estructura, decisiones tÃ©cnicas y comandos).
  - **VerificaciÃ³n:** `dotnet test Jellyfin.Plugin.Jellybris.sln` 6/6 en verde; `dotnet build -c Release` 0 avisos/0 errores; salida Release con `Jellyfin.Plugin.Jellybris.dll`, `plugin.xml`, `meta.json`, `.deps.json` y `.xml` de documentaciÃ³n, sin DLL del servidor.
- [x] **E4-T3 â€” Controlador REST autenticado.**
  - `[ApiController]` con `[Authorize]`.
  - Obtener el `UserId` desde la identidad autenticada por Jellyfin; **nunca** confiar en un `userId` enviado por el cliente.
  - Validar que el usuario tiene acceso al `itemId` antes de leer/escribir.
  - Endpoints:
    - `GET /Jellybris/Annotations?itemId=...` â€” lista las anotaciones del usuario.
    - `POST /Jellybris/Annotations` â€” crear/upsert.
    - `PUT /Jellybris/Annotations/{id}` â€” editar.
    - `DELETE /Jellybris/Annotations/{id}` â€” borrado lÃ³gico (*tombstone*).
    - `POST /Jellybris/Annotations/Sync` â€” lote de cambios + `since` para sincronizaciÃ³n incremental.
  - ImplementaciÃ³n:
    - `Controllers/AnnotationsController.cs`: `[ApiController]`, `[Authorize]`, ruta base `Jellybris/Annotations`; `UserId` extraÃ­do de la claim `Jellyfin-UserId` (fallback `ClaimTypes.NameIdentifier`) y nunca de query/cuerpo; acceso al `itemId` validado con `ILibraryManager.GetItemById<BaseItem>(itemId, userId)`.
    - Endpoints GET (con `includeDeleted` opcional), POST upsert, PUT `{id}`, DELETE `{id}` (tombstone) y POST `Sync` (lote atÃ³mico + `since` + filtro opcional `itemId`); errores 400/401/403/404 coherentes con el contrato.
    - `Models/AnnotationDtos.cs`: DTOs `AnnotationUpsertRequest`, `AnnotationDto`, `SyncRequest`, `SyncResponse` con JSON camelCase y `kind` en minÃºsculas (`highlight`/`note`/`bookmark`); `AnnotationDto` expone `revision`, `createdAt`, `updatedAt` y `deletedAt`.
    - `Models/AnnotationRecord.cs` y `Models/AnnotationKind.cs` (+ conversor JSON): modelo persistido y enum de tipos del MVP.
    - Aislamiento entre usuarios en todas las operaciones; `PUT` no permite cambiar `itemId`; `Sync` valida todo el lote antes de escribir y rechaza sin escrituras parciales si un cambio es invÃ¡lido o inaccesible.
    - DocumentaciÃ³n del contrato en `docs/plugin-api.md`.
  - **VerificaciÃ³n:** `AnnotationsControllerTests` (10 pruebas: atributos/rutas, filtrado por usuario y tombstones, autenticaciÃ³n/validaciÃ³n/acceso, upsert con `UserId` derivado del token y revisiÃ³n, ediciÃ³n, borrado lÃ³gico, sync incremental con tombstones, rechazo sin escrituras parciales y serializaciÃ³n JSON); `dotnet test` 26/26 en verde.
- [x] **E4-T4 â€” Almacenamiento persistente.**
  - **Recomendado:** SQLite en la carpeta de datos del plugin (concurrencia, Ã­ndices, migraciones); JSON por `{userId}_{itemId}` solo como alternativa MVP si se justifica.
  - Tabla/campos: `Id`, `UserId`, `ItemId`, `Kind`, `Format`, `CfiStart`, `CfiEnd`, `Page`, `Rects`, `SelectedText`, `Note`, `Color`, `CreatedAt`, `UpdatedAt`, `DeletedAt`, `Revision`.
  - Ãndices por `(UserId, ItemId)` y `UpdatedAt`; migraciones versionadas; copias/recuperaciÃ³n.
  - ImplementaciÃ³n:
    - `Services/IAnnotationStore.cs` y `Services/SqliteAnnotationStore.cs` con SQLite (`Microsoft.Data.Sqlite` 10.0.16 / SQLitePCLRaw 2.1.14) en `<Jellyfin DataPath>/Jellybris/annotations.db`, registrado como singleton `IAnnotationStore` en `PluginServiceRegistrator` mediante factory que resuelve `IApplicationPaths.DataPath`.
    - Tabla `Annotations` con clave primaria compuesta `(UserId, Id)` (aislamiento entre usuarios) y todos los campos del modelo; `Kind` en texto lowercase, `Rects` como JSON, fechas ISO-8601 UTC (`O`) y `Color` INTEGER de 64 bits. `CreatedAt` se conserva entre ediciones; `UpdatedAt` y `Revision` (monÃ³tona por anotaciÃ³n) los asigna el servidor.
    - Ãndices `IX_Annotations_UserId_ItemId`, `IX_Annotations_UserId_UpdatedAt` e `IX_Annotations_UpdatedAt`.
    - Migraciones versionadas con `PRAGMA user_version` (versiÃ³n actual 1), ejecuciÃ³n transaccional e idempotente; se rechaza una BD con versiÃ³n superior.
    - Operaciones: `GetByIdAsync`, `ListAsync` (filtro por usuario/item y tombstones opcionales), `UpsertAsync`, `UpsertManyAsync` (lote atÃ³mico), `SoftDeleteAsync` (idempotente), `GetChangesSinceAsync` (incluye tombstones), `CreateBackupAsync` (backup online SQLite) y `CheckIntegrityAsync` (`PRAGMA integrity_check`).
    - Concurrencia: conexiones con pooling, `busy_timeout=5000`, `foreign_keys=ON` y `journal_mode=WAL`; todas las escrituras en transacciÃ³n.
    - DocumentaciÃ³n en `docs/plugin-storage.md` (ubicaciÃ³n, esquema, Ã­ndices, migraciones, operaciones, backup/recuperaciÃ³n).
  - **VerificaciÃ³n:** `SqliteAnnotationStoreTests` (8 pruebas: esquema/Ã­ndices/idempotencia, round-trip y revisiÃ³n, aislamiento entre usuarios, filtros de lista, cambios incrementales con tombstones, soft-delete/restauraciÃ³n, lote atÃ³mico y backup/restauraciÃ³n/persistencia) + `PluginServiceRegistratorTests` actualizado; `dotnet test` 26/26; build Release 0 avisos/errores con `Microsoft.Data.Sqlite` y SQLitePCLRaw en la salida del plugin (sin ensamblados del servidor).
- [x] **E4-T5 â€” ValidaciÃ³n, seguridad y pruebas del plugin.**
  - LÃ­mites de tamaÃ±o de notas/texto seleccionado, validaciÃ³n de DTOs, control de errores y cÃ³digos HTTP coherentes.
  - Tests unitarios y de integraciÃ³n; aislamiento estricto entre usuarios.
  - ImplementaciÃ³n (en el repositorio externo del plugin `Jellyfin.Plugin.Jellybris`):
    - `Validation/AnnotationValidator.cs`: validaciÃ³n centralizada de UUID/GUID, `kind`, `format` (mÃ¡x. 32, caracteres permitidos), `page` (0..1.000.000), CFI (mÃ¡x. 512, sin controles), `selectedText`/`note` (mÃ¡x. 10.000 cada uno, sin controles salvo `\n`/`\r`/`\t`), `rects` (grupos de 4, mÃ¡x. 4000 valores finitos entre 0 y 1) y lotes `Sync` (mÃ¡x. 500 cambios, validaciÃ³n completa antes de escribir).
    - `Models/ApiErrorResponse.cs` y controlador: errores 400 de validaciÃ³n (`code: validation_error`) y 404 (`code: not_found`) con cuerpo JSON estructurado; `id`/`itemId` normalizados a GUID minÃºscula; `PUT`/`DELETE`/`PUT Sync` coherentes con el contrato.
    - `AnnotationsIntegrationTests` con store SQLite real: ciclo de vida completo con dos usuarios, reapertura de BD, aislamiento de acceso por usuario/`itemId`, `userId` inyectado por el cliente ignorado, normalizaciÃ³n de UUIDs, lÃ­mite de lote `Sync` y errores estructurados. `AnnotationValidatorTests` cubre lÃ­mites y casos invÃ¡lidos.
    - DocumentaciÃ³n actualizada en el repo del plugin: `docs/plugin-api.md` (secciÃ³n de validaciÃ³n/lÃ­mites y errores), `docs/plugin-development.md` y `README.md`.
  - **VerificaciÃ³n:** `dotnet test Jellyfin.Plugin.Jellybris.sln` **38/38** en verde; `dotnet build -c Release` 0 avisos/0 errores; commit `d5612c1` subido a `origin/main` del repo del plugin.

### 4.2 Cliente Flutter

- [x] **E4-T6 â€” `AnnotationApi`.**
  - Cliente Dio/Tentacle con cabecera `Authorization` y token de sesiÃ³n de Jellyfin.
  - DTOs y mapeo entre `BookAnnotation` local y el contrato del plugin.
  - DetecciÃ³n de plugin ausente/no disponible.
  - ImplementaciÃ³n:
    - `lib/services/annotation_api.dart`: `AnnotationApi` con Dio contra `/Jellybris/Annotations` (`listAnnotations`, `upsertAnnotation`, `updateAnnotation`, `deleteAnnotation`, `syncAnnotations`, `isPluginAvailable`), `AnnotationApiSession` desde `SharedPreferences` (`server`, `accessToken`, `client`, `device`, `deviceId`, `version`) y cabecera `Authorization: MediaBrowser Client=..., Device=..., DeviceId=..., Version=..., Token=...`; `AnnotationApi.fromPreferences`.
    - `lib/models/annotation_dto.dart`: `AnnotationDto.fromJson/fromLocal/toLocal/toRequestJson` (sin enviar `userId`), `AnnotationSyncResult`, mapeo `kind` lowercase (`highlight`/`note`/`bookmark`), fechas UTC, `rects`, `color`, `deletedAt`/tombstones y sincronizaciÃ³n de `dirty=false`/`serverRevision`/`lastSyncedAt`.
    - `AnnotationApiException` con `AnnotationApiErrorKind` (`pluginUnavailable`, `notConfigured`, `notAuthenticated`, `forbidden`, `notFound`, `validationError`, `serverError`, `networkError`, `invalidResponse`), parseo de `ApiErrorResponse` del plugin y detecciÃ³n de plugin ausente: `404` sin cuerpo `code=not_found` del plugin, `405` o `501` â†’ `pluginUnavailable`; `404` con `code=not_found` â†’ anotaciÃ³n no encontrada.
    - DocumentaciÃ³n en `docs/plugin-client.md`.
  - **VerificaciÃ³n:** `test/annotation_api_test.dart` (9 pruebas con adaptador Dio falso: mapeo, listado/cabecera, upsert/update/delete, sync con tombstones, plugin ausente vs not_found, errores 400/401/403/500/red, respuesta invÃ¡lida y sesiÃ³n desde preferencias); `flutter test test/annotation_api_test.dart` 9/9; suite completa `flutter test` 120/120; `flutter analyze lib` sin errores (solo infos/warnings heredados).
- [x] **E4-T7 â€” Repositorio local-first y cola de sincronizaciÃ³n.**
  - Leer siempre desde local; encolar altas/ediciones/borrados para subir.
  - Campos de estado: `dirty`, `lastSyncedAt`, `serverRevision`, `deletedAt`.
  - ImplementaciÃ³n:
    - `BookAnnotationRepository` ampliado: `pendingChanges`/`pendingUpserts`/`pendingTombstones` aceptan filtro opcional `itemId`; `applyRemote` inserta/actualiza la versiÃ³n del servidor conservando `isarId`, limpiando `dirty`/`conflict` y guardando `lastSyncedAt`, `serverRevision`, `updatedAt` y `deletedAt` (tambiÃ©n tombstones). `save`/`softDelete`/`restore`/`markSynced` siguen siendo la cola local offline-first.
    - `lib/services/annotation_sync_queue.dart`: `AnnotationSyncQueue` con `enqueueUpsert`, `enqueueDelete`, `pending`, `snapshot` (`total`, `upsertCount`, `tombstoneCount`), `pendingCount`, `getById`, `markSynced` y `applyServerVersion`.
    - Documentado en `docs/plugin-sync.md`.
  - **VerificaciÃ³n:** `test/annotation_sync_queue_test.dart` (4 pruebas con Isar real: altas/borrados en cola, snapshot/filtros/limit, aislamiento por usuario, `markSynced`, `applyServerVersion` con tombstones y conservaciÃ³n de `isarId`).
- [x] **E4-T8 â€” Motor de sincronizaciÃ³n.**
  - Descargar al abrir el libro y al iniciar sesiÃ³n.
  - Subir cambios al crear/editar/borrar (o en lote).
  - Reintentos con *backoff* y disparo al recuperar conectividad.
  - FusiÃ³n por `updatedAt` + `Revision`; resoluciÃ³n de conflictos y copia de conflicto si dos dispositivos editan la misma nota.
  - Borrados con *tombstones* para que no resuciten.
  - ImplementaciÃ³n:
    - `lib/services/annotation_sync_engine.dart`: `AnnotationSyncEngine.sync({userId, itemId?, push, sinceOverride?})` con flujo pull-first / push-second, cursor incremental por servidor+usuario+libro/global (`AnnotationSyncCursorStore`, `SharedPreferencesAnnotationSyncCursorStore` con clave `annotationSyncSince:...`, `InMemoryAnnotationSyncCursorStore` para tests), resumen `AnnotationSyncSummary` y conflictos `AnnotationSyncConflict`.
    - FusiÃ³n: remoto aplicado si local no existe o estÃ¡ limpio; eco con contenido igual se confirma como sincronizado; si `remote.revision <= local.serverRevision` se conserva el pendiente local; conflicto cuando remoto tiene revisiÃ³n mayor y contenido distinto: gana `updatedAt` mÃ¡s reciente (empate remoto) y el perdedor vivo se guarda como copia de conflicto con UUID nuevo, `dirty=true` y `serverRevision=0` que se sube en el mismo push. Tombstones remotos/locales se propagan sin resucitar anotaciones.
    - `lib/services/annotation_sync_service.dart`: `syncOnLogin`, `syncOnBookOpened`, `syncWithRetry` con backoff exponencial (3 intentos, 1 s Ã— 2^intento; solo `networkError`/`serverError`), `startConnectivityRecovery` (dispara solo en offline â†’ online) y `onlineConnectivityStream`/`hasOnlineConnectivity` con `connectivity_plus`.
    - Documentado en `docs/plugin-sync.md`.
  - **VerificaciÃ³n:** `test/annotation_sync_engine_test.dart` (6 pruebas con API Jellyfin falsa en memoria + Isar real: pull/cursor incremental, push upsert+tombstone, conflicto con victoria remota/local y copia, tombstone remoto, sync limitado a libro); `test/annotation_sync_service_test.dart` (6 pruebas: delegaciÃ³n login/libro, backoff, no reintento de errores no transitorios, agotamiento, transiciÃ³n offlineâ†’online y helper de conectividad). Suite completa `flutter test` **136/136**; `flutter analyze` de los archivos nuevos sin issues.
- [x] **E4-T9 â€” Modo degradado.**
  - Si el plugin no estÃ¡ instalado, la app sigue funcionando en local y muestra un aviso claro de â€œsincronizaciÃ³n no disponibleâ€, sin bloquear la lectura ni las anotaciones.
  - ImplementaciÃ³n:
    - `AnnotationSyncController` mapea `AnnotationApiErrorKind` a estados `pluginUnavailable`/`error` y mensajes claros en espaÃ±ol sin lanzar excepciones a login/lectores; los cambios locales permanecen en Isar (`dirty=true`) y el contador de pendientes se conserva.
    - `lib/widgets/annotation_sync_banner.dart`: `AnnotationSyncBanner` muestra Â«SincronizaciÃ³n no disponibleÂ» (o Â«No se pudo sincronizarÂ»), explicaciÃ³n y botÃ³n de reintento; `maybeShowAnnotationSyncSnackBar` muestra un SnackBar degradado con acciÃ³n Â«ReintentarÂ» al abrir libro si procede. Nunca bloquea la lectura ni las anotaciones locales.
  - **VerificaciÃ³n:** pruebas de controlador (`missing plugin switches to degraded mode without throwing`) y de panel/snackbar (`shows degraded-mode notice and retry while keeping notes`, `degraded snackbar offers retry action`); suite completa `flutter test` 145/145.

### 4.3 IntegraciÃ³n y publicaciÃ³n

- [x] **E4-T10 â€” Conectar la UI de notas con el repositorio y los estados de sincronizaciÃ³n.**
  - Indicadores de estado, reintento manual y mensajes de error claros.
  - ImplementaciÃ³n:
    - `lib/services/annotation_sync_controller.dart`: `AnnotationSyncUiState` (`phase`, `pendingCount`, `lastSyncedAt`, `errorMessage`), hooks `onLogin`, `onBookOpened`, `retry`, `onLocalChange` (debounce de subida) y recuperaciÃ³n de conectividad con actualizaciÃ³n de estado; fÃ¡brica por defecto con `SharedPreferences` + `Isar` + `AnnotationSyncQueue`/`Engine`/`Service`.
    - `lib/screens/loginScreen.dart`: dispara `AnnotationSyncController.instance.onLogin()` tras login correcto.
    - Lectores EPUB moderno, PDF, CBZ/CBR y EPUB clÃ¡sico/Linux: escuchan `syncGeneration` y recargan anotaciones locales desde el repositorio; disparan `onBookOpened` al cargar y `onLocalChange` tras crear/editar/borrar; muestran snackbar degradado si falla.
    - `AnnotationsPanel` (y hoja inferior mÃ³vil) integra `AnnotationSyncBanner` con estado global, contador de pendientes, errores, Ãºltima sincronizaciÃ³n y botÃ³n `annotationSyncRetryButton` de reintento manual, manteniendo los estados por anotaciÃ³n (`Local`/`Pendiente`/`Sincronizada`/`Conflicto`) y las acciones de salto/ediciÃ³n/borrado.
    - DocumentaciÃ³n en `docs/plugin-sync-ui.md`.
  - **VerificaciÃ³n:** `test/annotation_sync_controller_test.dart` (6 pruebas: login global, apertura de libro con pendientes, modo degradado, reintento manual, `onLocalChange` con debounce y recuperaciÃ³n de conectividad); `test/annotations_panel_test.dart` ampliado (responsive existente + 3 pruebas de banner/error/snackbar); suite completa `flutter test` **145/145**; `flutter analyze` de los archivos afectados sin errores (solo infos/warnings heredados).
- [x] **E4-T11 â€” Empaquetar y documentar el plugin.**
  - Generar DLL/ZIP instalable, documentar instalaciÃ³n en Jellyfin y publicar manifiesto de repositorio si se decide.
  - ImplementaciÃ³n (en el repositorio externo `Jellyfin.Plugin.Jellybris`):
    - `scripts/package_plugin.ps1`: ejecuta tests/build Release, monta el ZIP raÃ­z con DLL, `.deps.json`, `.xml`, `plugin.xml`, `meta.json`, `Microsoft.Data.Sqlite`/SQLitePCLRaw, `runtimes/` y `LICENSE` (sin `.pdb` ni ensamblados del servidor), genera `.sha256` y actualiza `manifest.json` con URL del release, MD5 y timestamp.
    - `manifest.json` publicado en la raÃ­z del repo del plugin para aÃ±adirlo como repositorio en Jellyfin (`https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json`).
    - `docs/plugin-installation.md`: contenido del paquete, comandos de empaquetado, instalaciÃ³n desde catÃ¡logo/repositorio y manual por ZIP (Windows/Linux/Docker), verificaciÃ³n, actualizaciÃ³n/desinstalaciÃ³n y publicaciÃ³n de releases; README y `docs/plugin-development.md` actualizados.
    - Release de GitHub `v0.1.0.0` publicada con `Jellyfin.Plugin.Jellybris-0.1.0.0.zip` y su `.sha256`.
  - **VerificaciÃ³n:** `scripts/package_plugin.ps1` ejecutado con 38/38 tests y build Release 0 avisos/errores; ZIP de ~17 MB con contenido correcto y checksums SHA-256/MD5; `gh release create v0.1.0.0` con assets subidos; commit `6307823` en `origin/main` del repo del plugin.
- [ ] **E4-T12 â€” ValidaciÃ³n extremo a extremo.**
  - Probar contra Jellyfin 12.4 real y contenedor Docker (con Jellyfin 12.x).
  - Verificar dos dispositivos con el mismo usuario y el aislamiento entre usuarios distintos.
  - Verificar cambios offline que se sincronizan al reconectar.

### Criterio de cierre de Etapa 4

- Una anotaciÃ³n creada en Windows aparece en Android y Linux (y macOS/iOS cuando estÃ©n) con el mismo usuario.
- Los cambios offline se sincronizan al reconectar.
- Un usuario no puede ver ni modificar anotaciones de otro.
- La app funciona en modo local si el plugin no estÃ¡ instalado.
- Plugin empaquetado, documentado y probado contra Jellyfin 12.x (referencia 12.4.0).

---

## 8. Etapa 5 â€” Linux: desarrollo y compilaciÃ³n

**Objetivo:** Jellybris funcional y empaquetado en Linux, reutilizando la lÃ³gica Dart comÃºn y los motores elegidos (Epub.js/WebView, pdfrx, Isar, plugin propio).
**Estado:** ðŸŸ¡ Parcial (~95 %). E5-T1..E5-T8 completadas; pendiente validaciÃ³n extremo a extremo (E5-T9).

**Prerrequisitos:** Etapa 1 cerrada (base y CI). Puede avanzar en paralelo a las Etapas 2â€“4 en la parte de plataforma, pero para cerrar necesita los lectores, anotaciones y sincronizaciÃ³n funcionando en Linux.

### Tareas

- [x] **E5-T1 â€” Verificar entorno Linux y estrategia de compilaciÃ³n.**
  - Estrategia elegida: **Docker Ubuntu 24.04 + Flutter 3.50.3** (`docker/linux-dev.Dockerfile`, imagen `jellybris-linux-dev:3.50.3`); Docker Desktop 29.7.2 operativo. El runner `ubuntu-latest` se aÃ±adirÃ¡ en E5-T8.
  - Imagen con Flutter 3.50.3 Linux y dependencias: `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`, `libsecret-1-dev`, `libwebkit2gtk-4.1-dev`, `libgstreamer1.0-dev`, `libgstreamer-plugins-base1.0-dev`, `libasound2-dev`, `libjsoncpp-dev`, `g++`, `file`, `git`, `curl`, `unzip`, `xz-utils`, `zip`.
  - `flutter config --enable-linux-desktop` aplicado en la imagen.
  - `docker run --rm jellybris-linux-dev:3.50.3 flutter doctor -v`: Flutter âœ“, Linux toolchain âœ“ (clang 18.1.3, cmake 3.28.3, ninja 1.11.1, pkg-config 1.8.1), Connected device (Linux) âœ“, Network âœ“. Android/Chrome no estÃ¡n en el contenedor por diseÃ±o (es una imagen solo-Linux).
  - La compilaciÃ³n del proyecto en Linux (`flutter build linux --release`) queda para E5-T2+.
- [x] **E5-T2 â€” Revisar y ajustar la carpeta `linux/` y primer build.**
  - `linux/CMakeLists.txt`: `project(jellybris)`, `BINARY_NAME "jellybris"`, `APPLICATION_ID "com.amaru221.jellybris"`.
  - `linux/my_application.cc`: tÃ­tulos Â«JellybrisÂ», tamaÃ±o inicial 1320Ã—860, mÃ­nimo 960Ã—640 e icono cargado desde `data/flutter_assets/assets/images/logo_512.png`.
  - `lib/main.dart`: en Linux centra la ventana con `windowManager.center()` (implementaciÃ³n nativa de `window_manager`), sin usar la FFI de `user32.dll` (exclusiva de Windows).
  - AÃ±adidos `linux/packaging/com.amaru221.jellybris.desktop` y `linux/packaging/jellybris.png` para el empaquetado de E5-T7.
  - Imagen Docker actualizada con `libcurl4-openssl-dev` (necesaria para `sentry-native`) y `openjdk-21-jdk-headless` + `JAVA_HOME` (necesaria para el plugin FFI `jni`).
  - **Primer build Linux correcto dentro del contenedor:** `âœ“ Built build/linux/x64/release/bundle/jellybris` (Ubuntu 24.04, Flutter 3.50.3). La pantalla completa `F11` sigue gestionÃ¡ndose vÃ­a `window_manager` en `homeScreen.dart`/lectores.
  - Nota para E5-T3: el plugin `sentry_flutter` exige `libcurl` en Linux y `jni` exige un JDK; ya estÃ¡n en la imagen. Queda validar en ejecuciÃ³n cada plugin (WebView, keyring, audio, etc.).
- [x] **E5-T3 â€” Matriz de plugins en Linux.**
  - Matriz completa documentada en `docs/linux-plugin-matrix.md` (soporte, dependencias del sistema, verificaciÃ³n y notas de cada plugin).
  - Verificados en compilaciÃ³n Linux: `audioplayers_linux`, `connectivity_plus`, `file_selector_linux`, `flutter_secure_storage_linux`, Isar (`libisar.so` + test), `pdfx`, `path_provider_linux`, `shared_preferences_linux`, `url_launcher_linux`, `window_manager`, `sentry_flutter`, `device_info_plus`, `image_picker` y `jni` (JDK 21 aÃ±adido a la imagen).
  - `pdfrx` 3.7.0 declara soporte Linux (se integrarÃ¡ en E2-T3).
  - **D-07 tomada (Linux):** se empaqueta 7-Zip 26.06 x64 como `linux/tools/7zz` (+ licencia), instalado en `data/tools/7zz`; `ArchiveExtractor` lo usa antes que el `PATH`. Motivo: el `7zip` 23.01 de Ubuntu 24.04 no extrae RAR5 de WinRAR 7.x. La parte macOS se decidirÃ¡ en E3-T5.
  - **D-10 tomada:** `flutter_inappwebview` 6.1.5 no soporta Linux y `flutter_inappwebview_linux` (WPE WebKit, beta) no es viable en Ubuntu 24.04; se mantiene `jellybook_epub_view` como lector EPUB temporal en Linux y `webview_cef` queda como candidato futuro para paridad Epub.js.
  - **D-06 aplicada:** `unrar_file` y `flutter_background_service` siguen encapsulados y fuera de la build Linux.
  - **VerificaciÃ³n Linux:** `flutter test` 13/13 en el contenedor (incluye Isar con `libisar.so`, extracciÃ³n RAR con `7zz` y renderizado EPUB) y `flutter build linux --release` OK; runtime de audio/keyring/ventana se validarÃ¡ en E5-T9.
- [x] **E5-T4 â€” Servicios de plataforma Linux.**
  - Rutas XDG: datos/ajustes en `~/.local/share`/`~/.config` (segÃºn `path_provider_linux`) y biblioteca por defecto en `Documents/Jellybris` o ruta XDG equivalente; documentar rutas.
  - ExtracciÃ³n RAR/CBR segÃºn D-07 (7-Zip/`unrar` del sistema, empaquetado o alternativa); documentar dependencias del paquete.
  - AlmacÃ©n de credenciales vÃ­a keyring/libsecret; diÃ¡logo de carpetas nativo; salida de audio.
  - ImplementaciÃ³n:
    - `lib/utils/xdg_paths.dart`: helpers puros para `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, `XDG_DOCUMENTS_DIR` y `~/.config/user-dirs.dirs` (expansiÃ³n de `$HOME`, comillas, rechazo de rutas relativas), con 7 pruebas en `test/xdg_paths_test.dart`.
    - `lib/utils/app_paths.dart`: en Linux, `getAppDataDirectory()` usa `path_provider_linux` (`$XDG_DATA_HOME/<application-id>`) con *fallback* XDG explÃ­cito a `~/.local/share/com.amaru221.jellybris`; `getDefaultLibraryDirectory()` usa el directorio XDG de Documentos con *fallback* a `user-dirs.dirs`, `XDG_DOCUMENTS_DIR` o `~/Documents` y aÃ±ade `Jellybris`.
    - `docs/linux-platform.md`: documentaciÃ³n completa de rutas XDG, 7-Zip `7zz` empaquetado (D-07), keyring/libsecret (`flutter_secure_storage_linux` con *fallback* si no hay Secret Service), diÃ¡logo nativo GTK (`file_selector_linux`), audio GStreamer (`audioplayers_linux`) y paquetes del sistema recomendados (Ubuntu 24.04).
    - `docs/linux-plugin-matrix.md` actualizado (pdfx retirado, pdfrx integrado, jellybook_epub_view vendorizado).
  - **VerificaciÃ³n:** `flutter test` 82/82 en Windows y Linux (incluye 7 pruebas XDG); `flutter analyze lib` sin errores; `flutter build linux --release` OK en Docker `jellybris-linux-dev:3.50.3`; `flutter build windows --release` y `flutter build apk --debug` OK. Runtime grÃ¡fico real (diÃ¡logo GTK, keyring, audio) pendiente de E5-T9.
- [x] **E5-T5 â€” Lectores y anotaciones en Linux.**
  - EPUB: en la primera versiÃ³n Linux se mantiene `jellybook_epub_view` (D-10); las anotaciones se integrarÃ¡n en ese lector o se pospondrÃ¡ la paridad Epub.js hasta evaluar `webview_cef`.
  - PDF: `pdfrx` con zoom, selecciÃ³n, resaltados, notas y bÃºsqueda.
  - CBZ/CBR y audiolibros con las mismas funciones que en Windows.
  - `BookAnnotation` en Isar y sincronizaciÃ³n con el plugin de la Etapa 4.
  - ImplementaciÃ³n:
    - **EPUB clÃ¡sico/Linux** (`legacyEpubReader.dart`): integraciÃ³n con `BookAnnotationRepository`; botÃ³n de **marcador** por CFI actual, **nota** por CFI/capÃ­tulo, **barra flotante de selecciÃ³n** (`SelectionArea` sobre `EpubView`, texto sin WORD JOINER) con 4 colores, Â«NotaÂ» y cancelar, y **panel lateral de anotaciones** con salto al CFI, editar y eliminar; las anotaciones se guardan con `format='epub'`, `cfiStart`, `selectedText`, `note`, `color`. En `third_party/jellybook_epub_view` se mantienen las correcciones de rayas, imÃ¡genes y tÃ­tulos.
    - **PDF** (`pdfReader.dart`): el mismo lector `pdfrx` con zoom, paneo, bÃºsqueda, selecciÃ³n, barra flotante, resaltados/notas, marcadores y panel de anotaciones â€” multiplataforma, tambiÃ©n en Linux.
    - **CBZ/CBR** (`cbrCbzReader.dart`): visor propio con marcadores, notas, zonas, ediciÃ³n y panel â€” multiplataforma, tambiÃ©n en Linux.
    - **Audiolibros/audio**: `audioplayers_linux` + GStreamer documentado en `docs/linux-platform.md` (runtime real en E5-T9).
    - **Persistencia/sync**: `BookAnnotation` en Isar vÃ­a `BookAnnotationRepository`, offline-first y preparado para la cola de sync; la sincronizaciÃ³n efectiva con el plugin llegarÃ¡ con la Etapa 4 (E4-T7/E4-T8).
    - **LimitaciÃ³n conocida:** los subrayados del EPUB clÃ¡sico/Linux se guardan y gestionan en el panel lateral, pero no se pintan inline sobre el texto en `flutter_html`; la paridad visual completa de Epub.js en Linux queda supeditada a evaluar `webview_cef` (D-10).
  - **VerificaciÃ³n:** `flutter test` 87/87 en Windows y Linux; `flutter analyze lib` sin errores; `flutter build linux --release` OK en Docker; `flutter build windows --release` y `flutter build apk --debug` OK. Prueba de runtime grÃ¡fico Linux pendiente de E5-T9.
- [x] **E5-T6 â€” UI/UX Linux.**
  - Barra lateral, atajos de teclado, menÃºs contextuales, panel de notas y diÃ¡logos adaptados.
  - Pruebas de los mismos breakpoints (360, 768, 1280, 1920) y revisiÃ³n de fuentes/escalado.
  - ImplementaciÃ³n:
    - Panel de notas compartido (`AnnotationsPanel`) integrado tambiÃ©n en el lector EPUB clÃ¡sico de Linux (`legacyEpubReader.dart`): panel lateral en escritorio y hoja inferior en ventanas estrechas, filtros por tipo/color, estados de sincronizaciÃ³n, salto por CFI, editar y eliminar.
    - Atajos de teclado en el lector EPUB clÃ¡sico/Linux: `F11` pantalla completa, `B` marcador, `N` nota, `[`/`]` anotaciÃ³n anterior/siguiente, `Escape` cierra panel/selecciÃ³n y `?`/`F1` abre la ayuda visual compartida (`showKeyboardShortcutsDialog`).
    - MenÃº contextual Â«MÃ¡s opcionesÂ» en la barra de selecciÃ³n del lector EPUB clÃ¡sico (copiar texto, aÃ±adir nota, cancelar selecciÃ³n) ademÃ¡s de los 4 colores y Â«NotaÂ»; los lectores PDF/CBZ/CBR/EPUB moderno ya compartÃ­an los menÃºs de E3-T1 y siguen usando el panel adaptativo.
    - La barra lateral de escritorio / navegaciÃ³n inferior de `homeScreen.dart` y los diÃ¡logos de anotaciÃ³n/atajos ya eran adaptativos y se mantienen; tipografÃ­a y escalado revisados en la suite responsive (incluye 360 px con `TextScaler` 1.3).
    - `test/annotations_panel_test.dart`: pruebas a 360, 768, 1280 y 1920 px sin overflow y revisiÃ³n de escalado de texto.
  - **VerificaciÃ³n:** `flutter test` 97/97 en Linux (Docker) y Windows; `flutter analyze lib` sin errores; `flutter build linux --release` OK en Docker `jellybris-linux-dev:3.50.3`; builds Windows release y Android debug OK. Runtime grÃ¡fico Linux pendiente de E5-T9.
- [x] **E5-T7 â€” CompilaciÃ³n Release y empaquetado Linux.**
  - `flutter build linux --release` en entorno limpio.
  - Resolver **D-09** (formato de distribuciÃ³n).
  - Generar paquete(s): `tar.gz` portable y/o `.deb`/AppImage, con `.desktop`, iconos, dependencias declaradas y scripts de instalaciÃ³n/desinstalaciÃ³n.
  - Publicar checksum SHA-256 del artefacto Linux.
  - ImplementaciÃ³n:
    - **D-09 tomada (opciÃ³n D):** distribuciÃ³n Linux en dos formatos complementarios: `tar.gz` portable + `.deb` (Ubuntu/Debian, referencia Ubuntu 24.04). Motivo: el `tar.gz` mantiene el actualizador in-app y funciona en cualquier distro x64; el `.deb` aporta integraciÃ³n de escritorio, iconos, documentaciÃ³n y dependencias declaradas. AppImage queda como formato futuro opcional.
    - `scripts/package_linux.sh`: compila (o reutiliza con `--skip-build`) el bundle release y genera en `dist/` (ignorado por Git):
      - `Jellybris-Linux-x64.tar.gz`: carpeta `Jellybris-Linux-x64/` con `jellybris`, `lib/`, `data/` (incluido `data/tools/7zz` ejecutable), `jellybris.desktop`, `jellybris.png`, `README.md`, `LICENSE`, `LICENSE.md`, `THIRD_PARTY_NOTICES.md`, `linux-platform.md`, `linux-packaging.md`, `VERSION`, `install.sh` y `uninstall.sh`.
      - `jellybris_<versiÃ³n>_amd64.deb` (versiÃ³n leÃ­da de `pubspec.yaml`, actualmente `jellybris_2.2.0+3_amd64.deb`): app en `/opt/jellybris`, enlace `/usr/bin/jellybris`, `.desktop` en `/usr/share/applications`, iconos 192/512 en `/usr/share/icons/hicolor/.../apps/jellybris.png`, docs en `/usr/share/doc/jellybris`, `DEBIAN/control` con `Depends` (`libc6`, `libgcc-s1`, `libstdc++6`, `libgtk-3-0`/`libgtk-3-0t64`, `libsecret-1-0`, `liblzma5`, `libjsoncpp25`/`libjsoncpp24`, `libcurl4t64`/`libcurl4`) y `Recommends` (GStreamer + ALSA), y `postinst`/`postrm` para permisos y cachÃ©s de escritorio/iconos. Construido con `dpkg-deb --root-owner-group`.
      - Checksums SHA-256 `<asset>.sha256` para ambos artefactos.
    - `scripts/Install-Jellybris.sh` (copiado como `install.sh`): instalaciÃ³n por usuario en `~/.local/opt/jellybris` (override `JELLYBRIS_PREFIX`), enlace en `~/.local/bin/jellybris` (override `JELLYBRIS_BIN_DIR`), `.desktop` con `Exec` absoluto en `${XDG_DATA_HOME:-~/.local/share}/applications`, iconos en `hicolor` y actualizaciÃ³n de cachÃ©s si estÃ¡n disponibles; sin permisos de administrador.
    - `scripts/Uninstall-Jellybris.sh` (copiado como `uninstall.sh`): elimina lanzador, `.desktop`, iconos y carpeta instalada conservando biblioteca/datos; `--purge` borra tambiÃ©n la BD/cachÃ© local.
    - `docs/linux-packaging.md`: documentaciÃ³n de D-09, contenido de ambos paquetes, compilaciÃ³n limpia en Docker, instalaciÃ³n/desinstalaciÃ³n portable y `.deb`, dependencias y verificaciÃ³n de checksums; `docs/linux-platform.md` actualizado con la referencia.
  - **VerificaciÃ³n:** build Linux release limpio en Docker (`jellybris-linux-dev:3.50.3`, copia limpia del repo, `flutter pub get` + `flutter test` 111/111 + `flutter build linux --release` + `bash scripts/package_linux.sh --skip-build`) OK; artefactos generados en `dist/`: `Jellybris-Linux-x64.tar.gz` (~20 MB) y `jellybris_2.2.0+3_amd64.deb` (~16 MB) con sus `.sha256`; `sha256sum -c` OK; `dpkg-deb -I/-c` y permisos correctos; instalaciÃ³n del `.deb` en contenedor limpio (`dpkg -i`, `/opt/jellybris/jellybris`, `7zz` ejecutable, enlace `/usr/bin/jellybris`, `.desktop` e iconos) OK; `install.sh` y `uninstall.sh` probados con `HOME` temporal (incluido `Exec` absoluto) OK. Builds Windows release y Android debug OK.
- [x] **E5-T8 â€” CI Linux.**
  - Job `ubuntu-latest` en CI con dependencias anteriores: `flutter test`, `flutter analyze lib` y `flutter build linux --release`.
  - Publicar el artefacto o al menos verificar que compila en cada push/PR.
  - Si es viable, smoke test con `xvfb-run`.
  - ImplementaciÃ³n:
    - `.github/workflows/ci.yml` aÃ±ade el job `linux` en `ubuntu-latest` con Flutter 3.50.3 y dependencias de compilaciÃ³n/runtime Linux (`clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`, `libsecret-1-dev`, `libwebkit2gtk-4.1-dev`, GStreamer dev, `libasound2-dev`, `libjsoncpp-dev`, `libcurl4-openssl-dev`, `xvfb`).
    - Pasos: `chmod +x linux/tools/7zz scripts/*.sh`, `flutter pub get`, `flutter analyze lib --no-fatal-infos --no-fatal-warnings`, `flutter test`, `flutter build linux --release`, `bash scripts/package_linux.sh --skip-build` (genera `Jellybris-Linux-x64.tar.gz` y `jellybris_2.2.0+3_amd64.deb` + `.sha256`), smoke test `xvfb-run -a timeout 10s ./build/linux/x64/release/bundle/jellybris` (Ã©xito si permanece vivo hasta el timeout: cÃ³digo 124) y subida del artifact `Jellybris-Linux-x64` con `actions/upload-artifact@v4` (`if-no-files-found: error`).
  - **VerificaciÃ³n local:** simulaciÃ³n completa del job Linux en Docker `jellybris-linux-dev:3.50.3` con `xvfb`: `flutter analyze` OK, `flutter test` 124/124, `flutter build linux --release` OK, empaquetado `.tar.gz`+`.deb` con checksums OK, smoke Xvfb con cÃ³digo 124 (proceso vivo 10 s) OK. Avisos de entorno headless (EGL/DRI3 sin GPU, D-Bus ausente, `cnativeapi`/keyring) no impiden el arranque.
- [ ] **E5-T9 â€” ValidaciÃ³n extremo a extremo en Linux.**
  - Login contra Jellyfin 12.x real, biblioteca, descarga, EPUB/PDF/CBZ/CBR/audio, anotaciones y sincronizaciÃ³n con el plugin.
  - Verificar que no hay regresiones en Windows/Android.
  - Actualizar README con instalaciÃ³n Linux y estado de soporte.

### Criterio de cierre de Etapa 5

- `flutter build linux --release` funciona en Ubuntu LTS limpio (WSL/CI) y el paquete arranca.
- Paquete Linux instalable/portable generado y documentado (segÃºn D-09), con icono y `.desktop`.
- Lectura, descarga, anotaciones y sincronizaciÃ³n funcionan en Linux.
- CI de Linux en verde y sin regresiones en Windows/Android.
- Dependencias, licencias y documentaciÃ³n actualizadas.

---

## 9. Backlog futuro (fuera del alcance de estas etapas)

- Exportar/importar anotaciones y compartirlas entre usuarios (diferido por D-04).
- Etiquetas avanzadas, carpetas de notas y estadÃ­sticas de lectura.
- SincronizaciÃ³n en tiempo real (WebSocket) mÃ¡s allÃ¡ de la sincronizaciÃ³n al abrir/guardar.
- PublicaciÃ³n oficial en stores (MSIX firmado, App Store, Play Store) y repositorios Linux (Flatpak, Snap, AUR).
- Firma de cÃ³digo Windows y CI/CD de releases automÃ¡ticas.
- Soporte nativo macOS/iOS una vez exista entorno Xcode.
- Integrar `webview_cef` + Epub.js en Linux para paridad total con Windows (D-10, candidato futuro).

---

## 10. Registro de progreso

AÃ±adir una fila por tarea completada. Formato sugerido:

| Fecha | Agente | Etapa | Tarea | Commit | Evidencia / notas |
| --- | --- | --- | --- | --- | --- |
| 2026-12-15 | Amaru221 + asistente | 1 | LÃ­nea base Windows/Jellybris v2.0.0 | `1642405` | Release v2.0.0 publicada; `flutter test` 11/11; build Windows OK |
| 2026-12-15 | Usuario + asistente | â€” | Decisiones D-01 a D-05 tomadas; aÃ±adida Etapa 5 Linux a la hoja de ruta | `e438f05` | `workflow_state.md` actualizado |
| 2026-12-15 | Asistente | 1 | E1-T5 â€” Toolchain Android completo y APK debug | â€” | `flutter doctor` sin avisos; `app-debug.apk` generado; AGP 9.1.1; `kotlin.incremental=false` |
| 2026-12-15 | Asistente | 5 | E5-T1 â€” Entorno Linux en Docker verificado | `da8421d` | `docker/linux-dev.Dockerfile`; imagen `jellybris-linux-dev:3.50.3`; `flutter doctor -v` Linux OK |
| 2026-12-15 | Asistente | 1 | E1-T6 â€” AuditorÃ­a de dependencias, D-06, servicios comunes y retirada de migraciÃ³n Android | â€” | 10 dependencias eliminadas; 3 servicios nuevos; `flutter analyze` OK; 11/11 tests; builds Windows y Android OK |
| 2026-12-15 | Asistente | 5 | E5-T2 â€” Ajustes de `linux/` y primer build Linux en Docker | `e585d2c` | `flutter build linux --release` OK; `.desktop` e icono aÃ±adidos; Docker con libcurl + JDK 21 |
| 2026-12-15 | Asistente | 1 | E1-T7 â€” CI GitHub Actions (Windows + Android) y smoke test de login | `5f58efa` / `c3781a6` | `.github/workflows/ci.yml`; `test/login_screen_smoke_test.dart`; 12/12 tests locales; CI en verde (run 49591887735) |
| 2026-12-15 | Asistente | 1 | E1-T8 â€” ADR 0001 de base tÃ©cnica | `5f58efa` | `docs/adr/0001-base-tecnica.md`; Etapa 1 cerrada |
| 2026-12-15 | Asistente | 2 | E2-T1 â€” ColecciÃ³n Isar `BookAnnotation` + codegen + test | `7af49ea` | `book_annotation.dart/.g.dart`; `BookAnnotationSchema` en `main.dart`; test passes en Windows y Linux |
| 2026-12-15 | Asistente | 2 | E2-T2 â€” Lector EPUB Epub.js + `flutter_inappwebview` + puente de anotaciones | `df43c9c` | `epubReader.dart`, `legacyEpubReader.dart`, `assets/epub_reader/*`; builds Windows/Android/Linux OK; probe Chromium headless OK; CI `49618833178` verde (Windows + Android) |
| 2026-12-15 | Asistente | 5 | E5-T3 â€” Matriz de plugins Linux, 7-Zip `7zz` empaquetado, D-07/D-10 | â€” | `docs/linux-plugin-matrix.md`; tests Linux 13/13; build Linux OK; `7zz` + licencia |
| 2026-12-15 | Asistente | â€” | Extra â€” Actualizador in-app desde GitHub Releases (aviso al inicio + Ajustes) para Windows/Linux/Android/macOS/iOS | `a3a163d` | `update_service.dart`, `update_installer.dart`, `updateProvider.dart`, `updateDialog.dart`, secciÃ³n Updates en Ajustes, `MainActivity.kt` (instalador APK), `docs/updates.md`; 37/37 tests; builds Windows/Android/Linux OK; CI `49631143418` verde (Windows + Android) |
| 2026-12-15 | Asistente | 2 | CorrecciÃ³n tipogrÃ¡fica de las rayas de diÃ¡logo `â€”` (U+2014) en EPUB: WORD JOINER para impedir el corte de lÃ­nea tras la raya (UAX #14) en el lector Epub.js y en el lector clÃ¡sico/Linux | `9848300` | `lib/utils/epub_text_fix.dart`, `assets/epub_reader/reader.js`, `third_party/jellybook_epub_view` (copia vendorizada parcheada), `test/epub_text_fix_test.dart`; 44/44 tests; probado con capÃ­tulo 4 de *La bailarina cuÃ¡ntica* en Chromium/Epub.js a 360â€“1320 px; builds Windows/Android/Linux OK; CI `49646054588` verde |
| 2026-12-15 | Asistente | 2 | RevisiÃ³n de formato EPUB (tÃ­tulos, imÃ¡genes, indentaciÃ³n/espaciado): imÃ¡genes centradas y ajustadas al ancho, tÃ­tulos centrados en el lector clÃ¡sico, imÃ¡genes de capÃ­tulos renderizadas offline en el lector clÃ¡sico | `9087f56` | `assets/epub_reader/reader.js` (CSS base de imÃ¡genes + centrado de imÃ¡genes sueltas/flotantes), `third_party/jellybook_epub_view` (data URIs, tÃ­tulos e imÃ¡genes centrados, margen entre pÃ¡rrafos, portada con `CoverImage`), `test/legacy_epub_formatting_test.dart`; probado con 9 EPUB (La bailarina cuÃ¡ntica, 4 de ejemplo del submÃ³dulo, Alicia ES, Frankenstein, Los miserables ES, Quijote) en Chromium/Epub.js; 45/45 tests; builds Windows/Android/Linux OK; CI `49654380640` verde |
| 2026-12-15 | Asistente | â€” | Release `v2.1.0` (`2.1.0+2`): APK Android release firmado, ZIP Windows x64 y bundle Linux x64 `.tar.gz`, con checksums SHA-256 | `d33db5f` | Publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.1.0 con `Jellybris-Android.apk` (42.4 MB), `Jellybris-Windows-x64.zip` (23.1 MB) y `Jellybris-Linux-x64.tar.gz` (17.9 MB) + `.sha256`; clave release en `D:\Personal-D\garcis\Proyects\Jellybris-signing`; `flutter test` 45/45; analyze sin errores; CI `49660897719` verde (Windows + Android) |
| 2026-12-16 | Asistente | 2 | E2-T3 â€” Lector PDF con `pdfrx`: zoom, paneo, salto de pÃ¡gina, bÃºsqueda, selecciÃ³n, resaltados y notas; `pdfx` como fallback | `61d26a4` | `pdfReader.dart`, `legacyPdfReader.dart`, `pdf_annotation_utils.dart`, `test/pdf_annotation_utils_test.dart`, `third_party/epubx` (vendored para `archive 4`/`image 4`); 51/51 tests; builds Windows/Android/Linux OK; prueba visual Windows con mock Jellyfin (zoom, bÃºsqueda, salto, selecciÃ³n, nota y overlay); CI `49672554816` verde (Windows + Android) |
| 2026-12-16 | Asistente | 2 | E2-T4 â€” Anotaciones en CBZ/CBR: marcador, nota y zona/rectÃ¡ngulo por pÃ¡gina en el visor propio, panel lateral y persistencia Isar | `01b6395` | `cbrCbzReader.dart`, `annotation_rect_utils.dart`, `test/annotation_rect_utils_test.dart`; 58/58 tests; builds Windows/Android/Linux OK; prueba visual Windows con `Quantum_Adventures.cbz` (marcador, nota, zona, panel, detalle y persistencia tras reiniciar); CI `49679042154` verde (Windows + Android) |
| 2026-12-16 | Asistente | 2 | E2-T5 â€” Repositorio offline-first `BookAnnotationRepository` sobre Isar, Ã­ndice `updatedAt`, lectores refactorizados y tests de CRUD/filtros/tombstones | `18e4e7c` | `lib/services/book_annotation_repository.dart`, `book_annotation.dart/.g.dart`, `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `test/book_annotation_repository_test.dart`; 71/71 tests; builds Windows/Android/Linux OK |
| 2026-12-16 | Asistente | 2 | E2-T6 â€” UI mÃ­nima de anotaciÃ³n local: barra flotante de selecciÃ³n (EPUB/PDF), editor compartido con color/nota, editar/eliminar en EPUB/PDF/CBZ/CBR, marcador de pÃ¡gina y panel de anotaciones en PDF | `40de597` | `annotation_editor_dialog.dart`, `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `test/annotation_editor_dialog_test.dart`; 75/75 tests; builds Windows/Android/Linux OK; prueba visual Windows del PDF (marcador, barra flotante, subrayado y panel); CI no esperada a peticiÃ³n del usuario |
| 2026-12-16 | Asistente | â€” | Release `v2.2.0` (`2.2.0+3`): Windows ZIP + EXE suelto, Android APK release firmado y Linux `.tar.gz`, con checksums SHA-256 | `40de597` | `dist/Jellybris-Windows-x64.zip` (25,1 MB), `dist/Jellybris-Windows-x64.exe` (179 KB), `dist/Jellybris-Android.apk` (54,4 MB), `dist/Jellybris-Linux-x64.tar.gz` (19,5 MB) y sus `.sha256`; publicada en https://github.com/Amaru221/Jellybris/releases/tag/v2.2.0 |
| 2026-12-16 | Asistente | 2 | E2-T7 â€” Retirada de motores antiguos: `pdfx`/`legacyPdfReader` y submÃ³dulo `jellybook_epub_view` eliminados; `jellybook_epub_view` vendorizado justificado por D-10; avisos y ADR actualizados | `e395f2b` | `pdfReader.dart`, `pubspec.yaml/.lock`, `.gitmodules`, `THIRD_PARTY_NOTICES.md`, `README.md`, `docs/adr/0001-base-tecnica.md`; 82/82 tests; builds Windows/Android/Linux OK |
| 2026-12-16 | Asistente | 5 | E5-T4 â€” Servicios de plataforma Linux: rutas XDG con fallback, documentaciÃ³n de keyring/libsecret, diÃ¡logo GTK, audio GStreamer y `7zz`; `docs/linux-platform.md` | `e395f2b` | `lib/utils/xdg_paths.dart`, `app_paths.dart`, `test/xdg_paths_test.dart`, `docs/linux-platform.md`, `docs/linux-plugin-matrix.md`; 7 pruebas XDG; build Linux release OK en Docker |
| 2026-12-16 | Asistente | 2 | E2-T8 â€” Pruebas de persistencia y offline: reinicio de Isar, ediciones offline, tombstones, localizadores CFI/pÃ¡gina/rects y operaciones sin red | â€” | `test/annotation_persistence_test.dart` (5 pruebas); 87/87 tests; builds Windows/Android/Linux OK |
| 2026-12-16 | Asistente | 5 | E5-T5 â€” Lectores y anotaciones en Linux: EPUB clÃ¡sico con marcadores/notas/selecciÃ³n/panel, PDF pdfrx y CBZ/CBR con anotaciones; persistencia Isar | `f9547ae` | `legacyEpubReader.dart` (SelectionArea + BookAnnotationRepository + panel), `epub_reader_test.dart`/`legacy_epub_formatting_test.dart` actualizados con `BookAnnotationSchema`; 87/87 tests; build Linux release OK; runtime grÃ¡fico pendiente E5-T9 |
| 2026-12-16 | Asistente | 3 | E3-T1 â€” Teclado y menÃºs contextuales: atajos EPUB vÃ­a WebView, menÃºs de selecciÃ³n/anotaciÃ³n (color, nota, copiar, eliminar), zoom PDF con Ctrl+rueda, atajos de anotaciones y ayuda visual de atajos | â€” | `shortcuts_help_dialog.dart`, `epubReader.dart`, `reader.js`, `pdfReader.dart`, `cbrCbzReader.dart`, `test/shortcuts_help_dialog_test.dart`; 88/88 tests; JS check OK; builds Windows/Android/Linux OK; verificaciÃ³n visual interactiva pendiente E3-T4/E5-T9 |
| 2026-12-16 | Asistente | 3, 5 | E3-T2 â€” Panel de notas adaptativo + estados de sincronizaciÃ³n; E5-T6 â€” UI/UX Linux (panel y atajos en EPUB clÃ¡sico, menÃº de selecciÃ³n, pruebas responsive) | `98cd69f` | `annotations_panel.dart`, `annotation_sync_status.dart`, `book_annotation.dart/.g.dart` (`conflict`), repositorio, `epubReader.dart`, `pdfReader.dart`, `cbrCbzReader.dart`, `legacyEpubReader.dart`, `test/annotations_panel_test.dart` (9 pruebas); 97/97 tests; builds Windows/Linux/Android OK |
| 2026-12-16 | Asistente | 3, 5 | E3-T3 â€” Pantallas heredadas adaptativas (`EditScreen`, `offlineBookReader`, `AudioPicker`) y ancho de lÃ­nea EPUB 800 px; E5-T7 â€” Empaquetado Linux `tar.gz` + `.deb` (D-09), scripts de instalaciÃ³n/desinstalaciÃ³n, docs y checksums SHA-256 | `7118b13` | `EditScreen.dart`, `offlineBookReader.dart`, `AudioPicker.dart`, lectores con `showAudioPicker`, `reader.css`, `scripts/package_linux.sh`, `scripts/Install-Jellybris.sh`, `scripts/Uninstall-Jellybris.sh`, `docs/linux-packaging.md`, `test/legacy_screens_responsive_test.dart` (14 pruebas); 111/111 tests; builds Windows/Linux/Android OK; `dist/Jellybris-Linux-x64.tar.gz` y `dist/jellybris_2.2.0+3_amd64.deb` con `.sha256`; instalaciÃ³n `.deb` y scripts probados en Docker |
| 2026-12-16 | Asistente | 3, 5 | E3-T4 â€” Pruebas responsive 360/768/1280/1920 (Login, shell HomeScreen mÃ³vil/escritorio con navegaciÃ³n, panel de notas en hoja/lateral) y correcciones de overflow/navegaciÃ³n; E5-T8 â€” Job Linux en GitHub Actions con analyze, tests, build release, empaquetado tar.gz/.deb, smoke Xvfb y artifact | `b5457f1` | `test/responsive_layout_test.dart` (13 pruebas), `homeScreen.dart`, `loginScreen.dart`, `downloadsScreen.dart`, `continueReadingScreen.dart`, `.github/workflows/ci.yml`; 124/124 tests Windows+Linux; analyze sin errores; builds Windows/Linux/Android OK; simulaciÃ³n Docker del job Linux con smoke Xvfb cÃ³digo 124 OK |
| 2026-12-16 | Asistente | â€” | Fix imÃ¡genes en lectura EPUB: portada SVG (`width/height=100%`, `preserveAspectRatio="none"`) y `<img>` ya no se estiran a todo lo ancho; se renderizan a tamaÃ±o intrÃ­nseco, centradas y manteniendo proporciÃ³n (mÃ¡x. ancho de pÃ¡gina/alto de ventana) | `b65ae50` | `assets/epub_reader/reader.js`, `test/epub_image_scaling_test.dart`; 126/126 tests; `node --check` OK; probado con *La bailarina cuÃ¡ntica* en Epub.js/Chromium: SVG de portada 481Ã—751 centrado en lugar de ocupar el ancho completo |
| 2026-12-16 | Asistente | â€” | Cambio de formato de pÃ¡ginas en EPUB de escritorio: botÃ³n en la barra superior para alternar **vista de una pÃ¡gina (horizontal)** y **vista de doble pÃ¡gina** (spread), con preferencia persistente `epubPageLayout`; en doble pÃ¡gina el visor amplÃ­a a 1200 px y Epub.js usa `spread: auto` (`minSpreadWidth: 600`) sin perder la posiciÃ³n CFI | `2cb8e5d` | `assets/epub_reader/reader.js` (`setDoublePage`), `assets/epub_reader/reader.css`, `epubReader.dart` (`epubPageLayoutButton`), `utils/epub_page_layout.dart`, `test/epub_page_layout_test.dart`; 130/130 tests; probado en Chromium/Epub.js con *La bailarina cuÃ¡ntica*: alterna 800 px/1 columna â†” 1200 px/doble y conserva CFI; build Windows release OK; solo escritorio (botÃ³n oculto en mÃ³vil; Linux clÃ¡sico D-10 sigue en scroll continuo) |
| 2026-12-16 | Asistente | â€” | SelecciÃ³n de fuente en EPUB: menÃº Â«FuenteÂ» con **Fuente del libro** (respeta CSS/fuentes originales) + Georgia, Times New Roman, Arial, Verdana, Trebuchet MS y Courier New (pilas con fallbacks Windows/Linux/macOS); preferencia persistente `epubFontFamily`; se aplica en caliente en Epub.js (todas las vistas y capÃ­tulos nuevos, sin perder CFI) y en el lector clÃ¡sico/Linux | `d5fd0c8` | `assets/epub_reader/reader.js` (`applyUserFontToDocument`/`setFontFamily`), `epubReader.dart`, `legacyEpubReader.dart`, `utils/epub_font_options.dart`, `widgets/epub_font_menu_button.dart`, `test/epub_font_options_test.dart`; 134/134 tests Windows+Linux; analyze sin errores; builds Windows release, Linux release y Android debug OK; probado en Chromium/Epub.js con *La bailarina cuÃ¡ntica*: Times New Roman del libro â†’ Courier â†’ restaurar Times New Roman |
| 2026-12-16 | Asistente | 4 | E4-T1 â€” Alcance congelado del MVP del plugin (subrayados, notas y marcadores; crear/editar/borrar lÃ³gico/listar/sync incremental; sin exportar/compartir/etiquetas/estadÃ­sticas) | `e295afd` | `docs/plugin-mvp.md`; D-04 aplicada; relaciÃ³n con E4-T1..E4-T12 y criterios de aceptaciÃ³n |
| 2026-12-16 | Asistente | 4 | E4-T2 â€” Proyecto de plugin Jellyfin 12.x en .NET 10: `BasePlugin`, DI, manifiestos `plugin.xml`/`meta.json` y proyecto de tests | `e295afd` | `plugin/global.json`, `plugin/Jellyfin.Plugin.Jellybris.sln`, `plugin/Jellyfin.Plugin.Jellybris/*`, `plugin/Jellyfin.Plugin.Jellybris.Tests/*`, `docs/plugin-development.md`, `.gitignore` (bin/obj/TestResults); `dotnet test` 6/6; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 4 | E4-T3 â€” Controlador REST autenticado `/Jellybris/Annotations` (`GET`, `POST` upsert, `PUT {id}`, `DELETE {id}`, `POST Sync`), `UserId` desde claim, validaciÃ³n de acceso al `itemId`, tombstones y sync incremental | `e38e876` | `Controllers/AnnotationsController.cs`, `Models/AnnotationDtos.cs`, `Models/AnnotationRecord.cs`, `Models/AnnotationKind.cs`, `docs/plugin-api.md`, `test/AnnotationsControllerTests.cs` (10 pruebas); `dotnet test` 26/26 |
| 2026-12-16 | Asistente | 4 | E4-T4 â€” Almacenamiento SQLite en `<DataPath>/Jellybris/annotations.db` con migraciones `user_version`, Ã­ndices, WAL, backups online e integrity check | `e38e876` | `Services/IAnnotationStore.cs`, `Services/SqliteAnnotationStore.cs`, `PluginServiceRegistrator.cs`, `Jellyfin.Plugin.Jellybris.csproj` (`Microsoft.Data.Sqlite` 10.0.16), `docs/plugin-storage.md`, `test/SqliteAnnotationStoreTests.cs` (8 pruebas); `dotnet test` 26/26; build Release 0 avisos/errores |
| 2026-12-16 | Asistente | 4 | ExtracciÃ³n del plugin a repositorio propio: https://github.com/Amaru221/Jellyfin.Plugin.Jellybris (cÃ³digo, tests, docs y LICENSE); eliminado `plugin/` y `docs/plugin-*.md` de JellyBris; referencias actualizadas en `workflow_state.md`, ADR y `.gitignore` | `8ed1158` | Repositorio externo creado y publicado (commit inicial `5671c81`); `dotnet test` 26/26 y build Release OK allÃ­; sin cambios de cÃ³digo Flutter |
| 2026-12-16 | Asistente | 4 | E4-T5 â€” ValidaciÃ³n/seguridad del plugin: `AnnotationValidator`, lÃ­mites de tamaÃ±o/formato, errores estructurados `ApiErrorResponse`, normalizaciÃ³n de UUIDs y pruebas unitarias/de integraciÃ³n con SQLite real y aislamiento de usuarios | `d5612c1` (repo plugin) | `Validation/AnnotationValidator.cs`, `Models/ApiErrorResponse.cs`, `Controllers/AnnotationsController.cs`, `AnnotationValidatorTests` (8 pruebas), `AnnotationsIntegrationTests` (4 pruebas), docs/README del plugin; 38/38 tests; build Release OK; push a `origin/main` del repo del plugin |
| 2026-12-16 | Asistente | 4 | E4-T6 â€” `AnnotationApi` en Flutter: cliente Dio con sesiÃ³n Jellyfin, DTOs/mapping `BookAnnotation`, sync incremental, detecciÃ³n de plugin ausente/errores tipados y tests con adaptador falso | `f2d53f5` | `lib/models/annotation_dto.dart`, `lib/services/annotation_api.dart`, `docs/plugin-client.md`, `test/annotation_api_test.dart` (9 pruebas); `flutter test` 120/120; `flutter analyze lib` sin errores |
| 2026-12-16 | Asistente | 4 | E4-T11 â€” Empaquetado y publicaciÃ³n del plugin: ZIP instalable, `.sha256`, `manifest.json` de repositorio Jellyfin, guÃ­a de instalaciÃ³n y release `v0.1.0.0` | `6307823` (repo plugin) | `scripts/package_plugin.ps1`, `docs/plugin-installation.md`, `manifest.json`, README; release https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.1.0.0 con ZIP y `.sha256`; 38/38 tests y build Release OK; push a `origin/main` del repo del plugin |
| 2026-12-16 | Asistente | 4 | E4-T7 â€” Repositorio local-first y cola de sincronizaciÃ³n: filtros `itemId` en pendientes, `applyRemote`, `AnnotationSyncQueue` y tests con Isar real | `ac6feb7` | `lib/services/book_annotation_repository.dart`, `lib/services/annotation_sync_queue.dart`, `docs/plugin-sync.md`, `test/annotation_sync_queue_test.dart` (4 pruebas) |
| 2026-12-16 | Asistente | 4 | E4-T8 â€” Motor de sincronizaciÃ³n: pull-first/push-second, cursores incrementales, fusiÃ³n por `updatedAt`+`revision`, copias de conflicto, tombstones, backoff y recuperaciÃ³n de conectividad | `ac6feb7` | `lib/services/annotation_sync_engine.dart`, `lib/services/annotation_sync_service.dart`, `docs/plugin-sync.md`, `test/annotation_sync_engine_test.dart` (6 pruebas), `test/annotation_sync_service_test.dart` (6 pruebas); suite completa `flutter test` 136/136 |
| 2026-12-16 | Asistente | 4 | E4-T9 â€” Modo degradado: aviso claro de sincronizaciÃ³n no disponible sin bloquear lectura/anotaciones locales, banner y snackbar con reintento | `58e3853` | `lib/services/annotation_sync_controller.dart`, `lib/widgets/annotation_sync_banner.dart`, `docs/plugin-sync-ui.md`, pruebas de controlador/panel |
| 2026-12-16 | Asistente | 4 | E4-T10 â€” Conectar UI de notas con repositorio/estados: `AnnotationSyncController`, hooks login/libro/cambios locales, recarga de anotaciones, banner de estados, errores y reintento manual en panel/lectores | `58e3853` | `lib/widgets/annotations_panel.dart`, `lib/screens/loginScreen.dart`, `lib/screens/readingScreens/{epubReader,pdfReader,cbrCbzReader,legacyEpubReader}.dart`, `test/annotation_sync_controller_test.dart` (6 pruebas), `test/annotations_panel_test.dart` (+3 pruebas); `flutter test` 145/145 |
|  |  |  |  |  |  |

### PrÃ³xima tarea recomendada al retomar

**E4-T12 â€” ValidaciÃ³n extremo a extremo** contra Jellyfin 12.4 real y contenedor Docker: login, instalaciÃ³n del plugin desde `manifest.json`, biblioteca, dos dispositivos con el mismo usuario y aislamiento entre usuarios, cambios offline que se sincronizan al reconectar y verificaciÃ³n de no regresiones en Windows/Android/Linux. En paralelo sigue pendiente **E5-T9 â€” E2E Linux**; **E3-T5** queda pendiente de entorno macOS con Xcode (D-07 macOS).

---

## 11. Plantilla de actualizaciÃ³n para el agente

Al completar una tarea:

1. Marcar `[x]` la tarea (o `[~]` si queda parcial, explicando quÃ© falta).
2. Si se tomÃ³ una decisiÃ³n: actualizar su fila en `Decisiones pendientes` (Estado: `Tomada`) y aÃ±adir fila en `Registro de decisiones`.
3. AÃ±adir fila en `Registro de progreso`.
4. Actualizar el estado de la etapa en `Veredicto por etapa` si cambia el porcentaje.
5. Ejecutar `flutter analyze lib` y `flutter test`; en cambios comunes, comprobar tambiÃ©n `flutter build windows --release` y `flutter build linux --release` (en WSL/CI). Anotar cualquier fallo conocido.
6. Commit con mensaje `[Etapa X] <descripciÃ³n> (Tarea E...-T...)` y push a `origin/main` si el usuario lo indica.

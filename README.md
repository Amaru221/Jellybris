<p align="center">
  <img src="assets/images/logo_512.png" alt="Jellybris" width="140" />
</p>

# Jellybris

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE.md)
[![Version: 2.4.4+10](https://img.shields.io/badge/Version-2.4.4%2B10-blue.svg)](https://github.com/Amaru221/Jellybris/releases/tag/v2.4.4)

Lector nativo para Windows de libros, cómics, PDFs y audiolibros desde tu servidor **Jellyfin**. Jellybris es una adaptación de [JellyBook](https://github.com/JellyBookOrg/JellyBook).

> **Autor de Jellybris:** Amaru221  
> **Basado en:** JellyBook (MIT). El aviso de copyright original y el texto completo de la licencia MIT se conservan en [`LICENSE.md`](LICENSE.md) y en [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

## 📱 Disponibilidad por plataforma

| Plataforma | Estado | Artefacto / notas |
| --- | --- | --- |
| **Windows 10/11 x64** | ✅ Disponible | `Jellybris-Setup-Windows-x64.exe` (instalador autónomo) y `Jellybris-Windows-x64.zip` (portable) |
| **Android** | ✅ Disponible | `Jellybris-Android.apk` (release firmado) |
| **Linux x64** | ✅ Disponible | `Jellybris-Linux-x64.tar.gz` (portable) y `jellybris_2.4.4+10_amd64.deb` (Debian/Ubuntu) |
| **macOS** | ⏳ Pendiente de compilación | Requiere entorno macOS con Xcode |
| **iOS** | ⏳ Pendiente de compilación | Requiere entorno macOS con Xcode |

---

## ✨ Qué incluye

### Funcionalidad

- Inicio de sesión contra Jellyfin (URL, usuario y contraseña) y sesión recordada.
- Biblioteca con colecciones y rejilla de libros, cómics y audiolibros.
- Búsqueda difusa en la biblioteca.
- Ficha de cada libro: portada, sinopsis Markdown, etiquetas, valoración, créditos, favoritos, marcar como leído y edición de metadatos.
- Descarga local para leer sin conexión y pantalla de **Descargas**.
- Lector de **PDF**, **EPUB**, cómics **CBZ/ZIP** y **CBR/RAR**.
- Reproductor de **audiolibros** con velocidad de reproducción y reanudación.
- Audio opcional de acompañamiento mientras lees un cómic, PDF o EPUB.
- Progreso de lectura guardado en local y sincronizado con Jellyfin.
- **Sincronización entre dispositivos con el plugin Jellybris**: anotaciones, progreso de lectura en 3 niveles con resolución de conflictos `409`, actualización en lote de hasta 100 libros, blobs JSON propios del cliente, sesiones de lectura con heartbeat y cierre automático por inactividad, y estadísticas de lectura. Funciona offline-first con cola local en Isar y modo degradado si el plugin no está disponible.
- **Estadísticas de lectura** en **Configuración → Progreso y estadísticas de lectura**: tiempo total, sesiones, libros terminados, media diaria, racha actual y más larga, desglose de los últimos 30 días y tiempo por libro.
- **Etapa 7 — madurez de sincronización y anotaciones:** centro de conflictos con versiones local/remota lado a lado (conservar local, remota, ambas o marcar resuelto); búsqueda global offline de notas/subrayados/marcadores con filtros, orden, paginación y salto al libro/página/CFI; exportación/importación JSON/Markdown/CSV; backup/restore de biblioteca local con SHA-256 y portadas opcionales; diagnóstico de sincronización con pendientes por libro, errores recientes y acciones; ajustes del lector (fuente, tamaño, colores, vista, dirección, velocidad de audio) sincronizados por blobs; y panel de administración del plugin en Jellyfin.
- Lector offline, temas (Sistema, Claro, Oscuro, AMOLED), idioma y dirección de lectura.
- Traducciones de la app original (incluido español).

### Adaptación a Windows

- **Aplicación de escritorio nativa** (Flutter + C++), no un envoltorio web.
- **Barra lateral de navegación** con accesos a Biblioteca, Descargas, Continuar leyendo y Configuración.
- **Atajos de teclado** en toda la app y en los lectores.
- **Rejilla responsive** que se adapta al tamaño de la ventana.
- **Ratón**: arrastrar páginas, rueda, clic en los laterales para pasar página, zoom en cómics.
- **Pantalla completa (F11)**, tamaño mínimo de ventana y ventana centrada al iniciar.
- **Rutas de Windows**: base de datos y logs en `%APPDATA%`, biblioteca de descargas configurable (por defecto `Documentos\Jellybris`).
- **Descargas en streaming** a disco (sin cargar el archivo entero en memoria), con progreso, cancelación y reintento.
- **Extracción CBR/RAR incluida**: se empaqueta 7-Zip (`7z.exe` + `7z.dll`) dentro de la app; no hace falta instalar WinRAR ni 7-Zip.
- **Correcciones de compatibilidad**: llamadas Android/iOS protegidas, extracción segura frente a *zip-slip*, nombres de archivo válidos en Windows (Unicode, nombres reservados, longitud), detección de extensiones, eliminación completa de descargas y varios errores de la versión original.
- **Tema e idioma del sistema** respetados por defecto.

---

## 📦 Instalación

### Opción A: instalador autónomo (recomendado)

1. Descarga `Jellybris-Setup-Windows-x64.exe` desde la página de [Releases](https://github.com/Amaru221/Jellybris/releases/latest).
2. Ejecútalo y pulsa **Instalar**. Instala la app para tu usuario en `%LOCALAPPDATA%\Programs\Jellybris`, crea accesos directos en el Escritorio y en el menú Inicio y, opcionalmente, abre Jellybris al finalizar. No necesita permisos de administrador ni archivos adicionales.

### Opción B: paquete portable (ZIP)

1. Descarga `Jellybris-Windows-x64.zip` desde [Releases](https://github.com/Amaru221/Jellybris/releases/latest) (o usa `dist/Jellybris-Windows-x64.zip` si lo has compilado tú) y descomprímelo.
2. Ejecuta `Install-Jellybris.ps1` (clic derecho → *Ejecutar con PowerShell*) o ejecuta directamente `jellybris.exe` desde la carpeta descomprimida.
3. La carpeta `data` y las DLL deben permanecer junto al `.exe`.

Si PowerShell bloquea el script por la política de ejecución:

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-Jellybris.ps1
```

> La build no está firmada con un certificado de código, así que SmartScreen puede mostrar un aviso la primera vez (*Más información → Ejecutar de todas formas*).

### Verificar la descarga (SHA-256)

Cada Release publica `.sha256` junto al instalador y al ZIP. Para comprobar que la descarga es íntegra en PowerShell:

```powershell
Get-FileHash .\Jellybris-Setup-Windows-x64.exe -Algorithm SHA256
Get-Content .\Jellybris-Setup-Windows-x64.exe.sha256
Get-FileHash .\Jellybris-Windows-x64.zip -Algorithm SHA256
Get-Content .\Jellybris-Windows-x64.zip.sha256
```

El hash SHA-256 calculado debe coincidir con el que aparece en el archivo `.sha256` y en la página de la Release.

> Nota sobre hashes: los commits e identificadores internos de Git usan **SHA-1** (es el algoritmo estándar de Git y el que soporta GitHub para repositorios). Para verificar descargas y publicar checksums de la Release se usa **SHA-256**, nunca SHA-1.

### Desinstalar

Ejecuta `Uninstall-Jellybris.ps1` desde la carpeta de instalación (o desde el paquete descomprimido). Elimina la app y los accesos directos; tus libros descargados en `Documentos\Jellybris` no se borran.

### Android

1. Descarga `Jellybris-Android.apk` desde [Releases](https://github.com/Amaru221/Jellybris/releases/latest).
2. Activa la instalación de apps de orígenes desconocidos para el explorador/gestor de archivos y abre el APK.
3. La build de release está firmada; las actualizaciones posteriores desde la propia app requieren que el APK use la misma clave de firma.

### Linux (x64)

- **Paquete portable (`Jellybris-Linux-x64.tar.gz`)**: descárgalo de [Releases](https://github.com/Amaru221/Jellybris/releases/latest), descomprímelo y ejecuta `./Jellybris-Linux-x64/jellybris` o `./install.sh` para instalarlo en tu usuario (`~/.local/opt/jellybris`, lanzador y acceso directo). Incluye `7zz` para cómics CBR/RAR.
- **Debian/Ubuntu (`.deb`)**: `sudo apt install ./jellybris_2.4.4+10_amd64.deb` o `sudo dpkg -i jellybris_2.4.4+10_amd64.deb && sudo apt-get -f install`. Instala en `/opt/jellybris`, crea el comando `jellybris`, el lanzador de escritorio y los iconos.
- Cada asset publica su checksum `.sha256`; instrucciones detalladas en [`docs/linux-packaging.md`](docs/linux-packaging.md).

> Para sincronizar anotaciones, progreso, sesiones, ajustes del lector y estadísticas entre Windows, Android y Linux, instala el **plugin Jellybris 0.2.2.0** en tu servidor Jellyfin (ver la sección siguiente).

---

## 🚀 Primeros pasos

1. **Conectar**: escribe la URL de tu servidor Jellyfin, por ejemplo `http://192.168.1.20:8096` o `https://jellyfin.midominio.com`. Si omites `http://`, la app lo añade.
2. Tu biblioteca debe ser de tipo **Libros** en Jellyfin (la que crea el plugin [Jellyfin Bookshelf](https://github.com/jellyfin/jellyfin-plugin-bookshelf) con tipo de colección *Books*).
3. Pulsa un libro para ver su ficha y elige **Descargar**. Cuando termine, el botón cambia a **Leer**/**Escuchar**.
4. Los libros descargados aparecen en **Descargas** y **Continuar leyendo**, y siguen disponibles sin conexión.

### Formatos

| Formato | Lector | Notas |
| --- | --- | --- |
| `.pdf` | PDFium (`pdfrx`) | Zoom, búsqueda, selección, resaltados, notas, marcadores y progreso |
| `.epub` | Epub.js + WebView (EPUB clásico en Linux) | Índice lateral, enlaces externos, anotaciones y progreso por CFI |
| `.cbz`, `.zip` | Visor de imágenes | Extracción Dart segura, zoom y audio opcional |
| `.cbr`, `.rar` | Visor de imágenes | Extracción con 7-Zip incluido en la app |
| `.mp3`, `.m4a`, `.m4b`, `.flac`, `.wav` | Reproductor de audio | Velocidad, ±30 s, reanudación |
| `.mobi`, `.azw3`, `.kpf`, `.cbt`, `.cb7` | — | No soportados (igual que JellyBook original) |

La disponibilidad real de cada formato de audio depende de tu servidor Jellyfin y del decodificador de Windows.

---

## 🔄 Sincronización entre dispositivos con el plugin Jellybris

Jellybris puede sincronizar tu actividad de lectura entre varios dispositivos y tu servidor **Jellyfin** mediante el plugin propio **Jellybris**, un plugin de Jellyfin 12.x (.NET 10) con almacenamiento SQLite aislado por usuario.

- **Repositorio del plugin:** https://github.com/Amaru221/Jellyfin.Plugin.Jellybris
- **Manifiesto de repositorio Jellyfin:** `https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json`
- **Licencia:** MIT.

### Qué sincroniza

| Dato | Detalles |
| --- | --- |
| **Anotaciones** | Subrayados, notas y marcadores por usuario y libro (`/Jellybris/Annotations`), con borrado lógico (tombstones) y sincronización incremental. |
| **Progreso de lectura** | Tres niveles: universal (`percentage`, `position`, `isFinished`), por página (`currentPage`/`totalPages`) y por capítulo (`chapterIndex`, `chapterTitle`, `pageInChapter`, `totalPagesInChapter`), con `revision` y conflicto `409` si otro dispositivo leyó después (`/Jellybris/Progress/{itemId}`), además de actualización en lote de hasta 100 libros (`/Jellybris/Progress/batch`). |
| **Datos propios del cliente** | Blobs JSON opacos por usuario y libro (`/Jellybris/Blobs`), por ejemplo ajustes del lector, marcas personales o citas; límite de 64 KiB por blob. No deben contener contraseñas, tokens ni secretos. |
| **Sesiones de lectura** | Ciclo `start` / `heartbeat` / `end` (`/Jellybris/Sessions`) con cierre automático de sesiones inactivas mediante una tarea programada de Jellyfin. El timeout es configurable en el plugin (30 minutos por defecto). |
| **Estadísticas** | Endpoint de solo lectura `/Jellybris/Statistics` con tiempo total de lectura, número de sesiones, libros terminados, media diaria, racha actual y más larga, desglose de los últimos 30 días y tiempo por libro. |

### Cómo funciona la sincronización

- **Aislamiento por usuario:** el `userId` se toma siempre del token autenticado de Jellyfin (nunca del cuerpo de la petición) y los datos de cada usuario quedan aislados en SQLite (`<Jellyfin DataPath>/Jellybris/annotations.db`).
- **Control de acceso:** antes de leer o escribir anotaciones, progreso, blobs o sesiones, el plugin comprueba que el usuario tiene acceso al `itemId` en la biblioteca de Jellyfin.
- **Local-first / offline-first:** la app guarda primero en Isar (incluidas las colecciones `ReadingProgressLocal` y `ClientDataBlobLocal`) y encola los cambios pendientes. Al iniciar sesión, al abrir un libro, al cambiar el progreso o al recuperar la conectividad se suben los pendientes y se descargan las novedades del servidor.
- **Reanudación entre dispositivos:** al abrir un libro la app consulta el progreso remoto del plugin y lo aplica a la posición local (`progress`, `epubCfi`, `pageNum`) antes de cargar el lector.
- **Resolución de conflictos:** si dos dispositivos modifican el mismo libro, el servidor rechaza el cambio obsoleto con `409 Conflict` y devuelve su estado actual. La app fusiona el progreso sin perder el avance más alto ni `isFinished`, fusiona los blobs JSON conservando claves locales y reintenta la subida. En los lotes, los conflictos se informan por elemento sin descartar los cambios válidos.
- **Sesiones de lectura:** los lectores EPUB, PDF, CBZ/CBR y audiolibros inician la sesión al abrir el libro, envían `heartbeat` cada minuto y la cierran al salir; las sesiones inactivas se cierran automáticamente en Jellyfin (30 minutos por defecto, configurable en el plugin).
- **Modo degradado:** si el plugin no está instalado o el servidor no está disponible, Jellybris permite seguir leyendo y guardando progreso y anotaciones en local, muestra el estado degradado en **Configuración → Progreso y estadísticas de lectura** y reintenta la sincronización más tarde.
- **Seguridad:** la sesión de Jellyfin se gestiona con el almacén seguro del dispositivo; los blobs de cliente no deben usarse para almacenar secretos.

### Instalar el plugin en Jellyfin

1. En Jellyfin abre **Panel de control → Complementos → Repositorios**.
2. Añade un repositorio nuevo llamado, por ejemplo, `Jellybris`, con esta URL:

```text
https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json
```

3. Guarda, refresca el catálogo de complementos y busca **Jellybris** versión **`0.2.2.0`** (requiere **Jellyfin 12.x**).
4. Instálalo y reinicia Jellyfin cuando lo solicite.

### Panel de administración del plugin

Con el rol de administrador de Jellyfin, abre **Panel de control → Complementos → Jellybris** para ver el estado/versión/ABI, activar o desactivar módulos (anotaciones, progreso, blobs, sesiones y estadísticas), ajustar límites y el timeout de sesiones, consultar tamaño/esquema/integridad de SQLite y descargar o restaurar backups de la base de datos con validación SHA-256.

### Documentación de Etapa 7 y sincronización

- [`docs/annotation-conflicts.md`](docs/annotation-conflicts.md): centro de conflictos de anotaciones.
- [`docs/annotation-search.md`](docs/annotation-search.md): búsqueda global offline y salto a libro/página/CFI.
- [`docs/annotation-transfer-backup.md`](docs/annotation-transfer-backup.md): exportar/importar anotaciones y backup/restore de biblioteca.
- [`docs/sync-diagnostics.md`](docs/sync-diagnostics.md): diagnóstico avanzado de sincronización.
- [`docs/reader-settings-sync.md`](docs/reader-settings-sync.md): ajustes del lector mediante Client Data Blobs.
- [`docs/plugin-reading-sync.md`](docs/plugin-reading-sync.md) y [`docs/plugin-sync-ui.md`](docs/plugin-sync-ui.md): integración offline-first y UI de sincronización.

La documentación detallada del plugin (API, almacenamiento, sesiones, estadísticas, panel de administración e instalación) está en [`Jellyfin.Plugin.Jellybris/docs`](https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/tree/main/docs), y la release del plugin en https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.2.2.0.

---

## ⌨️ Atajos de teclado

### Aplicación

| Atajo | Acción |
| --- | --- |
| `Ctrl + K` | Abrir búsqueda |
| `Ctrl + 1` … `Ctrl + 4` | Biblioteca, Descargas, Continuar leyendo, Configuración |
| `F11` | Alternar pantalla completa (también botón en la barra lateral) |

### Lector de cómics (CBZ/CBR)

| Atajo / ratón | Acción |
| --- | --- |
| `←` / `→` (o `A`/`D` según dirección) | Página anterior / siguiente |
| `↑` / `↓`, `Av Pág` / `Re Pág`, `Espacio` | Navegar |
| `Inicio` / `Fin` | Primera / última página |
| `+` / `-` / `0` | Zoom + / Zoom − / Ajustar |
| Clic en los laterales, rueda o arrastrar | Pasar página |
| `F11` | Pantalla completa |
| Botón de nota musical | Elegir audio de fondo |

### Lector de PDF

| Atajo | Acción |
| --- | --- |
| `←` / `→`, `Re Pág` / `Av Pág`, `Espacio` | Página anterior / siguiente |
| `Inicio` / `Fin` | Primera / última página |
| `F11` | Pantalla completa |

### Audiolibros

| Atajo | Acción |
| --- | --- |
| `Espacio` | Reproducir / pausar |
| `←` / `→` | Retroceder / avanzar 15 s |
| `F11` | Pantalla completa |

---

## 🗂️ Dónde se guardan los datos

| Dato | Ubicación |
| --- | --- |
| Base de datos, logs, preferencias | `%APPDATA%\user\Jellybris\` (build Release) |
| Biblioteca descargada | `Documentos\Jellybris\` por defecto; cambiable en **Configuración → Biblioteca → Cambiar carpeta** |
| Credenciales | Almacén seguro de Windows (`flutter_secure_storage`) y preferencias locales para la sesión |

Cambiar la carpeta de biblioteca no mueve las descargas existentes; solo afecta a las nuevas.

---

## 🛠️ Compilar desde el código

Requisitos:

- Windows 10/11 x64.
- [Flutter](https://docs.flutter.dev/get-started/install/windows) 3.50 o superior (Dart 3.14+).
- Visual Studio 2022/2026 con la carga de trabajo **Desarrollo para escritorio con C++**.
- Soporte de enlaces simbólicos para plugins (Activar **Modo para desarrolladores** en Windows, o ejecutar la terminal como administrador).

```powershell
git clone --recurse-submodules <este-repositorio> Jellybris
cd Jellybris
flutter pub get
flutter test
flutter build windows --release
```

El ejecutable queda en `build\windows\x64\runner\Release\jellybris.exe`.

Para generar el paquete distribuible (carpeta + ZIP en `dist/`):

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\package_windows.ps1
```

### Estructura relevante

```
assets/images/
  logo_1024.png, logo_512.png, logo_192.png   Iconos de Jellybris
  NoCoverArt.png, ProfilePicture.png          Placeholders genéricos
lib/
  main.dart                         Arranque, ventana, proveedores, tema/idioma
  screens/homeScreen.dart           Barra lateral de escritorio + navegación móvil
  screens/loginScreen.dart          Login responsive
  screens/MainScreens/              Biblioteca, Búsqueda, Descargas, Continuar, Ajustes
  screens/infoScreen.dart           Ficha del libro y acciones
  screens/downloaderScreen.dart     Descarga en streaming + extracción
  screens/readingScreens/           PDF, EPUB, CBZ/CBR y audiolibros
  screens/reading_statistics_screen.dart  Estadísticas y estado de sincronización de lectura
  services/annotation_api.dart       Cliente REST de anotaciones con el plugin
  services/reading_sync_*.dart      Cliente, repositorio Isar, motor offline-first y controlador de lectura
  services/reading_session_tracker.dart  Sesiones start/heartbeat/end desde los lectores
  services/archive_extractor.dart   ZIP (Dart) y RAR (7-Zip integrado / unrar en móvil)
  utils/app_paths.dart              Rutas, nombres seguros, URL, orden natural
  utils/background_service_compat.dart  Compatibilidad de plugin solo-móvil
  utils/scroll_behavior.dart        Arrastre con ratón en escritorio
windows/
  runner/                           Runner C++ (icono, metadatos, versión)
  tools/                            7z.exe + 7z.dll + licencia (extracción RAR)
scripts/                            Empaquetado e instalación
test/                               Pruebas unitarias y widget
LICENSE.md                          Licencia MIT de Jellybris + aviso original de JellyBook
THIRD_PARTY_NOTICES.md              Avisos de JellyBook, submódulos, 7-Zip y dependencias
```

---

## 📄 Licencia y créditos

- **Jellybris:** Copyright (c) 2026 **Amaru221**. Licencia MIT.
- **Basado en JellyBook:** https://github.com/JellyBookOrg/JellyBook — Copyright (c) 2022 Kara. Licencia MIT. El aviso de copyright original y el texto MIT completo se conservan en `LICENSE.md`; el submódulo `tentacle` y la copia vendorizada de `jellybook_epub_view` tienen sus propios avisos MIT en `THIRD_PARTY_NOTICES.md`.
- **7-Zip:** LGPL-2.1+ con restricción unRAR; licencia incluida en `data\tools\7z-License.txt`.
- Flutter, Tentacle, `pdfrx`, `flutter_inappwebview`/Epub.js, `audioplayers`, `jellybook_epub_view`, Isar y el resto de dependencias mantienen sus licencias respectivas (ver `THIRD_PARTY_NOTICES.md` y la página de licencias dentro de la app).

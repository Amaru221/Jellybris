# Jellybris

Lector nativo para Windows de libros, cómics, PDFs y audiolibros desde tu servidor **Jellyfin**. Jellybris es una adaptación de [JellyBook](https://github.com/JellyBookOrg/JellyBook) creada por **Amaru221**, con identidad propia, iconos nuevos y mejoras de escritorio para Windows.

> **Autor de Jellybris:** Amaru221  
> **Basado en:** JellyBook (MIT). El aviso de copyright original y el texto completo de la licencia MIT se conservan en [`LICENSE.md`](LICENSE.md) y en [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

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

### Identidad Jellybris

- Nombre y marca **Jellybris** en la app, el ejecutable, el instalador, los textos y los metadatos de Windows.
- Nuevos iconos de libro de cristal futurista en tres tamaños: `logo_1024.png`, `logo_512.png` y `logo_192.png` (`assets/images/`), usados también para el icono de Windows, Android e iOS.
- Todos los iconos y logotipos antiguos de JellyBook han sido retirados del proyecto.

---

## 📦 Instalación

### Opción A: instalador portable (recomendado)

1. Descarga `Jellybris-Windows-x64.zip` desde la página de [Releases](https://github.com/Amaru221/Jellybris/releases/latest) (o usa `dist/Jellybris-Windows-x64.zip` si lo has compilado tú) y descomprímelo.
2. Ejecuta `Install-Jellybris.ps1` (clic derecho → *Ejecutar con PowerShell*). Instala la app en `%LOCALAPPDATA%\Programs\Jellybris` y crea accesos directos en el menú Inicio y en el Escritorio.
3. Abre **Jellybris** desde el menú Inicio.

Si PowerShell bloquea el script por la política de ejecución:

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-Jellybris.ps1
```

### Opción B: portable

Ejecuta directamente `jellybris.exe` desde la carpeta descomprimida. La carpeta `data` y las DLL deben permanecer junto al `.exe`.

> La build no está firmada con un certificado de código, así que SmartScreen puede mostrar un aviso la primera vez (*Más información → Ejecutar de todas formas*).

### Verificar la descarga (SHA-256)

Cada Release publica el archivo `Jellybris-Windows-x64.zip.sha256` junto al ZIP. Para comprobar que la descarga es íntegra en PowerShell:

```powershell
Get-FileHash .\Jellybris-Windows-x64.zip -Algorithm SHA256
Get-Content .\Jellybris-Windows-x64.zip.sha256
```

El hash SHA-256 calculado debe coincidir con el que aparece en el archivo `.sha256` y en la página de la Release.

> Nota sobre hashes: los commits e identificadores internos de Git usan **SHA-1** (es el algoritmo estándar de Git y el que soporta GitHub para repositorios). Para verificar descargas y publicar checksums de la Release se usa **SHA-256**, nunca SHA-1.

### Desinstalar

Ejecuta `Uninstall-Jellybris.ps1` desde la carpeta de instalación (o desde el paquete descomprimido). Elimina la app y los accesos directos; tus libros descargados en `Documentos\Jellybris` no se borran.

---

## 🚀 Primeros pasos

1. **Conectar**: escribe la URL de tu servidor Jellyfin, por ejemplo `http://192.168.1.20:8096` o `https://jellyfin.midominio.com`. Si omites `http://`, la app lo añade.
2. Tu biblioteca debe ser de tipo **Libros** en Jellyfin (la que crea el plugin [Jellyfin Bookshelf](https://github.com/jellyfin/jellyfin-plugin-bookshelf) con tipo de colección *Books*).
3. Pulsa un libro para ver su ficha y elige **Descargar**. Cuando termine, el botón cambia a **Leer**/**Escuchar**.
4. Los libros descargados aparecen en **Descargas** y **Continuar leyendo**, y siguen disponibles sin conexión.

### Formatos

| Formato | Lector | Notas |
| --- | --- | --- |
| `.pdf` | PDFium (`pdfx`) | Navegación por teclado, deslizador, progreso |
| `.epub` | `jellybook_epub_view` | Índice lateral, enlaces externos, progreso por CFI |
| `.cbz`, `.zip` | Visor de imágenes | Extracción Dart segura, zoom y audio opcional |
| `.cbr`, `.rar` | Visor de imágenes | Extracción con 7-Zip incluido en la app |
| `.mp3`, `.m4a`, `.m4b`, `.flac`, `.wav` | Reproductor de audio | Velocidad, ±30 s, reanudación |
| `.mobi`, `.azw3`, `.kpf`, `.cbt`, `.cb7` | — | No soportados (igual que JellyBook original) |

La disponibilidad real de cada formato de audio depende de tu servidor Jellyfin y del decodificador de Windows.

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
| Base de datos, logs, preferencias | `%APPDATA%\Amaru221\Jellybris\` (build Release) |
| Biblioteca descargada | `Documentos\Jellybris\` por defecto; cambiable en **Configuración → Biblioteca → Cambiar carpeta** |
| Credenciales | Almacén seguro de Windows (`flutter_secure_storage`) y preferencias locales para la sesión |

Cambiar la carpeta de biblioteca no mueve las descargas existentes; solo afecta a las nuevas.

> **¿Vienes de la versión anterior JellyBookW?** Jellybris usa carpetas nuevas (`Amaru221\Jellybris` y `Documentos\Jellybris`). Si quieres conservar tus descargas anteriores, copia el contenido de `Documentos\JellyBook` a `Documentos\Jellybris` y vuelve a iniciar sesión.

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

## ✅ Estado de pruebas

- `flutter analyze lib`: sin errores de compilación.
- `flutter test`: **11 pruebas superadas**:
  - Saneamiento de nombres de archivo, rutas, URL, orden natural y seguridad *zip-slip*.
  - Extracción ZIP y extracción RAR/CBR con el 7-Zip del sistema/empaquetado.
  - Renderizado del lector EPUB con un EPUB real de Project Gutenberg.
- Pruebas manuales de extremo a extremo contra un servidor local compatible con la API de Jellyfin 10.11 (mock):
  - Login y sesión recordada.
  - Carga de biblioteca, colecciones, portadas, búsqueda y ficha.
  - Descarga de PDF, CBZ, CBR y EPUB; extracción y estado offline.
  - Lectura de PDF con teclado y sincronización de progreso.
  - Lectura de CBZ/CBR con teclado, deslizador y zoom.
  - Favoritos, marcar como leído y persistencia.
- Pruebas contra un **Jellyfin 12.4.0 real** (biblioteca de tipo Libros con 40 elementos: 39 EPUB y una carpeta):
  - Autenticación con `AuthenticateByName` y obtención de vistas (`UserViews`).
  - Obtención y parseo de los 40 elementos con la misma lógica de la app: 40/40 correctos, títulos con acentos, años, portadas y tipos.
  - Descarga real del EPUB *1984* (557 885 bytes, ZIP válido) con el mismo endpoint y cabeceras que la app.
  - Renderizado de ese EPUB real en el lector (portada «Cubierta», título «1984») mediante prueba de widget.
  - Endpoints de favoritos (`FavoriteItems`, HTTP 200) y progreso de reproducción (`Playing/Progress`, HTTP 204).

### Limitaciones conocidas

- El servidor real probado solo contiene EPUB, así que PDF/audiolibros/CBR no se han validado contra ese servidor; sí contra el mock local.
- El reproductor de audiolibros está implementado y compila, pero la reproducción real de audio no se validó de extremo a extremo en esta máquina.
- Una sola cuenta/servidor a la vez (limitación heredada de JellyBook).
- El instalador es portable + script de PowerShell; no hay MSIX firmado.
- El lector PDF no tiene zoom (limitación de `pdfx`); el de cómics sí.
- La edición de metadatos y la subida de portada dependen de los permisos del usuario en Jellyfin.

---

## 📄 Licencia y créditos

- **Jellybris:** Copyright (c) 2026 **Amaru221**. Licencia MIT.
- **Basado en JellyBook:** https://github.com/JellyBookOrg/JellyBook — Copyright (c) 2022 Kara. Licencia MIT. El aviso de copyright original y el texto MIT completo se conservan en `LICENSE.md`; los submódulos (`jellybook_epub_view` y `tentacle`) tienen sus propios avisos MIT en `THIRD_PARTY_NOTICES.md`.
- **7-Zip:** LGPL-2.1+ con restricción unRAR; licencia incluida en `data\tools\7z-License.txt`.
- Flutter, Tentacle, `pdfx`, `audioplayers`, `jellybook_epub_view`, Isar y el resto de dependencias mantienen sus licencias respectivas (ver `THIRD_PARTY_NOTICES.md` y la página de licencias dentro de la app).

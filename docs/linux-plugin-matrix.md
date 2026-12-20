# Matriz de plugins y soporte Linux (E5-T3)

- **Fecha:** 2026-12-15
- **Entorno de verificación:** Docker `ubuntu:24.04` + Flutter 3.50.3 (`docker/linux-dev.Dockerfile`, imagen `jellybris-linux-dev:3.50.3`).
- **Resultado global:**
  - `flutter pub get` y `flutter build linux --release`: **OK**.
  - `flutter test` en Linux: **13/13 tests OK** (incluye Isar con `libisar.so`, extracción RAR con el `7zz` empaquetado y renderizado EPUB).
  - Las pruebas de runtime con interfaz (audio real, keyring, ventana, diálogos) quedan para **E5-T9**; aquí se valida compilación, empaquetado y pruebas automatizadas.

## Matriz

| Componente / plugin | Uso en Jellybris | Soporte Linux | Dependencias del sistema | Verificación E5-T3 | Notas / decisión |
| --- | --- | --- | --- | --- | --- |
| `audioplayers` / `audioplayers_linux` | Audiolibros y audio de lectura | ✅ Oficial | GStreamer (`libgstreamer1.0-dev`, `libgstreamer-plugins-base1.0-dev`; runtime: plugins base/good) | Compila en Release | Runtime de audio a validar en E5-T9 |
| `connectivity_plus` | Detección online/offline | ✅ Oficial (Linux vía NetworkManager/DBus) | DBus/NetworkManager en runtime | Compila | `main.dart` ya captura errores y asume online si falla |
| `file_selector` / `file_selector_linux` | Elegir carpeta de biblioteca | ✅ Oficial | GTK 3 | Compila | — |
| `flutter_secure_storage` / `flutter_secure_storage_linux` | Guardar credenciales | ✅ Oficial (libsecret) | `libsecret-1-dev`; runtime: Secret Service (gnome-keyring/kwallet) | Compila | Si no hay keyring, `login.dart` captura el error y usa preferencias |
| `isar` + `isar_flutter_libs` | BD local (`Entry`, `Folder`, `Login`, `BookAnnotation`) | ✅ `linux/libisar.so` incluido en el fork | Ninguna extra | **Test `book_annotation_model_test` OK en Linux** | Decisión D-01: se mantiene Isar |
| `pdfx` | Lector PDF antiguo | ✅ Oficial (PDFium) | Ninguna extra | — | **Retirado en E2-T7**; sustituido por `pdfrx` |
| `pdfrx` | Lector PDF con zoom, búsqueda, selección, resaltados, notas y marcadores | ✅ Oficial (pub.dev 3.7.0: Android, iOS, Windows, macOS, Linux, Web) | Ninguna extra conocida | Integrado en E2-T3; compila en Linux | Requiere Flutter ≥3.50 / Dart ^3.14 (compatible con 3.50.3 / 3.14.3) |
| `flutter_inappwebview` (futuro E2-T2) | Epub.js en Windows/Android/iOS/macOS | ⚠️ Sin soporte Linux oficial en 6.1.5 | — | Analizado en E5-T3 | **D-10:** en Linux se mantiene `jellybook_epub_view` como lector EPUB temporal |
| `flutter_inappwebview_linux` (alternativa) | Implementación Linux de inappwebview | ⚠️ Beta `0.1.0-beta.1`, basada en WPE WebKit | WPE WebKit (no disponible en los repos de Ubuntu 24.04) | Descartada para Ubuntu 24.04 | No se usa |
| `webview_cef` (alternativa futura) | WebView CEF para Linux/macOS/Windows | ✅ Linux/macOS/Windows (CEF 149) | Descarga CEF (~330 MB), C++20 | No integrado | Candidato futuro para paridad Epub.js en Linux; coste alto de build/distribución |
| `path_provider` / `path_provider_linux` | Directorios de datos y documentos | ✅ Oficial (XDG) | Ninguna | Compila | Datos en `~/.local/share`/XDG; biblioteca en Documents/Jellybris |
| `shared_preferences` / `shared_preferences_linux` | Preferencias y sesión | ✅ Oficial | Ninguna | Compila | — |
| `url_launcher` / `url_launcher_linux` | Abrir enlaces externos | ✅ Oficial | GTK / `xdg-open` | Compila | — |
| `window_manager` (API legacy) | Tamaño, centrado, pantalla completa | ✅ Linux | Ninguna extra | Compila; centrado añadido en `main.dart` (E5-T2) | No importar la API nueva `window_manager.dart`/`cnativeapi` (rompe `flutter test`) |
| `sentry_flutter` | Reporte de errores opcional | ✅ Linux | `libcurl4-openssl-dev` (sentry-native) | Compila tras añadir libcurl a la imagen | Opt-in; por defecto desactivado |
| `device_info_plus` | Nombre/ID de dispositivo | ✅ Linux | Ninguna | Compila | Servicio `DeviceInfoService` |
| `image_picker` | Cambiar portada al editar | ✅ Linux vía `image_picker_linux`/`file_selector_linux` | GTK | Compila | Servicio `ImagePickerService` |
| `jni` (FFI transitivo) | Dependencia nativa de plugins Android | ✅ Compila en Linux | JDK 21 (`JAVA_HOME`) | Compila tras añadir OpenJDK 21 a la imagen | No se usa directamente en Linux |
| `jellybook_epub_view` (vendorizado en `third_party/`, parcheado) | Lector EPUB de Linux y *fallback* de escritorio | ✅ Dart/Flutter puro | Ninguna | Compila y test EPUB OK en Linux | **D-10:** lector EPUB de Linux hasta integrar CEF/Epub.js; submódulo retirado en E2-T7 |
| `unrar_file` | Extracción RAR en Android/iOS | ❌ Solo móvil | — | No se compila en Linux | **D-06:** encapsulado; en Linux se usa 7-Zip |
| `flutter_background_service` | Audio en segundo plano en Android/iOS | ❌ Solo móvil | — | No se compila en Linux | **D-06:** encapsulado en `BackgroundServiceCompat`; no necesario en escritorio |
| `archive` (Dart) | Extracción ZIP/CBZ | ✅ Dart puro | Ninguna | Tests OK en Linux | Con protección *zip-slip* |

## Decisiones tomadas en E5-T3

### D-07 — Extracción RAR/CBR en Linux

- Se **empaqueta 7-Zip 26.06 para Linux x64** como `7zz`:
  - Repositorio: `linux/tools/7zz` + `linux/tools/7zz-License.txt`.
  - Instalación CMake: `data/tools/7zz` junto al ejecutable Linux (permisos de ejecución).
  - `ArchiveExtractor` busca primero `<exe>/data/tools/7zz` y luego `7zz`/`7z` del `PATH`.
- Motivo: el paquete `7zip` de Ubuntu 24.04 (7-Zip 23.01) **no puede extraer RAR5 creados con WinRAR 7.x** (método no soportado); empaquetar 7-Zip 26.06 garantiza el mismo comportamiento que en Windows.
- Licencia: LGPL-2.1+ con restricción unRAR (texto en `linux/tools/7zz-License.txt`, incluido en el bundle).
- macOS: se decidirá en E3-T5 (misma estrategia si hay binario adecuado o dependencia del sistema).

### D-10 — WebView para Epub.js en Linux

- **Opción elegida: C — mantener `jellybook_epub_view` como lector EPUB temporal en Linux.**
- Evidencia:
  - `flutter_inappwebview` 6.1.5 no declara plataforma Linux.
  - `flutter_inappwebview_linux` 0.1.0-beta.1 depende de WPE WebKit, que no está empaquetado en Ubuntu 24.04.
  - `webview_cef` 0.7.0 sí soporta Linux, pero añade CEF (~330 MB de descarga y runtime pesado) y C++20; se deja como candidato futuro para paridad Epub.js.
- Consecuencia: en Windows/Android/iOS/macOS se usará Epub.js + `flutter_inappwebview` (E2-T2); en Linux se mantiene `jellybook_epub_view` en la primera versión Linux. Las anotaciones y la sincronización son independientes del motor y funcionarán igualmente.
- **Limitación conocida (E10-T11):** en el lector EPUB clásico/Linux los subrayados se guardan y gestionan en el panel lateral, pero no se pintan inline sobre el texto; no se promete paridad visual completa con Epub.js hasta evaluar `webview_cef`. Ver `docs/reader-maintainability.md`.

## Imagen Docker actualizada

`docker/linux-dev.Dockerfile` añade:

- `libcurl4-openssl-dev` — requerido por `sentry-native`.
- `openjdk-21-jdk-headless` + `JAVA_HOME` — requerido por el plugin FFI `jni`.
- `7zip` — herramienta de diagnóstico; la app usa su propio `7zz` empaquetado.

## Cómo reproducir

```powershell
# Construir imagen (si no existe)
docker build -f docker\linux-dev.Dockerfile -t jellybris-linux-dev:3.50.3 docker

# Tests completos en Linux (copia efímera del repo dentro del contenedor)
docker run --rm -v "${PWD}:/src:ro" -w /tmp jellybris-linux-dev:3.50.3 bash -lc "mkdir -p /workspace && cp -a /src/lib /src/linux /src/assets /src/submodules /src/test /src/pubspec.yaml /src/pubspec.lock /src/l10n.yaml /workspace/ && chmod +x /workspace/linux/tools/7zz && cd /workspace && flutter pub get >/tmp/pubget.log 2>&1 && flutter test"

# Build Release Linux
docker run --rm -v "${PWD}:/src:ro" -w /tmp jellybris-linux-dev:3.50.3 bash -lc "mkdir -p /workspace && cp -a /src/lib /src/linux /src/assets /src/submodules /src/test /src/pubspec.yaml /src/pubspec.lock /src/l10n.yaml /workspace/ && chmod +x /workspace/linux/tools/7zz && cd /workspace && flutter pub get >/tmp/pubget.log 2>&1 && flutter build linux --release"
```

# Servicios de plataforma Linux (E5-T4)

Guía de las rutas, dependencias y servicios del sistema que usa Jellybris en
Linux (x64). El bundle release se distribuye como `Jellybris-Linux-x64.tar.gz`
y como paquete Debian/Ubuntu `jellybris_<versión>_amd64.deb` (ver
`docs/linux-packaging.md`).

## Rutas XDG

Jellybris sigue la especificación XDG a través de `path_provider_linux` y
`shared_preferences_linux`, con un *fallback* explícito en
`lib/utils/app_paths.dart` + `lib/utils/xdg_paths.dart` para entornos mínimos
sin `xdg-user-dirs`:

| Uso | Ruta por defecto | Override |
| --- | --- | --- |
| Base de datos Isar (`default.isar`), logs y caché | `$XDG_DATA_HOME/com.amaru221.jellybris` (`~/.local/share/com.amaru221.jellybris`; `path_provider_linux` puede usar `~/.local/share/jellybris` en instalaciones antiguas) | `XDG_DATA_HOME` |
| Ajustes (`shared_preferences.json`) | En el directorio de soporte de la app (`~/.local/share/com.amaru221.jellybris/shared_preferences.json`) | `XDG_DATA_HOME` |
| Configuración del usuario (`user-dirs.dirs`) | `$XDG_CONFIG_HOME/user-dirs.dirs` (`~/.config/user-dirs.dirs`) | `XDG_CONFIG_HOME` |
| Biblioteca por defecto | `$XDG_DOCUMENTS_DIR/Jellybris` (p. ej. `~/Documentos/Jellybris` o `~/Documents/Jellybris`); si no hay `user-dirs.dirs`, `$XDG_DOCUMENTS_DIR` o `~/Documents/Jellybris` | Ajustes → Library → Change folder (`libraryPath` en prefs) |
| Temporales / actualizaciones | `$TMPDIR` o `/tmp` | `TMPDIR` |
| Caché | `$XDG_CACHE_HOME/com.amaru221.jellybris` (`~/.cache/...`) | `XDG_CACHE_HOME` |

Notas:

- `XDG_*` solo se aceptan si son rutas absolutas; si faltan o son relativas se
  usan los valores por defecto bajo `$HOME`.
- La biblioteca se crea automáticamente al resolverla; cambiarla desde Ajustes
  no mueve las descargas existentes.
- En el bundle, el ejecutable está en `Jellybris-Linux-x64/jellybris`.

## Extracción RAR/CBR (D-07)

- Jellybris empaqueta **7-Zip 26.06 para Linux x64** como `7zz`:
  - repositorio: `linux/tools/7zz` + `linux/tools/7zz-License.txt`,
  - instalado por CMake en `<bundle>/data/tools/7zz` con permisos de ejecución.
- `ArchiveExtractor` busca, en este orden: `<exe>/data/tools/7zz`,
  `<exe>/tools/7zz`, `linux/tools/7zz` (cuando se ejecuta desde el repo) y
  `7zz`/`7z` del `PATH`.
- ZIP/CBZ se extraen en Dart (`package:archive`) con protección *zip-slip*; no
  requieren herramientas del sistema.
- No hace falta instalar `7zip` del sistema para RAR/CBR; el `7zip` 23.01 de
  Ubuntu 24.04 no extrae RAR5 de WinRAR 7.x y por eso se incluye `7zz`.

## Credenciales y keyring

- `SecureStorageService` usa `flutter_secure_storage` →
  `flutter_secure_storage_linux`, que guarda la sesión en el **Secret Service**
  de D-Bus (libsecret: `gnome-keyring`, `kwallet`, etc.).
- En compilación se necesita `libsecret-1-dev` (incluido en la imagen Docker
  `jellybris-linux-dev:3.50.3`).
- En runtime se necesita un proveedor Secret Service activo. Si no está
  disponible, `login.dart` registra el aviso y continúa con el almacenamiento
  local de la app (preferencias/Isar); la sesión y las anotaciones siguen
  funcionando offline.
- No se almacenan contraseñas en texto plano fuera de los mecanismos de la app
  (prefs/Isar) cuando no hay keyring.

## Diálogo nativo de carpetas

- Ajustes → Library → Change folder usa `file_selector` →
  `file_selector_linux`, que abre el selector GTK 3 nativo del escritorio.
- En entornos sin portal/GTK (por ejemplo SSH sin `DISPLAY`) el diálogo no está
  disponible; se puede configurar `libraryPath` en las preferencias o usar una
  sesión gráfica.

## Audio

- Audiolibros y audio de acompañamiento usan `audioplayers` →
  `audioplayers_linux` (GStreamer).
- En compilación: `libgstreamer1.0-dev`, `libgstreamer-plugins-base1.0-dev`,
  `libasound2-dev` (ya en la imagen Docker).
- En runtime: GStreamer y sus plugins base/good instalados en el sistema.

## Dependencias del sistema para ejecutar el bundle

En Ubuntu 24.04 (o derivada) instala al menos:

```bash
sudo apt-get install -y \
  libgtk-3-0 libsecret-1-0 libjsoncpp25 liblzma5 \
  libgstreamer1.0-0 gstreamer1.0-plugins-base gstreamer1.0-plugins-good \
  libcurl4t64
```

- `libsecret-1-0` es necesario para el keyring (si falta, la app arranca pero
  sin almacén seguro).
- `gstreamer1.0-plugins-base/good` son necesarios para reproducir audio.
- El binario `7zz` va incluido en el bundle y no depende de `7zip` del sistema.
- Para PDF (`pdfrx`) la librería PDFium va incluida por el plugin; no requiere
  paquetes extra del sistema.

## Estado de verificación

- Compilación y tests automatizados: `flutter build linux --release` y
  `flutter test` en Docker Ubuntu 24.04 (`jellybris-linux-dev:3.50.3`).
- Rutas XDG: pruebas unitarias en `test/xdg_paths_test.dart` (overrides,
  defaults, `user-dirs.dirs`).
- Extracción RAR con `7zz`: prueba de `ArchiveExtractor.extractRar`.
- Runtime gráfico real (ventana, keyring, diálogo GTK, audio GStreamer) queda
  para **E5-T9 (validación extremo a extremo en Linux)**.
- Empaquetado Linux (E5-T7, D-09): `scripts/package_linux.sh` genera
  `dist/Jellybris-Linux-x64.tar.gz` y `dist/jellybris_<versión>_amd64.deb` con
  checksums SHA-256; ver `docs/linux-packaging.md`.

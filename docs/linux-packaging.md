# Empaquetado Linux (E5-T7)

Jellybris se distribuye en Linux x64 en dos formatos complementarios
(**D-09: combinación `tar.gz` portable + `.deb`**):

| Artefacto | Contenido | Instalación |
| --- | --- | --- |
| `dist/Jellybris-Linux-x64.tar.gz` | Bundle release portable con `jellybris`, `lib/`, `data/` (incluye `data/tools/7zz`), icono, `.desktop`, docs y scripts `install.sh` / `uninstall.sh`. | Descomprimir y ejecutar `./Jellybris-Linux-x64/jellybris` o `./install.sh` para una instalación por usuario. |
| `dist/jellybris_<versión>_amd64.deb` | Paquete Debian/Ubuntu con la app en `/opt/jellybris`, enlace `/usr/bin/jellybris`, `.desktop` en `/usr/share/applications`, iconos en `/usr/share/icons/hicolor` y docs en `/usr/share/doc/jellybris`. | `sudo apt install ./jellybris_<versión>_amd64.deb` o `sudo dpkg -i ...`. |

Cada artefacto tiene su checksum SHA-256 (`<archivo>.sha256`, formato
`<hash>  <archivo>`). El actualizador in-app de Linux usa el `.tar.gz`
portable (o un AppImage si en el futuro se publica); el `.deb` se actualiza
con el gestor de paquetes.

## Compilar y empaquetar

El script `scripts/package_linux.sh` compila el bundle release y genera ambos
paquetes y sus checksums en `dist/` (ignorado por Git):

```bash
# En Linux con Flutter 3.50.3 (o dentro del contenedor Docker de desarrollo)
bash scripts/package_linux.sh

# Si el bundle ya está compilado en build/linux/x64/release/bundle
bash scripts/package_linux.sh --skip-build
```

En Windows se usa la imagen Docker `jellybris-linux-dev:3.50.3`:

```powershell
docker run --rm -v "${PWD}:/workspace" -w /workspace jellybris-linux-dev:3.50.3 `
  bash -lc "chmod +x linux/tools/7zz scripts/*.sh && bash scripts/package_linux.sh"
```

Para una compilación limpia sin reutilizar artefactos de builds anteriores:

```powershell
docker run --rm -v "${PWD}:/workspace" -w /workspace jellybris-linux-dev:3.50.3 `
  bash -lc "rm -rf build dist && chmod +x linux/tools/7zz scripts/*.sh && flutter pub get && flutter test && bash scripts/package_linux.sh"
```

Versión del paquete: se lee de `pubspec.yaml` (`version: 2.5.3+15` →
`jellybris_2.5.3+15_amd64.deb`). Para publicar una versión nueva basta con
actualizar `pubspec.yaml`.

## Instalación portable (tar.gz)

```bash
tar -xzf Jellybris-Linux-x64.tar.gz
cd Jellybris-Linux-x64

# Opción A: ejecutar directamente
./jellybris

# Opción B: instalar por usuario
./install.sh
```

`install.sh` copia el bundle a `~/.local/opt/jellybris` (configurable con
`JELLYBRIS_PREFIX`), crea el enlace `~/.local/bin/jellybris` (configurable con
`JELLYBRIS_BIN_DIR`), instala el `.desktop` en
`${XDG_DATA_HOME:-~/.local/share}/applications/com.amaru221.jellybris.desktop`
y los iconos en `${XDG_DATA_HOME:-~/.local/share}/icons/hicolor/`. No necesita
permisos de administrador.

`uninstall.sh` elimina el lanzador, el `.desktop`, los iconos y
`~/.local/opt/jellybris`, pero conserva la biblioteca descargada y los datos de
usuario. `./uninstall.sh --purge` elimina además la base de datos local
(`~/.local/share/com.amaru221.jellybris`) y la caché.

## Instalación .deb

```bash
sudo apt install ./jellybris_2.5.3+15_amd64.deb
# o, si no hay red para resolver dependencias:
sudo dpkg -i jellybris_2.5.3+15_amd64.deb
sudo apt-get -f install
```

- Binario: `/opt/jellybris/jellybris` y enlace `/usr/bin/jellybris`.
- Escritorio: `/usr/share/applications/com.amaru221.jellybris.desktop`.
- Iconos: `/usr/share/icons/hicolor/192x192/apps/jellybris.png` y
  `/usr/share/icons/hicolor/512x512/apps/jellybris.png`.
- Datos de usuario y anotaciones: se guardan en los directorios XDG del
  usuario (ver `linux-platform.md`), nunca en `/opt` ni en el paquete.
- El archivo `7zz` se instala en `/opt/jellybris/data/tools/7zz` con permisos
  de ejecución (D-07), por lo que no hace falta instalar `7zip`.

Dependencias declaradas en `DEBIAN/control`:

- `Depends`: `libc6`, `libgcc-s1`, `libstdc++6`, `libgtk-3-0` (o
  `libgtk-3-0t64`), `libsecret-1-0`, `liblzma5`, `libjsoncpp25` (o
  `libjsoncpp24`), `libcurl4t64` (o `libcurl4`).
- `Recommends`: `libgstreamer1.0-0`, `gstreamer1.0-plugins-base`,
  `gstreamer1.0-plugins-good`, `libasound2t64` (o `libasound2`) para audio.

Para desinstalar:

```bash
sudo apt remove jellybris
# o
sudo dpkg -r jellybris
```

Los datos del usuario no se borran al desinstalar el paquete.

## Verificar los artefactos

```bash
cd dist
sha256sum -c Jellybris-Linux-x64.tar.gz.sha256
sha256sum -c jellybris_*_amd64.deb.sha256
dpkg-deb -I jellybris_*_amd64.deb
dpkg-deb -c jellybris_*_amd64.deb | head
tar -tzf Jellybris-Linux-x64.tar.gz | head
```

Comprobación de humo del bundle (sin abrir ventana, dentro de una imagen
Ubuntu 24.04 con las dependencias instaladas):

```bash
test -x ./Jellybris-Linux-x64/jellybris
test -x ./Jellybris-Linux-x64/data/tools/7zz
```

## CI Linux (E5-T8)

El job `linux` de `.github/workflows/ci.yml` se ejecuta en `ubuntu-latest` con
Flutter 3.50.3: instala las dependencias de compilación/runtime Linux, ejecuta
`flutter analyze lib --no-fatal-infos --no-fatal-warnings`, `flutter test`,
`flutter build linux --release`, `scripts/package_linux.sh --skip-build`, un
smoke test de arranque con `xvfb-run` (`timeout 10s`, éxito si el proceso sigue
vivo) y publica el artifact `Jellybris-Linux-x64` con el `.tar.gz`, el `.deb` y
sus `.sha256`.

## Decisión D-09

**Opción D — combinación: `tar.gz` portable + `.deb`.**

- El `tar.gz` mantiene compatibilidad con el actualizador in-app existente
  (`Jellybris-Linux-x64.tar.gz`) y funciona en cualquier distribución x64 sin
  gestor de paquetes.
- El `.deb` cubre Ubuntu/Debian (el entorno de referencia es Ubuntu 24.04)
  con integración de escritorio, iconos, documentación y dependencias
  declaradas.
- AppImage queda descartado por ahora: el updater ya lo contempla si se
  publicara en el futuro, pero añade un formato extra que mantener.

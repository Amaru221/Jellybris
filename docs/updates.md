# Actualizaciones in-app (GitHub Releases)

Jellybris comprueba si hay una versión nueva en
`https://github.com/Amaru221/Jellybris/releases` y permite actualizar desde la
propia aplicación en Windows, Linux, Android, macOS e iOS.

## Comportamiento

- **Al abrir la aplicación** se consulta la última release estable de GitHub
  (con 2 s de retraso para no bloquear el arranque). Si hay una versión más
  reciente se muestra el aviso **New version available** con las notas de la
  release y los botones `Update now`, `GitHub`, `Later` y `Skip this version`.
- El aviso se puede desactivar en **Settings → Updates** (interruptor
  `Notify me when a new version is available`). `Skip this version` guarda la
  versión omitida en `SharedPreferences` (`updateSkippedVersion`) y no vuelve a
  avisar de esa misma versión (una versión posterior sí vuelve a avisar).
- **Settings → Updates** muestra la versión instalada y el estado, con el botón
  `Check for updates` para consultar GitHub manualmente en cualquier momento.
- Las comprobaciones automáticas reutilizan la última respuesta de GitHub
  durante 30 minutos (`updateCacheJson` / `updateCacheTime`) para respetar el
  límite de peticiones de la API pública. Las comprobaciones manuales siempre
  consultan la red.
- La comparación de versiones es SemVer (`v2.1.0` > `2.0.0`; una pre-release
  es anterior a la versión estable equivalente). La versión instalada se lee
  con `package_info_plus` (la de `pubspec.yaml`).

Código principal:

- `lib/services/update_service.dart`: API de GitHub, comparación de versiones,
  selección de asset por plataforma y verificación SHA-256.
- `lib/services/update_installer.dart`: descarga e instalación por plataforma.
- `lib/providers/updateProvider.dart`: estado global (`UpdateChangeNotifier`).
- `lib/widgets/updateDialog.dart`: diálogo de aviso/actualización.
- `lib/main.dart`: comprobación al arrancar.
- `lib/screens/MainScreens/settingsScreen.dart`: sección **Updates**.

## Nombres de assets en la release

La release debe publicar el paquete de cada plataforma con estos nombres (la
selección no distingue mayúsculas/minúsculas):

| Plataforma | Asset | Instalación |
| --- | --- | --- |
| Windows | `Jellybris-Windows-x64.zip` | Automática: se extrae y un script de PowerShell espera a que salga la app, copia los archivos sobre la carpeta de instalación con `robocopy` y la reinicia. |
| Windows (instalador manual) | `Jellybris-Setup-Windows-x64.exe` | Manual: instalador autónomo con la app integrada; instala en `%LOCALAPPDATA%\Programs\Jellybris`, crea accesos directos, incluye `Uninstall-Jellybris.exe` y registra Jellybris en Configuración → Aplicaciones (Add/Remove Programs). El actualizador automático sigue usando el ZIP. |
| Android | `Jellybris-Android.apk` | Automática: se descarga el APK y se abre el instalador del sistema (`REQUEST_INSTALL_PACKAGES` + `FileProvider`). |
| Linux (AppImage) | `Jellybris-Linux-x64.AppImage` | Automática: sustituye el AppImage en ejecución (`$APPIMAGE`) y lo reinicia. |
| Linux (portable) | `Jellybris-Linux-x64.tar.gz` | Automática: extrae el bundle, intercambia la carpeta de instalación y reinicia el ejecutable. |
| macOS | `Jellybris-macOS-<arch>.zip` o `.dmg` | Automática: reemplaza `Jellybris.app` y lo vuelve a abrir. |
| iOS | — | No permite autoinstalación: se abre la página de la release en GitHub (App Store/TestFlight llegará con E3-T5 y la publicación iOS). |

- La verificación **SHA-256 es obligatoria**: cada release debe publicar
  `<asset>.sha256` (formato `<hash>  <archivo>` o solo el hash) para el asset
  instalable. Si falta, no se puede descargar o no coincide con el paquete
  descargado, la instalación se cancela (fail-closed) y se borra el archivo
  descargado.
- El actualizador solo acepta URLs `https://` (salvo el mock local de
  desarrollo en loopback) y valida que los ZIP/TAR no contengan rutas
  absolutas, unidades de disco ni segmentos `..` antes de extraer. Los
  scripts de reemplazo guardan una copia de respaldo y la restauran si falla
  la copia/instalación.
- Los scripts `scripts/package_windows.ps1` / `scripts/package_linux.sh`
  generan `dist/Jellybris-Windows-x64.zip`, `dist/Jellybris-Setup-Windows-x64.exe`
  y sus `.sha256`.

Si la release no incluye un asset instalable para la plataforma actual, el
diálogo lo indica y el botón principal abre la página de la release en GitHub.
En Linux solo se considera instalable el `.AppImage` cuando la app se ejecuta
como AppImage; en caso contrario se busca el `.tar.gz`.

## Permisos y requisitos

- **Windows**: la carpeta de instalación debe ser escribible por el usuario
  (instalación por usuario en `%LOCALAPPDATA%\Programs\Jellybris`). Si no lo
  es, se muestra un error y se sugiere descargar manualmente desde GitHub.
- **Android**: la actualización debe estar firmada con la misma clave que la
  app instalada. El APK de release debe publicarse con la clave de release
  (`android/key.properties`); un APK debug solo actualiza instalaciones debug.
  La primera vez Android pedirá permitir la instalación de apps desconocidas
  para Jellybris; el actualizador abre esa pantalla y luego se puede reintentar.
- **Linux**: la carpeta del AppImage o la carpeta padre del bundle deben ser
  escribibles. En instalaciones del sistema (p. ej. `/opt`) hace falta usar el
  gestor de paquetes o descargar manualmente.
- **iOS**: solo se abre GitHub; la actualización real depende de App Store o
  TestFlight.
- **macOS**: `Jellybris.app` debe estar en una carpeta escribible (por ejemplo
  `~/Applications` o `/Applications` con permisos).

## Pruebas y depuración

La URL base de la API se puede cambiar en tiempo de compilación para probar
contra un servidor local que imite la API de GitHub:

```powershell
flutter build windows --release --dart-define=JELLYBRIS_UPDATE_API_BASE=http://127.0.0.1:8099
```

`test/update_service_test.dart` cubre comparación de versiones, selección de
assets, parseo/errores de la API, descarga con SHA-256, caché, aviso de inicio
y estados de instalación usando un servidor HTTP local. `test/update_dialog_test.dart`
cubre el diálogo (notas, `Update now`, `Skip this version`).

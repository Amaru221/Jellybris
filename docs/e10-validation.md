# Validación y cierre de la Etapa 10 (E10-T13)

## Validación automatizada completada (2026-12-20)

- `flutter analyze lib --fatal-warnings --no-fatal-infos`: **exit 0**
  (0 errores, 0 warnings; infos de estilo no fatales).
- `flutter test`: **465/465 en verde**.
- Suites de regresión añadidas durante la Etapa 10:
  - `test/tls_policy_test.dart` y `test/update_security_test.dart` (TLS acotado,
    URLs externas, zip-slip, saneado de cabeceras de cola).
  - `test/update_installer_test.dart` (fail-closed sin SHA-256, hash
    incorrecto, zip-slip con hash válido).
  - `test/download_manager_profiles_test.dart` (descargas simultáneas y
    secuenciales de dos perfiles, cambio de perfil a mitad de descarga).
  - `test/download_manager_state_test.dart` (pausa/fallo persistentes,
    cancelación durante extracción sin huérfanos).
  - `test/shared_download_cache_test.dart` (20 referencias concurrentes,
    refs corruptas/ausentes, validación de archivos, `removeProfile`).
  - `test/offline_reader_lifecycle_test.dart` (listener cancelado, refresco
    conservando estado, transición online, mensaje sin contenido).
  - `test/profile_switch_coordination_test.dart` (espera de sync en vuelo y
    coordinación de descargas/controladores al cambiar de perfil).
  - `test/localization_complete_test.dart` (paridad de claves en 39 locales,
    es/en/fr y widget offline localizado).
  - `test/error_handling_test.dart` (sonda TCP local, botón Conectar, estado
    de error de sync, fallo de escritura en descarga).
  - `test/reader_sync_lifecycle_test.dart` (ciclo de vida común de lectores).

## Pendientes externos (no bloquean en código)

Estos puntos requieren infraestructura que no está disponible en este entorno
y quedan registrados como pendientes externos, sin marcar la Etapa 10 como
incompleta en código:

1. **Validación E2E contra Jellyfin 12.4 real (E4-T12/E5-T9):**
   - El daemon Docker local no está operativo y la imagen
     `jellyfin/jellyfin:12.4.0` no está disponible en el registro usado.
   - Cuando exista un Jellyfin 12.4 accesible: instalar el plugin Jellybris
     `0.2.4.0`, iniciar sesión desde Jellybris, abrir un libro, crear
     anotaciones/subrayados/marcadores, cambiar progreso y favoritos, crear
     un segundo perfil y verificar aislamiento y sincronización entre ambos;
     probar modo degradado desactivando el plugin.
   - Validar también un servidor Jellyfin autoalojado con certificado
     autofirmado activando el interruptor de login, y otro por `http://` en
     LAN.
2. **Runtime gráfico real Windows/Linux (E5-T9):**
   - En Windows: abrir un EPUB con WebView2 (Epub.js, selección, TTS,
     transiciones), un PDF con `pdfrx`, un CBZ/CBR con 7-Zip y un audiolibro;
     comprobar WebView2, audio y bandeja.
   - En Linux (Docker/Ubuntu con Xvfb o escritorio): lector EPUB clásico,
     keyring (`libsecret`), diálogo de archivos GTK, audio y smoke de 10 s.
3. **macOS/iOS (E3-T5):** requieren macOS con Xcode; no hay entorno Apple.

## Comandos de verificación

```powershell
$env:Path = "D:\Personal-D\tools\flutter-sdk\flutter\bin;$env:Path"
flutter analyze lib --fatal-warnings --no-fatal-infos
flutter test
flutter build windows --release
```

```bash
# Linux / Docker (cuando el daemon esté disponible)
docker build -f docker/linux-dev.Dockerfile -t jellybris-linux-dev:3.50.3 docker
docker run --rm -v "${PWD}:/workspace" -w /workspace jellybris-linux-dev:3.50.3 \
  bash -lc "flutter pub get && flutter test && flutter build linux --release"
```

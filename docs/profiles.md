# Perfiles multiusuario en el mismo dispositivo — E9-T2

Cada cuenta de Jellyfin guardada en el dispositivo tiene su propio perfil con
base de datos Isar, carpeta de descargas, credenciales y preferencias aisladas.

## Estructura en disco

```text
<datos de la app>/
  profiles/
    <profileId>/default.isar      # biblioteca, anotaciones, progreso, estudio...
<Documentos>/Jellybris/shared_downloads/
  <serverKey>/<entryId>/          # archivos descargados UNA sola vez por dispositivo
  .refs.json                      # referencias de qué perfiles usan cada libro
```

### Caché de descargas compartida

- Los archivos físicos descargados viven una sola vez en
  `shared_downloads/<serverKey>/<entryId>/` (configurable globalmente desde
  **Configuración → Sistema → Carpeta compartida de descargas**).
- Cada perfil mantiene su propia entrada en Isar (`Entry.downloaded`,
  `folderPath`, `filePath`, progreso, anotaciones), así que sigue viendo solo
  su biblioteca y su estado de descarga.
- Si otro perfil del mismo dispositivo quiere el mismo libro, `DownloadScreen`
  detecta la copia en la caché compartida y la marca como descargada sin volver
  a descargarla.
- Al borrar una descarga desde un perfil se elimina solo su referencia; el
  archivo físico se borra cuando el último perfil que lo usa lo elimina
  (`.refs.json`).
- Al abrir un perfil, `ProfileManager.openActiveDatabase` migra sus descargas
  heredadas (de `profiles/<id>/` o de la carpeta antigua) a la caché compartida
  y deduplica copias repetidas entre perfiles.

- `profileId` es un hash SHA-1 estable de `servidor|UserId` (`p_<16 hex>`).
- Las credenciales de cada perfil se guardan en el almacén seguro del sistema
  con prefijo `profile:<profileId>:` (además del registro de perfiles).
- Las preferencias con ámbito de usuario se guardan como instantánea dentro del
  registro de perfiles en `SharedPreferences` (`jellybris.profiles.registry`).
  Al cambiar de perfil se restauran las preferencias del perfil destino y se
  conservan las credenciales/ajustes globales del dispositivo.

## Migración desde el perfil único

En el primer arranque con esta versión, `ProfileManager.initialize`:

1. Detecta la sesión existente en `SharedPreferences`.
2. Crea el primer perfil con la carpeta de biblioteca actual (sin perder
   descargas) y guarda una instantánea de sus preferencias.
3. Mueve los archivos `default.isar*` de la raíz de datos a
   `profiles/<profileId>/` antes de abrir Isar.
4. Conserva la sesión, ajustes y todos los datos existentes.

## Cambio rápido de perfil

**Configuración → Perfiles y cambio de cuenta**:

- Lista de perfiles guardados con indicador de perfil activo.
- Tocar otro perfil (o **Cambiar a este perfil**) usa
  `ProfileSwitchCoordinator` (E10-T8): pausa las descargas activas del perfil
  anterior, cancela timers/listeners y espera a que terminen las
  sincronizaciones en curso de anotaciones, progreso y ajustes del lector
  antes de cerrar Isar; después restaura preferencias/credenciales, abre la
  base aislada del nuevo perfil, reinicia los controladores con estado limpio
  y vuelve a la pantalla principal sin pedir contraseña.
- **Añadir otro perfil** abre el login de Jellyfin; al autenticarse se crea o
  activa el perfil correspondiente.
- **Renombrar** y **Quitar perfil** (los perfiles inactivos pueden eliminarse
  junto con su base de datos local).

## Aislamiento

- Biblioteca, colecciones, descargas, progreso, anotaciones, tarjetas de
  estudio, ajustes del lector, idioma/tema y cursores de sincronización quedan
  dentro del perfil activo.
- El cierre de sesión (`Sign out`) limpia solo la sesión del perfil activo.
- `ProfileManager` expone `resetForTests()` y `profileLibraryRootOverride`
  para pruebas deterministas de migración y aislamiento.

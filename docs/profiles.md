# Perfiles multiusuario en el mismo dispositivo — E9-T2

Cada cuenta de Jellyfin guardada en el dispositivo tiene su propio perfil con
base de datos Isar, carpeta de descargas, credenciales y preferencias aisladas.

## Estructura en disco

```text
<datos de la app>/
  profiles/
    <profileId>/default.isar      # biblioteca, anotaciones, progreso, estudio...
<Documentos>/Jellybris/profiles/<profileId>/   # descargas por defecto de perfiles nuevos
```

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
- Tocar otro perfil (o **Cambiar a este perfil**) cierra Isar, restaura sus
  preferencias y credenciales, abre su base de datos aislada y vuelve a la
  pantalla principal sin pedir contraseña.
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

# Sistema de logros (Etapa 10)

Documentación técnica del sistema de logros de Jellybris implementado el 2026-12-20.

## Resumen

- **87 tarjetas**: 80 logros base del diseño + 4 tarjetas de la Etapa 10 (`notas-creadas`, `diccionario-buscas`, `wikipedia-buscas`, `tts-uso`) + 3 tarjetas de descargas/offline (`primer-libro-descargado`, `biblioteca-portatil`, `lector-sin-red`).
- **29 iconos WebP** en `assets/badges/`: 13 imágenes base + 13 iconos propios (`completista`, `critico-bolsillo`, `notas-creadas`, `diccionario-buscas`, `wikipedia-buscas`, `tts-uso`, `archivero`, `aniversario`, `cazador-pendientes`, `reencuentro`, `ladrillo-domado`, `monstruo-tinta`, `bocado-rapido`) + 3 de descargas/offline (`primer-libro-descargado`, `biblioteca-portatil`, `lector-sin-red`).
- **Plugin recomendado:** `Jellyfin.Plugin.Jellybris 0.2.5.0` (whitelist de los GUIDs globales de logros y valoraciones).
- **5 rarezas estáticas** (`common`, `uncommon`, `rare`, `epic`, `legendary`) con geometría y marco propios (`circle`, `bevel`, `octagon`, `shield`, `laurel`). Familia de marco aprobada por rareza (2026-12-20): **Común → Heráldico**, **Poco común → Radiante**, **Raro → Cristal**, **Épico → Arcano**, **Legendario → Radiante** con toda la ornamentación legendaria (rayos, aura fuerte, orbes y partículas).
- **Contador + barra de progreso** en cada tarjeta (`X de Y` hacia la fase activa).
- **Logros multiphase** (6 tarjetas): `critico-bolsillo` (1/5/10 valoraciones), `oido-atento` y `vineta-vineta` (1/5/10/50), `notas-creadas`, `diccionario-buscas` y `wikipedia-buscas` (1/5/10/25/50). Las fases futuras aparecen bloqueadas con candado.
- **Por perfil**: todo el estado vive en la base Isar del perfil activo y las Preferencias del perfil.
- **Sincronización por Client Data Blobs** con dos GUIDs globales reservados:
  - `achievementsGlobalItemId = b7c2f1a4-3e5d-4a6b-8c9d-0e1f2a3b4c5d`
  - `ratingsGlobalItemId = c8d3e2b5-4f6a-4b7c-9d0e-1f2a3b4c5d6e`

## Catálogo y reglas

- Catálogo tipado en `lib/data/achievements_catalog.dart`; modelos en `lib/models/achievement.dart`.
- Cada definición declara `metricKey` y una o varias fases con objetivo y rareza. El evaluador (`AchievementService`) construye una instantánea de métricas locales y desbloquea fases de forma idempotente y monotónica (un desbloqueo sincronizado nunca se revierte).
- Las métricas derivan de:
  - `Entry` (progreso, tipo, favorito, valoración, año, géneros, idioma, serie, autores y países de autor).
  - `Folder` (colecciones), `BookAnnotation` activas (citas/subrayados y notas).
  - Historial local de actividad: `ReadingSessionLocal`, `ReadingDailyStats`, `BookReadingHistory`, `AchievementCounter`.
  - Estadísticas del plugin (`seedReadingSecondsTotal`, `seedBestStreakDays`) como semilla opcional.
- Reglas destacadas:
  - **Notas**: anotaciones activas `kind == note` o con texto en `note`.
  - **Citas/subrayados**: anotaciones activas con `selectedText` no vacío.
  - **Diccionario / Wikipedia**: búsquedas exitosas desde `LookupDialog`.
  - **Lectura en voz alta (TTS)**: `TtsController.speakText` inicia una reproducción correctamente (`ttsStarted`).
  - **Crítico de bolsillo**: valoraciones del usuario guardadas en `Entry.rating` desde `EditScreen` (no cuentan las valoraciones comunitarias importadas de Jellyfin).
  - **País del autor**: `ProductionLocations` del ítem Person de Jellyfin, cacheado en `SharedPreferences` (`achievementAuthorCountries:v1`). Si no existe, ese autor no suma.
  - **Sin remordimientos**: detecta un reinicio de progreso (>0 % y <100 % → 0 %).
  - **Minimalista**: 7 días consecutivos con 0 libros activos registrados (no se desbloquea en una instalación nueva sin historial).
  - **Primer libro descargado / Biblioteca portátil**: cuentan entradas con `downloaded == true` (1 y 10 respectivamente).
  - **Lector sin red**: contador `offlineSessions`, incrementado al cerrar una sesión iniciada sin conectividad/servidor y que no recuperó conexión durante la lectura.
  - **Completista**: cuenta tarjetas con todas sus fases completadas (excluyéndose a sí mismo).

## Persistencia Isar (por perfil)

Registradas en `profileSchemas` (`lib/services/profile_manager.dart`):

- `AchievementRecord`: fases completadas, valor, fechas de desbloqueo/notificación, `pinned`/`pinnedOrder`, `dirty`/`lastSyncedAt`.
- `ReadingSessionLocal`: sesiones de lectura locales (funcionan sin Jellyfin ni plugin).
- `ReadingDailyStats`: agregado diario local (segundos, páginas, sesiones, franjas horarias, flags de domingo/sábado/lunes, libros activos al final).
- `BookReadingHistory`: por libro (primer inicio, último progreso, finalizaciones, formatos, géneros, idioma, países de autor, serie, año).
- `AchievementCounter`: contadores monotónicos.

Las valoraciones del usuario se guardan además en `SharedPreferences` bajo `achievementRatings:v1` para sincronizarlas por blob.

## Flujo de lectura y popup de celebración

- `ReadingSessionTracker` registra la sesión local siempre (inicio, heartbeat y fin) además del envío opcional al plugin.
- `ReadingSyncController.onProgressChanged` notifica a `AchievementService.onProgressChanged` para actualizar páginas, historial, finalizaciones, resets y formatos.
- Mientras hay una sesión de lectura activa, los desbloqueos se **difieren**. Al cerrar cualquier lector (`dispose` → `ReadingSessionTracker.endSession`), se evalúan y se encolan como celebraciones.
- `AchievementCelebrationHost` (en `MaterialApp.builder`) muestra un popup estilo Reddit con el medallón animado, confeti/brillo, texto «¡Logro desbloqueado!» o «¡Fase X de Y desbloqueada!», cola de pendientes, auto-cierre, cierre táctil, `Semantics(liveRegion)` y respeto a `MediaQuery.disableAnimations`.

## Expositor en Cuenta

- `AchievementsShowcase` está integrado en **Configuración → Cuenta** (`SettingsScreen`) y funciona en local aunque falle la carga del plugin.
- Muestra resumen `X de 87 logros`, barra global, 6 ranuras (por defecto los últimos desbloqueados; se pueden fijar/desfijar hasta 6 y se sincronizan en el blob) y el botón «Ver todos los logros» que abre `AchievementsScreen`.

## Metadatos Jellyfin

- `Entry` ampliado con `authors`, `authorIds`, `authorCountries`, `genres`, `language`, `seriesName`.
- `fetchBooks.dart` solicita `Genres`, `People`, `ProductionLocations` y `Studios`, mapea autores/géneros/idioma/serie y enriquece países de autor en segundo plano desde el ítem Person.
- Al refrescar la biblioteca se conserva la valoración propia del usuario si existe en `achievementRatings:v1`.

## Sincronización y plugin

- Cliente: `lib/services/achievement_sync_service.dart` implementa push/pull/merge monotónico para logros y para valoraciones, con `dirty`/`updatedAt` en Preferencias, comparación canónica y modo degradado.
- El plugin externo `Jellyfin.Plugin.Jellybris` debe añadir los dos GUIDs reservados a la lista blanca de `BlobsController` (GET/PUT/batch sin ítem de biblioteca) en una release posterior a `0.2.4.0`. Hasta entonces el cliente guarda todo en local y reintenta sin bloquear la app.

## Pruebas

`test/achievements_test.dart` cubre: catálogo (87 tarjetas/iconos/fases), fases bloqueadas y contador, progreso/sesiones/finalización, TTS/diccionario/Wikipedia/valoraciones, celebraciones diferidas, metadatos, fusión y sincronización push/pull, pantalla de logros, expositor en Cuenta (incluido error offline) y popup de celebración.

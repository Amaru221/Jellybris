// Catalogue of all 87 achievement cards (80 base + 4 Etapa 10 + 3 offline/download).
// Rules are evaluated by `AchievementService` from a metric snapshot keyed by
// `metricKey`; each phase is fulfilled when the metric reaches `target`.

import 'package:jellybris/models/achievement.dart';

const String badgeStreak = 'assets/badges/streak-ribbon-flame.webp';
const String badgeTime = 'assets/badges/time-hourglass-books.webp';
const String badgeVolume = 'assets/badges/volume-stack-magnifier.webp';
const String badgeLaurel = 'assets/badges/events-laurel-seal.webp';
const String badgePhoenix = 'assets/badges/events-phoenix-book.webp';
const String badgeOwl = 'assets/badges/schedule-owl-moon.webp';
const String badgeWings = 'assets/badges/speed-winged-book.webp';
const String badgeWorld = 'assets/badges/explore-world-map.webp';
const String badgeFormats = 'assets/badges/explore-formats.webp';
const String badgeHeadphones = 'assets/badges/explore-headphones.webp';
const String badgeComic = 'assets/badges/explore-comic.webp';
const String badgeNotes = 'assets/badges/habits-check-quill.webp';
const String badgeShield = 'assets/badges/habits-bookmark-shield.webp';
const String badgeCompletista = 'assets/badges/completista.webp';
const String badgeCritico = 'assets/badges/critico-bolsillo.webp';
const String badgeNotas = 'assets/badges/notas-creadas.webp';
const String badgeDiccionario = 'assets/badges/diccionario-buscas.webp';
const String badgeWikipedia = 'assets/badges/wikipedia-buscas.webp';
const String badgeTts = 'assets/badges/tts-uso.webp';
const String badgeArchivero = 'assets/badges/archivero.webp';
const String badgeAniversario = 'assets/badges/aniversario.webp';
const String badgeCazador = 'assets/badges/cazador-pendientes.webp';
const String badgeReencuentro = 'assets/badges/reencuentro.webp';
const String badgeLadrillo = 'assets/badges/ladrillo-domado.webp';
const String badgeMonstruo = 'assets/badges/monstruo-tinta.webp';
const String badgeBocado = 'assets/badges/bocado-rapido.webp';
const String badgePrimerDescarga = 'assets/badges/primer-libro-descargado.webp';
const String badgeBibliotecaPortatil = 'assets/badges/biblioteca-portatil.webp';
const String badgeLectorSinRed = 'assets/badges/lector-sin-red.webp';

AchievementDefinition _one({
  required String id,
  required String title,
  required String description,
  required AchievementCategory category,
  required String icon,
  required String metric,
  required int target,
  required AchievementRarity rarity,
}) =>
    AchievementDefinition(
      id: id,
      title: title,
      description: description,
      category: category,
      icon: icon,
      metricKey: metric,
      phases: [AchievementPhase(target: target, rarity: rarity)],
    );

AchievementDefinition _phased({
  required String id,
  required String title,
  required String description,
  required AchievementCategory category,
  required String icon,
  required String metric,
  required List<int> targets,
  required List<AchievementRarity> rarities,
}) =>
    AchievementDefinition(
      id: id,
      title: title,
      description: description,
      category: category,
      icon: icon,
      metricKey: metric,
      phases: [
        for (var i = 0; i < targets.length; i++)
          AchievementPhase(
            target: targets[i],
            rarity: rarities[i < rarities.length ? i : rarities.length - 1],
          ),
      ],
    );

const _c = AchievementRarity.common;
const _u = AchievementRarity.uncommon;
const _r = AchievementRarity.rare;
const _e = AchievementRarity.epic;
const _l = AchievementRarity.legendary;

final List<AchievementDefinition> achievementsCatalog = <AchievementDefinition>[
  // -------------------------------------------------------------------------
  // 1. Rachas y constancia (14)
  // -------------------------------------------------------------------------
  _one(id: 'racha-2-dias', title: 'Primera chispa', description: 'Mantén una racha de 2 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 2, rarity: _c),
  _one(id: 'racha-3-dias', title: 'Calentando motores', description: 'Mantén una racha de 3 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 3, rarity: _c),
  _one(id: 'racha-5-dias', title: 'Hábito en marcha', description: 'Mantén una racha de 5 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 5, rarity: _c),
  _one(id: 'racha-7-dias', title: 'Semana de tinta', description: 'Mantén una racha de 7 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 7, rarity: _u),
  _one(id: 'racha-10-dias', title: 'Diez días sin soltarlo', description: 'Mantén una racha de 10 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 10, rarity: _u),
  _one(id: 'racha-14-dias', title: 'Dos semanas lectoras', description: 'Mantén una racha de 14 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 14, rarity: _u),
  _one(id: 'racha-20-dias', title: 'Veinte días de vértigo', description: 'Mantén una racha de 20 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 20, rarity: _r),
  _one(id: 'racha-30-dias', title: 'Mes de páginas', description: 'Mantén una racha de 30 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 30, rarity: _r),
  _one(id: 'racha-45-dias', title: 'Mes y medio literario', description: 'Mantén una racha de 45 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 45, rarity: _r),
  _one(id: 'racha-60-dias', title: 'Dos meses de inercia', description: 'Mantén una racha de 60 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 60, rarity: _e),
  _one(id: 'racha-90-dias', title: 'Trimestre de papel', description: 'Mantén una racha de 90 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 90, rarity: _e),
  _one(id: 'racha-100-dias', title: 'Cien días de adicción', description: 'Mantén una racha de 100 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 100, rarity: _e),
  _one(id: 'racha-180-dias', title: 'Medio año entre líneas', description: 'Mantén una racha de 180 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 180, rarity: _l),
  _one(id: 'racha-365-dias', title: 'Vuelta al sol lectora', description: 'Mantén una racha de 365 días leyendo.', category: AchievementCategory.streaks, icon: badgeStreak, metric: 'bestStreakDays', target: 365, rarity: _l),

  // -------------------------------------------------------------------------
  // 2. Volumen y libros terminados (12)
  // -------------------------------------------------------------------------
  _one(id: 'libros-1', title: 'Punto y final', description: 'Completa tu primer libro.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 1, rarity: _c),
  _one(id: 'libros-2', title: 'Dúo dinámico', description: 'Completa 2 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 2, rarity: _c),
  _one(id: 'libros-3', title: 'La tercera es la vencida', description: 'Completa 3 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 3, rarity: _c),
  _one(id: 'libros-5', title: 'Mano llena', description: 'Completa 5 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 5, rarity: _u),
  _one(id: 'libros-12', title: 'Docena cubierta', description: 'Completa 12 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 12, rarity: _r),
  _one(id: 'libros-25', title: 'Veinticinco en el estante', description: 'Completa 25 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 25, rarity: _r),
  _one(id: 'libros-50', title: 'Medio centenar', description: 'Completa 50 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 50, rarity: _e),
  _one(id: 'libros-100', title: 'Club de los cien', description: 'Completa 100 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 100, rarity: _l),
  _one(id: 'libros-250', title: 'Biblioteca propia', description: 'Completa 250 libros.', category: AchievementCategory.volume, icon: badgeVolume, metric: 'booksFinished', target: 250, rarity: _l),
  _one(id: 'libro-600-paginas', title: 'Ladrillo domado', description: 'Termina un libro de más de 600 páginas.', category: AchievementCategory.volume, icon: badgeLadrillo, metric: 'longestBookPages', target: 601, rarity: _r),
  _one(id: 'libro-1000-paginas', title: 'Monstruo de tinta', description: 'Termina un libro de más de 1000 páginas.', category: AchievementCategory.volume, icon: badgeMonstruo, metric: 'longestBookPages', target: 1001, rarity: _e),
  _one(id: 'libro-corto', title: 'Bocado rápido', description: 'Termina un libro de menos de 120 páginas.', category: AchievementCategory.volume, icon: badgeBocado, metric: 'shortBookFinished', target: 1, rarity: _u),

  // -------------------------------------------------------------------------
  // 3. Páginas y tiempo acumulado (10)
  // -------------------------------------------------------------------------
  _one(id: 'paginas-1000', title: 'Primer millar', description: 'Acumula 1.000 páginas leídas.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'pagesTotal', target: 1000, rarity: _c),
  _one(id: 'paginas-5000', title: 'Cinco mil hojas', description: 'Acumula 5.000 páginas leídas.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'pagesTotal', target: 5000, rarity: _u),
  _one(id: 'paginas-10000', title: 'Bosque talado', description: 'Acumula 10.000 páginas leídas.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'pagesTotal', target: 10000, rarity: _r),
  _one(id: 'paginas-50000', title: 'Océano de papel', description: 'Acumula 50.000 páginas leídas.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'pagesTotal', target: 50000, rarity: _l),
  _one(id: 'tiempo-1h', title: 'Hora punta', description: 'Acumula 1 hora de lectura total.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'readingSecondsTotal', target: 3600, rarity: _c),
  _one(id: 'tiempo-8h', title: 'Jornada laboral', description: 'Acumula 8 horas de lectura total.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'readingSecondsTotal', target: 8 * 3600, rarity: _c),
  _one(id: 'tiempo-24h', title: 'Fin de semana largo', description: 'Acumula 24 horas de lectura total.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'readingSecondsTotal', target: 24 * 3600, rarity: _u),
  _one(id: 'tiempo-168h', title: 'Semana entera', description: 'Acumula 168 horas de lectura total.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'readingSecondsTotal', target: 168 * 3600, rarity: _r),
  _one(id: 'tiempo-1000h', title: 'Mil horas de vuelo', description: 'Acumula 1.000 horas de lectura total.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'readingSecondsTotal', target: 1000 * 3600, rarity: _l),
  _one(id: 'velocidad-crucero', title: 'Velocidad crucero', description: 'Lee 50 páginas en un solo día.', category: AchievementCategory.pagesTime, icon: badgeTime, metric: 'maxPagesInDay', target: 50, rarity: _u),

  // -------------------------------------------------------------------------
  // 4. Horarios y ritmos (10)
  // -------------------------------------------------------------------------
  _one(id: 'buho-nocturno', title: 'Búho nocturno', description: 'Lee entre las 00:00 y las 04:00.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'readIn00to04', target: 1, rarity: _c),
  _one(id: 'madrugador-tinta', title: 'Madrugador de tinta', description: 'Lee entre las 05:00 y las 07:00.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'readIn05to07', target: 1, rarity: _c),
  _one(id: 'cafe-capitulos', title: 'Café y capítulos', description: 'Lee entre las 07:00 y las 09:00.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'readIn07to09', target: 1, rarity: _c),
  _one(id: 'pausa-mediodia', title: 'Pausa del mediodía', description: 'Lee entre las 13:00 y las 15:00.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'readIn13to15', target: 1, rarity: _c),
  _one(id: 'tarde-lluvia', title: 'Tarde de lluvia', description: 'Lee en una sesión de tarde (17:00–20:00).', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'readIn17to20', target: 1, rarity: _c),
  _one(id: 'desconexion-total', title: 'Desconexión total', description: 'Lee después de las 22:00 durante 5 días.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'readAfter22Days', target: 5, rarity: _r),
  _one(id: 'domingo-manta', title: 'Domingo de manta', description: 'Completa una sesión de lectura un domingo.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'readOnSunday', target: 1, rarity: _c),
  _one(id: 'lunes-sin-drama', title: 'Lunes sin drama', description: 'Lee al menos 15 minutos un lunes antes de las 09:00.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'mondayEarlyQualified', target: 1, rarity: _r),
  _one(id: 'atracon-sabado', title: 'Atracón de sábado', description: 'Lee 3 horas en un mismo sábado.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'maxSaturdayReadingSeconds', target: 3 * 3600, rarity: _r),
  _one(id: 'relojero', title: 'Relojero', description: 'Completa 30 sesiones de lectura de al menos 20 minutos.', category: AchievementCategory.schedule, icon: badgeOwl, metric: 'qualifiedSessions', target: 30, rarity: _r),

  // -------------------------------------------------------------------------
  // 5. Velocidad y maratones (8)
  // -------------------------------------------------------------------------
  _one(id: 'de-una-sentada', title: 'De una sentada', description: 'Termina un libro en menos de 24 horas.', category: AchievementCategory.speed, icon: badgeWings, metric: 'booksFinishedIn24h', target: 1, rarity: _r),
  _one(id: 'finde-expres', title: 'Fin de semana exprés', description: 'Termina 2 libros en un mismo fin de semana.', category: AchievementCategory.speed, icon: badgeWings, metric: 'booksFinishedInWeekend', target: 2, rarity: _r),
  _one(id: 'sprint-literario', title: 'Sprint literario', description: 'Lee 100 páginas en un solo día.', category: AchievementCategory.speed, icon: badgeWings, metric: 'maxPagesInDay', target: 100, rarity: _r),
  _one(id: 'sin-pestanear', title: 'Sin pestañear', description: 'Mantén una sesión continua de 2 horas.', category: AchievementCategory.speed, icon: badgeWings, metric: 'maxContinuousSessionSeconds', target: 2 * 3600, rarity: _u),
  _one(id: 'maratoniano', title: 'Maratoniano', description: 'Mantén una sesión continua de 4 horas.', category: AchievementCategory.speed, icon: badgeWings, metric: 'maxContinuousSessionSeconds', target: 4 * 3600, rarity: _e),
  _one(id: 'mes-relampago', title: 'Mes relámpago', description: 'Termina 5 libros en un mismo mes.', category: AchievementCategory.speed, icon: badgeWings, metric: 'maxBooksFinishedInMonth', target: 5, rarity: _e),
  _one(id: 'rafaga-corta', title: 'Ráfaga corta', description: 'Lee 3 días seguidos al menos 60 páginas al día.', category: AchievementCategory.speed, icon: badgeWings, metric: 'consecutiveDays60Pages', target: 3, rarity: _r),
  _one(id: 'freno-mano', title: 'Freno de mano', description: 'Termina un libro que llevabas más de 6 meses a medias.', category: AchievementCategory.speed, icon: badgeWings, metric: 'booksFinishedAfter6Months', target: 1, rarity: _r),

  // -------------------------------------------------------------------------
  // 6. Exploración, géneros y formatos (10)
  // -------------------------------------------------------------------------
  _one(id: 'fuera-de-zona', title: 'Fuera de zona', description: 'Lee un libro de un género que nunca habías leído.', category: AchievementCategory.exploration, icon: badgeWorld, metric: 'newGenreRead', target: 1, rarity: _u),
  _one(id: 'pasaporte-literario', title: 'Pasaporte literario', description: 'Lee autores de 5 países distintos.', category: AchievementCategory.exploration, icon: badgeWorld, metric: 'authorCountriesCount', target: 5, rarity: _r),
  _one(id: 'vuelta-al-mundo', title: 'Vuelta al mundo', description: 'Lee autores de 15 países distintos.', category: AchievementCategory.exploration, icon: badgeWorld, metric: 'authorCountriesCount', target: 15, rarity: _e),
  _one(id: 'poliglota', title: 'Políglota', description: 'Lee un libro en un idioma distinto al tuyo habitual.', category: AchievementCategory.exploration, icon: badgeWorld, metric: 'readInForeignLanguage', target: 1, rarity: _r),
  _one(id: 'doble-formato', title: 'Doble formato', description: 'Lee el mismo libro en dos formatos distintos.', category: AchievementCategory.exploration, icon: badgeFormats, metric: 'doubleFormatRead', target: 1, rarity: _r),
  _phased(id: 'oido-atento', title: 'Oído atento', description: 'Completa audiolibros.', category: AchievementCategory.exploration, icon: badgeHeadphones, metric: 'audiobooksFinished', targets: [1, 5, 10, 50], rarities: [_c, _u, _r, _l]),
  _phased(id: 'vineta-vineta', title: 'Viñeta a viñeta', description: 'Completa cómics, mangas o novelas gráficas.', category: AchievementCategory.exploration, icon: badgeComic, metric: 'comicsFinished', targets: [1, 5, 10, 50], rarities: [_c, _u, _r, _l]),
  _one(id: 'clasico-desempolvado', title: 'Clásico desempolvado', description: 'Termina un libro publicado hace más de 50 años.', category: AchievementCategory.exploration, icon: badgeWorld, metric: 'classicBookFinished', target: 1, rarity: _r),
  _one(id: 'novedad-fresca', title: 'Novedad fresca', description: 'Termina un libro publicado en el año en curso.', category: AchievementCategory.exploration, icon: badgeWorld, metric: 'currentYearBookFinished', target: 1, rarity: _c),
  _one(id: 'no-ficcion-poder', title: 'No ficción al poder', description: 'Termina 3 libros de no ficción (ensayo, ciencia, biografía, historia, filosofía…).', category: AchievementCategory.exploration, icon: badgeWorld, metric: 'nonfictionFinished', target: 3, rarity: _r),

  // -------------------------------------------------------------------------
  // 7. Hábitos de librería y organización (8 base + 1 nueva)
  // -------------------------------------------------------------------------
  _one(id: 'cazador-pendientes', title: 'Cazador de pendientes', description: 'Empieza un libro de tu lista de favoritos.', category: AchievementCategory.organization, icon: badgeCazador, metric: 'favoriteStarted', target: 1, rarity: _c),
  _one(id: 'sin-remordimientos', title: 'Sin remordimientos', description: 'Vuelve al inicio un libro que ya habías empezado.', category: AchievementCategory.organization, icon: badgeShield, metric: 'dnfReset', target: 1, rarity: _u),
  _one(id: 'reencuentro', title: 'Reencuentro', description: 'Relee un libro que ya habías terminado antes.', category: AchievementCategory.organization, icon: badgeReencuentro, metric: 'rereadBooks', target: 1, rarity: _r),
  _one(id: 'citas-25', title: 'Coleccionista de citas', description: 'Guarda 25 subrayados o citas.', category: AchievementCategory.organization, icon: badgeNotes, metric: 'quotesCount', target: 25, rarity: _u),
  _one(id: 'citas-100', title: 'Archivero', description: 'Guarda 100 subrayados o citas.', category: AchievementCategory.organization, icon: badgeArchivero, metric: 'quotesCount', target: 100, rarity: _e),
  _phased(id: 'critico-bolsillo', title: 'Crítico de bolsillo', description: 'Valora tus libros con el campo de valoración.', category: AchievementCategory.organization, icon: badgeCritico, metric: 'ratingsCount', targets: [1, 5, 10], rarities: [_c, _u, _r]),
  _one(id: 'etiquetador', title: 'Etiquetador', description: 'Organiza tu biblioteca con al menos 5 colecciones.', category: AchievementCategory.organization, icon: badgeShield, metric: 'collectionsCount', target: 5, rarity: _c),
  _one(id: 'fiel-saga', title: 'Fiel a la saga', description: 'Termina 3 libros de la misma serie o saga.', category: AchievementCategory.organization, icon: badgeShield, metric: 'seriesBooksFinished', target: 3, rarity: _r),
  _phased(id: 'notas-creadas', title: 'Notas creadas', description: 'Crea notas en tus libros.', category: AchievementCategory.organization, icon: badgeNotas, metric: 'notesCount', targets: [1, 5, 10, 25, 50], rarities: [_c, _u, _r, _e, _l]),
  _one(id: 'primer-libro-descargado', title: 'Primer libro descargado', description: 'Descarga tu primer libro para leerlo sin conexión.', category: AchievementCategory.organization, icon: badgePrimerDescarga, metric: 'downloadedBooksCount', target: 1, rarity: _c),
  _one(id: 'biblioteca-portatil', title: 'Biblioteca portátil', description: 'Ten 10 libros disponibles sin conexión.', category: AchievementCategory.organization, icon: badgeBibliotecaPortatil, metric: 'downloadedBooksCount', target: 10, rarity: _r),

  // -------------------------------------------------------------------------
  // 8. Eventos, resiliencia y secretos (8)
  // -------------------------------------------------------------------------
  _one(id: 'resurreccion', title: 'Resurrección', description: 'Vuelve a leer tras una inactividad de 30 días o más.', category: AchievementCategory.events, icon: badgePhoenix, metric: 'resurrection', target: 1, rarity: _r),
  _one(id: 'anio-nuevo-hoja-nueva', title: 'Año nuevo, hoja nueva', description: 'Lee el 1 de enero.', category: AchievementCategory.events, icon: badgePhoenix, metric: 'readOnJan1', target: 1, rarity: _r),
  _one(id: 'cierre-teleton', title: 'Cierre de telón', description: 'Termina un libro el 31 de diciembre.', category: AchievementCategory.events, icon: badgeLaurel, metric: 'finishedOnDec31', target: 1, rarity: _e),
  _one(id: 'aniversario', title: 'Aniversario', description: 'Cumple 1 año usando la app.', category: AchievementCategory.events, icon: badgeAniversario, metric: 'appAgeDays', target: 365, rarity: _r),
  _one(id: 'minimalista', title: 'Minimalista', description: 'Ten 0 libros "leyendo ahora" durante una semana.', category: AchievementCategory.events, icon: badgePhoenix, metric: 'minimalistDays', target: 7, rarity: _r),
  _one(id: 'caos-controlado', title: 'Caos controlado', description: 'Ten 5 libros "leyendo ahora" a la vez.', category: AchievementCategory.events, icon: badgePhoenix, metric: 'caosActiveBooks', target: 5, rarity: _u),
  _one(id: 'numero-capicua', title: 'Número capicúa', description: 'Alcanza un total o sesión de páginas capicúa (≥ 100).', category: AchievementCategory.events, icon: badgeTime, metric: 'palindromeCount', target: 1, rarity: _r),
  _one(id: 'lector-sin-red', title: 'Lector sin red', description: 'Completa una sesión de lectura totalmente sin conexión.', category: AchievementCategory.events, icon: badgeLectorSinRed, metric: 'offlineSessionsCompleted', target: 1, rarity: _r),
  _one(id: 'completista', title: 'Completista', description: 'Desbloquea 50 logros distintos.', category: AchievementCategory.events, icon: badgeCompletista, metric: 'completedAchievements', target: 50, rarity: _l),

  // -------------------------------------------------------------------------
  // 9. Herramientas de lectura (3 nuevas)
  // -------------------------------------------------------------------------
  _phased(id: 'diccionario-buscas', title: 'Diccionario', description: 'Busca palabras en el diccionario.', category: AchievementCategory.tools, icon: badgeDiccionario, metric: 'dictionaryLookups', targets: [1, 5, 10, 25, 50], rarities: [_c, _u, _r, _e, _l]),
  _phased(id: 'wikipedia-buscas', title: 'Wikipedia', description: 'Busca palabras en Wikipedia.', category: AchievementCategory.tools, icon: badgeWikipedia, metric: 'wikipediaLookups', targets: [1, 5, 10, 25, 50], rarities: [_c, _u, _r, _e, _l]),
  _one(id: 'tts-uso', title: 'Lectura en voz alta', description: 'Usa la lectura en voz alta (TTS) al menos una vez.', category: AchievementCategory.tools, icon: badgeTts, metric: 'ttsUses', target: 1, rarity: _c),
];

/// Visible catalogue in catalogue order.
List<AchievementDefinition> get visibleAchievementsCatalog {
  final seen = <String>{};
  final result = <AchievementDefinition>[];
  for (final def in achievementsCatalog) {
    if (seen.add(def.id)) result.add(def);
  }
  return result;
}

AchievementDefinition? achievementById(String id) {
  for (final def in visibleAchievementsCatalog) {
    if (def.id == id) return def;
  }
  return null;
}

import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/data/achievements_catalog.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/models/achievement_local.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/screens/achievements_screen.dart';
import 'package:jellybris/screens/reading_statistics_screen.dart';
import 'package:jellybris/services/achievement_controller.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/achievement_sync_service.dart';
import 'package:jellybris/services/reader_settings_sync_service.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/widgets/achievement_celebration_overlay.dart';
import 'package:jellybris/widgets/achievement_showcase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_bootstrap.dart';

class _FakeBlobApi implements ReaderSettingsBlobApi {
  final Map<String, ClientDataBlobDto> blobs = {};

  @override
  Future<ClientDataBlobDto?> getBlob(String itemId, {cancelToken}) async =>
      blobs[itemId];

  @override
  Future<ClientDataBlobWriteResult> putBlob(
    ClientDataBlobDto blob, {
    cancelToken,
  }) async {
    final stored = ClientDataBlobDto(
      itemId: blob.itemId,
      data: blob.data,
      deviceId: blob.deviceId,
      updatedAt: blob.updatedAt,
      serverUpdatedAt: blob.updatedAt,
      revision: (blobs[blob.itemId]?.revision ?? 0) + 1,
    );
    blobs[blob.itemId] = stored;
    return ClientDataBlobWriteResult(blob: stored, conflict: false);
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late DateTime now;
  late SharedPreferences prefs;
  late AchievementService service;
  late AchievementController controller;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jb_achievements');
    isar = await Isar.open(
      [
        EntrySchema,
        FolderSchema,
        BookAnnotationSchema,
        ReadingProgressLocalSchema,
        AchievementRecordSchema,
        ReadingSessionLocalSchema,
        ReadingDailyStatsSchema,
        BookReadingHistorySchema,
        AchievementCounterSchema,
      ],
      directory: tempDir.path,
    );
    now = DateTime(2026, 12, 20, 10, 0);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    service = AchievementService(
      isar: isar,
      prefs: prefs,
      clock: () => now,
      currentLanguage: 'es',
    );
    service.attach(isar, prefs);
    controller = AchievementController(
      service: service,
      autoSync: false,
    );
  });

  tearDown(() async {
    controller.dispose();
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> addEntry({
    required String id,
    String title = 'Libro',
    double progress = 0,
    double rating = -1,
    EntryType type = EntryType.book,
    String releaseDate = '',
    List<String> genres = const [],
    List<String> tags = const [],
    String language = '',
    String seriesName = '',
    List<String> authorCountries = const [],
    List<String> authors = const [],
    bool favorited = false,
    bool downloaded = false,
    String path = 'file.epub',
  }) async {
    await isar.writeTxn(() async {
      await isar.entrys.put(Entry(
        id: id,
        title: title,
        description: '',
        imagePath: '',
        releaseDate: releaseDate,
        path: path,
        url: '',
        tags: tags,
        rating: rating,
        progress: progress,
        type: type,
        genres: genres,
        language: language,
        seriesName: seriesName,
        authorCountries: authorCountries,
        authors: authors,
        isFavorited: favorited,
        downloaded: downloaded,
        filePath: path,
      ));
    });
  }

  Future<void> addAnnotation({
    required String id,
    required BookAnnotation annotation,
  }) async {
    annotation
      ..id = id
      ..itemId = 'book-1'
      ..userId = 'user-1';
    await isar.writeTxn(() async {
      await isar.bookAnnotations.put(annotation);
    });
  }

  test('catalogue has 87 unique cards, valid icons and the TTS card', () {
    final catalog = visibleAchievementsCatalog;
    expect(catalog.length, 87);
    expect(catalog.map((d) => d.id).toSet().length, 87);
    expect(catalog.where((d) => d.isMultiPhase).length, 6);
    expect(achievementById('oido-atento')!.phases.map((p) => p.target),
        [1, 5, 10, 50]);
    expect(achievementById('vineta-vineta')!.phases.map((p) => p.target),
        [1, 5, 10, 50]);
    expect(achievementById('primer-libro-descargado'), isNotNull);
    expect(achievementById('biblioteca-portatil'), isNotNull);
    expect(achievementById('lector-sin-red'), isNotNull);
    final tts = achievementById('tts-uso');
    expect(tts, isNotNull);
    expect(tts!.title, 'Lectura en voz alta');
    expect(achievementById('dictado-voz'), isNull);
    expect(achievementById('racha-10-dias')!.title, 'Diez días sin soltarlo');
    expect(achievementById('racha-14-dias')!.title, 'Dos semanas lectoras');
    expect(achievementById('racha-45-dias')!.title, 'Mes y medio literario');
    expect(
      achievementById('no-ficcion-poder')!.description,
      contains('no ficción'),
    );
    for (final def in catalog) {
      expect(def.phases, isNotEmpty);
      var previous = 0;
      for (final phase in def.phases) {
        expect(phase.target, greaterThan(previous));
        previous = phase.target;
      }
      if (def.icon.isNotEmpty) {
        expect(File(def.icon).existsSync(), isTrue,
            reason: 'Missing icon asset ${def.icon}');
      }
    }
  });

  test('multi-phase notes card shows active phase counter and locks future phases',
      () async {
    await controller.initialize(evaluateNow: true, syncAfter: false);
    var notes = controller.progress
        .firstWhere((p) => p.definition.id == 'notas-creadas');
    expect(notes.completedPhases, 0);
    expect(notes.activePhaseIndex, 0);
    expect(notes.counterText, '0 de 1');
    expect(notes.isPhaseUnlocked(0), isFalse);
    expect(notes.unlocked, isFalse);

    for (var i = 0; i < 3; i++) {
      await addAnnotation(
        id: 'note-$i',
        annotation: BookAnnotation(
          id: 'note-$i',
          itemId: 'book-1',
          userId: 'user-1',
          kind: AnnotationKind.note,
          note: 'Nota $i',
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await controller.refresh();
    notes = controller.progress
        .firstWhere((p) => p.definition.id == 'notas-creadas');
    expect(notes.completedPhases, 1);
    expect(notes.activePhaseIndex, 1);
    expect(notes.counterText, '3 de 5');
    expect(notes.isPhaseUnlocked(0), isTrue);
    expect(notes.isPhaseUnlocked(1), isFalse);
    expect(notes.isPhaseUnlocked(4), isFalse);
  });

  test('reading progress, session and completion unlock book achievements',
      () async {
    await addEntry(id: 'book-1', title: 'Uno', path: 'a.epub');
    await controller.initialize(evaluateNow: true, syncAfter: false);

    await service.onReadingSessionStarted(itemId: 'book-1');
    expect(service.isReadingActive, isTrue);
    await service.onProgressChanged(
      itemId: 'book-1',
      percentage: 50,
      currentPage: 25,
      totalPages: 50,
    );
    await service.onProgressChanged(
      itemId: 'book-1',
      percentage: 100,
      currentPage: 50,
      totalPages: 50,
      isFinished: true,
    );
    await service.onReadingSessionEnded();
    expect(service.isReadingActive, isFalse);
    final progress = await service.progressList();
    final libros1 =
        progress.firstWhere((p) => p.definition.id == 'libros-1');
    expect(libros1.unlocked, isTrue);
    expect(libros1.unlockedAt, isNotNull);
    expect(
      progress.firstWhere((p) => p.definition.id == 'libro-corto').unlocked,
      isTrue,
    );
    final history = await service.repository!.historyFor('book-1');
    expect(history!.finishedCount, 1);
    expect(history.totalPages, 50);
    expect(history.formatsSeen, contains('epub'));
  });

  test('audiobook and comic cards advance through 5, 10 and 50 phases',
      () async {
    await controller.initialize(evaluateNow: true, syncAfter: false);
    for (var i = 0; i < 50; i++) {
      await addEntry(
        id: 'audio-$i',
        title: 'Audio $i',
        progress: 100,
        type: EntryType.audiobook,
        path: 'audio-$i.m4b',
      );
      await addEntry(
        id: 'comic-$i',
        title: 'Comic $i',
        progress: 100,
        type: EntryType.comic,
        path: 'comic-$i.cbz',
      );
    }
    await controller.refresh();
    final audio = controller.progress
        .firstWhere((p) => p.definition.id == 'oido-atento');
    final comic = controller.progress
        .firstWhere((p) => p.definition.id == 'vineta-vineta');
    expect(audio.completedPhases, 4);
    expect(audio.unlocked, isTrue);
    expect(comic.completedPhases, 4);
    expect(comic.unlocked, isTrue);
  });

  test('downloads unlock first download and portable library cards',
      () async {
    await controller.initialize(evaluateNow: true, syncAfter: false);
    await addEntry(id: 'dl-0', title: 'Descargado 0', downloaded: true);
    await controller.refresh();
    var progress = controller.progress;
    expect(
      progress.firstWhere((p) => p.definition.id == 'primer-libro-descargado').unlocked,
      isTrue,
    );
    expect(
      progress.firstWhere((p) => p.definition.id == 'biblioteca-portatil').unlocked,
      isFalse,
    );
    for (var i = 1; i < 10; i++) {
      await addEntry(id: 'dl-$i', title: 'Descargado $i', downloaded: true);
    }
    await controller.refresh();
    progress = controller.progress;
    expect(
      progress.firstWhere((p) => p.definition.id == 'biblioteca-portatil').unlocked,
      isTrue,
    );
  });

  test('completely offline reading session unlocks Lector sin red', () async {
    await addEntry(id: 'book-1', path: 'a.epub');
    await controller.initialize(evaluateNow: true, syncAfter: false);

    await service.onReadingSessionStarted(itemId: 'book-1', offline: false);
    await service.onReadingSessionEnded(offline: false);
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'lector-sin-red')
          .unlocked,
      isFalse,
    );

    await service.onReadingSessionStarted(itemId: 'book-1', offline: true);
    now = now.add(const Duration(seconds: 61));
    await service.onReadingSessionEnded(offline: true);
    await controller.refresh();
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'lector-sin-red')
          .unlocked,
      isTrue,
    );
  });

  test('brief open/close sessions do not count as reading activity', () async {
    now = DateTime(2026, 12, 20, 3, 0);
    await addEntry(id: 'book-1', path: 'a.epub');
    await controller.initialize(evaluateNow: true, syncAfter: false);

    await service.onReadingSessionStarted(itemId: 'book-1', offline: true);
    await service.onReadingSessionEnded(offline: true);
    await controller.refresh();
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'buho-nocturno')
          .unlocked,
      isFalse,
    );
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'lector-sin-red')
          .unlocked,
      isFalse,
    );

    await service.onReadingSessionStarted(itemId: 'book-1', offline: true);
    now = now.add(const Duration(seconds: 61));
    await service.onReadingSessionEnded(offline: true);
    await controller.refresh();
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'buho-nocturno')
          .unlocked,
      isTrue,
    );
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'lector-sin-red')
          .unlocked,
      isTrue,
    );
  });

  test('idle reader time does not count as continuous reading', () async {
    await addEntry(id: 'book-1', path: 'a.epub');
    await controller.initialize(evaluateNow: true, syncAfter: false);
    await service.onReadingSessionStarted(itemId: 'book-1');
    now = now.add(const Duration(hours: 4));
    await service.onReadingSessionEnded();
    await controller.refresh();
    final progress = controller.progress;
    expect(
      progress
          .firstWhere((p) => p.definition.id == 'sin-pestanear')
          .unlocked,
      isFalse,
    );
    expect(
      progress
          .firstWhere((p) => p.definition.id == 'maratoniano')
          .unlocked,
      isFalse,
    );
  });

  test('double format ignores unread library copies and new genre needs two',
      () async {
    await addEntry(
      id: 'copy-1',
      title: 'Mismo título',
      path: 'a.epub',
    );
    await addEntry(
      id: 'copy-2',
      title: 'Mismo título',
      path: 'a.pdf',
    );
    await addEntry(
      id: 'genre-1',
      title: 'Uno',
      progress: 100,
      genres: const ['Ciencia'],
      path: '1.epub',
    );
    await controller.initialize(evaluateNow: true, syncAfter: false);
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'doble-formato')
          .unlocked,
      isFalse,
    );
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'fuera-de-zona')
          .unlocked,
      isFalse,
    );
    await addEntry(
      id: 'genre-2',
      title: 'Dos',
      progress: 100,
      genres: const ['Ensayo'],
      path: '2.epub',
    );
    await controller.refresh();
    expect(
      controller.progress
          .firstWhere((p) => p.definition.id == 'fuera-de-zona')
          .unlocked,
      isTrue,
    );
  });

  test('audiobook listening counts progress, completion and format', () async {
    await addEntry(
      id: 'audio-1',
      title: 'Audiolibro',
      type: EntryType.audiobook,
      path: 'a.m4b',
    );
    await controller.initialize(evaluateNow: true, syncAfter: false);

    await service.onReadingSessionStarted(itemId: 'audio-1');
    await service.onProgressChanged(
      itemId: 'audio-1',
      percentage: 50,
      position: '3600000',
    );
    await service.onProgressChanged(
      itemId: 'audio-1',
      percentage: 100,
      position: '7200000',
      isFinished: true,
    );
    await service.onReadingSessionEnded();

    final progress = await service.progressList();
    final oido = progress.firstWhere((p) => p.definition.id == 'oido-atento');
    expect(oido.completedPhases, greaterThanOrEqualTo(1));
    expect(oido.isPhaseUnlocked(0), isTrue);
    expect(
      progress.firstWhere((p) => p.definition.id == 'libros-1').unlocked,
      isTrue,
    );
    final history = await service.repository!.historyFor('audio-1');
    expect(history!.finishedCount, 1);
    expect(history.formatsSeen, contains('audiobook'));
    expect(history.lastProgress, 100);
  });

  test('TTS, dictionary, Wikipedia and ratings counters work', () async {
    await controller.initialize(evaluateNow: true, syncAfter: false);
    await service.onTtsStarted();
    await service.onDictionaryLookup();
    await service.onWikipediaLookup();
    for (var i = 0; i < 10; i++) {
      await service.onRatingChanged(itemId: 'book-$i', rating: 8);
    }
    await controller.refresh();
    final progress = controller.progress;
    expect(
      progress.firstWhere((p) => p.definition.id == 'tts-uso').unlocked,
      isTrue,
    );
    final dict = progress
        .firstWhere((p) => p.definition.id == 'diccionario-buscas');
    expect(dict.completedPhases, 1);
    expect(dict.counterText, '1 de 5');
    expect(
      progress.firstWhere((p) => p.definition.id == 'wikipedia-buscas').completedPhases,
      1,
    );
    final critico = progress
        .firstWhere((p) => p.definition.id == 'critico-bolsillo');
    expect(critico.unlocked, isTrue);
    expect(critico.completedPhases, 3);
  });

  test('celebrations are deferred during reading and released when closing',
      () async {
    await addEntry(id: 'book-1', path: 'a.pdf');
    await controller.initialize(evaluateNow: true, syncAfter: false);
    await service.onReadingSessionStarted(itemId: 'book-1');
    await service.onProgressChanged(
      itemId: 'book-1',
      percentage: 100,
      currentPage: 10,
      totalPages: 10,
      isFinished: true,
    );
    expect(controller.celebrations, isEmpty);
    await service.onReadingSessionEnded();
    expect(controller.celebrations, isNotEmpty);
    expect(
      controller.celebrations.any((e) => e.definition.id == 'libros-1'),
      isTrue,
    );
    final first = controller.celebrations.firstWhere(
      (e) => e.definition.id == 'libros-1',
    );
    expect(first.definition.id, 'libros-1');
    // Dismiss until libros-1 is notified.
    while (controller.celebrations.isNotEmpty &&
        controller.celebrations.first.key != first.key) {
      await controller.dismissCelebration();
    }
    await controller.dismissCelebration();
    await service.markEventNotified(first);
    final record = await service.repository!.recordFor('libros-1');
    expect(record!.phaseNotifiedAtMs.first, greaterThan(0));
  });

  test('metadata-driven achievements: countries, language, series, nonfiction',
      () async {
    await addEntry(
      id: 'b1',
      title: 'Uno',
      progress: 100,
      releaseDate: '1950',
      genres: const ['Ciencia'],
      language: 'en',
      seriesName: 'Saga',
      authorCountries: const ['ES'],
      authors: const ['Autor 1'],
      path: '1.epub',
    );
    await addEntry(
      id: 'b2',
      title: 'Dos',
      progress: 100,
      genres: const ['Ensayo'],
      language: 'fr',
      seriesName: 'Saga',
      authorCountries: const ['FR'],
      path: '2.epub',
    );
    await addEntry(
      id: 'b3',
      title: 'Tres',
      progress: 100,
      genres: const ['biografia'],
      seriesName: 'Saga',
      authorCountries: const ['MX'],
      path: '3.epub',
    );
    await controller.initialize(evaluateNow: true, syncAfter: false);
    final progress = controller.progress;
    expect(
      progress.firstWhere((p) => p.definition.id == 'fiel-saga').unlocked,
      isTrue,
    );
    expect(
      progress
          .firstWhere((p) => p.definition.id == 'no-ficcion-poder')
          .unlocked,
      isTrue,
    );
    expect(
      progress
          .firstWhere((p) => p.definition.id == 'clasico-desempolvado')
          .unlocked,
      isTrue,
    );
    expect(
      progress.firstWhere((p) => p.definition.id == 'poliglota').unlocked,
      isTrue,
    );
  });

  test('sync merge is monotonic for achievements and ratings', () async {
    final local = <String, dynamic>{
      'schemaVersion': 1,
      'kind': 'achievements',
      'scope': 'global',
      'updatedAt': '2026-12-20T10:00:00.000Z',
      'achievements': {
        'libros-1': {
          'completedPhases': 1,
          'currentValue': 1,
          'unlockedAt': '2026-12-20T10:00:00.000Z',
          'phaseUnlockedAt': ['2026-12-20T10:00:00.000Z'],
          'pinned': true,
          'pinnedOrder': 1,
        },
      },
      'counters': {'ttsUses': 2},
      'daily': {
        '2026-12-20': {
          'seconds': 60,
          'pages': 10,
          'sessions': 1,
          'qualified': 0,
          'finished': 1,
          'started': 1,
          'active': 0,
          'after22': false,
          'hourSlots': 1,
          'weekday': 7,
          'maxSession': 60,
          'saturday': 0,
          'sunday': 1,
          'mondayEarly': false,
        },
      },
    };
    final remote = jsonDecode(jsonEncode(local)) as Map<String, dynamic>;
    (remote['achievements']['libros-1'] as Map)['completedPhases'] = 2;
    (remote['achievements']['libros-1'] as Map)['unlockedAt'] =
        '2026-12-19T08:00:00.000Z';
    (remote['counters'] as Map)['dictionaryLookups'] = 4;
    (remote['daily']['2026-12-20'] as Map)['pages'] = 25;
    final merged = mergeAchievementPayloads(local, remote);
    expect((merged['achievements']['libros-1'] as Map)['completedPhases'], 2);
    expect(
      (merged['achievements']['libros-1'] as Map)['unlockedAt'],
      '2026-12-19T08:00:00.000Z',
    );
    expect((merged['counters'] as Map)['ttsUses'], 2);
    expect((merged['counters'] as Map)['dictionaryLookups'], 4);
    expect((merged['daily']['2026-12-20'] as Map)['pages'], 25);
    expect((merged['achievements']['libros-1'] as Map)['pinned'], isTrue);

    final ratingsMerge = mergeRatingPayloads(
      {
        'kind': 'ratings',
        'updatedAt': '2026-12-20T10:00:00.000Z',
        'ratings': {
          'b1': {'rating': 6, 'updatedAt': '2026-12-20T09:00:00.000Z'},
          'b2': {'rating': 8, 'updatedAt': '2026-12-20T08:00:00.000Z'},
        },
      },
      {
        'kind': 'ratings',
        'updatedAt': '2026-12-20T11:00:00.000Z',
        'ratings': {
          'b1': {'rating': 10, 'updatedAt': '2026-12-20T10:30:00.000Z'},
        },
      },
    );
    expect((ratingsMerge['ratings']['b1'] as Map)['rating'], 10);
    expect((ratingsMerge['ratings']['b2'] as Map)['rating'], 8);
  });

  test('sync service pushes, pulls and merges achievements and ratings',
      () async {
    await addEntry(id: 'book-1', path: 'a.epub');
    await controller.initialize(evaluateNow: true, syncAfter: false);
    await service.onTtsStarted();
    await service.onRatingChanged(itemId: 'book-1', rating: 8);
    await prefs.setBool(achievementSyncDirtyKey, true);
    await prefs.setBool(ratingsSyncDirtyKey, true);
    final api = _FakeBlobApi();
    final syncService = AchievementSyncService(clock: () => now);
    final result = await syncService.syncAll(
      prefs: prefs,
      api: api,
      service: service,
    );
    expect(result.achievementsOutcome, AchievementSyncOutcome.pushed);
    expect(result.ratingsOutcome, AchievementSyncOutcome.pushed);
    expect(api.blobs[achievementsGlobalItemId], isNotNull);
    expect(api.blobs[ratingsGlobalItemId], isNotNull);
    expect(prefs.getBool(achievementSyncDirtyKey), isFalse);

    // Simulate another device updating the remote payload; this device must
    // pull and merge without losing its own unlock.
    final remote = (api.blobs[achievementsGlobalItemId]!.data as Map)
        .cast<String, dynamic>();
    final remoteCopy = jsonDecode(jsonEncode(remote)) as Map<String, dynamic>;
    remoteCopy['updatedAt'] = now.add(const Duration(minutes: 5)).toIso8601String();
    (remoteCopy['achievements'] as Map)['libros-5'] = {
      'completedPhases': 1,
      'currentValue': 5,
      'unlockedAt': now.toUtc().toIso8601String(),
      'phaseUnlockedAt': [now.toUtc().toIso8601String()],
    };
    api.blobs[achievementsGlobalItemId] = ClientDataBlobDto(
      itemId: achievementsGlobalItemId,
      data: remoteCopy,
      updatedAt: now.add(const Duration(minutes: 5)),
      serverUpdatedAt: now.add(const Duration(minutes: 5)),
      revision: 2,
    );
    final pulled = await syncService.syncAll(
      prefs: prefs,
      api: api,
      service: service,
    );
    expect(pulled.achievementsOutcome, AchievementSyncOutcome.pulled);
    final records = await service.repository!.allRecords();
    final tts = records.firstWhere((r) => r.id == 'tts-uso');
    final libros5 = records.firstWhere((r) => r.id == 'libros-5');
    expect(tts.completedPhases, 1);
    expect(libros5.completedPhases, 1);
  });

  testWidgets('achievements screen renders counter, progress bar and phases',
      (tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 3; i++) {
        await addAnnotation(
          id: 'note-$i',
          annotation: BookAnnotation(
            id: 'note-$i',
            itemId: 'book-1',
            userId: 'user-1',
            kind: AnnotationKind.note,
            note: 'Nota $i',
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
      await controller.initialize(evaluateNow: true, syncAfter: false);
    });
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: AchievementsScreen(controller: controller),
    ));
    await settle(tester);
    expect(find.text('Logros'), findsOneWidget);
    // Only the simplified status filters remain (no category filters).
    expect(find.text('Todos'), findsOneWidget);
    expect(find.text('Desbloqueados'), findsOneWidget);
    expect(find.text('Bloqueados'), findsOneWidget);
    expect(find.text('En progreso'), findsOneWidget);
    expect(find.text('Rachas y constancia'), findsNothing);
    expect(find.text('CATEGORÍAS'), findsNothing);
    // The lazy grid does not build far-away cards until scrolled to.
    expect(find.byKey(const Key('achievementCard-tts-uso')), findsNothing);

    await tester.tap(find.text('En progreso'));
    await settle(tester);
    expect(find.byKey(const Key('achievementCard-notas-creadas')),
        findsOneWidget);
    expect(find.text('3 de 5'), findsOneWidget);
    expect(find.byKey(const Key('achievementProgress-notas-creadas')),
        findsOneWidget);
    // Phase 0 completed, phase 1 active, phases 2..4 locked (icons check).
    final slots = find.byKey(const Key('achievementPhase-notas-creadas-4'));
    expect(slots, findsOneWidget);
    expect(
      find.descendant(of: slots, matching: find.byIcon(Icons.lock_rounded)),
      findsOneWidget,
    );

    // Scrolling with "Todos" builds far cards lazily.
    await tester.tap(find.text('Todos'));
    await settle(tester);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -6000),
      3000,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    expect(find.byKey(const Key('achievementCard-tts-uso')), findsOneWidget);
  });

  testWidgets('locked filter excludes in-progress achievements',
      (tester) async {
    await tester.runAsync(() async {
      await addAnnotation(
        id: 'note-0',
        annotation: BookAnnotation(
          id: 'note-0',
          itemId: 'book-1',
          userId: 'user-1',
          kind: AnnotationKind.note,
          note: 'Nota 0',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await controller.initialize(evaluateNow: true, syncAfter: false);
    });
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: AchievementsScreen(controller: controller),
    ));
    await settle(tester);
    await tester.tap(find.text('Bloqueados'));
    await settle(tester);
    expect(find.byKey(const Key('achievementCard-notas-creadas')),
        findsNothing);
    await tester.tap(find.text('En progreso'));
    await settle(tester);
    expect(find.byKey(const Key('achievementCard-notas-creadas')),
        findsOneWidget);
  });

  testWidgets('pending local changes show Pendiente instead of Sincronizado',
      (tester) async {
    await tester.runAsync(() async {
      await controller.initialize(evaluateNow: true, syncAfter: false);
      await controller.syncNow(api: _FakeBlobApi());
    });
    controller.markLocalChanged();
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: AchievementsScreen(controller: controller),
    ));
    await settle(tester);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Sincronizado'), findsNothing);
  });

  testWidgets('celebrations show over the achievements section', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await addEntry(id: 'book-1', path: 'a.epub');
      await controller.initialize(evaluateNow: true, syncAfter: false);
      await service.onReadingSessionStarted(itemId: 'book-1');
      await service.onProgressChanged(
        itemId: 'book-1',
        percentage: 100,
        currentPage: 10,
        totalPages: 10,
        isFinished: true,
      );
      await service.onReadingSessionEnded();
    });
    expect(controller.celebrations, isNotEmpty);
    await tester.runAsync(() async {
      // Pre-mark notifications so the widget's async persistence never touches
      // Isar inside the fake-async widget test zone.
      for (final event in controller.celebrations) {
        await service.markEventNotified(event);
      }
    });

    await tester.pumpWidget(MaterialApp(
      home: AchievementCelebrationHost(
        controller: controller,
        child: Scaffold(
          body: SingleChildScrollView(
            child: AchievementsShowcase(controller: controller),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byKey(const Key('achievementsShowcase')), findsOneWidget);
    expect(find.byKey(const Key('achievementShowcaseSummary')), findsOneWidget);
    expect(find.byKey(const Key('achievementsShowAll')), findsOneWidget);
    expect(find.byKey(const Key('achievementCelebrationPopup')),
        findsOneWidget);
    expect(find.textContaining('Logro desbloqueado'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('reading statistics no longer embeds the achievements showcase',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await controller.initialize(evaluateNow: true, syncAfter: false);
    });
    final statsController =
        ReadingSyncController(runtimeFactory: () async => null);
    addTearDown(statsController.dispose);
    await tester.pumpWidget(MaterialApp(
      home: ReadingStatisticsScreen(
        controller: statsController,
        statisticsLoader: () async => throw Exception('offline'),
        bookTitlesLoader: () async => const {},
      ),
    ));
    await settle(tester);
    expect(find.byKey(const Key('achievementsShowcase')), findsNothing);
    expect(find.byKey(const Key('readingStatsErrorCard')), findsOneWidget);
  });

  testWidgets('showcase and achievements screen can be shown directly',
      (tester) async {
    await tester.runAsync(() async {
      await controller.initialize(evaluateNow: true, syncAfter: false);
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AchievementsShowcase(controller: controller),
        ),
      ),
    ));
    await settle(tester);
    expect(find.text('Expositor de logros'), findsOneWidget);
    expect(find.text('0 de 87 logros'), findsOneWidget);
    await tester.tap(find.byKey(const Key('achievementsShowAll')));
    await settle(tester);
    expect(find.byKey(const Key('achievementsSummaryCard')), findsOneWidget);
  });
}


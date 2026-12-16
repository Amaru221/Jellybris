import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/services/annotation_search.dart';
import 'package:jellybris/services/annotation_transfer_service.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/services/library_backup_service.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _itemA = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _itemB = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
const _id1 = '00000000-0000-4000-8000-000000000001';
const _id2 = '00000000-0000-4000-8000-000000000002';
const _copyId = '00000000-0000-4000-8000-000000000003';
const _extraId = '00000000-0000-4000-8000-000000000004';

Entry _entry(String id, String title) => Entry(
      id: id,
      title: title,
      description: '',
      imagePath: '',
      releaseDate: '',
      path: '',
      url: '',
      tags: const [],
      rating: 0,
    );

BookAnnotation _annotation({
  required String id,
  required String itemId,
  String note = 'nota',
  String selectedText = 'texto seleccionado',
  String format = 'epub',
  AnnotationKind kind = AnnotationKind.note,
  int page = 4,
}) =>
    BookAnnotation(
      id: id,
      itemId: itemId,
      userId: _user,
      kind: kind,
      format: format,
      cfiStart: 'epubcfi(/6/4!/4/2/1:0)',
      cfiEnd: 'epubcfi(/6/4!/4/2/1:10)',
      page: page,
      rects: const [0.1, 0.2, 0.5, 0.25],
      selectedText: selectedText,
      note: note,
      color: 0xFFFFEB3B,
      createdAt: DateTime.utc(2026, 12, 1, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      dirty: false,
      serverRevision: 1,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late BookAnnotationRepository repository;
  late AnnotationConflictRepository conflicts;
  late AnnotationConflictResolver resolver;
  late AnnotationExportService exportService;
  late AnnotationImportService importService;
  late LibraryBackupService backupService;
  final now = DateTime.utc(2026, 12, 16, 12);

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_etapa7_integration');
    isar = await Isar.open(
      [
        EntrySchema,
        FolderSchema,
        BookAnnotationSchema,
        AnnotationConflictSchema,
      ],
      directory: tempDir.path,
    );
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  setUp(() async {
    await isar.writeTxn(() async {
      await isar.entrys.clear();
      await isar.folders.clear();
      await isar.bookAnnotations.clear();
      await isar.annotationConflicts.clear();
      await isar.entrys.putAll([
        _entry(_itemA, 'La bailarina cuántica'),
        _entry(_itemB, 'El Quijote'),
      ]);
    });
    repository = BookAnnotationRepository(isar, clock: () => now);
    conflicts = AnnotationConflictRepository(isar, clock: () => now);
    resolver = AnnotationConflictResolver(
      conflicts: conflicts,
      annotations: repository,
      clock: () => now,
      idGenerator: () => _copyId,
    );
    exportService = AnnotationExportService(
      repository: repository,
      isar: isar,
      clock: () => now,
    );
    importService = AnnotationImportService(
      repository: repository,
      clock: () => now,
    );
    backupService = LibraryBackupService(isar: isar, clock: () => now);
  });

  test('E7 flow: conflict resolution, global search, export/import and backup',
      () async {
    await repository.save(_annotation(
      id: _id1,
      itemId: _itemA,
      note: 'nota local',
      selectedText: 'texto clave',
    ));
    await repository.save(_annotation(
      id: _id2,
      itemId: _itemB,
      kind: AnnotationKind.highlight,
      format: 'pdf',
      page: 12,
      note: '',
      selectedText: 'fragmento del quijote',
    ));

    // E7-T1: conflicting local/remote versions are persisted and resolved
    // keeping both snapshots without losing content.
    final local = _annotation(
      id: _id1,
      itemId: _itemA,
      note: 'nota local',
      selectedText: 'texto clave',
    );
    final remote = _annotation(
      id: _id1,
      itemId: _itemA,
      note: 'nota remota',
      selectedText: 'texto clave',
    )
      ..serverRevision = 3
      ..lastSyncedAt = DateTime.utc(2026, 12, 16, 11);
    final conflict = await conflicts.addConflict(
      local: local,
      remote: remote,
      conflictCopyId: _copyId,
    );
    expect(await conflicts.countForUser(_user), 1);
    await resolver.keepBoth(conflict);
    expect(await conflicts.countForUser(_user), 0);
    final preservedLocal = await repository.getById(_id1);
    final preservedRemote = await repository.getById(_copyId);
    expect(preservedLocal!.note, 'nota local');
    expect(preservedLocal.dirty, isTrue);
    expect(preservedRemote!.note, 'nota remota');
    expect(preservedRemote.dirty, isTrue);

    // E7-T2: global offline search by note, selected text and book title with
    // filters and pagination.
    final byNote = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(query: 'remota'),
    );
    expect(byNote.items.map((a) => a.id), [_copyId]);
    final byBook = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(query: 'quijote'),
    );
    expect(byBook.items.map((a) => a.id), [_id2]);
    expect(byBook.titles[_itemB], 'El Quijote');
    final highlightOnly = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(
        kind: AnnotationKind.highlight,
        format: 'pdf',
      ),
    );
    expect(highlightOnly.items.map((a) => a.id), [_id2]);
    final paged = await repository.searchAnnotations(
      userId: _user,
      limit: 2,
    );
    expect(paged.total, 3);
    expect(paged.items, hasLength(2));
    expect(paged.hasMore, isTrue);

    // E7-T3: versioned JSON/Markdown/CSV export and import with update.
    final exportData = await exportService.load(userId: _user);
    expect(exportData.annotations, hasLength(3));
    final exportJson = exportService.toJson(exportData);
    final decoded = jsonDecode(exportJson) as Map<String, dynamic>;
    expect(decoded['format'], annotationExportFormat);
    expect(decoded['version'], annotationExportVersion);
    expect(decoded['count'], 3);
    expect(exportService.toMarkdown(exportData),
        contains('La bailarina cuántica'));
    expect(exportService.toCsv(exportData), contains('"El Quijote"'));

    final modified = Map<String, dynamic>.from(decoded);
    final annotations =
        (modified['annotations'] as List).cast<Map<String, dynamic>>();
    final target = annotations.firstWhere((a) => a['id'] == _id1);
    target['note'] = 'nota importada';
    final importPreview = await importService.preview(
      userId: _user,
      jsonText: jsonEncode(modified),
    );
    expect(importPreview.newCount, 0);
    expect(importPreview.conflictCount, 1);
    final importResult = await importService.apply(
      userId: _user,
      jsonText: jsonEncode(modified),
      strategy: AnnotationImportStrategy.updateExisting,
    );
    expect(importResult.updated, 1);
    expect((await repository.getById(_id1))!.note, 'nota importada');

    // Backup/restore with SHA-256 integrity preserves local-only items.
    final backupJson = await backupService.createBackupJson(userId: _user);
    final backupDecoded = jsonDecode(backupJson) as Map<String, dynamic>;
    expect(backupDecoded['format'], libraryBackupFormat);
    expect(backupDecoded['integrity']['algorithm'], 'sha256');

    await repository.save(_annotation(
      id: _id1,
      itemId: _itemA,
      note: 'cambio posterior al backup',
    ));
    await repository.save(_annotation(
      id: _extraId,
      itemId: _itemB,
      note: 'solo existe localmente',
    ));
    final restoreResult = await backupService.restoreBackupJson(
      backupJson,
      userId: _user,
    );
    expect(restoreResult.integrityVerified, isTrue);
    expect(restoreResult.annotationsRestored, 3);
    expect((await repository.getById(_id1))!.note, 'nota importada');
    expect(
        (await repository.getById(_extraId))!.note, 'solo existe localmente');
    expect(await repository.getById(_copyId), isNotNull);
  });
}

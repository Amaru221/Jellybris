import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/annotation_transfer_service.dart';
import 'package:jellybris/services/book_annotation_repository.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _uuid = '00000000-0000-4000-8000-000000000001';
const _uuid2 = '00000000-0000-4000-8000-000000000002';
const _uuid3 = '00000000-0000-4000-8000-000000000003';
const _uuid4 = '00000000-0000-4000-8000-000000000004';

Entry _entry() => Entry(
      id: _item,
      title: 'El Quijote',
      description: '',
      imagePath: '',
      releaseDate: '',
      path: '',
      url: '',
      tags: const [],
      rating: 0,
      downloaded: true,
      folderPath: '',
      filePath: '',
    );

BookAnnotation _ann({
  String id = _uuid,
  String note = 'nota local',
  String selectedText = 'texto seleccionado',
  bool deleted = false,
}) =>
    BookAnnotation(
      id: id,
      itemId: _item,
      userId: _user,
      kind: AnnotationKind.highlight,
      format: 'epub',
      cfiStart: 'epubcfi(/6/4!/4/2/1:0)',
      cfiEnd: 'epubcfi(/6/4!/4/2/1:10)',
      page: 5,
      rects: const [0.1, 0.2, 0.5, 0.25],
      selectedText: selectedText,
      note: note,
      color: 0xFFFFEB3B,
      createdAt: DateTime.utc(2026, 12, 1, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      deletedAt: deleted ? DateTime.utc(2026, 12, 16, 11) : null,
      dirty: true,
      serverRevision: 2,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late BookAnnotationRepository repository;
  late AnnotationExportService exportService;
  late AnnotationImportService importService;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_annotation_transfer');
    isar = await Isar.open(
      [EntrySchema, BookAnnotationSchema],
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
      await isar.bookAnnotations.clear();
      await isar.entrys.put(_entry());
    });
    repository = BookAnnotationRepository(isar);
    exportService = AnnotationExportService(repository: repository, isar: isar);
    importService = AnnotationImportService(
      repository: repository,
      idGenerator: () => _uuid4,
    );
  });

  test('exports all or selected annotations to versioned JSON, Markdown, CSV',
      () async {
    await repository.save(_ann(id: _uuid, note: 'nota "con comillas", y coma'));
    await repository.save(_ann(id: _uuid2, note: 'segunda nota'));

    final all = await exportService.load(userId: _user);
    expect(all.annotations, hasLength(2));
    final jsonText = exportService.toJson(all);
    final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
    expect(decoded['format'], annotationExportFormat);
    expect(decoded['version'], annotationExportVersion);
    expect(decoded['count'], 2);
    final annotations = decoded['annotations'] as List;
    expect(annotations, hasLength(2));
    expect(annotations.first['bookTitle'], 'El Quijote');
    expect(
      annotations.any(
          (annotation) => annotation['note'] == 'nota "con comillas", y coma'),
      isTrue,
    );

    final markdown = exportService.toMarkdown(all);
    expect(markdown, contains('# Anotaciones de Jellybris'));
    expect(markdown, contains('## El Quijote'));
    expect(markdown, contains('texto seleccionado'));
    expect(markdown, contains('nota "con comillas", y coma'));

    final csv = exportService.toCsv(all);
    final lines = csv.trim().split('\n');
    expect(lines.first,
        '"id","itemId","bookTitle","kind","format","page","cfiStart","cfiEnd","selectedText","note","color","createdAt","updatedAt","deletedAt"');
    expect(csv, contains('"nota ""con comillas"", y coma"'));

    final selected =
        await exportService.load(userId: _user, annotationIds: {_uuid2});
    expect(selected.annotations.single.id, _uuid2);
    expect(exportService.toJson(selected), contains('"count": 1'));
  });

  test('preview reports new, existing and conflicting annotations', () async {
    await repository.save(_ann(id: _uuid2, note: 'igual'));
    await repository.save(_ann(id: _uuid3, note: 'versión local'));

    final data = AnnotationExportData(
      userId: 'otro-usuario',
      annotations: [
        _ann(id: _uuid, note: 'nueva'),
        _ann(id: _uuid2, note: 'igual'),
        _ann(id: _uuid3, note: 'versión importada'),
      ],
      bookTitles: const {_item: 'El Quijote'},
      exportedAt: DateTime.utc(2026, 12, 16),
    );
    final jsonText = exportService.toJson(data);

    final preview =
        await importService.preview(userId: _user, jsonText: jsonText);
    expect(preview.annotations, hasLength(3));
    expect(preview.newCount, 1);
    expect(preview.existingCount, 2);
    expect(preview.conflictCount, 1);
    expect(preview.conflicts.single.incoming.id, _uuid3);
    expect(preview.conflicts.single.existing.note, 'versión local');
    expect(preview.annotations.every((a) => a.userId == _user), isTrue);
  });

  test('apply addNewOnly adds new and skips existing/conflicting', () async {
    await repository.save(_ann(id: _uuid2, note: 'igual'));
    await repository.save(_ann(id: _uuid3, note: 'versión local'));
    final data = AnnotationExportData(
      userId: _user,
      annotations: [
        _ann(id: _uuid, note: 'nueva'),
        _ann(id: _uuid2, note: 'igual'),
        _ann(id: _uuid3, note: 'versión importada'),
      ],
      bookTitles: const {_item: 'El Quijote'},
      exportedAt: DateTime.utc(2026, 12, 16),
    );
    final jsonText = exportService.toJson(data);

    final result = await importService.apply(
      userId: _user,
      jsonText: jsonText,
      strategy: AnnotationImportStrategy.addNewOnly,
    );

    expect(result.added, 1);
    expect(result.updated, 0);
    expect(result.keptBoth, 0);
    expect(result.skipped, 2);
    expect(result.conflicts, 1);
    final added = await repository.getById(_uuid);
    expect(added!.note, 'nueva');
    expect(added.dirty, isTrue);
    expect((await repository.getById(_uuid3))!.note, 'versión local');
  });

  test('apply updateExisting overwrites conflicting annotations preserving id',
      () async {
    final existing =
        await repository.save(_ann(id: _uuid3, note: 'versión local'));
    final data = AnnotationExportData(
      userId: _user,
      annotations: [
        _ann(id: _uuid, note: 'nueva'),
        _ann(id: _uuid3, note: 'versión importada'),
      ],
      bookTitles: const {_item: 'El Quijote'},
      exportedAt: DateTime.utc(2026, 12, 16),
    );

    final result = await importService.apply(
      userId: _user,
      jsonText: exportService.toJson(data),
      strategy: AnnotationImportStrategy.updateExisting,
    );

    expect(result.added, 1);
    expect(result.updated, 1);
    expect(result.conflicts, 1);
    final updated = await repository.getById(_uuid3);
    expect(updated!.isarId, existing.isarId);
    expect(updated.note, 'versión importada');
    expect(updated.dirty, isTrue);
    expect(updated.conflict, isFalse);
  });

  test('apply keepBothOnConflict preserves local and imported copies',
      () async {
    await repository.save(_ann(id: _uuid3, note: 'versión local'));
    final data = AnnotationExportData(
      userId: _user,
      annotations: [
        _ann(id: _uuid3, note: 'versión importada'),
      ],
      bookTitles: const {_item: 'El Quijote'},
      exportedAt: DateTime.utc(2026, 12, 16),
    );

    final result = await importService.apply(
      userId: _user,
      jsonText: exportService.toJson(data),
      strategy: AnnotationImportStrategy.keepBothOnConflict,
    );

    expect(result.keptBoth, 1);
    expect(result.added, 0);
    expect(result.updated, 0);
    expect(result.conflicts, 1);
    final local = await repository.getById(_uuid3);
    expect(local!.note, 'versión local');
    final imported = await repository.getById(_uuid4);
    expect(imported, isNotNull);
    expect(imported!.note, 'versión importada');
    expect(imported.id, isNot(local.id));
    expect(imported.dirty, isTrue);
    expect(await repository.listAllForUser(userId: _user), hasLength(2));
  });

  test('rejects invalid export files and duplicate ids', () async {
    await expectLater(
      importService.preview(userId: _user, jsonText: 'not-json'),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      importService.preview(
        userId: _user,
        jsonText:
            jsonEncode({'format': 'other', 'version': 1, 'annotations': []}),
      ),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      importService.preview(
        userId: _user,
        jsonText: jsonEncode({
          'format': annotationExportFormat,
          'version': 99,
          'annotations': [],
        }),
      ),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      importService.preview(
        userId: _user,
        jsonText: jsonEncode({
          'format': annotationExportFormat,
          'version': 1,
          'annotations': [
            {'id': 'bad-id', 'itemId': _item},
          ],
        }),
      ),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      importService.preview(
        userId: _user,
        jsonText: jsonEncode({
          'format': annotationExportFormat,
          'version': 1,
          'annotations': [
            {'id': _uuid, 'itemId': _item},
            {'id': _uuid, 'itemId': _item},
          ],
        }),
      ),
      throwsA(isA<FormatException>()),
    );
  });
}

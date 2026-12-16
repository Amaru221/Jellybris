import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/services/library_backup_service.dart';
import 'package:jellybris/utils/annotation_codec.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _uuid = '00000000-0000-4000-8000-000000000001';
const _conflictId = '00000000-0000-4000-8000-000000000009';

Entry _entry({String id = _item, String imagePath = ''}) => Entry(
      id: id,
      title: 'El Quijote',
      description: 'descripción',
      imagePath: imagePath,
      releaseDate: '1605',
      downloaded: true,
      path: 'https://example/book.epub',
      url: 'https://example/book.epub',
      tags: const ['clásico', 'aventura'],
      rating: 4.5,
      progress: 42.5,
      pageNum: 7,
      folderPath: '/tmp/folder',
      filePath: '/tmp/book.epub',
      type: EntryType.book,
      parentId: 'parent-1',
      epubCfi: 'epubcfi(/6/4!/4/2/1:0)',
      isFavorited: true,
      writer: 'Cervantes',
      publisher: 'Editorial',
    );

BookAnnotation _annotation({String note = 'nota', bool deleted = false}) =>
    BookAnnotation(
      id: _uuid,
      itemId: _item,
      userId: _user,
      kind: AnnotationKind.note,
      format: 'epub',
      cfiStart: 'epubcfi(/6/4!/4/2/1:0)',
      cfiEnd: 'epubcfi(/6/4!/4/2/1:10)',
      page: 3,
      rects: const [0.1, 0.2, 0.5, 0.25],
      selectedText: 'texto',
      note: note,
      color: 0xFFFFEB3B,
      createdAt: DateTime.utc(2026, 12, 1, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      deletedAt: deleted ? DateTime.utc(2026, 12, 16, 11) : null,
      dirty: false,
      conflict: false,
      lastSyncedAt: DateTime.utc(2026, 12, 10, 10),
      serverRevision: 3,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late LibraryBackupService service;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_library_backup');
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

  Future<void> clearAll() async {
    await isar.writeTxn(() async {
      await isar.entrys.clear();
      await isar.folders.clear();
      await isar.bookAnnotations.clear();
      await isar.annotationConflicts.clear();
    });
  }

  Future<void> seed() async {
    await isar.writeTxn(() async {
      await isar.entrys.put(_entry(imagePath: '/tmp/cover.png'));
      await isar.folders.put(Folder(
        id: 'folder-1',
        name: 'Favoritos',
        image: 'folder.png',
        bookIds: [_item],
      ));
      await isar.bookAnnotations.put(_annotation(note: 'nota activa'));
      await isar.bookAnnotations.put(
        _annotation(note: 'nota borrada', deleted: true)
            .let((a) => a..id = '00000000-0000-4000-8000-000000000002'),
      );
      await isar.annotationConflicts.put(AnnotationConflict(
        id: _conflictId,
        userId: _user,
        itemId: _item,
        annotationId: _uuid,
        conflictCopyId: '00000000-0000-4000-8000-000000000003',
        localJson: encodeBookAnnotation(_annotation(note: 'local')),
        remoteJson: encodeBookAnnotation(_annotation(note: 'remota')),
        detectedAt: DateTime.utc(2026, 12, 16, 12),
      ));
    });
  }

  setUp(() async {
    await clearAll();
    await seed();
    service = LibraryBackupService(
        isar: isar, clock: () => DateTime.utc(2026, 12, 16, 12));
  });

  test('JSON backup has SHA-256 integrity and restores full round-trip',
      () async {
    final jsonText = await service.createBackupJson(userId: _user);
    final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
    expect(decoded['format'], libraryBackupFormat);
    expect(decoded['version'], libraryBackupVersion);
    expect(decoded['integrity']['algorithm'], 'sha256');
    expect((decoded['integrity']['checksum'] as String).length, 64);

    await clearAll();
    // Extra local item not present in the backup must survive next restore.
    await isar.writeTxn(() => isar.entrys.put(_entry(id: 'extra-local')));

    final result = await service.restoreBackupJson(jsonText, userId: _user);

    expect(result.integrityVerified, isTrue);
    expect(result.entriesRestored, 1);
    expect(result.foldersRestored, 1);
    expect(result.annotationsRestored, 2);
    expect(result.conflictsRestored, 1);
    expect(result.coversRestored, 0);

    final entry = await isar.entrys.where().idEqualTo(_item).findFirst();
    expect(entry!.title, 'El Quijote');
    expect(entry.tags, ['clásico', 'aventura']);
    expect(entry.rating, 4.5);
    expect(entry.progress, 42.5);
    expect(entry.writer, 'Cervantes');
    expect(entry.epubCfi, 'epubcfi(/6/4!/4/2/1:0)');
    expect(entry.imagePath, '/tmp/cover.png');
    expect(await isar.entrys.where().idEqualTo('extra-local').findFirst(),
        isNotNull);

    final folder =
        await isar.folders.filter().idEqualTo('folder-1').findFirst();
    expect(folder!.name, 'Favoritos');
    expect(folder.bookIds, [_item]);

    final annotations = await isar.bookAnnotations.where().findAll();
    expect(annotations, hasLength(2));
    final active = annotations.firstWhere((a) => !a.isDeleted);
    expect(active.note, 'nota activa');
    expect(active.userId, _user);
    expect(active.rects, [0.1, 0.2, 0.5, 0.25]);
    expect(active.serverRevision, 3);
    expect(annotations.any((a) => a.isDeleted), isTrue);

    final conflict = await isar.annotationConflicts.where().findFirst();
    expect(conflict!.id, _conflictId);
    expect(conflict.userId, _user);
    expect(conflict.conflictCopyId, '00000000-0000-4000-8000-000000000003');
    expect(conflict.localJson, contains('local'));
    expect(conflict.remoteJson, contains('remota'));
  });

  test('rejects corrupted or invalid backups explicitly', () async {
    final jsonText = await service.createBackupJson(userId: _user);
    final tampered = jsonText.replaceFirst('nota activa', 'nota alterada');
    await expectLater(
      service.restoreBackupJson(tampered, userId: _user),
      throwsA(isA<FormatException>().having(
        (e) => e.message,
        'message',
        contains('Integridad'),
      )),
    );
    await expectLater(
      service.restoreBackupJson(
        jsonEncode({'format': libraryBackupFormat, 'version': 1}),
        userId: _user,
      ),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      service.restoreBackupJson(
        jsonEncode({'format': 'otro', 'version': 1}),
        userId: _user,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('ZIP backup includes covers and notes, validates and restores them',
      () async {
    final coverFile = File('${tempDir.path}${Platform.pathSeparator}cover.png');
    final coverBytes = Uint8List.fromList([1, 2, 3, 4, 5, 6]);
    await coverFile.writeAsBytes(coverBytes);
    final existingEntry =
        await isar.entrys.where().idEqualTo(_item).findFirst();
    existingEntry!.imagePath = coverFile.path;
    await isar.writeTxn(() => isar.entrys.put(existingEntry));

    final zipBytes = await service.createBackupZip(
      userId: _user,
      includeCovers: true,
    );
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final names = archive.map((f) => f.name).toList();
    expect(names, contains('backup.json'));
    expect(names, contains('annotations.md'));
    expect(names, contains('annotations.json'));
    expect(names.any((n) => n.startsWith('covers/cover_$_item')), isTrue);

    await clearAll();
    final coversDir =
        Directory('${tempDir.path}${Platform.pathSeparator}restored_covers');
    final result = await service.restoreBackupZip(
      zipBytes,
      userId: _user,
      coversDirectory: coversDir,
    );

    expect(result.integrityVerified, isTrue);
    expect(result.entriesRestored, 1);
    expect(result.annotationsRestored, 2);
    expect(result.conflictsRestored, 1);
    expect(result.coversRestored, 1);
    final entry = await isar.entrys.where().idEqualTo(_item).findFirst();
    expect(entry, isNotNull);
    expect(entry!.imagePath, isNot(coverFile.path));
    expect(await File(entry.imagePath).readAsBytes(), coverBytes);
  });

  test('ZIP without backup.json is rejected', () async {
    final archive = Archive()
      ..addFile(ArchiveFile('annotations.md', 5, utf8.encode('notes')));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    await expectLater(
      service.restoreBackupZip(bytes, userId: _user),
      throwsA(isA<FormatException>()),
    );
  });
}

extension<T> on T {
  T let(T Function(T) block) => block(this);
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/annotation_search.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_sync_status.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _itemQuijote = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _itemCien = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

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
      downloaded: true,
      folderPath: '',
      filePath: '',
    );

BookAnnotation _annotation({
  required String id,
  required String itemId,
  AnnotationKind kind = AnnotationKind.highlight,
  String note = '',
  String selectedText = '',
  String format = 'epub',
  int color = 0xFFFFEB3B,
  int page = 0,
  String cfiStart = '',
  required DateTime createdAt,
  required DateTime updatedAt,
  bool dirty = false,
  bool conflict = false,
  DateTime? lastSyncedAt,
  int revision = 1,
  DateTime? deletedAt,
}) =>
    BookAnnotation(
      id: id,
      itemId: itemId,
      userId: _user,
      kind: kind,
      format: format,
      cfiStart: cfiStart,
      cfiEnd: cfiStart.isEmpty ? '' : '${cfiStart}end',
      page: page,
      selectedText: selectedText,
      note: note,
      color: color,
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
      dirty: dirty,
      conflict: conflict,
      lastSyncedAt: lastSyncedAt,
      serverRevision: revision,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late BookAnnotationRepository repository;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_annotations_search');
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
    });
    repository = BookAnnotationRepository(isar);
    await isar.writeTxn(() async {
      await isar.entrys.putAll([
        _entry(_itemQuijote, 'El Quijote'),
        _entry(_itemCien, 'Cien años de soledad'),
      ]);
      await isar.bookAnnotations.putAll([
        _annotation(
          id: 'a1',
          itemId: _itemQuijote,
          note: 'dragón en el capítulo',
          selectedText: 'había un dragón',
          format: 'epub',
          color: 0xFFFFEB3B,
          page: 5,
          cfiStart: 'cfi-a1',
          createdAt: DateTime.utc(2026, 12, 1, 10),
          updatedAt: DateTime.utc(2026, 12, 10, 10),
          lastSyncedAt: DateTime.utc(2026, 12, 10, 11),
        ),
        _annotation(
          id: 'a2',
          itemId: _itemQuijote,
          kind: AnnotationKind.note,
          note: 'nota sobre los molinos',
          selectedText: 'molinos de viento',
          format: 'pdf',
          color: 0xFF4CAF50,
          page: 12,
          createdAt: DateTime.utc(2026, 12, 2, 10),
          updatedAt: DateTime.utc(2026, 12, 11, 10),
          dirty: true,
          lastSyncedAt: DateTime.utc(2026, 12, 2, 11),
          revision: 2,
        ),
        _annotation(
          id: 'a3',
          itemId: _itemCien,
          kind: AnnotationKind.bookmark,
          format: 'cbz',
          color: 0xFF2196F3,
          page: 3,
          createdAt: DateTime.utc(2026, 12, 3, 10),
          updatedAt: DateTime.utc(2026, 12, 12, 10),
          dirty: true,
          conflict: true,
          lastSyncedAt: DateTime.utc(2026, 12, 3, 11),
          revision: 3,
        ),
        _annotation(
          id: 'a4',
          itemId: _itemCien,
          note: 'dragón en otro libro',
          selectedText: 'dragón',
          format: 'epub',
          color: 0xFFFFEB3B,
          page: 8,
          cfiStart: 'cfi-a4',
          createdAt: DateTime.utc(2026, 12, 4, 10),
          updatedAt: DateTime.utc(2026, 12, 13, 10),
          dirty: true,
          revision: 0,
        ),
        _annotation(
          id: 'deleted',
          itemId: _itemQuijote,
          note: 'dragón eliminado',
          selectedText: 'dragón',
          createdAt: DateTime.utc(2026, 12, 5, 10),
          updatedAt: DateTime.utc(2026, 12, 14, 10),
          deletedAt: DateTime.utc(2026, 12, 14, 11),
        ),
      ]);
    });
  });

  test('searches by note, selected text and book title offline', () async {
    var page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(query: 'dragón'),
    );
    expect(page.total, 2);
    expect(page.items.map((a) => a.id).toSet(), {'a1', 'a4'});
    expect(page.titles[_itemQuijote], 'El Quijote');

    page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(query: 'MOLINOS'),
    );
    expect(page.items.single.id, 'a2');

    page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(query: 'quijote'),
    );
    expect(page.items.map((a) => a.id).toSet(), {'a1', 'a2'});

    page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(query: 'cien años'),
    );
    expect(page.items.map((a) => a.id).toSet(), {'a3', 'a4'});

    page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(query: 'eliminado'),
    );
    expect(page.total, 0);
  });

  test('filters by kind, color, format, date and sync status', () async {
    var page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(kind: AnnotationKind.highlight),
    );
    expect(page.items.map((a) => a.id).toSet(), {'a1', 'a4'});

    page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(color: 0xFFFFEB3B),
    );
    expect(page.items.map((a) => a.id).toSet(), {'a1', 'a4'});

    page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(format: 'PDF'),
    );
    expect(page.items.single.id, 'a2');

    page = await repository.searchAnnotations(
      userId: _user,
      filter: AnnotationSearchFilter(
        updatedFrom: DateTime.utc(2026, 12, 11),
        updatedBefore: DateTime.utc(2026, 12, 13),
      ),
    );
    expect(page.items.map((a) => a.id).toSet(), {'a2', 'a3'});

    const statuses = {
      AnnotationSyncStatus.local: {'a4'},
      AnnotationSyncStatus.pending: {'a2'},
      AnnotationSyncStatus.synced: {'a1'},
      AnnotationSyncStatus.conflict: {'a3'},
    };
    for (final entry in statuses.entries) {
      page = await repository.searchAnnotations(
        userId: _user,
        filter: AnnotationSearchFilter(syncStatus: entry.key),
      );
      expect(page.items.map((a) => a.id).toSet(), entry.value,
          reason: 'status ${entry.key}');
    }
  });

  test('supports each sort order with deterministic ties', () async {
    Future<List<String>> ids(AnnotationGlobalSort sort) async {
      final page = await repository.searchAnnotations(
        userId: _user,
        filter: AnnotationSearchFilter(sort: sort),
      );
      return page.items.map((a) => a.id).toList();
    }

    expect(await ids(AnnotationGlobalSort.updatedNewest),
        ['a4', 'a3', 'a2', 'a1']);
    expect(await ids(AnnotationGlobalSort.updatedOldest),
        ['a1', 'a2', 'a3', 'a4']);
    expect(await ids(AnnotationGlobalSort.createdNewest),
        ['a4', 'a3', 'a2', 'a1']);
    expect(await ids(AnnotationGlobalSort.createdOldest),
        ['a1', 'a2', 'a3', 'a4']);
    expect(await ids(AnnotationGlobalSort.bookTitle), ['a4', 'a3', 'a2', 'a1']);
    expect(await ids(AnnotationGlobalSort.page), ['a3', 'a1', 'a4', 'a2']);
  });

  test('paginates efficiently with total and hasMore', () async {
    var page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(),
      offset: 0,
      limit: 2,
    );
    expect(page.items.map((a) => a.id).toList(), ['a4', 'a3']);
    expect(page.total, 4);
    expect(page.hasMore, isTrue);
    expect(page.limit, 2);

    page = await repository.searchAnnotations(
      userId: _user,
      filter: const AnnotationSearchFilter(),
      offset: 2,
      limit: 2,
    );
    expect(page.items.map((a) => a.id).toList(), ['a2', 'a1']);
    expect(page.total, 4);
    expect(page.hasMore, isFalse);

    page = await repository.searchAnnotations(
      userId: _user,
      offset: 10,
      limit: 2,
    );
    expect(page.items, isEmpty);
    expect(page.total, 4);
    expect(page.hasMore, isFalse);
  });
}

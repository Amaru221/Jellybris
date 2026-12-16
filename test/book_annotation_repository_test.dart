import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/book_annotation_repository.dart';

import 'test_bootstrap.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Isar isar;
  late DateTime now;
  late BookAnnotationRepository repository;

  BookAnnotation annotation({
    required String id,
    String itemId = 'item-1',
    String userId = 'user-1',
    AnnotationKind kind = AnnotationKind.highlight,
    String format = 'epub',
    int page = 0,
    List<double> rects = const [],
    String cfiStart = '',
    String note = '',
    String selectedText = '',
    int color = 0xFFFFEB3B,
    DateTime? createdAt,
  }) {
    final created = createdAt ?? DateTime.utc(2026, 12, 1, 10, 0, 0);
    return BookAnnotation(
      id: id,
      itemId: itemId,
      userId: userId,
      kind: kind,
      format: format,
      cfiStart: cfiStart,
      page: page,
      rects: rects,
      selectedText: selectedText,
      note: note,
      color: color,
      createdAt: created,
      updatedAt: created,
    );
  }

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_annotation_repo_test');
    isar = await Isar.open([BookAnnotationSchema], directory: tempDir.path);
  });

  setUp(() async {
    await isar.writeTxn(() => isar.bookAnnotations.clear());
    now = DateTime.utc(2026, 12, 16, 9, 0, 0);
    repository = BookAnnotationRepository(isar, clock: () => now);
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('save persists a new annotation offline and marks it dirty', () async {
    final highlight = annotation(
      id: 'ann-1',
      cfiStart: 'epubcfi(/6/2!/4/2/2)',
      selectedText: 'texto seleccionado',
      note: 'nota inicial',
      color: 0xFF90CAF9,
    );

    final saved = await repository.save(highlight);
    expect(saved.dirty, isTrue);
    expect(saved.updatedAt.isAtSameMomentAs(now), isTrue);
    expect(saved.createdAt.isAtSameMomentAs(DateTime.utc(2026, 12, 1, 10)),
        isTrue);

    final loaded = await repository.getById('ann-1');
    expect(loaded, isNotNull);
    expect(loaded!.kind, AnnotationKind.highlight);
    expect(loaded.format, 'epub');
    expect(loaded.cfiStart, 'epubcfi(/6/2!/4/2/2)');
    expect(loaded.selectedText, 'texto seleccionado');
    expect(loaded.note, 'nota inicial');
    expect(loaded.color, 0xFF90CAF9);
    expect(loaded.dirty, isTrue);
    expect(loaded.updatedAt.isAtSameMomentAs(now), isTrue);
  });

  test('save replaces an existing annotation with the same id in place',
      () async {
    final first = await repository.save(annotation(
      id: 'ann-1',
      note: 'original',
      createdAt: DateTime.utc(2026, 12, 1, 10),
    ));
    final originalIsarId = first.isarId;

    now = now.add(const Duration(minutes: 5));
    final updated = await repository.save(annotation(
      id: 'ann-1',
      note: 'editada',
      color: 0xFFA5D6A7,
      createdAt: DateTime.utc(2026, 12, 1, 10),
    ));

    expect(updated.isarId, originalIsarId);
    expect(updated.dirty, isTrue);
    expect(updated.updatedAt.isAtSameMomentAs(now), isTrue);
    final all = await isar.bookAnnotations.where().findAll();
    expect(all, hasLength(1));
    expect(all.single.note, 'editada');
    expect(all.single.color, 0xFFA5D6A7);
  });

  test('save rejects an empty id', () async {
    expect(
      () => repository.save(annotation(id: '   ')),
      throwsArgumentError,
    );
  });

  test('saveAll persists several annotations in one transaction', () async {
    final list = await repository.saveAll([
      annotation(id: 'ann-1', page: 1, format: 'pdf'),
      annotation(id: 'ann-2', page: 2, format: 'pdf', rects: [0.1, 0.2, 0.3, 0.4]),
    ]);
    expect(list, hasLength(2));
    expect(list.every((a) => a.dirty && a.updatedAt.isAtSameMomentAs(now)),
        isTrue);
    final stored = await isar.bookAnnotations.where().findAll();
    expect(stored.map((a) => a.id).toSet(), {'ann-1', 'ann-2'});
    expect(stored.firstWhere((a) => a.id == 'ann-2').rects,
        [0.1, 0.2, 0.3, 0.4]);
  });

  test('listForBook filters by book, user, formats, kind and deletion',
      () async {
    await repository.saveAll([
      annotation(id: 'a1', page: 2, createdAt: DateTime.utc(2026, 12, 1, 9)),
      annotation(
          id: 'a2',
          page: 1,
          kind: AnnotationKind.note,
          format: 'pdf',
          createdAt: DateTime.utc(2026, 12, 1, 8)),
      annotation(id: 'a3', format: 'cbz', createdAt: DateTime.utc(2026, 12, 1, 7)),
      annotation(id: 'other-book', itemId: 'item-2'),
      annotation(id: 'other-user', userId: 'user-2'),
    ]);
    await repository.softDelete('a2');

    final epub = await repository.listForBook(
      itemId: 'item-1',
      userId: 'user-1',
      formats: const {'epub'},
    );
    expect(epub.map((a) => a.id), ['a1']);

    final comics = await repository.listForBook(
      itemId: 'item-1',
      userId: 'user-1',
      formats: const {'cbz', 'cbr'},
    );
    expect(comics.map((a) => a.id), ['a3']);

    final live = await repository.listForBook(
      itemId: 'item-1',
      userId: 'user-1',
    );
    expect(live.map((a) => a.id).toSet(), {'a1', 'a3'});

    final all = await repository.listForBook(
      itemId: 'item-1',
      userId: 'user-1',
      includeDeleted: true,
      sort: AnnotationSort.page,
    );
    expect(all.map((a) => a.id), ['a3', 'a2', 'a1']);

    final notes = await repository.listForBook(
      itemId: 'item-1',
      userId: 'user-1',
      kind: AnnotationKind.note,
      includeDeleted: true,
    );
    expect(notes.map((a) => a.id), ['a2']);
  });

  test('softDelete creates a dirty tombstone and restore brings it back',
      () async {
    await repository.save(annotation(id: 'ann-1', note: 'viva'));

    now = now.add(const Duration(minutes: 1));
    final tombstone = await repository.softDelete('ann-1');
    expect(tombstone, isNotNull);
    expect(tombstone!.isDeleted, isTrue);
    expect(tombstone.dirty, isTrue);
    expect(tombstone.updatedAt.isAtSameMomentAs(now), isTrue);
    expect(tombstone.deletedAt!.isAtSameMomentAs(now), isTrue);

    expect((await repository.listForBook(itemId: 'item-1', userId: 'user-1')),
        isEmpty);
    final withDeleted = await repository.listForBook(
        itemId: 'item-1', userId: 'user-1', includeDeleted: true);
    expect(withDeleted.single.isDeleted, isTrue);

    final pending = await repository.pendingChanges(userId: 'user-1');
    expect(pending.map((a) => a.id), ['ann-1']);
    expect(await repository.pendingUpserts(userId: 'user-1'), isEmpty);
    expect((await repository.pendingTombstones(userId: 'user-1')).single.id,
        'ann-1');
    expect((await repository.tombstones(userId: 'user-1')).single.id, 'ann-1');

    now = now.add(const Duration(minutes: 1));
    final restored = await repository.restore('ann-1');
    expect(restored!.isDeleted, isFalse);
    expect(restored.dirty, isTrue);
    expect(restored.updatedAt.isAtSameMomentAs(now), isTrue);
    expect((await repository.listForBook(itemId: 'item-1', userId: 'user-1'))
        .single
        .id, 'ann-1');
    expect(await repository.tombstones(userId: 'user-1'), isEmpty);

    expect(await repository.softDelete('missing-id'), isNull);
  });

  test('pendingChanges is sorted by updatedAt, limited and per user',
      () async {
    await repository.saveAll([
      annotation(id: 'u1-a', userId: 'user-1'),
      annotation(id: 'u1-b', userId: 'user-1'),
      annotation(id: 'u2-a', userId: 'user-2'),
    ]);
    // Give predictable, distinct update times.
    now = DateTime.utc(2026, 12, 16, 9, 1, 0);
    await repository.save(annotation(id: 'u1-a', userId: 'user-1'));
    now = DateTime.utc(2026, 12, 16, 9, 2, 0);
    await repository.save(annotation(id: 'u1-b', userId: 'user-1'));

    final pending = await repository.pendingChanges(userId: 'user-1');
    expect(pending.map((a) => a.id), ['u1-a', 'u1-b']);

    final limited = await repository.pendingChanges(userId: 'user-1', limit: 1);
    expect(limited.map((a) => a.id), ['u1-a']);

    final user2 = await repository.pendingChanges(userId: 'user-2');
    expect(user2.map((a) => a.id), ['u2-a']);
  });

  test('changesSince returns annotations modified after the given instant',
      () async {
    await repository.save(annotation(id: 'old'));
    final since = now;
    now = now.add(const Duration(minutes: 10));
    await repository.save(annotation(id: 'new'));
    await repository.softDelete('old');
    now = now.add(const Duration(minutes: 10));
    final changed = await repository.changesSince(
        userId: 'user-1', since: since.add(const Duration(seconds: 1)));
    expect(changed.map((a) => a.id).toSet(), {'old', 'new'});
    final liveOnly = await repository.changesSince(
      userId: 'user-1',
      since: since.add(const Duration(seconds: 1)),
      includeDeleted: false,
    );
    expect(liveOnly.map((a) => a.id), ['new']);
  });

  test('markSynced clears dirty and updates sync metadata', () async {
    await repository.save(annotation(id: 'ann-1'));
    expect((await repository.pendingChanges(userId: 'user-1')).length, 1);

    now = now.add(const Duration(minutes: 3));
    final synced = await repository.markSynced(
      'ann-1',
      serverRevision: 7,
    );
    expect(synced, isNotNull);
    expect(synced!.dirty, isFalse);
    expect(synced.serverRevision, 7);
    expect(synced.lastSyncedAt!.isAtSameMomentAs(now), isTrue);
    expect(await repository.pendingChanges(userId: 'user-1'), isEmpty);

    final missing = await repository.markSynced('missing', serverRevision: 1);
    expect(missing, isNull);
  });

  test('purgeSyncedTombstones removes only clean tombstones', () async {
    await repository.saveAll([
      annotation(id: 'synced-old'),
      annotation(id: 'synced-new'),
      annotation(id: 'dirty-tombstone'),
    ]);
    final deletionTime = now;
    for (final id in ['synced-old', 'synced-new', 'dirty-tombstone']) {
      await repository.softDelete(id, deletedAt: deletionTime);
    }
    await repository.markSynced('synced-old', serverRevision: 1);
    await repository.markSynced('synced-new', serverRevision: 1);
    // dirty-tombstone intentionally stays dirty.

    final purged = await repository.purgeSyncedTombstones(
      userId: 'user-1',
      olderThan: deletionTime.add(const Duration(seconds: 1)),
    );
    expect(purged, 2);
    final remaining = await repository.tombstones(userId: 'user-1');
    expect(remaining.map((a) => a.id), ['dirty-tombstone']);
    expect(await repository.getById('synced-old'), isNull);
    expect(await repository.getById('dirty-tombstone'), isNotNull);
  });

  test('purgeSyncedTombstones respects olderThan', () async {
    await repository.save(annotation(id: 'old-delete'));
    await repository.softDelete('old-delete', deletedAt: DateTime.utc(2026, 1, 1));
    await repository.markSynced('old-delete', serverRevision: 1);

    await repository.save(annotation(id: 'new-delete'));
    await repository.softDelete('new-delete', deletedAt: DateTime.utc(2026, 12, 1));
    await repository.markSynced('new-delete', serverRevision: 1);

    final purged = await repository.purgeSyncedTombstones(
      userId: 'user-1',
      olderThan: DateTime.utc(2026, 6, 1),
    );
    expect(purged, 1);
    final remaining = await repository.tombstones(userId: 'user-1');
    expect(remaining.map((a) => a.id), ['new-delete']);
  });

  test('deletePermanently removes a row and reports missing ids', () async {
    await repository.save(annotation(id: 'ann-1'));
    expect(await repository.deletePermanently('ann-1'), isTrue);
    expect(await repository.getById('ann-1'), isNull);
    expect(await repository.deletePermanently('ann-1'), isFalse);
  });

  test('watchForBook emits the current annotations for a book', () async {
    final initial = await repository
        .watchForBook(itemId: 'item-1', userId: 'user-1')
        .first;
    expect(initial, isEmpty);

    await repository.save(annotation(
      id: 'ann-1',
      format: 'pdf',
      page: 3,
      rects: [0.1, 0.2, 0.4, 0.5],
    ));
    await repository.save(annotation(id: 'ann-2', format: 'epub'));
    await repository.softDelete('ann-2');

    final pdf = await repository
        .watchForBook(
          itemId: 'item-1',
          userId: 'user-1',
          formats: const {'pdf'},
        )
        .first;
    expect(pdf.map((a) => a.id), ['ann-1']);
    expect(pdf.single.page, 3);
    expect(pdf.single.rects, [0.1, 0.2, 0.4, 0.5]);

    final all = await repository
        .watchForBook(
          itemId: 'item-1',
          userId: 'user-1',
          includeDeleted: true,
        )
        .first;
    expect(all.map((a) => a.id).toSet(), {'ann-1', 'ann-2'});
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_sync_queue.dart';
import 'package:jellybris/services/book_annotation_repository.dart';

import 'test_bootstrap.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Isar isar;
  late DateTime now;
  late BookAnnotationRepository repository;
  late AnnotationSyncQueue queue;

  BookAnnotation annotation({
    required String id,
    String itemId = 'item-1',
    String userId = 'user-1',
    String note = 'note',
    DateTime? createdAt,
    bool dirty = true,
    int serverRevision = 0,
  }) {
    final created = createdAt ?? DateTime.utc(2026, 12, 1, 10);
    return BookAnnotation(
      id: id,
      itemId: itemId,
      userId: userId,
      kind: AnnotationKind.highlight,
      format: 'epub',
      cfiStart: 'epubcfi(/6/2!/4/2/2)',
      selectedText: 'selected',
      note: note,
      color: 0xFFFFEB3B,
      createdAt: created,
      updatedAt: created,
      dirty: dirty,
      serverRevision: serverRevision,
    );
  }

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_annotation_queue_test');
    isar = await Isar.open([BookAnnotationSchema], directory: tempDir.path);
  });

  setUp(() async {
    await isar.writeTxn(() => isar.bookAnnotations.clear());
    now = DateTime.utc(2026, 12, 16, 9);
    repository = BookAnnotationRepository(isar, clock: () => now);
    queue = AnnotationSyncQueue(repository);
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('enqueues upserts and tombstones and reports queue snapshot', () async {
    await queue.enqueueUpsert(annotation(id: 'a1', itemId: 'item-1'));
    now = now.add(const Duration(seconds: 1));
    await queue.enqueueUpsert(annotation(id: 'b1', itemId: 'item-2'));
    now = now.add(const Duration(seconds: 1));
    await queue.enqueueUpsert(annotation(id: 'c1', itemId: 'item-1'));
    now = now.add(const Duration(seconds: 1));
    final deleted = await queue.enqueueDelete('c1');

    expect(deleted, isNotNull);
    expect(deleted!.deletedAt, now);
    expect(deleted.dirty, isTrue);

    final snapshot = await queue.snapshot(userId: 'user-1');
    expect(snapshot.total, 3);
    expect(snapshot.upsertCount, 2);
    expect(snapshot.tombstoneCount, 1);
    expect(snapshot.isNotEmpty, isTrue);
    expect(await queue.pendingCount(userId: 'user-1'), 3);
    expect(await queue.pendingCount(userId: 'user-1', itemId: 'item-1'), 2);

    final item2 = await queue.pending(userId: 'user-1', itemId: 'item-2');
    expect(item2.map((a) => a.id), ['b1']);

    final limited = await queue.pending(userId: 'user-1', limit: 1);
    expect(limited, hasLength(1));
    expect(limited.single.id, 'a1');
  });

  test('pending queue includes only dirty rows of the requested user', () async {
    await queue.enqueueUpsert(annotation(id: 'mine', userId: 'user-1'));
    await queue.enqueueUpsert(annotation(id: 'theirs', userId: 'user-2'));
    final clean = annotation(id: 'clean', userId: 'user-1', dirty: false)
      ..lastSyncedAt = now
      ..serverRevision = 3;
    await repository.applyRemote(clean, syncedAt: now);

    final pending = await queue.pending(userId: 'user-1');
    expect(pending.map((a) => a.id), ['mine']);
  });

  test('markSynced clears pending state while preserving content', () async {
    await queue.enqueueUpsert(annotation(id: 'a1', note: 'local note'));
    now = now.add(const Duration(minutes: 2));

    final synced = await queue.markSynced(
      'a1',
      serverRevision: 4,
      syncedAt: now,
    );

    expect(synced, isNotNull);
    expect(synced!.dirty, isFalse);
    expect(synced.conflict, isFalse);
    expect(synced.serverRevision, 4);
    expect(synced.lastSyncedAt, now);
    expect(synced.note, 'local note');
    expect(await queue.pending(userId: 'user-1'), isEmpty);
  });

  test('applyServerVersion inserts/updates clean rows including tombstones',
      () async {
    final local = await queue.enqueueUpsert(annotation(
      id: 'a1',
      note: 'old local',
      createdAt: DateTime.utc(2026, 12, 1, 10),
    ));
    final localIsarId = local.isarId;

    final remoteDeletedAt = DateTime.utc(2026, 12, 16, 10, 30);
    final remote = annotation(
      id: 'a1',
      note: 'server note',
      dirty: false,
      serverRevision: 5,
      createdAt: DateTime.utc(2026, 12, 1, 10),
    )
      ..updatedAt = DateTime.utc(2026, 12, 16, 10, 30)
      ..deletedAt = remoteDeletedAt;

    final stored = await queue.applyServerVersion(
      remote,
      syncedAt: DateTime.utc(2026, 12, 16, 10, 31),
    );

    expect(stored.isarId, localIsarId);
    expect(stored.dirty, isFalse);
    expect(stored.note, 'server note');
    expect(stored.deletedAt, remoteDeletedAt);
    expect(stored.serverRevision, 5);
    expect(stored.lastSyncedAt, DateTime.utc(2026, 12, 16, 10, 31));

    final reloaded = await repository.getById('a1');
    expect(reloaded!.note, 'server note');
    expect(reloaded.dirty, isFalse);

    final remoteOnly = annotation(
      id: 'remote-only',
      note: 'from another device',
      dirty: false,
      serverRevision: 2,
    );
    final inserted = await queue.applyServerVersion(remoteOnly);
    expect(inserted.id, 'remote-only');
    expect(inserted.dirty, isFalse);
    expect(await repository.listForBook(itemId: 'item-1', userId: 'user-1'),
        hasLength(1));
  });
}

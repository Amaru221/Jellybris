import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/annotation_dto.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/services/annotation_sync_engine.dart';
import 'package:jellybris/services/annotation_sync_queue.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_id.dart';

import 'test_bootstrap.dart';

const _userId = '11111111-1111-1111-1111-111111111111';
const _item1 = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _item2 = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
const _id1 = '00000000-0000-0000-0000-000000000001';
const _id2 = '00000000-0000-0000-0000-000000000002';

class _SyncCall {
  final int changeCount;
  final DateTime? since;
  final String? itemId;

  const _SyncCall(this.changeCount, this.since, this.itemId);
}

class _FakeAnnotationApi extends AnnotationApi {
  _FakeAnnotationApi()
      : super(
          session: const AnnotationApiSession(
            serverUrl: 'http://fake-jellyfin',
            accessToken: 'token',
          ),
        );

  final Map<String, AnnotationDto> _server = <String, AnnotationDto>{};
  final List<_SyncCall> calls = <_SyncCall>[];
  String activeUserId = _userId;
  DateTime serverNow = DateTime.utc(2026, 12, 16, 10);

  void seed(AnnotationDto dto) {
    _server['${dto.userId}|${dto.id}'] = dto;
  }

  AnnotationDto? serverGet(String id, {String? userId}) =>
      _server['${userId ?? activeUserId}|$id'];

  List<AnnotationDto> get serverAnnotations => _server.values.toList();

  @override
  Future<AnnotationSyncResult> syncAnnotations({
    Iterable<BookAnnotation> changes = const <BookAnnotation>[],
    DateTime? since,
    String? itemId,
    CancelToken? cancelToken,
  }) async {
    final changeList = changes.toList(growable: false);
    calls.add(_SyncCall(changeList.length, since, itemId));

    for (final local in changeList) {
      final request = AnnotationDto.fromLocal(local);
      final key = '$activeUserId|${request.id}';
      final existing = _server[key];
      final saved = AnnotationDto(
        id: request.id,
        userId: activeUserId,
        itemId: request.itemId,
        kind: request.kind,
        format: request.format,
        cfiStart: request.cfiStart,
        cfiEnd: request.cfiEnd,
        page: request.page,
        rects: request.rects,
        selectedText: request.selectedText,
        note: request.note,
        color: request.color,
        createdAt: existing?.createdAt ?? request.createdAt,
        updatedAt: serverNow,
        deletedAt: request.deletedAt,
        revision: (existing?.revision ?? 0) + 1,
      );
      _server[key] = saved;
    }

    final changed = _server.values
        .where((dto) =>
            dto.userId == activeUserId &&
            (itemId == null || dto.itemId == itemId) &&
            (since == null || dto.updatedAt.isAfter(since.toUtc())))
        .toList()
      ..sort((a, b) {
        final byUpdated = a.updatedAt.compareTo(b.updatedAt);
        if (byUpdated != 0) return byUpdated;
        final byRevision = a.revision.compareTo(b.revision);
        if (byRevision != 0) return byRevision;
        return a.id.compareTo(b.id);
      });

    final serverTime = serverNow;
    serverNow = serverNow.add(const Duration(seconds: 1));
    return AnnotationSyncResult(
      serverTime: serverTime,
      applied: changeList.length,
      annotations: changed,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Isar isar;
  late DateTime localNow;
  late BookAnnotationRepository repository;
  late AnnotationSyncQueue queue;
  late AnnotationConflictRepository conflictRepository;
  late _FakeAnnotationApi api;
  late InMemoryAnnotationSyncCursorStore cursorStore;
  late AnnotationSyncEngine engine;
  var conflictCounter = 0;

  BookAnnotation localAnnotation({
    String id = _id1,
    String userId = _userId,
    String itemId = _item1,
    String note = 'local note',
    DateTime? createdAt,
    DateTime? updatedAt,
    AnnotationKind kind = AnnotationKind.highlight,
    List<double> rects = const [0.1, 0.2, 0.5, 0.25],
    int serverRevision = 0,
    bool dirty = true,
    bool conflict = false,
  }) {
    final created = createdAt ?? DateTime.utc(2026, 12, 1, 10);
    return BookAnnotation(
      id: id,
      itemId: itemId,
      userId: userId,
      kind: kind,
      format: 'epub',
      cfiStart: 'epubcfi(/6/4!/4/2/1:0)',
      cfiEnd: 'epubcfi(/6/4!/4/2/1:10)',
      page: 2,
      rects: rects,
      selectedText: 'selected',
      note: note,
      color: 0xFFFFEB3B,
      createdAt: created,
      updatedAt: updatedAt ?? localNow,
      dirty: dirty,
      conflict: conflict,
      serverRevision: serverRevision,
    );
  }

  AnnotationDto remoteDto({
    String id = _id1,
    String userId = _userId,
    String itemId = _item1,
    String note = 'remote note',
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    int revision = 1,
  }) {
    return AnnotationDto(
      id: id,
      userId: userId,
      itemId: itemId,
      kind: AnnotationKind.highlight,
      format: 'epub',
      cfiStart: 'epubcfi(/6/4!/4/2/1:0)',
      cfiEnd: 'epubcfi(/6/4!/4/2/1:10)',
      page: 2,
      rects: const [0.1, 0.2, 0.5, 0.25],
      selectedText: 'selected',
      note: note,
      color: 0xFFFFEB3B,
      createdAt: createdAt ?? DateTime.utc(2026, 12, 1, 10),
      updatedAt: updatedAt ?? DateTime.utc(2026, 12, 16, 10),
      deletedAt: deletedAt,
      revision: revision,
    );
  }

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir =
        await Directory.systemTemp.createTemp('jb_annotation_engine_test');
    isar = await Isar.open(
      [BookAnnotationSchema, AnnotationConflictSchema],
      directory: tempDir.path,
    );
  });

  setUp(() async {
    await isar.writeTxn(() async {
      await isar.bookAnnotations.clear();
      await isar.annotationConflicts.clear();
    });
    localNow = DateTime.utc(2026, 12, 16, 10);
    repository = BookAnnotationRepository(isar, clock: () => localNow);
    queue = AnnotationSyncQueue(repository);
    conflictRepository =
        AnnotationConflictRepository(isar, clock: () => localNow);
    api = _FakeAnnotationApi();
    cursorStore = InMemoryAnnotationSyncCursorStore();
    conflictCounter = 0;
    engine = AnnotationSyncEngine(
      api: api,
      queue: queue,
      conflictRepository: conflictRepository,
      cursorStore: cursorStore,
      conflictIdGenerator: () =>
          '99999999-9999-4999-8999-${(++conflictCounter).toString().padLeft(12, '0')}',
      clock: () => localNow,
    );
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('sync pulls remote annotations, persists cursor and is incremental',
      () async {
    api.seed(remoteDto(revision: 3, note: 'from server'));

    final first = await engine.sync(userId: _userId);

    expect(first.pulledCount, 1);
    expect(first.pushedCount, 0);
    expect(api.calls, hasLength(1));
    expect(api.calls.single.changeCount, 0);
    expect(api.calls.single.since, isNull);
    final local = await repository.getById(_id1);
    expect(local, isNotNull);
    expect(local!.note, 'from server');
    expect(local.dirty, isFalse);
    expect(local.serverRevision, 3);
    expect(local.lastSyncedAt!.isAtSameMomentAs(first.serverTime), isTrue);

    final scope = AnnotationSyncEngine.cursorScope(
      serverUrl: api.session.normalizedServerUrl,
      userId: _userId,
    );
    expect(await cursorStore.read(scope), first.serverTime);

    final second = await engine.sync(userId: _userId);
    expect(second.pulledCount, 0);
    expect(api.calls.last.since, first.serverTime);

    api.seed(remoteDto(
      revision: 4,
      note: 'newer remote',
      updatedAt: DateTime.utc(2026, 12, 16, 11),
    ));
    final third = await engine.sync(userId: _userId);
    expect(third.pulledCount, 1);
    expect((await repository.getById(_id1))!.note, 'newer remote');
    expect((await repository.getById(_id1))!.serverRevision, 4);
  });

  test('sync pushes pending upserts and tombstones then clears dirty',
      () async {
    await queue.enqueueUpsert(localAnnotation(note: 'new local'));

    final first = await engine.sync(userId: _userId);

    expect(first.pulledCount, 0);
    expect(first.pushedCount, 1);
    expect(first.appliedCount, 1);
    expect(api.calls, hasLength(2));
    expect(api.calls[0].changeCount, 0);
    expect(api.calls[1].changeCount, 1);
    var storedLocal = await repository.getById(_id1);
    expect(storedLocal!.dirty, isFalse);
    expect(storedLocal.serverRevision, 1);
    expect(storedLocal.note, 'new local');
    var serverValue = api.serverGet(_id1);
    expect(serverValue, isNotNull);
    expect(serverValue!.note, 'new local');
    expect(serverValue.revision, 1);

    localNow = localNow.add(const Duration(minutes: 1));
    await queue.enqueueDelete(_id1);
    final deletedAt = localNow;
    final second = await engine.sync(userId: _userId);

    expect(second.pushedCount, 1);
    storedLocal = await repository.getById(_id1);
    expect(storedLocal!.dirty, isFalse);
    expect(storedLocal.deletedAt!.isAtSameMomentAs(deletedAt), isTrue);
    expect(storedLocal.serverRevision, 2);
    serverValue = api.serverGet(_id1);
    expect(serverValue!.deletedAt!.isAtSameMomentAs(deletedAt), isTrue);
    expect(serverValue.revision, 2);
  });

  test('conflict: newer remote wins and local edit is preserved as copy',
      () async {
    localNow = DateTime.utc(2026, 12, 16, 9);
    await queue.enqueueUpsert(localAnnotation(
      note: 'local edit',
      updatedAt: DateTime.utc(2026, 12, 16, 9),
      serverRevision: 1,
    ));
    api.seed(remoteDto(
      note: 'remote edit',
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    ));
    api.serverNow = DateTime.utc(2026, 12, 16, 10, 1);

    final summary = await engine.sync(userId: _userId);

    expect(summary.conflicts, hasLength(1));
    final conflict = summary.conflicts.single;
    expect(conflict.annotationId, _id1);
    expect(conflict.winner, AnnotationSyncWinner.remote);
    expect(conflict.conflictCopyId, isNotNull);

    final original = await repository.getById(_id1);
    expect(original!.note, 'remote edit');
    expect(original.dirty, isFalse);
    expect(original.serverRevision, 2);

    final copy = await repository.getById(conflict.conflictCopyId!);
    expect(copy, isNotNull);
    expect(copy!.note, 'local edit');
    expect(copy.dirty, isFalse);
    expect(copy.serverRevision, 1);
    expect(api.serverGet(conflict.conflictCopyId!), isNotNull);
  });

  test('conflict: newer local wins and remote version is preserved as copy',
      () async {
    localNow = DateTime.utc(2026, 12, 16, 10, 30);
    await queue.enqueueUpsert(localAnnotation(
      note: 'local edit',
      updatedAt: DateTime.utc(2026, 12, 16, 10, 30),
      serverRevision: 1,
    ));
    api.seed(remoteDto(
      note: 'remote edit',
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    ));

    final summary = await engine.sync(userId: _userId);

    expect(summary.conflicts, hasLength(1));
    final conflict = summary.conflicts.single;
    expect(conflict.winner, AnnotationSyncWinner.local);
    expect(conflict.conflictCopyId, isNotNull);
    expect(summary.pushedCount, 2);

    final original = await repository.getById(_id1);
    expect(original!.note, 'local edit');
    expect(original.dirty, isFalse);
    expect(original.serverRevision, 3);
    expect(api.serverGet(_id1)!.note, 'local edit');
    expect(api.serverGet(_id1)!.revision, 3);

    final copy = await repository.getById(conflict.conflictCopyId!);
    expect(copy!.note, 'remote edit');
    expect(copy.dirty, isFalse);
    expect(copy.serverRevision, 1);
    expect(api.serverGet(conflict.conflictCopyId!)!.note, 'remote edit');
  });

  test('conflict is persisted with local and remote snapshots', () async {
    localNow = DateTime.utc(2026, 12, 16, 9);
    await queue.enqueueUpsert(localAnnotation(
      note: 'local edit',
      updatedAt: DateTime.utc(2026, 12, 16, 9),
      serverRevision: 1,
    ));
    api.seed(remoteDto(
      note: 'remote edit',
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    ));
    api.serverNow = DateTime.utc(2026, 12, 16, 10, 1);

    final summary = await engine.sync(userId: _userId);
    final conflict = summary.conflicts.single;

    final records = await conflictRepository.listForUser(_userId);
    expect(records, hasLength(1));
    final record = records.single;
    expect(record.itemId, _item1);
    expect(record.annotationId, _id1);
    expect(record.conflictCopyId, conflict.conflictCopyId);
    expect(conflictRepository.localAnnotation(record).note, 'local edit');
    expect(conflictRepository.remoteAnnotation(record).note, 'remote edit');
    expect(await conflictRepository.countForUser(_userId), 1);
  });

  test('remote tombstone wins over an older clean local annotation', () async {
    await repository.applyRemote(localAnnotation(
      note: 'live',
      dirty: false,
      serverRevision: 1,
    )..updatedAt = DateTime.utc(2026, 12, 16, 9));
    api.seed(remoteDto(
      note: 'live',
      deletedAt: DateTime.utc(2026, 12, 16, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    ));

    final summary = await engine.sync(userId: _userId);

    expect(summary.pulledCount, 1);
    expect(summary.pushedCount, 0);
    final local = await repository.getById(_id1);
    expect(
      local!.deletedAt!.isAtSameMomentAs(DateTime.utc(2026, 12, 16, 10)),
      isTrue,
    );
    expect(local.dirty, isFalse);
    expect(local.serverRevision, 2);
    expect(
      await repository.listForBook(itemId: _item1, userId: _userId),
      isEmpty,
    );
  });

  test('sync migrates legacy non-UUID pending ids before uploading', () async {
    await queue.enqueueUpsert(localAnnotation(
      id: 'ann-legacy-123',
      note: 'legacy note',
    ));

    final summary = await engine.sync(userId: _userId);

    expect(summary.pushedCount, 1);
    expect(await repository.getById('ann-legacy-123'), isNull);
    final serverAnnotations = api.serverAnnotations;
    expect(serverAnnotations, hasLength(1));
    final uploadedId = serverAnnotations.single.id;
    expect(uploadedId, isNot('ann-legacy-123'));
    expect(isValidAnnotationUuid(uploadedId), isTrue);
    final local = await repository.getById(uploadedId);
    expect(local, isNotNull);
    expect(local!.dirty, isFalse);
    expect(local.note, 'legacy note');
    expect(local.serverRevision, 1);
  });

  test('book-scoped sync only pushes/pulls that item and keeps other pending',
      () async {
    await queue.enqueueUpsert(localAnnotation(id: _id1, itemId: _item1));
    await queue.enqueueUpsert(localAnnotation(
      id: _id2,
      itemId: _item2,
      note: 'other book',
    ));
    api.seed(remoteDto(
      id: '00000000-0000-0000-0000-000000000099',
      itemId: _item2,
      note: 'remote other book',
      revision: 1,
    ));

    final summary = await engine.sync(userId: _userId, itemId: _item1);

    expect(summary.pulledCount, 0);
    expect(summary.pushedCount, 1);
    expect(api.calls.every((call) => call.itemId == _item1), isTrue);
    expect(api.serverGet(_id1), isNotNull);
    expect(api.serverGet(_id2), isNull);
    expect(await repository.getById(_id1), isNotNull);
    final other = await repository.getById(_id2);
    expect(other!.dirty, isTrue);
    expect(other.note, 'other book');
  });
}

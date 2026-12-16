import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/services/book_annotation_repository.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _id = '00000000-0000-0000-0000-000000000001';
const _copyId = '00000000-0000-0000-0000-000000000002';

BookAnnotation _annotation({
  String id = _id,
  String note = 'note',
  String itemId = _item,
  bool dirty = false,
  bool conflict = false,
  int revision = 1,
}) =>
    BookAnnotation(
      id: id,
      itemId: itemId,
      userId: _user,
      kind: AnnotationKind.highlight,
      format: 'epub',
      cfiStart: 'epubcfi(/6/4!/4/2/1:0)',
      cfiEnd: 'epubcfi(/6/4!/4/2/1:10)',
      page: 2,
      rects: const [0.1, 0.2, 0.5, 0.25],
      selectedText: 'selected text',
      note: note,
      color: 0xFFFFEB3B,
      createdAt: DateTime.utc(2026, 12, 1, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      dirty: dirty,
      conflict: conflict,
      serverRevision: revision,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late BookAnnotationRepository annotations;
  late AnnotationConflictRepository conflicts;
  late AnnotationConflictResolver resolver;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_conflict_repo_test');
    isar = await Isar.open(
      [BookAnnotationSchema, AnnotationConflictSchema],
      directory: tempDir.path,
    );
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  setUp(() async {
    await isar.writeTxn(() async {
      await isar.bookAnnotations.clear();
      await isar.annotationConflicts.clear();
    });
    annotations = BookAnnotationRepository(isar);
    conflicts = AnnotationConflictRepository(isar);
    resolver = AnnotationConflictResolver(
      conflicts: conflicts,
      annotations: annotations,
    );
  });

  test('stores conflicts with both snapshots and decodes them', () async {
    final local = _annotation(note: 'local note', dirty: true, conflict: true);
    final remote = _annotation(note: 'remote note', revision: 2);

    final record = await conflicts.addConflict(
      local: local,
      remote: remote,
      conflictCopyId: _copyId,
    );

    expect(await conflicts.countForUser(_user), 1);
    final list = await conflicts.listForUser(_user);
    expect(list.single.id, record.id);
    expect(record.itemId, _item);
    expect(record.annotationId, _id);
    expect(record.conflictCopyId, _copyId);

    final decodedLocal = conflicts.localAnnotation(record);
    expect(decodedLocal.note, 'local note');
    expect(decodedLocal.selectedText, 'selected text');
    expect(decodedLocal.page, 2);
    expect(decodedLocal.rects, [0.1, 0.2, 0.5, 0.25]);
    expect(decodedLocal.kind, AnnotationKind.highlight);
    expect(decodedLocal.createdAt, DateTime.utc(2026, 12, 1, 10));

    final decodedRemote = conflicts.remoteAnnotation(record);
    expect(decodedRemote.note, 'remote note');
    expect(decodedRemote.serverRevision, 2);

    final watched = await conflicts.watchForUser(_user).first;
    expect(watched, hasLength(1));
    await conflicts.removeConflict(record.id);
    expect(await conflicts.countForUser(_user), 0);
  });

  test('keepLocal keeps local content, removes copy and clears conflict',
      () async {
    await annotations
        .applyRemote(_annotation(note: 'remote note', revision: 2));
    await annotations.save(_annotation(id: _copyId, note: 'local note'));
    final record = await conflicts.addConflict(
      local: _annotation(note: 'local note', dirty: true, conflict: true),
      remote: _annotation(note: 'remote note', revision: 2),
      conflictCopyId: _copyId,
    );

    await resolver.keepLocal(record);

    final original = await annotations.getById(_id);
    expect(original!.note, 'local note');
    expect(original.dirty, isTrue);
    expect(original.conflict, isFalse);
    final copy = await annotations.getById(_copyId);
    expect(copy, isNotNull);
    expect(copy!.isDeleted, isTrue);
    expect(copy.dirty, isTrue);
    expect(await conflicts.countForUser(_user), 0);
  });

  test('keepRemote keeps remote content, removes copy and queues canonical',
      () async {
    await annotations.applyRemote(_annotation(note: 'local note', revision: 3));
    await annotations.save(_annotation(id: _copyId, note: 'remote saved copy'));
    final record = await conflicts.addConflict(
      local: _annotation(note: 'local note', dirty: true),
      remote: _annotation(note: 'remote note', revision: 2),
      conflictCopyId: _copyId,
    );

    await resolver.keepRemote(record);

    final original = await annotations.getById(_id);
    expect(original!.note, 'remote note');
    expect(original.dirty, isTrue);
    expect(original.conflict, isFalse);
    final copy = await annotations.getById(_copyId);
    expect(copy!.isDeleted, isTrue);
    expect(await conflicts.countForUser(_user), 0);
  });

  test('keepBoth preserves local and remote as independent annotations',
      () async {
    await annotations
        .applyRemote(_annotation(note: 'remote winner', revision: 2));
    await annotations.save(_annotation(id: _copyId, note: 'local loser'));
    final record = await conflicts.addConflict(
      local: _annotation(note: 'local edit', dirty: true),
      remote: _annotation(note: 'remote edit', revision: 2),
      conflictCopyId: _copyId,
    );

    await resolver.keepBoth(record);

    final original = await annotations.getById(_id);
    final copy = await annotations.getById(_copyId);
    expect(original!.note, 'local edit');
    expect(original.dirty, isTrue);
    expect(original.conflict, isFalse);
    expect(copy!.note, 'remote edit');
    expect(copy.dirty, isTrue);
    expect(copy.isDeleted, isFalse);
    expect(copy.id, isNot(original.id));
    expect(await conflicts.countForUser(_user), 0);
  });

  test('keepBoth creates a new annotation when no conflict copy exists',
      () async {
    await annotations
        .applyRemote(_annotation(note: 'remote edit', revision: 2));
    final record = await conflicts.addConflict(
      local: _annotation(note: 'local edit', dirty: true),
      remote: _annotation(note: 'remote edit', revision: 2),
    );

    await resolver.keepBoth(record);

    final all = await annotations.listForBook(itemId: _item, userId: _user);
    expect(all, hasLength(2));
    expect(all.map((a) => a.note).toSet(), {'local edit', 'remote edit'});
    expect(all.every((a) => a.dirty), isTrue);
    expect(await conflicts.countForUser(_user), 0);
  });

  test('markResolved clears conflict flags without discarding pending rows',
      () async {
    await annotations.save(_annotation(dirty: true, conflict: true));
    await annotations
        .save(_annotation(id: _copyId, dirty: true, conflict: true));
    final record = await conflicts.addConflict(
      local: _annotation(note: 'local', dirty: true, conflict: true),
      remote: _annotation(note: 'remote'),
      conflictCopyId: _copyId,
    );

    await resolver.markResolved(record);

    final original = await annotations.getById(_id);
    final copy = await annotations.getById(_copyId);
    expect(original!.conflict, isFalse);
    expect(original.dirty, isTrue);
    expect(copy!.conflict, isFalse);
    expect(copy.dirty, isTrue);
    expect(await conflicts.countForUser(_user), 0);
  });
}

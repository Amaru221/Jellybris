import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';

import 'test_bootstrap.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Isar isar;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_annotations_test');
    isar = await Isar.open([BookAnnotationSchema], directory: tempDir.path);
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('persists highlights, notes and bookmarks with sync metadata', () async {
    final now = DateTime.utc(2026, 12, 15, 12, 0, 0);
    final highlight = BookAnnotation(
      id: 'ann-highlight-1',
      itemId: 'item-1',
      userId: 'user-1',
      kind: AnnotationKind.highlight,
      format: 'epub',
      cfiStart: 'epubcfi(/6/2!/4/2/2)',
      cfiEnd: 'epubcfi(/6/2!/4/2/4)',
      selectedText: 'texto seleccionado',
      note: 'nota inicial',
      color: 0xFFFFEB3B,
      createdAt: now,
      updatedAt: now,
    );
    final bookmark = BookAnnotation(
      id: 'ann-bookmark-1',
      itemId: 'item-1',
      userId: 'user-1',
      kind: AnnotationKind.bookmark,
      format: 'pdf',
      page: 12,
      dirty: false,
      serverRevision: 3,
      createdAt: now,
      updatedAt: now,
    );
    final otherUser = BookAnnotation(
      id: 'ann-other-user',
      itemId: 'item-1',
      userId: 'user-2',
      kind: AnnotationKind.note,
      format: 'epub',
      note: 'no debe verse desde user-1',
      createdAt: now,
      updatedAt: now,
    );

    await isar.writeTxn(() async {
      await isar.bookAnnotations.putAll([highlight, bookmark, otherUser]);
    });

    final stored = await isar.bookAnnotations
        .filter()
        .itemIdEqualTo('item-1')
        .and()
        .userIdEqualTo('user-1')
        .sortByPage()
        .findAll();
    expect(stored.length, 2);

    final storedHighlight =
        stored.firstWhere((annotation) => annotation.id == 'ann-highlight-1');
    expect(storedHighlight.kind, AnnotationKind.highlight);
    expect(storedHighlight.cfiStart, 'epubcfi(/6/2!/4/2/2)');
    expect(storedHighlight.cfiEnd, 'epubcfi(/6/2!/4/2/4)');
    expect(storedHighlight.selectedText, 'texto seleccionado');
    expect(storedHighlight.note, 'nota inicial');
    expect(storedHighlight.color, 0xFFFFEB3B);
    expect(storedHighlight.rects, isEmpty);
    expect(storedHighlight.dirty, isTrue);
    // Isar stores the instant and reads it back with a local timezone marker.
    expect(storedHighlight.createdAt.isAtSameMomentAs(now), isTrue);
    expect(storedHighlight.updatedAt.isAtSameMomentAs(now), isTrue);

    final storedBookmark =
        stored.firstWhere((annotation) => annotation.kind == AnnotationKind.bookmark);
    expect(storedBookmark.page, 12);
    expect(storedBookmark.dirty, isFalse);
    expect(storedBookmark.serverRevision, 3);

    final pending = await isar.bookAnnotations.filter().dirtyEqualTo(true).findAll();
    expect(pending.map((annotation) => annotation.id).toSet(),
        {'ann-highlight-1', 'ann-other-user'});

    // Edit + soft delete (tombstone) keeps the row and marks it dirty for sync.
    final editedAt = now.add(const Duration(minutes: 5));
    await isar.writeTxn(() async {
      storedHighlight
        ..note = 'nota editada'
        ..updatedAt = editedAt
        ..deletedAt = editedAt
        ..dirty = true;
      await isar.bookAnnotations.put(storedHighlight);
    });

    final updated = await isar.bookAnnotations
        .where()
        .idEqualTo('ann-highlight-1')
        .findFirst();
    expect(updated, isNotNull);
    expect(updated!.note, 'nota editada');
    expect(updated.updatedAt.isAtSameMomentAs(editedAt), isTrue);
    expect(updated.deletedAt!.isAtSameMomentAs(editedAt), isTrue);
    expect(updated.isDeleted, isTrue);
  });
}

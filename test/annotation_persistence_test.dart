import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_rect_utils.dart';
import 'package:jellybris/utils/pdf_annotation_utils.dart';

import 'test_bootstrap.dart';

class _NoNetworkOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    throw StateError('Network access is not allowed during offline tests');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Isar isar;
  final fixedNow = DateTime.utc(2026, 12, 16, 10, 0, 0);

  Future<Isar> openDatabase() =>
      Isar.open([BookAnnotationSchema], directory: tempDir.path);

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_annotation_persist');
  });

  setUp(() async {
    // Start from a clean database file for every test.
    try {
      isar = await Isar.open([BookAnnotationSchema], directory: tempDir.path);
      await isar.writeTxn(() => isar.bookAnnotations.clear());
      await isar.close(deleteFromDisk: false);
    } catch (_) {}
  });

  tearDownAll(() async {
    try {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  test('annotations survive an app restart with their full localizers',
      () async {
    isar = await openDatabase();
    var repository = BookAnnotationRepository(isar, clock: () => fixedNow);
    final epub = BookAnnotation(
      id: 'epub-1',
      itemId: 'book-1',
      userId: 'user-1',
      kind: AnnotationKind.highlight,
      format: 'epub',
      cfiStart: 'epubcfi(/6/14!/4/2/2/2/1:0)',
      selectedText: 'Un fragmento del capítulo',
      note: 'nota epub',
      color: 0xFF90CAF9,
      createdAt: fixedNow,
      updatedAt: fixedNow,
      dirty: true,
    );
    final pdf = BookAnnotation(
      id: 'pdf-1',
      itemId: 'book-1',
      userId: 'user-1',
      kind: AnnotationKind.note,
      format: 'pdf',
      page: 4,
      rects: [0.1, 0.2, 0.5, 0.25],
      selectedText: 'texto pdf',
      note: 'nota pdf',
      color: 0xFFFFEB3B,
      createdAt: fixedNow,
      updatedAt: fixedNow,
      dirty: true,
    );
    final comic = BookAnnotation(
      id: 'cbz-1',
      itemId: 'book-1',
      userId: 'user-1',
      kind: AnnotationKind.note,
      format: 'cbz',
      page: 2,
      rects: [0.2, 0.3, 0.8, 0.7],
      note: 'zona del cómic',
      color: 0xFFA5D6A7,
      createdAt: fixedNow,
      updatedAt: fixedNow,
      dirty: true,
    );
    await repository.saveAll([epub, pdf, comic]);

    // Simulate closing and reopening the application.
    await isar.close(deleteFromDisk: false);
    isar = await openDatabase();
    repository = BookAnnotationRepository(isar, clock: () => fixedNow);

    final restored = await repository.listForBook(
      itemId: 'book-1',
      userId: 'user-1',
    );
    expect(restored, hasLength(3));

    final restoredEpub =
        restored.firstWhere((a) => a.id == 'epub-1');
    expect(restoredEpub.format, 'epub');
    expect(restoredEpub.kind, AnnotationKind.highlight);
    expect(restoredEpub.cfiStart, 'epubcfi(/6/14!/4/2/2/2/1:0)');
    expect(restoredEpub.selectedText, 'Un fragmento del capítulo');
    expect(restoredEpub.note, 'nota epub');
    expect(restoredEpub.color, 0xFF90CAF9);
    expect(restoredEpub.dirty, isTrue);

    final restoredPdf = restored.firstWhere((a) => a.id == 'pdf-1');
    expect(restoredPdf.page, 4);
    expect(restoredPdf.rects, [0.1, 0.2, 0.5, 0.25]);
    expect(restoredPdf.note, 'nota pdf');
    expect(restoredPdf.kind, AnnotationKind.note);

    final restoredComic = restored.firstWhere((a) => a.id == 'cbz-1');
    expect(restoredComic.format, 'cbz');
    expect(restoredComic.page, 2);
    expect(restoredComic.rects, [0.2, 0.3, 0.8, 0.7]);
    expect(restoredComic.note, 'zona del cómic');

    final pending = await repository.pendingChanges(userId: 'user-1');
    expect(pending.map((a) => a.id).toSet(), {'epub-1', 'pdf-1', 'cbz-1'});

    await isar.close(deleteFromDisk: false);
  });

  test('edits made offline stay dirty and survive a restart', () async {
    isar = await openDatabase();
    var repository = BookAnnotationRepository(isar, clock: () => fixedNow);
    await repository.save(BookAnnotation(
      id: 'ann-edit',
      itemId: 'book-2',
      userId: 'user-1',
      kind: AnnotationKind.highlight,
      format: 'pdf',
      page: 1,
      rects: [0.1, 0.1, 0.2, 0.2],
      note: 'original',
      color: 0xFFFFEB3B,
      createdAt: fixedNow,
      updatedAt: fixedNow,
    ));

    final editedAt = fixedNow.add(const Duration(minutes: 5));
    repository = BookAnnotationRepository(isar, clock: () => editedAt);
    final stored = await repository.getById('ann-edit');
    stored!
      ..note = 'editada sin red'
      ..color = 0xFFF48FB1;
    await repository.save(stored);

    await isar.close(deleteFromDisk: false);
    isar = await openDatabase();
    repository = BookAnnotationRepository(isar, clock: () => editedAt);
    final reloaded = await repository.getById('ann-edit');
    expect(reloaded!.note, 'editada sin red');
    expect(reloaded.color, 0xFFF48FB1);
    expect(reloaded.dirty, isTrue);
    expect(reloaded.updatedAt.isAtSameMomentAs(editedAt), isTrue);
    expect(reloaded.createdAt.isAtSameMomentAs(fixedNow), isTrue);
    await isar.close(deleteFromDisk: false);
  });

  test('tombstones persist across restart and block the annotation', () async {
    isar = await openDatabase();
    var repository = BookAnnotationRepository(isar, clock: () => fixedNow);
    await repository.save(BookAnnotation(
      id: 'ann-delete',
      itemId: 'book-3',
      userId: 'user-1',
      kind: AnnotationKind.bookmark,
      format: 'cbz',
      page: 3,
      createdAt: fixedNow,
      updatedAt: fixedNow,
    ));
    final deletedAt = fixedNow.add(const Duration(minutes: 1));
    await repository.softDelete('ann-delete', deletedAt: deletedAt);

    await isar.close(deleteFromDisk: false);
    isar = await openDatabase();
    repository = BookAnnotationRepository(isar, clock: () => deletedAt);
    expect(
      await repository.listForBook(itemId: 'book-3', userId: 'user-1'),
      isEmpty,
    );
    final all = await repository.listForBook(
      itemId: 'book-3',
      userId: 'user-1',
      includeDeleted: true,
    );
    expect(all.single.isDeleted, isTrue);
    expect(all.single.deletedAt!.isAtSameMomentAs(deletedAt), isTrue);
    expect((await repository.pendingTombstones(userId: 'user-1')).single.id,
        'ann-delete');

    final restored = await repository.restore('ann-delete');
    expect(restored!.isDeleted, isFalse);
    expect(restored.dirty, isTrue);
    expect(
      (await repository.listForBook(itemId: 'book-3', userId: 'user-1'))
          .single
          .id,
      'ann-delete',
    );
    await isar.close(deleteFromDisk: false);
  });

  test('localizers restore the rendered rectangles after reopening', () async {
    isar = await openDatabase();
    final repository = BookAnnotationRepository(isar, clock: () => fixedNow);
    await repository.saveAll([
      BookAnnotation(
        id: 'pdf-localizer',
        itemId: 'book-4',
        userId: 'user-1',
        kind: AnnotationKind.highlight,
        format: 'pdf',
        page: 2,
        rects: [0.1, 0.2, 0.5, 0.3],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      ),
      BookAnnotation(
        id: 'cbz-localizer',
        itemId: 'book-4',
        userId: 'user-1',
        kind: AnnotationKind.highlight,
        format: 'cbz',
        page: 1,
        rects: [0.25, 0.25, 0.75, 0.6],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      ),
    ]);
    await isar.close(deleteFromDisk: false);

    // Simulate reopening the book from the local database.
    isar = await openDatabase();
    final reopened = BookAnnotationRepository(isar, clock: () => fixedNow);
    final pdf = await reopened.getById('pdf-localizer');
    final comic = await reopened.getById('cbz-localizer');

    // PDF overlay coordinates are computed relative to the rendered page.
    const pdfPageRect = Rect.fromLTWH(100, 50, 800, 600);
    final pdfRect = pdfNormalizedRectAt(pdf!.rects, 0, pageRect: pdfPageRect);
    expect(pdfRect.left, closeTo(180, 1e-6));
    expect(pdfRect.top, closeTo(170, 1e-6));
    expect(pdfRect.right, closeTo(500, 1e-6));
    expect(pdfRect.bottom, closeTo(230, 1e-6));

    // Comic area coordinates are normalized against the fitted page area.
    const imageRect = Rect.fromLTWH(20, 40, 400, 300);
    final comicRect = normalizedRectAt(comic!.rects, 0, pageRect: imageRect);
    expect(comicRect.left, closeTo(120, 1e-6));
    expect(comicRect.top, closeTo(115, 1e-6));
    expect(comicRect.right, closeTo(320, 1e-6));
    expect(comicRect.bottom, closeTo(220, 1e-6));
    final roundTrip = normalizeRectWithin(comicRect, imageRect);
    for (var i = 0; i < 4; i++) {
      expect(roundTrip[i], closeTo(comic.rects[i], 1e-9));
    }
    await isar.close(deleteFromDisk: false);
  });

  test('offline annotation operations never touch the network', () async {
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = _NoNetworkOverrides();
    try {
      isar = await openDatabase();
      final repository = BookAnnotationRepository(isar, clock: () => fixedNow);
      final annotation = BookAnnotation(
        id: 'offline-1',
        itemId: 'book-offline',
        userId: 'user-1',
        kind: AnnotationKind.note,
        format: 'epub',
        cfiStart: 'epubcfi(/6/2!/4/2/2)',
        selectedText: 'sin conexión',
        note: 'creada offline',
        color: 0xFFFFEB3B,
        createdAt: fixedNow,
        updatedAt: fixedNow,
      );

      await repository.save(annotation);
      final listed = await repository.listForBook(
        itemId: 'book-offline',
        userId: 'user-1',
      );
      expect(listed.single.note, 'creada offline');

      final watchFirst = await repository
          .watchForBook(itemId: 'book-offline', userId: 'user-1')
          .first;
      expect(watchFirst.single.id, 'offline-1');

      await repository.softDelete('offline-1');
      expect((await repository.pendingTombstones(userId: 'user-1')).single.id,
          'offline-1');
      await repository.restore('offline-1');
      await repository.markSynced('offline-1', serverRevision: 1);
      expect(await repository.pendingChanges(userId: 'user-1'), isEmpty);
      await isar.close(deleteFromDisk: false);
    } finally {
      HttpOverrides.global = previousOverrides;
    }
  });
}

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/annotations_search_screen.dart';
import 'package:jellybris/services/annotation_search.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_sync_status.dart';

import 'test_bootstrap.dart';

class _FakeSearchRepository extends BookAnnotationRepository {
  _FakeSearchRepository(
    Isar isar,
    this.annotations,
    this.titles,
  ) : super(isar);

  final List<BookAnnotation> annotations;
  final Map<String, String> titles;

  @override
  Future<AnnotationSearchPage> searchAnnotations({
    required String userId,
    AnnotationSearchFilter filter = const AnnotationSearchFilter(),
    int offset = 0,
    int limit = 50,
  }) async {
    final query = filter.query.trim().toLowerCase();
    final filtered = annotations.where((a) {
      if (a.deletedAt != null) return false;
      if (filter.kind != null && a.kind != filter.kind) return false;
      if (filter.format != null &&
          a.format.toLowerCase() != filter.format!.toLowerCase()) {
        return false;
      }
      if (filter.syncStatus != null &&
          annotationSyncStatus(a) != filter.syncStatus) {
        return false;
      }
      if (filter.color != null && a.color != filter.color) return false;
      if (filter.updatedFrom != null &&
          a.updatedAt.isBefore(filter.updatedFrom!)) {
        return false;
      }
      if (filter.updatedBefore != null &&
          !a.updatedAt.isBefore(filter.updatedBefore!)) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystack = '${a.note} ${a.selectedText} ${titles[a.itemId] ?? ''}'
            .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      int compare;
      switch (filter.sort) {
        case AnnotationGlobalSort.updatedNewest:
          compare = b.updatedAt.compareTo(a.updatedAt);
          break;
        case AnnotationGlobalSort.updatedOldest:
          compare = a.updatedAt.compareTo(b.updatedAt);
          break;
        case AnnotationGlobalSort.createdNewest:
          compare = b.createdAt.compareTo(a.createdAt);
          break;
        case AnnotationGlobalSort.createdOldest:
          compare = a.createdAt.compareTo(b.createdAt);
          break;
        case AnnotationGlobalSort.bookTitle:
          compare = (titles[a.itemId] ?? a.itemId)
              .toLowerCase()
              .compareTo((titles[b.itemId] ?? b.itemId).toLowerCase());
          break;
        case AnnotationGlobalSort.page:
          compare = a.page.compareTo(b.page);
          break;
      }
      if (compare != 0) return compare;
      return a.id.compareTo(b.id);
    });

    final total = filtered.length;
    final start = offset < 0 ? 0 : offset;
    final page = start >= total
        ? <BookAnnotation>[]
        : filtered.sublist(start, (start + limit).clamp(start, total));
    return AnnotationSearchPage(
      items: page,
      total: total,
      offset: start,
      limit: limit,
      hasMore: start + page.length < total,
      titles: titles,
    );
  }
}

const _user = '11111111-1111-1111-1111-111111111111';
const _book1 = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _book2 = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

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

BookAnnotation _ann({
  required String id,
  required String itemId,
  required String note,
  String selectedText = '',
  AnnotationKind kind = AnnotationKind.highlight,
  String format = 'epub',
  int page = 0,
  String cfi = '',
  int color = 0xFFFFEB3B,
  required DateTime updatedAt,
  bool dirty = false,
  DateTime? lastSyncedAt,
}) =>
    BookAnnotation(
      id: id,
      itemId: itemId,
      userId: _user,
      kind: kind,
      format: format,
      cfiStart: cfi,
      page: page,
      selectedText: selectedText,
      note: note,
      color: color,
      createdAt: updatedAt,
      updatedAt: updatedAt,
      dirty: dirty,
      lastSyncedAt: lastSyncedAt,
      serverRevision: dirty ? 0 : 1,
    );

Future<void> _settleIsar(WidgetTester tester) async {
  await tester.pumpAndSettle();
}

Future<void> _waitDebounce(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await _settleIsar(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late BookAnnotationRepository repository;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_annotations_search_ui');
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
      await isar.entrys.putAll([
        _entry(_book1, 'El Quijote'),
        _entry(_book2, 'Cien años de soledad'),
      ]);
      await isar.bookAnnotations.putAll([
        _ann(
          id: 'a1',
          itemId: _book1,
          note: 'dragón en el capítulo',
          selectedText: 'había un dragón',
          page: 5,
          cfi: 'epubcfi(/6/4!/4/2/1:0)',
          updatedAt: DateTime.utc(2026, 12, 10, 10),
          lastSyncedAt: DateTime.utc(2026, 12, 10, 11),
        ),
        _ann(
          id: 'a2',
          itemId: _book1,
          kind: AnnotationKind.note,
          note: 'nota sobre molinos',
          selectedText: 'molinos de viento',
          format: 'pdf',
          page: 12,
          updatedAt: DateTime.utc(2026, 12, 11, 10),
          dirty: true,
          lastSyncedAt: DateTime.utc(2026, 12, 10, 11),
        ),
        _ann(
          id: 'a3',
          itemId: _book2,
          kind: AnnotationKind.bookmark,
          note: '',
          format: 'cbz',
          page: 3,
          updatedAt: DateTime.utc(2026, 12, 12, 10),
          lastSyncedAt: DateTime.utc(2026, 12, 12, 11),
        ),
        _ann(
          id: 'a4',
          itemId: _book2,
          note: 'dragón en otro libro',
          selectedText: 'dragón',
          page: 8,
          cfi: 'cfi-a4',
          updatedAt: DateTime.utc(2026, 12, 13, 10),
          dirty: true,
        ),
      ]);
    });
    repository = _FakeSearchRepository(
      isar,
      await isar.bookAnnotations.where().findAll(),
      {
        _book1: 'El Quijote',
        _book2: 'Cien años de soledad',
      },
    );
  });

  testWidgets('lists, searches, filters and jumps to page/CFI', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final opened = <List<Object?>>[];

    await tester.pumpWidget(MaterialApp(
      home: AnnotationsSearchScreen(
        repository: repository,
        userId: _user,
        onOpenBook: (annotation, title, page, cfi) async {
          opened.add([annotation.id, title, page, cfi]);
        },
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('4 resultados'), findsOneWidget);
    expect(find.text('El Quijote'), findsNWidgets(2));
    expect(find.text('Cien años de soledad'), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('annotationSearchTile-a4')));
    await tester.pumpAndSettle();
    expect(opened.single, ['a4', 'Cien años de soledad', 8, 'cfi-a4']);

    await tester.enterText(
        find.byKey(const Key('annotationSearchField')), 'dragón');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('2 resultados'), findsOneWidget);
    expect(find.byKey(const Key('annotationSearchTile-a1')), findsOneWidget);
    expect(find.byKey(const Key('annotationSearchTile-a4')), findsOneWidget);
    expect(find.byKey(const Key('annotationSearchTile-a2')), findsNothing);

    await tester.tap(find.byKey(const Key('annotationSearchTile-a1')));
    await tester.pumpAndSettle();
    expect(opened.last, ['a1', 'El Quijote', 5, 'epubcfi(/6/4!/4/2/1:0)']);

    await tester.enterText(find.byKey(const Key('annotationSearchField')), '');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('annotationSearchKindNote')));
    await tester.pumpAndSettle();
    expect(find.text('1 resultado'), findsOneWidget);
    expect(find.byKey(const Key('annotationSearchTile-a2')), findsOneWidget);
    expect(find.byKey(const Key('annotationSearchTile-a1')), findsNothing);

    await tester.tap(find.byKey(const Key('annotationSearchClearFilters')));
    await tester.pumpAndSettle();
    expect(find.text('4 resultados'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('list renders without overflow at 360 px', (tester) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: AnnotationsSearchScreen(
        repository: repository,
        userId: _user,
        onOpenBook: (_, __, ___, ____) async {},
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('4 resultados'), findsOneWidget);
    expect(find.byKey(const Key('annotationSearchTile-a4')), findsOneWidget);

    await tester.drag(
        find.byKey(const Key('annotationSearchResults')), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

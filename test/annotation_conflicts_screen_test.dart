import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/screens/annotation_conflicts_screen.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/l10n/app_localizations.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _id = '00000000-0000-0000-0000-000000000001';
const _copyId = '00000000-0000-0000-0000-000000000002';

BookAnnotation _annotation({
  String id = _id,
  required String note,
  bool deleted = false,
}) =>
    BookAnnotation(
      id: id,
      itemId: _item,
      userId: _user,
      kind: AnnotationKind.note,
      format: 'epub',
      cfiStart: 'epubcfi(/6/4!/4/2/1:0)',
      cfiEnd: 'epubcfi(/6/4!/4/2/1:10)',
      page: 3,
      rects: const [0.1, 0.2, 0.5, 0.25],
      selectedText: 'texto seleccionado',
      note: note,
      color: 0xFFFFEB3B,
      createdAt: DateTime.utc(2026, 12, 1, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      deletedAt: deleted ? DateTime.utc(2026, 12, 16, 11) : null,
      dirty: true,
      conflict: true,
      serverRevision: 1,
    );

AnnotationConflict _conflict() => AnnotationConflict(
      id: 'conflict-1',
      userId: _user,
      itemId: _item,
      annotationId: _id,
      conflictCopyId: _copyId,
      localJson: AnnotationConflictRepository.encodeAnnotation(
        _annotation(note: 'nota local'),
      ),
      remoteJson: AnnotationConflictRepository.encodeAnnotation(
        _annotation(id: _copyId, note: 'nota remota'),
      ),
      detectedAt: DateTime.utc(2026, 12, 16, 12),
    );

void main() {
  test('resolves titles across compact and canonical GUID forms', () {
    final conflict = _conflict();
    expect(
      resolveAnnotationConflictTitle(
        conflict,
        titlesByCanonicalId: {
          'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa': 'La bailarina cuántica',
        },
      ),
      'La bailarina cuántica',
    );
    // Entry ids are compact 32-hex in Isar; the screen maps them to canonical
    // ids before calling the resolver. Exact raw itemId keys also work.
    expect(
      resolveAnnotationConflictTitle(
        conflict,
        titlesByCanonicalId: {
          conflict.itemId: '1984',
        },
      ),
      '1984',
    );
    // Custom resolver still takes precedence.
    expect(
      resolveAnnotationConflictTitle(
        conflict,
        titleResolver: (_) => 'Custom title',
        titlesByCanonicalId: const {},
      ),
      'Custom title',
    );
    // Falls back to item id only when no title exists.
    expect(
      resolveAnnotationConflictTitle(conflict, titlesByCanonicalId: const {}),
      conflict.itemId,
    );
  });

  testWidgets('shows side-by-side versions, book title, count and actions',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final conflicts = [_conflict()];
    final actions = <AnnotationConflictAction>[];

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AnnotationConflictsScreen(
        conflictsLoader: () async => conflicts,
        titleResolver: (_) => 'La bailarina cuántica',
        onRetry: () async {},
        onResolve: (conflict, action) async {
          actions.add(action);
          conflicts.clear();
        },
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Conflictos de anotaciones'), findsOneWidget);
    expect(find.byKey(const Key('annotationConflictsCount')), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('La bailarina cuántica'), findsOneWidget);
    expect(find.text('Versión local'), findsOneWidget);
    expect(find.text('Versión remota'), findsOneWidget);
    expect(find.text('nota local'), findsOneWidget);
    expect(find.text('nota remota'), findsOneWidget);
    expect(find.text('texto seleccionado'), findsNWidgets(2));
    expect(find.text('Conservar local'), findsOneWidget);
    expect(find.text('Conservar remota'), findsOneWidget);
    expect(find.text('Conservar ambas'), findsOneWidget);
    expect(find.text('Marcar resuelto'), findsOneWidget);

    await tester.tap(find.byKey(const Key('conflictKeepLocal-conflict-1')));
    await tester.pumpAndSettle();

    expect(actions, [AnnotationConflictAction.keepLocal]);
    expect(find.text('No hay conflictos de anotaciones pendientes.'),
        findsOneWidget);
    expect(find.text('Conflicto resuelto.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders without overflow at 360 px and resolves keeping both',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final conflicts = [_conflict()];
    final actions = <AnnotationConflictAction>[];

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AnnotationConflictsScreen(
        conflictsLoader: () async => conflicts,
        titleResolver: (_) => 'Libro de prueba',
        onRetry: () async {},
        onResolve: (conflict, action) async {
          actions.add(action);
          conflicts.clear();
        },
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Versión local'), findsOneWidget);
    expect(find.text('Versión remota'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('conflictKeepBoth-conflict-1')));
    await tester.pumpAndSettle();

    expect(actions, [AnnotationConflictAction.keepBoth]);
    expect(find.text('No hay conflictos de anotaciones pendientes.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks deleted snapshot as removed', (tester) async {
    final conflict = AnnotationConflict(
      id: 'conflict-deleted',
      userId: _user,
      itemId: _item,
      annotationId: _id,
      localJson: AnnotationConflictRepository.encodeAnnotation(
        _annotation(note: 'local'),
      ),
      remoteJson: AnnotationConflictRepository.encodeAnnotation(
        _annotation(id: _copyId, note: 'remote', deleted: true),
      ),
      detectedAt: DateTime.utc(2026, 12, 16, 12),
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AnnotationConflictsScreen(
        conflictsLoader: () async => [conflict],
        titleResolver: (_) => 'Libro',
        onRetry: () async {},
        onResolve: (_, __) async {},
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Eliminada'), findsOneWidget);
    expect(find.text('Anotación eliminada en esta versión.'), findsOneWidget);
  });
}

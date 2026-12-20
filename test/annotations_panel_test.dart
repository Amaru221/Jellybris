import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/utils/annotation_sync_status.dart';
import 'package:jellybris/widgets/annotation_sync_banner.dart';
import 'package:jellybris/widgets/annotations_panel.dart';
import 'package:jellybris/l10n/app_localizations.dart';

class _FakeSyncController extends AnnotationSyncController {
  _FakeSyncController(this._state)
      : super(runtimeFactory: () async => null);

  final AnnotationSyncUiState _state;
  int retries = 0;

  @override
  AnnotationSyncUiState get uiState => _state;

  @override
  Future<void> retry() async {
    retries++;
  }
}

BookAnnotation _annotation({
  required String id,
  AnnotationKind kind = AnnotationKind.highlight,
  int page = 0,
  int color = 0xFFFFEB3B,
  String note = '',
  String selectedText = '',
  bool dirty = true,
  bool conflict = false,
  DateTime? lastSyncedAt,
  int serverRevision = 0,
  List<double> rects = const [],
}) {
  final created = DateTime.utc(2026, 12, 16, 10);
  return BookAnnotation(
    id: id,
    itemId: 'item-1',
    userId: 'user-1',
    kind: kind,
    format: 'pdf',
    page: page,
    rects: rects,
    selectedText: selectedText,
    note: note,
    color: color,
    conflict: conflict,
    dirty: dirty,
    lastSyncedAt: lastSyncedAt,
    serverRevision: serverRevision,
    createdAt: created,
    updatedAt: created,
  );
}

void main() {
  group('annotationSyncStatus', () {
    test('classifies local, pending, synced and conflict states', () {
      expect(annotationSyncStatus(_annotation(id: 'local')),
          AnnotationSyncStatus.local);
      expect(
        annotationSyncStatus(_annotation(
            id: 'pending', lastSyncedAt: DateTime.utc(2026, 12, 15))),
        AnnotationSyncStatus.pending,
      );
      expect(
        annotationSyncStatus(_annotation(
            id: 'synced', dirty: false, serverRevision: 2)),
        AnnotationSyncStatus.synced,
      );
      expect(
        annotationSyncStatus(_annotation(id: 'conflict', conflict: true)),
        AnnotationSyncStatus.conflict,
      );
      expect(annotationSyncLabel(AnnotationSyncStatus.local), 'Local');
      expect(annotationSyncLabel(AnnotationSyncStatus.pending), 'Pendiente');
      expect(annotationSyncLabel(AnnotationSyncStatus.synced), 'Sincronizada');
      expect(annotationSyncLabel(AnnotationSyncStatus.conflict), 'Conflicto');
    });
  });

  group('AnnotationsPanel responsive layout', () {
    final annotations = [
      _annotation(
        id: 'bookmark',
        kind: AnnotationKind.bookmark,
        page: 1,
        color: 0xFFFFC107,
      ),
      _annotation(
        id: 'note',
        kind: AnnotationKind.note,
        page: 1,
        note: 'Mi nota',
        dirty: false,
        serverRevision: 3,
      ),
      _annotation(
        id: 'highlight',
        page: 2,
        color: 0xFF90CAF9,
        selectedText: 'texto subrayado',
        conflict: true,
      ),
      _annotation(
        id: 'cn',
        kind: AnnotationKind.note,
        page: 3,
        color: 0xFF90CAF9,
        note: 'Nota en chino',
      ),
    ];

    Widget host({
      double width = 1280,
      double textScale = 1.0,
      VoidCallback? onJump,
      VoidCallback? onEdit,
      VoidCallback? onDelete,
      VoidCallback? onClose,
      AnnotationSyncController? syncController,
    }) {
      return MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 800),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: SizedBox(
              width: width,
              height: 800,
              child: AnnotationsPanel(
                annotations: annotations,
                sortByPage: true,
                onClose: onClose,
                syncController: syncController,
                onJump: (a) => onJump?.call(),
                onEdit: (a) => onEdit?.call(),
                onDelete: (a) => onDelete?.call(),
              ),
            ),
          ),
        ),
      );
    }

    for (final width in [360.0, 768.0, 1280.0, 1920.0]) {
      testWidgets('renders at breakpoint ${width.toInt()} px without overflow',
          (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(host(width: width));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Anotaciones (4)'), findsOneWidget);
        expect(find.text('4 de 4'), findsOneWidget);
      });
    }

    testWidgets('renders at 360 px with 1.3x text scale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(host(width: 360, textScale: 1.3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Anotaciones (4)'), findsOneWidget);
    });

    testWidgets('filters by type and color', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Marcadores'));
      await tester.pumpAndSettle();
      expect(find.text('1 de 4'), findsOneWidget);
      expect(find.text('Página 1 · Marcador'), findsOneWidget);

      await tester.tap(find.text('Notas'));
      await tester.pumpAndSettle();
      expect(find.text('2 de 4'), findsOneWidget);

      await tester.tap(find.text('Resaltados'));
      await tester.pumpAndSettle();
      expect(find.text('1 de 4'), findsOneWidget);

      await tester.tap(find.text('Todos'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('annotationFilterColor-${0xFF90CAF9}')));
      await tester.pumpAndSettle();
      expect(find.text('2 de 4'), findsOneWidget);

      // Tapping the same color again clears the color filter.
      await tester.tap(find.byKey(const Key('annotationFilterColor-${0xFF90CAF9}')));
      await tester.pumpAndSettle();
      expect(find.text('4 de 4'), findsOneWidget);
    });

    testWidgets('shows sync statuses and calls jump/edit/delete callbacks',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var jumps = 0;
      var edits = 0;
      var deletes = 0;
      await tester.pumpWidget(host(
        onJump: () => jumps++,
        onEdit: () => edits++,
        onDelete: () => deletes++,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Local'), findsNWidgets(2));
      expect(find.text('Sincronizada'), findsOneWidget);
      expect(find.text('Conflicto'), findsOneWidget);

      await tester.tap(find.byKey(const Key('annotationTile-bookmark')));
      await tester.pumpAndSettle();
      expect(jumps, 1);

      final editButtons = find.byTooltip('Editar');
      await tester.tap(editButtons.first);
      await tester.pumpAndSettle();
      expect(edits, 1);

      final deleteButtons = find.byTooltip('Eliminar');
      final before = deleteButtons.evaluate().length;
      await tester.tap(deleteButtons.first);
      await tester.pumpAndSettle();
      expect(deletes, 1);
      expect(find.byTooltip('Eliminar').evaluate().length, before - 1);
    });

    testWidgets('wide layout breakpoint distinguishes mobile and desktop',
        (tester) async {
      bool? narrow;
      bool? wide;
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 800)),
          child: Builder(builder: (context) {
            narrow = isWideAnnotationsLayout(context);
            return const SizedBox();
          }),
        ),
      ));
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(1280, 800)),
          child: Builder(builder: (context) {
            wide = isWideAnnotationsLayout(context);
            return const SizedBox();
          }),
        ),
      ));
      expect(wideAnnotationsLayoutBreakpoint, 840);
      expect(narrow, isFalse);
      expect(wide, isTrue);
    });

    testWidgets('shows degraded-mode notice and retry while keeping notes',
        (tester) async {
      final controller = _FakeSyncController(const AnnotationSyncUiState(
        phase: AnnotationSyncPhase.pluginUnavailable,
        pendingCount: 2,
        errorMessage:
            'Sincronización no disponible: el plugin Jellybris no está instalado o no está activo en Jellyfin. Tus anotaciones siguen funcionando en local.',
      ));
      addTearDown(controller.dispose);
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(host(width: 360, syncController: controller));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('annotationSyncBanner')), findsOneWidget);
      expect(find.text('Sincronización no disponible'), findsOneWidget);
      expect(find.byKey(const Key('annotationSyncRetryButton')), findsOneWidget);
      expect(find.text('Anotaciones (4)'), findsOneWidget);
      expect(find.byKey(const Key('annotationTile-highlight')), findsOneWidget);

      await tester.tap(find.byKey(const Key('annotationSyncRetryButton')));
      await tester.pump();
      expect(controller.retries, 1);
    });

    testWidgets('shows error message and synced state in banner',
        (tester) async {
      final errorController = _FakeSyncController(const AnnotationSyncUiState(
        phase: AnnotationSyncPhase.error,
        pendingCount: 1,
        errorMessage: 'Sin conexión con Jellyfin. Se reintentará al reconectar.',
      ));
      addTearDown(errorController.dispose);
      await tester.pumpWidget(host(syncController: errorController));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo sincronizar'), findsOneWidget);
      expect(
        find.text('Sin conexión con Jellyfin. Se reintentará al reconectar.'),
        findsOneWidget,
      );

      final syncedController = _FakeSyncController(AnnotationSyncUiState(
        phase: AnnotationSyncPhase.synced,
        lastSyncedAt: DateTime.utc(2026, 12, 16, 10),
      ));
      addTearDown(syncedController.dispose);
      await tester.pumpWidget(host(syncController: syncedController));
      await tester.pumpAndSettle();
      expect(find.text('Anotaciones sincronizadas'), findsOneWidget);
    });

    testWidgets('degraded snackbar offers retry action', (tester) async {
      final controller = _FakeSyncController(const AnnotationSyncUiState(
        phase: AnnotationSyncPhase.pluginUnavailable,
        errorMessage: 'Sincronización no disponible.',
      ));
      addTearDown(controller.dispose);
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                maybeShowAnnotationSyncSnackBar(context, controller);
              },
              child: const Text('show'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('show'));
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}

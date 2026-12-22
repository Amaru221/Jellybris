import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/screens/sync_diagnostics_screen.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/sync_diagnostics_service.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

SyncHealthReport _report({
  List<SyncPendingBook> pendingBooks = const [],
  List<SyncErrorRecord> errors = const [],
  List<SyncDiagnosticIssue> issues = const [],
  int conflicts = 0,
  SyncPluginStatus pluginStatus = SyncPluginStatus.available,
  SyncHealthLevel level = SyncHealthLevel.attention,
}) {
  final pendingTotal = pendingBooks.fold<int>(0, (sum, b) => sum + b.total);
  return SyncHealthReport(
    generatedAt: DateTime.utc(2026, 12, 16, 12),
    userId: _user,
    session: const SyncSessionDiagnostics(
      configured: true,
      authenticated: true,
      userId: _user,
      serverUrl: 'https://jellyfin.example',
      activeSessionId: 'sess-1',
    ),
    pluginStatus: pluginStatus,
    level: level,
    annotationState: const AnnotationSyncUiState(
      phase: AnnotationSyncPhase.synced,
    ),
    readingState: const ReadingSyncUiState(
      phase: ReadingSyncPhase.synced,
    ),
    lastSyncedAt: DateTime.utc(2026, 12, 16, 11, 45),
    annotationPendingCount:
        pendingBooks.fold(0, (s, b) => s + b.annotationCount),
    progressPendingCount: pendingBooks.fold(0, (s, b) => s + b.progressCount),
    blobPendingCount: pendingBooks.fold(0, (s, b) => s + b.blobCount),
    conflictCount: conflicts,
    pendingBooks: pendingBooks,
    recentErrors: errors,
    issues: issues,
  );
}

Widget _app(Widget child) => MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );

void main() {
  testWidgets('shows health summary, pending books, errors and causes',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final annotationController =
        AnnotationSyncController(runtimeFactory: () async => null);
    final readingController =
        ReadingSyncController(runtimeFactory: () async => null);
    addTearDown(annotationController.dispose);
    addTearDown(readingController.dispose);

    final report = _report(
      pendingBooks: const [
        SyncPendingBook(
          itemId: _item,
          title: 'La bailarina cuántica',
          progressCount: 1,
          blobCount: 1,
          annotationCount: 2,
        ),
      ],
      errors: [
        SyncErrorRecord(
          source: SyncErrorSource.annotations,
          code: 'networkError',
          message: 'Sin conexión con Jellyfin.',
          occurredAt: DateTime.utc(2026, 12, 16, 11, 50),
        ),
      ],
      issues: const [
        SyncDiagnosticIssue(
          code: 'networkOffline',
          title: 'Sin conexión con Jellyfin',
          description: 'Los cambios se subirán al reconectar.',
          actionLabel: 'Reintentar',
          severity: SyncDiagnosticSeverity.warning,
        ),
      ],
      conflicts: 1,
      level: SyncHealthLevel.attention,
    );

    await tester.pumpWidget(_app(SyncDiagnosticsScreen(
      reportLoader: () async => report,
      annotationController: annotationController,
      readingController: readingController,
      onSyncNow: () async {},
      onRetryItem: (_) async {},
      onOpenConflicts: () {},
    )));
    await tester.pumpAndSettle();

    expect(find.text('Diagnóstico de sincronización'), findsOneWidget);
    expect(find.byKey(const Key('syncDiagnosticsStatus')), findsOneWidget);
    expect(find.text('Requiere atención'), findsOneWidget);
    expect(find.textContaining('Última sincronización:'), findsOneWidget);
    expect(find.text('Pendientes: 4'), findsOneWidget);
    expect(find.text('Conflictos: 1'), findsOneWidget);
    expect(find.text('Plugin disponible'), findsAtLeastNWidgets(1));
    expect(find.text('Sesión activa'), findsAtLeastNWidgets(1));
    expect(find.text('La bailarina cuántica'), findsOneWidget);
    expect(find.text('Progreso: 1'), findsOneWidget);
    expect(find.text('Ajustes: 1'), findsOneWidget);
    expect(find.text('Anotaciones: 2'), findsOneWidget);
    expect(find.textContaining('Hay 1 conflicto pendiente'), findsOneWidget);
    expect(find.text('Anotaciones · networkError'), findsOneWidget);
    expect(find.text('Sin conexión con Jellyfin.'), findsOneWidget);
    expect(find.text('Sin conexión con Jellyfin'), findsOneWidget);
    expect(find.text('Acción: Reintentar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sync now, per-book retry and conflict actions invoke callbacks',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var loads = 0;
    var syncNowCalls = 0;
    var conflictsOpened = 0;
    final retried = <String>[];
    final controller =
        AnnotationSyncController(runtimeFactory: () async => null);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(SyncDiagnosticsScreen(
      reportLoader: () async {
        loads++;
        return _report(
          pendingBooks: const [
            SyncPendingBook(
              itemId: _item,
              title: 'Libro pendiente',
              progressCount: 1,
              blobCount: 0,
              annotationCount: 0,
            ),
          ],
          conflicts: 1,
        );
      },
      annotationController: controller,
      readingController:
          ReadingSyncController(runtimeFactory: () async => null),
      onSyncNow: () async => syncNowCalls++,
      onRetryItem: (itemId) async => retried.add(itemId),
      onOpenConflicts: () => conflictsOpened++,
    )));
    await tester.pumpAndSettle();
    expect(loads, 1);

    await tester.tap(find.byKey(const Key('syncDiagnosticsSyncNow')));
    await tester.pumpAndSettle();
    expect(syncNowCalls, 1);
    expect(loads, 2);

    await tester
        .ensureVisible(find.byKey(const Key('syncDiagnosticsRetry-$_item')));
    await tester.tap(find.byKey(const Key('syncDiagnosticsRetry-$_item')));
    await tester.pumpAndSettle();
    expect(retried, [_item]);
    expect(loads, 3);

    await tester
        .ensureVisible(find.byKey(const Key('syncDiagnosticsOpenConflicts')));
    await tester.tap(find.byKey(const Key('syncDiagnosticsOpenConflicts')));
    await tester.pumpAndSettle();
    expect(conflictsOpened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders without overflow across breakpoints', (tester) async {
    for (final width in <double>[360, 768, 1280, 1920]) {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller =
          AnnotationSyncController(runtimeFactory: () async => null);
      final readingController =
          ReadingSyncController(runtimeFactory: () async => null);

      await tester.pumpWidget(_app(SyncDiagnosticsScreen(
        reportLoader: () async => _report(
          pendingBooks: const [
            SyncPendingBook(
              itemId: _item,
              title: 'Un título de libro bastante largo para comprobar saltos',
              progressCount: 1,
              blobCount: 1,
              annotationCount: 1,
            ),
          ],
          errors: [
            SyncErrorRecord(
              source: SyncErrorSource.reading,
              code: 'pluginUnavailable',
              message:
                  'Sincronización de lectura no disponible: instala o actualiza el plugin Jellybris.',
              occurredAt: DateTime.utc(2026, 12, 16, 11, 50),
            ),
          ],
          issues: const [
            SyncDiagnosticIssue(
              code: 'pluginUnavailable',
              title: 'Plugin Jellybris no disponible',
              description:
                  'El plugin no está instalado o no está activo en Jellyfin. Instala o activa Jellybris 0.2.5.0 y reinicia el servidor.',
              actionLabel: 'Instalar/activar plugin',
              severity: SyncDiagnosticSeverity.critical,
            ),
          ],
          conflicts: 2,
          pluginStatus: SyncPluginStatus.unavailable,
          level: SyncHealthLevel.critical,
        ),
        annotationController: controller,
        readingController: readingController,
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'width $width');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      controller.dispose();
      readingController.dispose();
    }
  });

  testWidgets('shows error state and recovers on retry', (tester) async {
    tester.view.physicalSize = const Size(1280, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var attempts = 0;
    final controller =
        AnnotationSyncController(runtimeFactory: () async => null);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(SyncDiagnosticsScreen(
      reportLoader: () async {
        attempts++;
        if (attempts == 1) throw StateError('base de datos no disponible');
        return _report(level: SyncHealthLevel.healthy);
      },
      annotationController: controller,
      readingController:
          ReadingSyncController(runtimeFactory: () async => null),
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('No se pudo cargar el diagnóstico'),
        findsOneWidget);
    expect(find.textContaining('base de datos no disponible'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Saludable'), findsOneWidget);
    expect(
        find.text('No hay cambios pendientes de sincronizar.'), findsOneWidget);
    expect(
        find.text('Sin incidencias detectadas. La sincronización está al día.'),
        findsOneWidget);
  });
}

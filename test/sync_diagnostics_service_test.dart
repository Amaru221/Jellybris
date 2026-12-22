import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/sync_diagnostics_service.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _otherUser = '22222222-2222-2222-2222-222222222222';
const _item1 = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _item2 = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

const _session = SyncSessionDiagnostics(
  configured: true,
  authenticated: true,
  userId: _user,
  serverUrl: 'https://jellyfin.example',
  activeSessionId: 'session-1',
);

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
    );

BookAnnotation _annotation(
  String id,
  String itemId, {
  String userId = _user,
  bool dirty = true,
}) =>
    BookAnnotation(
      id: id,
      itemId: itemId,
      userId: userId,
      kind: AnnotationKind.highlight,
      format: 'epub',
      selectedText: 'texto',
      note: 'nota',
      createdAt: DateTime.utc(2026, 12, 16, 9),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      dirty: dirty,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('sync diagnostics mapping (pure)', () {
    const idleAnnotation = AnnotationSyncUiState();
    const idleReading = ReadingSyncUiState();

    test('no session and expired session map to actionable causes', () {
      final noSession = buildSyncIssues(
        annotationState: idleAnnotation,
        readingState: idleReading,
        session: const SyncSessionDiagnostics(
          configured: false,
          authenticated: false,
        ),
        pluginStatus: SyncPluginStatus.unknown,
        pendingTotal: 0,
        conflictCount: 0,
      );
      expect(noSession.map((i) => i.code), contains('noSession'));
      expect(noSession.first.severity, SyncDiagnosticSeverity.critical);
      expect(noSession.first.actionLabel, 'Iniciar sesión');

      final expired = buildSyncIssues(
        annotationState: idleAnnotation,
        readingState: idleReading,
        session: const SyncSessionDiagnostics(
          configured: true,
          authenticated: false,
          userId: _user,
          serverUrl: 'https://jellyfin.example',
        ),
        pluginStatus: SyncPluginStatus.available,
        pendingTotal: 0,
        conflictCount: 0,
      );
      expect(expired.map((i) => i.code), contains('sessionExpired'));
      expect(expired.first.actionLabel, 'Volver a iniciar sesión');
    });

    test('plugin unavailable and outdated come from phase/error code', () {
      final unavailable = derivePluginStatus(
        annotationState: const AnnotationSyncUiState(
          phase: AnnotationSyncPhase.pluginUnavailable,
          errorCode: 'pluginUnavailable',
        ),
        readingState: idleReading,
      );
      expect(unavailable, SyncPluginStatus.unavailable);
      final unavailableIssues = buildSyncIssues(
        annotationState: const AnnotationSyncUiState(
          phase: AnnotationSyncPhase.pluginUnavailable,
          errorCode: 'pluginUnavailable',
        ),
        readingState: idleReading,
        session: _session,
        pluginStatus: unavailable,
        pendingTotal: 2,
        conflictCount: 0,
      );
      expect(unavailableIssues.map((i) => i.code),
          containsAll(['pluginUnavailable', 'pendingChanges']));
      expect(
        unavailableIssues
            .firstWhere((i) => i.code == 'pluginUnavailable')
            .description,
        contains('0.2.5.0'),
      );

      final outdatedFromUnavailablePhase = derivePluginStatus(
        annotationState: idleAnnotation,
        readingState: const ReadingSyncUiState(
          phase: ReadingSyncPhase.pluginUnavailable,
          errorCode: 'invalidResponse',
        ),
      );
      expect(outdatedFromUnavailablePhase, SyncPluginStatus.outdated);

      final outdated = derivePluginStatus(
        annotationState: const AnnotationSyncUiState(
          phase: AnnotationSyncPhase.synced,
        ),
        readingState: const ReadingSyncUiState(
          phase: ReadingSyncPhase.error,
          errorCode: 'invalidResponse',
        ),
      );
      expect(outdated, SyncPluginStatus.outdated);
      final outdatedIssues = buildSyncIssues(
        annotationState: const AnnotationSyncUiState(
          phase: AnnotationSyncPhase.synced,
        ),
        readingState: const ReadingSyncUiState(
          phase: ReadingSyncPhase.error,
          errorCode: 'invalidResponse',
        ),
        session: _session,
        pluginStatus: outdated,
        pendingTotal: 0,
        conflictCount: 0,
      );
      expect(outdatedIssues.map((i) => i.code), contains('pluginOutdated'));
    });

    test('maps network, permissions, validation, server and unexpected errors',
        () {
      List<String> codesFor(String errorCode) => buildSyncIssues(
            annotationState: AnnotationSyncUiState(
              phase: AnnotationSyncPhase.error,
              errorCode: errorCode,
            ),
            readingState: idleReading,
            session: _session,
            pluginStatus: SyncPluginStatus.available,
            pendingTotal: 0,
            conflictCount: 0,
          ).map((i) => i.code).toList();

      expect(codesFor('networkError'), contains('networkOffline'));
      expect(codesFor('networkError'), isNot(contains('unexpectedError')));
      expect(codesFor('forbidden'), contains('forbidden'));
      expect(codesFor('validationError'), contains('validationError'));
      expect(codesFor('serverError'), contains('serverError'));
      expect(codesFor('unexpected'), contains('unexpectedError'));
      expect(codesFor('notAuthenticated'), contains('sessionExpired'));
      expect(codesFor('pluginUnavailable'), isEmpty);
    });

    test('pending changes and conflicts produce warning issues', () {
      final issues = buildSyncIssues(
        annotationState: idleAnnotation,
        readingState: idleReading,
        session: _session,
        pluginStatus: SyncPluginStatus.unknown,
        pendingTotal: 3,
        conflictCount: 2,
      );
      expect(issues.map((i) => i.code),
          containsAll(['pendingChanges', 'pendingConflicts']));
      expect(issues.every((i) => i.severity == SyncDiagnosticSeverity.warning),
          isTrue);
      expect(
        issues.firstWhere((i) => i.code == 'pendingConflicts').actionLabel,
        'Revisar conflictos',
      );
      expect(
        issues.firstWhere((i) => i.code == 'pendingChanges').actionLabel,
        'Sincronizar ahora',
      );
    });

    test('healthy session with synced states has no issues', () {
      final status = derivePluginStatus(
        annotationState: const AnnotationSyncUiState(
          phase: AnnotationSyncPhase.synced,
        ),
        readingState: const ReadingSyncUiState(
          phase: ReadingSyncPhase.synced,
        ),
      );
      expect(status, SyncPluginStatus.available);
      final issues = buildSyncIssues(
        annotationState: const AnnotationSyncUiState(
          phase: AnnotationSyncPhase.synced,
        ),
        readingState: const ReadingSyncUiState(
          phase: ReadingSyncPhase.synced,
        ),
        session: _session,
        pluginStatus: status,
        pendingTotal: 0,
        conflictCount: 0,
      );
      expect(issues, isEmpty);
    });
  });

  group('SyncDiagnosticsService aggregate report', () {
    late Directory tempDir;
    late Isar isar;
    late SyncDiagnosticsService service;
    final now = DateTime.utc(2026, 12, 16, 12);

    setUpAll(() async {
      await ensureIsarNativeLibrary();
      tempDir = await Directory.systemTemp.createTemp('jb_sync_diagnostics');
      isar = await Isar.open(
        [
          EntrySchema,
          BookAnnotationSchema,
          AnnotationConflictSchema,
          ReadingProgressLocalSchema,
          FavoriteLocalSchema,
          ClientDataBlobLocalSchema,
        ],
        directory: tempDir.path,
      );
    });

    tearDownAll(() async {
      await isar.close(deleteFromDisk: true);
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    Future<void> clear() async {
      await isar.writeTxn(() async {
        await isar.entrys.clear();
        await isar.bookAnnotations.clear();
        await isar.annotationConflicts.clear();
        await isar.readingProgressLocals.clear();
        await isar.clientDataBlobLocals.clear();
      });
    }

    setUp(() async {
      await clear();
      service = SyncDiagnosticsService(isar: isar, clock: () => now);
    });

    test('aggregates pending per book, conflicts, errors and session state',
        () async {
      await isar.writeTxn(() async {
        await isar.entrys.put(_entry(_item1, 'El Quijote'));
        await isar.bookAnnotations.putAll([
          _annotation('ann-1', _item1),
          _annotation('ann-2', _item2),
          _annotation('ann-3', _item2),
          _annotation('ann-4', _item2, userId: _otherUser),
          _annotation('ann-5', _item2, dirty: false),
        ]);
        await isar.readingProgressLocals.putAll([
          ReadingProgressLocal(
            localKey: '$_user|$_item1',
            userId: _user,
            itemId: _item1,
            percentage: 20,
            updatedAt: DateTime.utc(2026, 12, 16, 11, 30),
            dirty: true,
          ),
          ReadingProgressLocal(
            localKey: '$_user|$_item2',
            userId: _user,
            itemId: _item2,
            percentage: 30,
            updatedAt: DateTime.utc(2026, 12, 16, 11, 20),
            dirty: true,
          ),
          ReadingProgressLocal(
            localKey: '$_user|clean-item',
            userId: _user,
            itemId: 'clean-item',
            percentage: 100,
            updatedAt: DateTime.utc(2026, 12, 16, 11),
            dirty: false,
          ),
          ReadingProgressLocal(
            localKey: '$_otherUser|$_item1',
            userId: _otherUser,
            itemId: _item1,
            percentage: 50,
            updatedAt: DateTime.utc(2026, 12, 16, 11),
            dirty: true,
          ),
        ]);
        await isar.clientDataBlobLocals.put(ClientDataBlobLocal(
          localKey: '$_user|$_item1',
          userId: _user,
          itemId: _item1,
          dataJson: '{"fontSize":18}',
          updatedAt: DateTime.utc(2026, 12, 16, 11, 40),
          serverUpdatedAt: DateTime.utc(2026, 12, 16, 10),
          dirty: true,
        ));
        await isar.annotationConflicts.put(AnnotationConflict(
          id: 'conflict-1',
          userId: _user,
          itemId: _item1,
          annotationId: 'ann-1',
          localJson: '{}',
          remoteJson: '{}',
          detectedAt: DateTime.utc(2026, 12, 16, 11),
        ));
      });

      final annotationState = AnnotationSyncUiState(
        phase: AnnotationSyncPhase.synced,
        lastSyncedAt: DateTime.utc(2026, 12, 16, 10, 5),
        pendingCount: 3,
        recentErrors: [
          SyncErrorRecord(
            source: SyncErrorSource.annotations,
            code: 'networkError',
            message: 'Sin conexión',
            occurredAt: DateTime.utc(2026, 12, 16, 10, 2),
          ),
        ],
      );
      final readingState = ReadingSyncUiState(
        phase: ReadingSyncPhase.synced,
        lastSyncedAt: DateTime.utc(2026, 12, 16, 10, 10),
        pendingCount: 2,
        recentErrors: [
          SyncErrorRecord(
            source: SyncErrorSource.reading,
            code: 'serverError',
            message: 'Error del servidor',
            occurredAt: DateTime.utc(2026, 12, 16, 10, 8),
          ),
        ],
      );

      final report = await service.buildReport(
        userId: _user,
        annotationState: annotationState,
        readingState: readingState,
        session: _session,
      );

      expect(report.generatedAt, now);
      expect(report.annotationPendingCount, 3);
      expect(report.progressPendingCount, 2);
      expect(report.blobPendingCount, 1);
      expect(report.pendingTotal, 6);
      expect(report.pendingBooks, hasLength(2));
      final first = report.pendingBooks.first;
      expect(first.itemId, _item1);
      expect(first.title, 'El Quijote');
      expect(first.annotationCount, 1);
      expect(first.progressCount, 1);
      expect(first.blobCount, 1);
      expect(first.total, 3);
      expect(first.latestChangeAt, DateTime.utc(2026, 12, 16, 11, 40));
      final second = report.pendingBooks.last;
      expect(second.itemId, _item2);
      expect(second.title, _item2);
      expect(second.annotationCount, 2);
      expect(second.progressCount, 1);
      expect(second.blobCount, 0);
      expect(second.total, 3);
      expect(second.latestChangeAt, DateTime.utc(2026, 12, 16, 11, 20));
      expect(report.conflictCount, 1);
      expect(report.lastSyncedAt, DateTime.utc(2026, 12, 16, 10, 10));
      expect(report.pluginStatus, SyncPluginStatus.available);
      expect(report.recentErrors.map((e) => e.code),
          ['serverError', 'networkError']);
      expect(report.issues.map((i) => i.code),
          containsAll(['pendingConflicts', 'pendingChanges']));
      expect(report.level, SyncHealthLevel.attention);
    });

    test('healthy report has no pending items, conflicts or issues', () async {
      final report = await service.buildReport(
        userId: _user,
        annotationState: const AnnotationSyncUiState(
          phase: AnnotationSyncPhase.synced,
          lastSyncedAt: null,
        ),
        readingState: const ReadingSyncUiState(
          phase: ReadingSyncPhase.synced,
        ),
        session: _session,
      );

      expect(report.pendingBooks, isEmpty);
      expect(report.pendingTotal, 0);
      expect(report.conflictCount, 0);
      expect(report.recentErrors, isEmpty);
      expect(report.issues, isEmpty);
      expect(report.pluginStatus, SyncPluginStatus.available);
      expect(report.level, SyncHealthLevel.healthy);
      expect(report.levelLabel, 'Saludable');
    });
  });
}

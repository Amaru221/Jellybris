// Sync health diagnostics (E7-T4): aggregates local pending queues, conflicts,
// recent errors, session/plugin status and actionable causes for the
// diagnostics screen.

import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/item_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SyncPluginStatus { available, unavailable, outdated, unknown }

enum SyncHealthLevel { healthy, attention, critical }

enum SyncDiagnosticSeverity { info, warning, critical }

class SyncDiagnosticIssue {
  final String code;
  final String title;
  final String description;
  final String actionLabel;
  final SyncDiagnosticSeverity severity;

  const SyncDiagnosticIssue({
    required this.code,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.severity,
  });
}

class SyncPendingBook {
  final String itemId;
  final String title;
  final int progressCount;
  final int blobCount;
  final int annotationCount;
  final DateTime? latestChangeAt;

  const SyncPendingBook({
    required this.itemId,
    required this.title,
    required this.progressCount,
    required this.blobCount,
    required this.annotationCount,
    this.latestChangeAt,
  });

  int get total => progressCount + blobCount + annotationCount;
}

class SyncSessionDiagnostics {
  final bool configured;
  final bool authenticated;
  final String userId;
  final String serverUrl;
  final String? activeSessionId;

  const SyncSessionDiagnostics({
    required this.configured,
    required this.authenticated,
    this.userId = '',
    this.serverUrl = '',
    this.activeSessionId,
  });

  factory SyncSessionDiagnostics.fromPreferences(
    SharedPreferences prefs, {
    String? activeSessionId,
  }) {
    final userId = prefs.getString('UserId')?.trim() ?? '';
    final server = prefs.getString('server')?.trim() ?? '';
    final token = SessionStore.tokenFromPreferences(prefs);
    return SyncSessionDiagnostics(
      configured: userId.isNotEmpty && server.isNotEmpty,
      authenticated: userId.isNotEmpty && token.isNotEmpty,
      userId: userId,
      serverUrl: server,
      activeSessionId:
          activeSessionId ?? prefs.getString('readingSessionId')?.trim(),
    );
  }
}

class SyncHealthReport {
  final DateTime generatedAt;
  final String userId;
  final SyncSessionDiagnostics session;
  final SyncPluginStatus pluginStatus;
  final SyncHealthLevel level;
  final AnnotationSyncUiState annotationState;
  final ReadingSyncUiState readingState;
  final DateTime? lastSyncedAt;
  final int annotationPendingCount;
  final int progressPendingCount;
  final int blobPendingCount;
  final int conflictCount;
  final List<SyncPendingBook> pendingBooks;
  final List<SyncErrorRecord> recentErrors;
  final List<SyncDiagnosticIssue> issues;

  const SyncHealthReport({
    required this.generatedAt,
    required this.userId,
    required this.session,
    required this.pluginStatus,
    required this.level,
    required this.annotationState,
    required this.readingState,
    required this.lastSyncedAt,
    required this.annotationPendingCount,
    required this.progressPendingCount,
    required this.blobPendingCount,
    required this.conflictCount,
    required this.pendingBooks,
    required this.recentErrors,
    required this.issues,
  });

  int get pendingTotal =>
      annotationPendingCount + progressPendingCount + blobPendingCount;

  String get levelLabel {
    switch (level) {
      case SyncHealthLevel.healthy:
        return 'Saludable';
      case SyncHealthLevel.attention:
        return 'Requiere atención';
      case SyncHealthLevel.critical:
        return 'Con problemas';
    }
  }

  String get pluginStatusLabel {
    switch (pluginStatus) {
      case SyncPluginStatus.available:
        return 'Plugin disponible';
      case SyncPluginStatus.unavailable:
        return 'Plugin no disponible';
      case SyncPluginStatus.outdated:
        return 'Plugin desactualizado';
      case SyncPluginStatus.unknown:
        return 'Plugin sin comprobar';
    }
  }
}

SyncPluginStatus derivePluginStatus({
  required AnnotationSyncUiState annotationState,
  required ReadingSyncUiState readingState,
}) {
  final codes = <String?>[
    annotationState.errorCode,
    readingState.errorCode,
  ];
  if (annotationState.phase == AnnotationSyncPhase.pluginUnavailable ||
      readingState.phase == ReadingSyncPhase.pluginUnavailable) {
    return SyncPluginStatus.unavailable;
  }
  if (codes.contains('invalidResponse')) {
    return SyncPluginStatus.outdated;
  }
  if (annotationState.phase == AnnotationSyncPhase.synced ||
      readingState.phase == ReadingSyncPhase.synced) {
    return SyncPluginStatus.available;
  }
  return SyncPluginStatus.unknown;
}

List<SyncDiagnosticIssue> buildSyncIssues({
  required AnnotationSyncUiState annotationState,
  required ReadingSyncUiState readingState,
  required SyncSessionDiagnostics session,
  required SyncPluginStatus pluginStatus,
  required int pendingTotal,
  required int conflictCount,
}) {
  final issues = <SyncDiagnosticIssue>[];
  final seenCodes = <String>{};

  void add(SyncDiagnosticIssue issue) {
    if (seenCodes.add(issue.code)) issues.add(issue);
  }

  if (!session.configured) {
    add(const SyncDiagnosticIssue(
      code: 'noSession',
      title: 'Sin sesión de Jellyfin',
      description:
          'No hay una sesión activa. Inicia sesión en Jellyfin para sincronizar anotaciones y progreso.',
      actionLabel: 'Iniciar sesión',
      severity: SyncDiagnosticSeverity.critical,
    ));
  } else if (!session.authenticated) {
    add(const SyncDiagnosticIssue(
      code: 'sessionExpired',
      title: 'Sesión caducada',
      description:
          'La sesión de Jellyfin ya no tiene credenciales válidas. Vuelve a iniciar sesión.',
      actionLabel: 'Volver a iniciar sesión',
      severity: SyncDiagnosticSeverity.critical,
    ));
  }

  if (pluginStatus == SyncPluginStatus.unavailable) {
    add(const SyncDiagnosticIssue(
      code: 'pluginUnavailable',
      title: 'Plugin Jellybris no disponible',
      description:
          'El plugin no está instalado o no está activo en Jellyfin. Instala o activa Jellybris 0.2.0.0 y reinicia el servidor.',
      actionLabel: 'Instalar/activar plugin',
      severity: SyncDiagnosticSeverity.critical,
    ));
  } else if (pluginStatus == SyncPluginStatus.outdated) {
    add(const SyncDiagnosticIssue(
      code: 'pluginOutdated',
      title: 'Plugin Jellybris desactualizado',
      description:
          'El servidor devolvió una respuesta inesperada. Actualiza el plugin a la versión 0.2.0.0 o superior y reinicia Jellyfin.',
      actionLabel: 'Actualizar plugin',
      severity: SyncDiagnosticSeverity.critical,
    ));
  }

  final errorCodes = <String>{
    if (annotationState.errorCode != null) annotationState.errorCode!,
    if (readingState.errorCode != null) readingState.errorCode!,
  };
  for (final code in errorCodes) {
    switch (code) {
      case 'noSession':
      case 'notConfigured':
        add(const SyncDiagnosticIssue(
          code: 'noSession',
          title: 'Sin sesión de Jellyfin',
          description:
              'No se pudo sincronizar porque no hay una sesión activa. Inicia sesión para continuar.',
          actionLabel: 'Iniciar sesión',
          severity: SyncDiagnosticSeverity.critical,
        ));
        break;
      case 'notAuthenticated':
        add(const SyncDiagnosticIssue(
          code: 'sessionExpired',
          title: 'Sesión caducada',
          description:
              'La sesión de Jellyfin ha caducado. Vuelve a iniciar sesión para reanudar la sincronización.',
          actionLabel: 'Volver a iniciar sesión',
          severity: SyncDiagnosticSeverity.critical,
        ));
        break;
      case 'forbidden':
        add(const SyncDiagnosticIssue(
          code: 'forbidden',
          title: 'Permisos insuficientes',
          description:
              'Tu usuario no tiene acceso a este contenido en Jellyfin. Revisa los permisos de la biblioteca.',
          actionLabel: 'Revisar permisos',
          severity: SyncDiagnosticSeverity.critical,
        ));
        break;
      case 'serverError':
        add(const SyncDiagnosticIssue(
          code: 'serverError',
          title: 'Error del servidor Jellyfin',
          description:
              'El servidor o el plugin devolvieron un error. Revisa los registros del plugin en Jellyfin y reintenta.',
          actionLabel: 'Reintentar',
          severity: SyncDiagnosticSeverity.critical,
        ));
        break;
      case 'networkError':
        add(const SyncDiagnosticIssue(
          code: 'networkOffline',
          title: 'Sin conexión con Jellyfin',
          description:
              'Los cambios se guardan en local y se subirán automáticamente al recuperar la conexión.',
          actionLabel: 'Reintentar',
          severity: SyncDiagnosticSeverity.warning,
        ));
        break;
      case 'validationError':
        add(const SyncDiagnosticIssue(
          code: 'validationError',
          title: 'Datos rechazados por el plugin',
          description:
              'El servidor rechazó algún cambio por validación. Comprueba que el plugin esté actualizado y revisa el elemento pendiente.',
          actionLabel: 'Reintentar',
          severity: SyncDiagnosticSeverity.warning,
        ));
        break;
      case 'pluginUnavailable':
      case 'invalidResponse':
        // Already handled by pluginStatus above.
        break;
      case 'unexpected':
        add(const SyncDiagnosticIssue(
          code: 'unexpectedError',
          title: 'Error inesperado de sincronización',
          description:
              'No se pudo completar la sincronización. Tus datos siguen guardados en local; reintenta.',
          actionLabel: 'Reintentar',
          severity: SyncDiagnosticSeverity.warning,
        ));
        break;
    }
  }

  if (conflictCount > 0) {
    add(SyncDiagnosticIssue(
      code: 'pendingConflicts',
      title: conflictCount == 1
          ? '1 conflicto pendiente'
          : '$conflictCount conflictos pendientes',
      description:
          'Hay versiones locales y remotas que necesitan tu decisión. Ningún contenido se pierde.',
      actionLabel: 'Revisar conflictos',
      severity: SyncDiagnosticSeverity.warning,
    ));
  }

  if (pendingTotal > 0) {
    add(SyncDiagnosticIssue(
      code: 'pendingChanges',
      title: pendingTotal == 1
          ? '1 cambio pendiente de subir'
          : '$pendingTotal cambios pendientes de subir',
      description:
          'Hay cambios guardados en local esperando sincronizarse con Jellyfin.',
      actionLabel: 'Sincronizar ahora',
      severity: SyncDiagnosticSeverity.warning,
    ));
  }

  return issues;
}

class SyncDiagnosticsService {
  SyncDiagnosticsService({
    required this.isar,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final Isar isar;
  final DateTime Function() _clock;

  Future<SyncHealthReport> buildReport({
    required String userId,
    required AnnotationSyncUiState annotationState,
    required ReadingSyncUiState readingState,
    required SyncSessionDiagnostics session,
  }) async {
    final now = _clock();
    final annotations = await isar.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .and()
        .dirtyEqualTo(true)
        .findAll();
    final progress = await isar.readingProgressLocals
        .filter()
        .userIdEqualTo(userId)
        .and()
        .dirtyEqualTo(true)
        .findAll();
    final blobs = await isar.clientDataBlobLocals
        .filter()
        .userIdEqualTo(userId)
        .and()
        .dirtyEqualTo(true)
        .findAll();
    final conflicts =
        await AnnotationConflictRepository(isar).listForUser(userId);
    final entries = await isar.entrys.where().findAll();
    final titles = <String, String>{
      for (final entry in entries)
        if (entry.title.trim().isNotEmpty) ...{
          entry.id: entry.title,
          canonicalItemId(entry.id): entry.title,
        },
    };

    final builders = <String, _PendingBuilder>{};
    _PendingBuilder builder(String itemId) =>
        builders.putIfAbsent(itemId, () => _PendingBuilder(itemId));
    for (final annotation in annotations) {
      final b = builder(annotation.itemId);
      b.annotations++;
      b.track(annotation.updatedAt);
    }
    for (final local in progress) {
      final b = builder(local.itemId);
      b.progress++;
      b.track(local.updatedAt);
      b.track(local.lastReadAt);
    }
    for (final local in blobs) {
      final b = builder(local.itemId);
      b.blobs++;
      b.track(local.updatedAt);
    }

    final pendingBooks = builders.values
        .map((b) => SyncPendingBook(
              itemId: b.itemId,
              title: titles[canonicalItemId(b.itemId)]?.trim().isNotEmpty == true
                  ? titles[canonicalItemId(b.itemId)]!
                  : (titles[b.itemId]?.trim().isNotEmpty == true
                      ? titles[b.itemId]!
                      : b.itemId),
              progressCount: b.progress,
              blobCount: b.blobs,
              annotationCount: b.annotations,
              latestChangeAt: b.latest,
            ))
        .toList()
      ..sort((a, b) {
        final total = b.total.compareTo(a.total);
        if (total != 0) return total;
        final time =
            (b.latestChangeAt ?? now).compareTo(a.latestChangeAt ?? now);
        if (time != 0) return time;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });

    final recentErrors = <SyncErrorRecord>[
      ...annotationState.recentErrors,
      ...readingState.recentErrors,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final trimmedErrors = recentErrors.length > maxRecentSyncErrors
        ? recentErrors.sublist(0, maxRecentSyncErrors)
        : recentErrors;

    DateTime? lastSyncedAt;
    for (final candidate in [
      annotationState.lastSyncedAt,
      readingState.lastSyncedAt,
    ]) {
      if (candidate == null) continue;
      if (lastSyncedAt == null || candidate.isAfter(lastSyncedAt)) {
        lastSyncedAt = candidate;
      }
    }

    final pluginStatus = derivePluginStatus(
      annotationState: annotationState,
      readingState: readingState,
    );
    final pendingTotal = annotations.length + progress.length + blobs.length;
    final issues = buildSyncIssues(
      annotationState: annotationState,
      readingState: readingState,
      session: session,
      pluginStatus: pluginStatus,
      pendingTotal: pendingTotal,
      conflictCount: conflicts.length,
    );
    final SyncHealthLevel level;
    if (issues.any((i) => i.severity == SyncDiagnosticSeverity.critical)) {
      level = SyncHealthLevel.critical;
    } else if (issues.isNotEmpty ||
        annotationState.phase == AnnotationSyncPhase.syncing ||
        readingState.phase == ReadingSyncPhase.syncing ||
        annotationState.phase == AnnotationSyncPhase.error ||
        readingState.phase == ReadingSyncPhase.error) {
      level = SyncHealthLevel.attention;
    } else {
      level = SyncHealthLevel.healthy;
    }

    return SyncHealthReport(
      generatedAt: now,
      userId: userId,
      session: session,
      pluginStatus: pluginStatus,
      level: level,
      annotationState: annotationState,
      readingState: readingState,
      lastSyncedAt: lastSyncedAt,
      annotationPendingCount: annotations.length,
      progressPendingCount: progress.length,
      blobPendingCount: blobs.length,
      conflictCount: conflicts.length,
      pendingBooks: pendingBooks,
      recentErrors: trimmedErrors,
      issues: issues,
    );
  }
}

class _PendingBuilder {
  _PendingBuilder(this.itemId);

  final String itemId;
  int annotations = 0;
  int progress = 0;
  int blobs = 0;
  DateTime? latest;

  void track(DateTime? value) {
    if (value == null) return;
    final utc = value.toUtc();
    if (latest == null || utc.isAfter(latest!)) latest = utc;
  }
}

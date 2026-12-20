// App-level controller for annotation synchronization state (E4-T9/E4-T10).
//
// Connects the local repository/sync engine with the UI: degraded mode when
// the plugin is missing, pending counts, last sync time, clear error messages,
// manual retry, login/book-open hooks and connectivity recovery.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/service_localizations.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/services/annotation_sync_engine.dart';
import 'package:jellybris/services/annotation_sync_queue.dart';
import 'package:jellybris/services/annotation_sync_service.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/item_id.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/variables.dart';

enum AnnotationSyncPhase { idle, syncing, synced, pluginUnavailable, error }

class AnnotationSyncUiState {
  final AnnotationSyncPhase phase;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? errorMessage;
  final String? errorCode;
  final List<SyncErrorRecord> recentErrors;

  const AnnotationSyncUiState({
    this.phase = AnnotationSyncPhase.idle,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.errorMessage,
    this.errorCode,
    this.recentErrors = const [],
  });

  bool get isSyncing => phase == AnnotationSyncPhase.syncing;

  bool get isPluginUnavailable =>
      phase == AnnotationSyncPhase.pluginUnavailable;

  bool get isDegraded =>
      phase == AnnotationSyncPhase.pluginUnavailable ||
      phase == AnnotationSyncPhase.error;

  AnnotationSyncUiState copyWith({
    AnnotationSyncPhase? phase,
    int? pendingCount,
    DateTime? lastSyncedAt,
    String? errorMessage,
    String? errorCode,
    List<SyncErrorRecord>? recentErrors,
    bool clearError = false,
  }) {
    return AnnotationSyncUiState(
      phase: phase ?? this.phase,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      errorCode: clearError ? null : errorCode ?? this.errorCode,
      recentErrors: recentErrors ?? this.recentErrors,
    );
  }
}

class AnnotationSyncRuntime {
  final String userId;
  final AnnotationSyncService service;
  final AnnotationSyncQueue queue;
  final AnnotationConflictRepository? conflictRepository;

  const AnnotationSyncRuntime({
    required this.userId,
    required this.service,
    required this.queue,
    this.conflictRepository,
  });
}

typedef AnnotationSyncRuntimeFactory = Future<AnnotationSyncRuntime?>
    Function();
typedef AnnotationSyncOnlineStreamFactory = Stream<bool> Function();

String annotationSyncErrorMessage(AnnotationApiException error) {
  final l = ServiceLocalizations.current;
  switch (error.kind) {
    case AnnotationApiErrorKind.pluginUnavailable:
      return l?.syncAnnotationPluginUnavailable ??
          'Sincronización no disponible: el plugin Jellybris no está instalado o no está activo en Jellyfin. Tus anotaciones siguen funcionando en local.';
    case AnnotationApiErrorKind.notConfigured:
      return l?.syncAnnotationNotConfigured ??
          'Inicia sesión en Jellyfin para sincronizar las anotaciones.';
    case AnnotationApiErrorKind.notAuthenticated:
      return l?.syncAnnotationNotAuthenticated ??
          'La sesión de Jellyfin ha caducado. Vuelve a iniciar sesión.';
    case AnnotationApiErrorKind.forbidden:
      return l?.syncAnnotationForbidden ??
          'No tienes acceso a este libro en Jellyfin.';
    case AnnotationApiErrorKind.notFound:
      return error.message;
    case AnnotationApiErrorKind.validationError:
      return error.message;
    case AnnotationApiErrorKind.serverError:
      return l?.syncAnnotationServerError ??
          'El servidor Jellyfin ha devuelto un error. Las anotaciones siguen guardadas en local.';
    case AnnotationApiErrorKind.networkError:
      return l?.syncAnnotationNetworkError ??
          'Sin conexión con Jellyfin. Las anotaciones se guardarán en local y se subirán al reconectar.';
    case AnnotationApiErrorKind.invalidResponse:
      return l?.syncAnnotationInvalidResponse ??
          'El plugin Jellybris no está actualizado o devolvió una respuesta inesperada. Instala la versión 0.2.0.0 o superior en Jellyfin.';
  }
}

class AnnotationSyncController extends ChangeNotifier {
  AnnotationSyncController({
    AnnotationSyncRuntimeFactory? runtimeFactory,
    AnnotationSyncOnlineStreamFactory? onlineStreamFactory,
    DateTime Function()? clock,
    this.localChangeDebounce = const Duration(milliseconds: 400),
  })  : _runtimeFactory = runtimeFactory ?? _defaultRuntimeFactory,
        _onlineStreamFactory =
            onlineStreamFactory ?? (() => onlineConnectivityStream()),
        _clock = clock ?? (() => DateTime.now().toUtc());

  static AnnotationSyncController instance = AnnotationSyncController();

  final AnnotationSyncRuntimeFactory _runtimeFactory;
  final AnnotationSyncOnlineStreamFactory _onlineStreamFactory;
  final DateTime Function() _clock;
  final Duration localChangeDebounce;

  AnnotationSyncRuntime? _runtime;
  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _localChangeTimer;
  AnnotationSyncUiState _state = const AnnotationSyncUiState();
  String? _activeItemId;
  int _syncGeneration = 0;
  bool _syncInFlight = false;
  bool _syncQueued = false;
  bool _disposed = false;
  int _sessionGeneration = 0;
  Future<void>? _syncFuture;

  AnnotationSyncUiState get uiState => _state;

  int get syncGeneration => _syncGeneration;

  String? get activeItemId => _activeItemId;

  static Future<AnnotationSyncRuntime?> _defaultRuntimeFactory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('UserId')?.trim() ?? '';
      if (userId.isEmpty) return null;
      final isar = Isar.getInstance();
      if (isar == null) return null;
      final api = await AnnotationApi.fromPreferences(prefs: prefs);
      final repository = BookAnnotationRepository(isar);
      await repository.migrateLegacyItemIds(userId);
      final queue = AnnotationSyncQueue(repository);
      final conflictRepository = AnnotationConflictRepository(isar);
      final engine = AnnotationSyncEngine(
        api: api,
        queue: queue,
        conflictRepository: conflictRepository,
      );
      final service = AnnotationSyncService(engine: engine);
      return AnnotationSyncRuntime(
        userId: userId,
        service: service,
        queue: queue,
        conflictRepository: conflictRepository,
      );
    } catch (_) {
      return null;
    }
  }

  /// Hook called after a successful Jellyfin login: syncs all annotations and
  /// starts listening for connectivity recovery. Never throws into login.
  Future<void> onLogin() async {
    _activeItemId = null;
    await _runSync(itemId: null, refreshRuntime: true);
    await startConnectivityRecovery();
  }

  bool _isCurrent(int generation) =>
      !_disposed && generation == _sessionGeneration;

  /// Stops timers/listeners and waits for any in-flight sync of the previous
  /// profile before the active profile database/session is switched (E10-T8).
  Future<void> resetForProfileSwitch() async {
    _sessionGeneration++;
    final generation = _sessionGeneration;
    _localChangeTimer?.cancel();
    _localChangeTimer = null;
    final subscription = _connectivitySubscription;
    _connectivitySubscription = null;
    if (subscription != null) {
      try {
        await subscription.cancel();
      } catch (e) { logger.w('Swallowed error in annotation_sync_controller.dart: $e'); }
    }
    _runtime = null;
    _activeItemId = null;
    _syncQueued = false;
    _state = const AnnotationSyncUiState();
    if (!_disposed) notifyListeners();
    final pending = _syncFuture;
    if (pending != null) {
      try {
        await pending;
      } catch (e) { logger.w('Swallowed error in annotation_sync_controller.dart: $e'); }
    }
    if (generation == _sessionGeneration) {
      _syncInFlight = false;
      _syncQueued = false;
      _syncFuture = null;
      _state = const AnnotationSyncUiState();
      if (!_disposed) notifyListeners();
    }
  }

  /// Hook called when a book reader opens: syncs that item incrementally.
  Future<void> onBookOpened({required String itemId}) async {
    _activeItemId = canonicalItemId(itemId);
    await _runSync(itemId: _activeItemId, refreshRuntime: false);
  }

  /// Manual retry from the UI. Flushes the global local queue so pending
  /// changes from other books or blobs cannot keep the banner stuck.
  Future<void> retry() => _runSync(itemId: null, refreshRuntime: false);

  /// Global "Sincronizar ahora": flushes every pending annotation.
  Future<void> syncNow() => _runSync(itemId: null, refreshRuntime: false);

  /// Retries synchronization for a single book from the diagnostics screen.
  Future<void> retryItem(String itemId) =>
      _runSync(itemId: canonicalItemId(itemId), refreshRuntime: false);

  /// Registers a local create/edit/delete already persisted in Isar and
  /// schedules an upload shortly after.
  Future<void> onLocalChange({required String itemId}) async {
    final generation = _sessionGeneration;
    final canonicalId = canonicalItemId(itemId);
    _activeItemId = canonicalId;
    final runtime = _runtime ??= await _runtimeFactory();
    if (runtime != null && _isCurrent(generation)) {
      final pending = await runtime.queue.pendingCount(
        userId: runtime.userId,
      );
      if (!_isCurrent(generation)) return;
      _setState(_state.copyWith(pendingCount: pending));
    }
    _localChangeTimer?.cancel();
    if (localChangeDebounce == Duration.zero) {
      unawaited(_runSync(itemId: null, refreshRuntime: false));
    } else {
      _localChangeTimer = Timer(localChangeDebounce, () {
        unawaited(_runSync(itemId: null, refreshRuntime: false));
      });
    }
  }

  /// Starts connectivity recovery if a Jellyfin session/runtime is available.
  Future<void> startConnectivityRecovery({Stream<bool>? onlineStream}) async {
    if (_connectivitySubscription != null || _disposed) return;
    final runtime = _runtime ??= await _runtimeFactory();
    if (runtime == null || _disposed) return;
    final generation = _sessionGeneration;
    final stream = onlineStream ?? _onlineStreamFactory();
    _connectivitySubscription = runtime.service.startConnectivityRecovery(
      onlineStream: stream,
      userIdProvider: () => _runtime?.userId ?? runtime.userId,
      onSynced: (summary) async {
        final current = _runtime;
        if (current == null || !_isCurrent(generation)) return;
        final pending = await current.queue.pendingCount(
          userId: current.userId,
        );
        if (!_isCurrent(generation)) return;
        _syncGeneration++;
        _setState(AnnotationSyncUiState(
          phase: AnnotationSyncPhase.synced,
          pendingCount: pending,
          lastSyncedAt: summary.serverTime,
          recentErrors: _state.recentErrors,
        ));
      },
      onError: (error, stack) {
        if (!_isCurrent(generation)) return;
        _handleError(error);
      },
    );
  }

  Future<void> _runSync({
    required String? itemId,
    required bool refreshRuntime,
  }) async {
    if (_disposed) return;
    final scopedItemId = itemId == null ? null : canonicalItemId(itemId);
    if (_syncInFlight) {
      _syncQueued = true;
      return;
    }
    _syncInFlight = true;
    final generation = _sessionGeneration;
    final completer = Completer<void>();
    _syncFuture = completer.future;
    _setState(_state.copyWith(
      phase: AnnotationSyncPhase.syncing,
      clearError: true,
    ));

    AnnotationSyncRuntime? runtime;
    try {
      if (refreshRuntime) _runtime = null;
      runtime = _runtime ??= await _runtimeFactory();
      if (!_isCurrent(generation)) return;
      if (runtime == null) {
        _setState(_state.copyWith(
          phase: AnnotationSyncPhase.error,
          errorMessage:
              'No hay una sesión de Jellyfin activa para sincronizar las anotaciones.',
          errorCode: 'noSession',
          recentErrors: appendSyncError(
            _state.recentErrors,
            SyncErrorRecord(
              source: SyncErrorSource.annotations,
              code: 'noSession',
              message:
                  'No hay una sesión de Jellyfin activa para sincronizar las anotaciones.',
              occurredAt: _clock(),
            ),
          ),
        ));
        return;
      }
      var summary = scopedItemId == null
          ? await runtime.service.syncOnLogin(userId: runtime.userId)
          : await runtime.service.syncOnBookOpened(
              userId: runtime.userId,
              itemId: scopedItemId,
            );
      var pending = await runtime.queue.pendingCount(userId: runtime.userId);
      if (pending > 0 && scopedItemId != null) {
        // Changes from other books must not leave the banner stuck in
        // "sincronización parcial" after a per-book open sync.
        try {
          summary = await runtime.service.syncOnLogin(userId: runtime.userId);
          pending = await runtime.queue.pendingCount(userId: runtime.userId);
        } catch (_) {
          // Keep the per-book result; manual retry will flush the rest.
        }
      }
      if (!_isCurrent(generation)) return;
      _syncGeneration++;
      _setState(AnnotationSyncUiState(
        phase: AnnotationSyncPhase.synced,
        pendingCount: pending,
        lastSyncedAt: summary.serverTime,
        recentErrors: _state.recentErrors,
      ));
    } on AnnotationApiException catch (error) {
      if (!_isCurrent(generation)) return;
      await _refreshPendingAfterError(runtime);
      if (!_isCurrent(generation)) return;
      final phase = error.kind == AnnotationApiErrorKind.pluginUnavailable
          ? AnnotationSyncPhase.pluginUnavailable
          : AnnotationSyncPhase.error;
      final message = annotationSyncErrorMessage(error);
      _syncGeneration++;
      _setState(AnnotationSyncUiState(
        phase: phase,
        pendingCount: _state.pendingCount,
        lastSyncedAt: _state.lastSyncedAt,
        errorMessage: message,
        errorCode: error.kind.name,
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.annotations,
            code: error.kind.name,
            message: message,
            occurredAt: _clock(),
          ),
        ),
      ));
    } catch (_) {
      if (!_isCurrent(generation)) return;
      await _refreshPendingAfterError(runtime);
      if (!_isCurrent(generation)) return;
      const message =
          'No se pudo sincronizar. Las anotaciones siguen guardadas en local.';
      _syncGeneration++;
      _setState(AnnotationSyncUiState(
        phase: AnnotationSyncPhase.error,
        pendingCount: _state.pendingCount,
        lastSyncedAt: _state.lastSyncedAt,
        errorMessage: message,
        errorCode: 'unexpected',
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.annotations,
            code: 'unexpected',
            message: message,
            occurredAt: _clock(),
          ),
        ),
      ));
    } finally {
      if (!completer.isCompleted) completer.complete();
      if (identical(_syncFuture, completer.future)) _syncFuture = null;
      if (generation == _sessionGeneration) {
        _syncInFlight = false;
        if (_syncQueued && !_disposed) {
          _syncQueued = false;
          unawaited(_runSync(itemId: null, refreshRuntime: false));
        }
      }
    }
  }

  Future<void> _refreshPendingAfterError(
    AnnotationSyncRuntime? runtime,
  ) async {
    runtime ??= _runtime;
    if (runtime == null) return;
    try {
      final pending = await runtime.queue.pendingCount(
        userId: runtime.userId,
      );
      if (_disposed) return;
      _setState(_state.copyWith(pendingCount: pending));
    } catch (_) {
      // Keep previous count if local queue cannot be read.
    }
  }

  void _handleError(Object error) {
    _syncGeneration++;
    if (error is AnnotationApiException) {
      final message = annotationSyncErrorMessage(error);
      _setState(AnnotationSyncUiState(
        phase: error.kind == AnnotationApiErrorKind.pluginUnavailable
            ? AnnotationSyncPhase.pluginUnavailable
            : AnnotationSyncPhase.error,
        pendingCount: _state.pendingCount,
        lastSyncedAt: _state.lastSyncedAt,
        errorMessage: message,
        errorCode: error.kind.name,
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.annotations,
            code: error.kind.name,
            message: message,
            occurredAt: _clock(),
          ),
        ),
      ));
    } else {
      const message =
          'No se pudo sincronizar. Las anotaciones siguen guardadas en local.';
      _setState(_state.copyWith(
        phase: AnnotationSyncPhase.error,
        errorMessage: message,
        errorCode: 'unexpected',
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.annotations,
            code: 'unexpected',
            message: message,
            occurredAt: _clock(),
          ),
        ),
      ));
    }
  }

  void _setState(AnnotationSyncUiState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _localChangeTimer?.cancel();
    unawaited(_connectivitySubscription?.cancel());
    super.dispose();
  }
}

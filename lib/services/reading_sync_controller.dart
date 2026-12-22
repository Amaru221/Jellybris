// App-level controller for reading progress/blob synchronization state
// (Etapa 6 / E6-T6): login/book-open/local-change triggers, offline-first
// pending queue, 409 conflict handling, connectivity recovery and degraded
// mode when the Jellybris plugin is unavailable.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/service_localizations.dart';
import 'package:jellybris/models/favorite_dto.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_sync_service.dart'
    show onlineConnectivityStream;
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/reading_sync_engine.dart';
import 'package:jellybris/services/reading_sync_repository.dart';
import 'package:jellybris/services/reading_sync_service.dart';
import 'package:jellybris/services/sync_reset_service.dart';
import 'package:jellybris/utils/item_id.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/variables.dart';

enum ReadingSyncPhase { idle, syncing, synced, pluginUnavailable, error }

class ReadingSyncUiState {
  final ReadingSyncPhase phase;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? errorMessage;
  final String? errorCode;
  final List<SyncErrorRecord> recentErrors;

  const ReadingSyncUiState({
    this.phase = ReadingSyncPhase.idle,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.errorMessage,
    this.errorCode,
    this.recentErrors = const [],
  });

  bool get isSyncing => phase == ReadingSyncPhase.syncing;

  bool get isPluginUnavailable => phase == ReadingSyncPhase.pluginUnavailable;

  bool get isDegraded =>
      phase == ReadingSyncPhase.pluginUnavailable ||
      phase == ReadingSyncPhase.error;

  ReadingSyncUiState copyWith({
    ReadingSyncPhase? phase,
    int? pendingCount,
    DateTime? lastSyncedAt,
    String? errorMessage,
    String? errorCode,
    List<SyncErrorRecord>? recentErrors,
    bool clearError = false,
  }) {
    return ReadingSyncUiState(
      phase: phase ?? this.phase,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      errorCode: clearError ? null : errorCode ?? this.errorCode,
      recentErrors: recentErrors ?? this.recentErrors,
    );
  }
}

class ReadingSyncRuntime {
  final String userId;
  final String deviceId;
  final ReadingSyncService service;
  final ReadingSyncEngine engine;
  final ReadingSyncRepository repository;

  const ReadingSyncRuntime({
    required this.userId,
    required this.deviceId,
    required this.service,
    required this.engine,
    required this.repository,
  });
}

typedef ReadingSyncRuntimeFactory = Future<ReadingSyncRuntime?> Function();
typedef ReadingSyncOnlineStreamFactory = Stream<bool> Function();

String readingSyncErrorMessage(AnnotationApiException error) {
  final l = ServiceLocalizations.current;
  switch (error.kind) {
    case AnnotationApiErrorKind.pluginUnavailable:
      return l?.syncReadingPluginUnavailable ??
          'Sincronización de lectura no disponible: instala o actualiza el plugin Jellybris a la versión 0.2.5.0 en Jellyfin. El progreso y tus datos siguen guardándose en local.';
    case AnnotationApiErrorKind.notConfigured:
      return l?.syncReadingNotConfigured ??
          'Inicia sesión en Jellyfin para sincronizar el progreso de lectura.';
    case AnnotationApiErrorKind.notAuthenticated:
      return l?.syncReadingNotAuthenticated ??
          'La sesión de Jellyfin ha caducado. Vuelve a iniciar sesión.';
    case AnnotationApiErrorKind.forbidden:
      return l?.syncReadingForbidden ??
          'No tienes acceso a este libro en Jellyfin.';
    case AnnotationApiErrorKind.notFound:
      return error.message;
    case AnnotationApiErrorKind.validationError:
      return error.message;
    case AnnotationApiErrorKind.serverError:
      return l?.syncReadingServerError ??
          'El servidor Jellyfin ha devuelto un error. El progreso sigue guardado en local.';
    case AnnotationApiErrorKind.networkError:
      return l?.syncReadingNetworkError ??
          'Sin conexión con Jellyfin. El progreso se guardará en local y se subirá al reconectar.';
    case AnnotationApiErrorKind.invalidResponse:
      return l?.syncReadingInvalidResponse ??
          'El plugin Jellybris no está actualizado o devolvió una respuesta inesperada. Instala la versión 0.2.5.0 o superior en Jellyfin.';
  }
}

class ReadingSyncController extends ChangeNotifier {
  ReadingSyncController({
    ReadingSyncRuntimeFactory? runtimeFactory,
    ReadingSyncOnlineStreamFactory? onlineStreamFactory,
    DateTime Function()? clock,
    this.localChangeDebounce = const Duration(milliseconds: 400),
  })  : _runtimeFactory = runtimeFactory ?? _defaultRuntimeFactory,
        _onlineStreamFactory =
            onlineStreamFactory ?? (() => onlineConnectivityStream()),
        _clock = clock ?? (() => DateTime.now().toUtc());

  static ReadingSyncController instance = ReadingSyncController();

  final ReadingSyncRuntimeFactory _runtimeFactory;
  final ReadingSyncOnlineStreamFactory _onlineStreamFactory;
  final DateTime Function() _clock;
  final Duration localChangeDebounce;

  ReadingSyncRuntime? _runtime;
  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _localChangeTimer;
  ReadingSyncUiState _state = const ReadingSyncUiState();
  String? _activeItemId;
  int _syncGeneration = 0;
  bool _syncInFlight = false;
  bool _syncQueued = false;
  bool _disposed = false;
  int _sessionGeneration = 0;
  Future<void>? _syncFuture;

  ReadingSyncUiState get uiState => _state;

  int get syncGeneration => _syncGeneration;

  String? get activeItemId => _activeItemId;

  static Future<ReadingSyncRuntime?> _defaultRuntimeFactory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('UserId')?.trim() ?? '';
      if (userId.isEmpty) return null;
      final isar = Isar.getInstance();
      if (isar == null) return null;
      final api = await ReadingSyncApi.fromPreferences(prefs: prefs);
      final repository = ReadingSyncRepository(isar);
      await repository.migrateLegacyItemIds(userId);
      final engine = ReadingSyncEngine(api: api, repository: repository);
      final service = ReadingSyncService(engine: engine);
      return ReadingSyncRuntime(
        userId: userId,
        deviceId: prefs.getString('deviceId') ?? '',
        service: service,
        engine: engine,
        repository: repository,
      );
    } catch (_) {
      return null;
    }
  }

  /// Syncs all pending progress/blobs after login and starts connectivity
  /// recovery. Never throws into the login flow.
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
      } catch (e) { logger.w('Swallowed error in reading_sync_controller.dart: $e'); }
    }
    _runtime = null;
    _activeItemId = null;
    _syncQueued = false;
    _state = const ReadingSyncUiState();
    if (!_disposed) notifyListeners();
    final pending = _syncFuture;
    if (pending != null) {
      try {
        await pending;
      } catch (e) { logger.w('Swallowed error in reading_sync_controller.dart: $e'); }
    }
    if (generation == _sessionGeneration) {
      _syncInFlight = false;
      _syncQueued = false;
      _syncFuture = null;
      _state = const ReadingSyncUiState();
      if (!_disposed) notifyListeners();
    }
  }

  /// Pulls/pushes the progress and blob of a book being opened.
  Future<void> onBookOpened({required String itemId}) async {
    _activeItemId = canonicalItemId(itemId);
    await _runSync(itemId: _activeItemId, refreshRuntime: false);
  }

  /// Persists a local reading progress change in Isar and schedules an upload.
  /// With [preserveMetadata] existing chapter/page details are kept when the
  /// caller does not provide them (e.g. manual mark-as-read from book details).
  Future<void> onProgressChanged({
    required String itemId,
    required double percentage,
    String position = '',
    bool isFinished = false,
    int currentPage = 0,
    int totalPages = 0,
    int chapterIndex = 0,
    String chapterTitle = '',
    int pageInChapter = 0,
    int totalPagesInChapter = 0,
    bool preserveMetadata = false,
    bool trackAchievements = true,
  }) async {
    if (trackAchievements) {
      try {
        unawaited(AchievementService.instance.onProgressChanged(
          itemId: itemId,
          percentage: percentage.clamp(0.0, 100.0).toDouble(),
          isFinished: isFinished || percentage >= 100,
          currentPage: currentPage,
          totalPages: totalPages,
          position: position,
        ));
      } catch (_) {}
    }
    try {
      final generation = _sessionGeneration;
      final canonicalId = canonicalItemId(itemId);
      final runtime = _runtime ??= await _runtimeFactory();
      if (runtime == null || !_isCurrent(generation)) return;
      final existing =
          await runtime.repository.getProgress(runtime.userId, canonicalId);
      if (!_isCurrent(generation)) return;
      final now = _clock();
      final progress = ReadingProgressDto(
        userId: runtime.userId,
        itemId: canonicalId,
        percentage: percentage.clamp(0.0, 100.0).toDouble(),
        position: preserveMetadata && position.isEmpty
            ? (existing?.position ?? '')
            : position,
        isFinished: isFinished || percentage >= 100,
        currentPage: preserveMetadata && currentPage == 0
            ? (existing?.currentPage ?? 0)
            : currentPage,
        totalPages: preserveMetadata && totalPages == 0
            ? (existing?.totalPages ?? 0)
            : totalPages,
        chapterIndex: preserveMetadata && chapterIndex == 0
            ? (existing?.chapterIndex ?? 0)
            : chapterIndex,
        chapterTitle: preserveMetadata && chapterTitle.isEmpty
            ? (existing?.chapterTitle ?? '')
            : chapterTitle,
        pageInChapter: preserveMetadata && pageInChapter == 0
            ? (existing?.pageInChapter ?? 0)
            : pageInChapter,
        totalPagesInChapter: preserveMetadata && totalPagesInChapter == 0
            ? (existing?.totalPagesInChapter ?? 0)
            : totalPagesInChapter,
        deviceId: runtime.deviceId,
        lastReadAt: now,
        updatedAt: existing?.updatedAt ?? now,
        revision: existing?.revision ?? 0,
      );
      await runtime.repository.saveLocalProgress(
        userId: runtime.userId,
        progress: progress,
        deviceId: runtime.deviceId,
      );
      if (!_isCurrent(generation)) return;
      final pending = await runtime.repository.pendingCount(runtime.userId);
      if (!_isCurrent(generation)) return;
      _setState(_state.copyWith(pendingCount: pending));
      _scheduleSync(itemId: canonicalId);
    } catch (_) {
      // Local reading must never fail because sync bookkeeping failed.
    }
  }

  /// Persists a local favorite toggle in Isar and schedules an upload to the
  /// plugin favorites endpoint so it syncs across devices.
  Future<void> onFavoriteChanged({
    required String itemId,
    required bool isFavorite,
  }) async {
    try {
      final generation = _sessionGeneration;
      final canonicalId = canonicalItemId(itemId);
      final runtime = _runtime ??= await _runtimeFactory();
      if (runtime == null || !_isCurrent(generation)) return;
      final existing = await runtime.repository.getFavoriteRecord(
        runtime.userId,
        canonicalId,
      );
      if (!_isCurrent(generation)) return;
      final now = _clock();
      final favorite = FavoriteDto(
        userId: runtime.userId,
        itemId: canonicalId,
        isFavorite: isFavorite,
        deviceId: runtime.deviceId,
        updatedAt: now,
        serverUpdatedAt: existing?.serverUpdatedAt ?? now,
        revision: existing?.revision ?? 0,
      );
      await runtime.repository.saveLocalFavorite(
        userId: runtime.userId,
        favorite: favorite,
        deviceId: runtime.deviceId,
      );
      if (!_isCurrent(generation)) return;
      await runtime.repository.applyFavoriteToEntry(canonicalId, isFavorite);
      if (!_isCurrent(generation)) return;
      final pending = await runtime.repository.pendingCount(runtime.userId);
      if (!_isCurrent(generation)) return;
      _setState(_state.copyWith(pendingCount: pending));
      _scheduleSync(itemId: canonicalId);
    } catch (_) {
      // Favoriting must never fail locally because sync bookkeeping failed.
    }
  }

  /// Persists a local opaque client data blob change in Isar and schedules an
  /// upload.
  Future<void> onBlobChanged({
    required String itemId,
    required Object? data,
  }) async {
    try {
      final generation = _sessionGeneration;
      final canonicalId = canonicalItemId(itemId);
      final runtime = _runtime ??= await _runtimeFactory();
      if (runtime == null || !_isCurrent(generation)) return;
      final existing =
          await runtime.repository.getBlob(runtime.userId, canonicalId);
      if (!_isCurrent(generation)) return;
      final now = _clock();
      final blob = ClientDataBlobDto(
        userId: runtime.userId,
        itemId: canonicalId,
        data: data,
        deviceId: runtime.deviceId,
        updatedAt: now,
        serverUpdatedAt: existing?.serverUpdatedAt ?? now,
        revision: existing?.revision ?? 0,
      );
      await runtime.repository.saveLocalBlob(
        userId: runtime.userId,
        blob: blob,
        deviceId: runtime.deviceId,
      );
      if (!_isCurrent(generation)) return;
      final pending = await runtime.repository.pendingCount(runtime.userId);
      if (!_isCurrent(generation)) return;
      _setState(_state.copyWith(pendingCount: pending));
      _scheduleSync(itemId: canonicalId);
    } catch (_) {
      // Local reader data must never fail because sync bookkeeping failed.
    }
  }

  void _scheduleSync({required String itemId}) {
    _activeItemId = canonicalItemId(itemId);
    _localChangeTimer?.cancel();
    if (localChangeDebounce == Duration.zero) {
      unawaited(_runSync(itemId: null, refreshRuntime: false));
    } else {
      _localChangeTimer = Timer(localChangeDebounce, () {
        unawaited(_runSync(itemId: null, refreshRuntime: false));
      });
    }
  }

  /// Manual retry / "Sincronizar": pushes every pending local change across
  /// all books and blobs, then updates the status banner.
  Future<void> retry() => _runSync(itemId: null, refreshRuntime: false);

  /// Alias for global sync from the diagnostics screen.
  Future<void> syncNow() => retry();

  /// Retries synchronization for a single book's progress/blobs.
  Future<void> retryItem(String itemId) =>
      _runSync(itemId: canonicalItemId(itemId), refreshRuntime: false);

  /// Refreshes the pending local change count for the UI.
  Future<int> refreshPendingCount() async {
    try {
      final runtime = _runtime ??= await _runtimeFactory();
      if (runtime == null) return _state.pendingCount;
      final pending = await runtime.repository.pendingCount(runtime.userId);
      if (!_disposed) {
        _setState(_state.copyWith(pendingCount: pending));
      }
      return pending;
    } catch (_) {
      return _state.pendingCount;
    }
  }

  /// Fetches the user's reading statistics from the plugin (read-only).
  Future<ReadingStatisticsDto> fetchStatistics({ReadingSyncApi? api}) async {
    final client = api ?? await ReadingSyncApi.fromPreferences();
    return client.getStatistics();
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
        final pending = await current.repository.pendingCount(current.userId);
        if (!_isCurrent(generation)) return;
        _syncGeneration++;
        _setState(ReadingSyncUiState(
          phase: ReadingSyncPhase.synced,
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
      phase: ReadingSyncPhase.syncing,
      clearError: true,
    ));

    ReadingSyncRuntime? runtime;
    try {
      if (refreshRuntime) _runtime = null;
      runtime = _runtime ??= await _runtimeFactory();
      if (!_isCurrent(generation)) return;
      if (runtime == null) {
        const message =
            'No hay una sesión de Jellyfin activa para sincronizar el progreso de lectura.';
        _setState(_state.copyWith(
          phase: ReadingSyncPhase.error,
          errorMessage: message,
          errorCode: 'noSession',
          recentErrors: appendSyncError(
            _state.recentErrors,
            SyncErrorRecord(
              source: SyncErrorSource.reading,
              code: 'noSession',
              message: message,
              occurredAt: _clock(),
            ),
          ),
        ));
        return;
      }
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
      } catch (_) {
        // Headless tests may not initialize SharedPreferences.
      }
      if (prefs != null) {
        final resetPending = await SyncResetService.instance.checkEpoch(
          api: runtime.engine.api,
          prefs: prefs,
          userId: runtime.userId,
        );
        if (!_isCurrent(generation)) return;
        if (resetPending) {
          _setState(_state.copyWith(phase: ReadingSyncPhase.idle));
          return;
        }
      }
      var summary = scopedItemId == null
          ? await runtime.service.syncOnLogin(userId: runtime.userId)
          : await runtime.service.syncOnBookOpened(
              userId: runtime.userId,
              itemId: scopedItemId,
            );
      var pending = await runtime.repository.pendingCount(runtime.userId);
      if (pending > 0 && scopedItemId != null) {
        // A book open may coincide with pending changes from other books
        // (offline queue). Flush them globally so the banner does not stay in
        // "sincronización parcial" forever.
        try {
          summary = await runtime.service.syncOnLogin(userId: runtime.userId);
          pending = await runtime.repository.pendingCount(runtime.userId);
        } catch (_) {
          // Keep the per-book result; retry will flush the remaining queue.
        }
      }
      if (!_isCurrent(generation)) return;
      _syncGeneration++;
      _setState(ReadingSyncUiState(
        phase: ReadingSyncPhase.synced,
        pendingCount: pending,
        lastSyncedAt: summary.serverTime,
        recentErrors: _state.recentErrors,
      ));
    } on AnnotationApiException catch (error) {
      if (!_isCurrent(generation)) return;
      await _refreshPendingAfterError(runtime);
      if (!_isCurrent(generation)) return;
      final isPluginUnavailable =
          error.kind == AnnotationApiErrorKind.pluginUnavailable;
      final phase = isPluginUnavailable
          ? ReadingSyncPhase.pluginUnavailable
          : ReadingSyncPhase.error;
      final message = readingSyncErrorMessage(error);
      _syncGeneration++;
      _setState(ReadingSyncUiState(
        phase: phase,
        pendingCount: _state.pendingCount,
        lastSyncedAt: _state.lastSyncedAt,
        errorMessage: message,
        errorCode: error.kind.name,
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.reading,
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
          'No se pudo sincronizar el progreso. Los cambios siguen guardados en local.';
      _syncGeneration++;
      _setState(ReadingSyncUiState(
        phase: ReadingSyncPhase.error,
        pendingCount: _state.pendingCount,
        lastSyncedAt: _state.lastSyncedAt,
        errorMessage: message,
        errorCode: 'unexpected',
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.reading,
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

  Future<void> _refreshPendingAfterError(ReadingSyncRuntime? runtime) async {
    runtime ??= _runtime;
    if (runtime == null) return;
    try {
      final pending = await runtime.repository.pendingCount(runtime.userId);
      if (_disposed) return;
      _setState(_state.copyWith(pendingCount: pending));
    } catch (_) {
      // Keep previous count if local queue cannot be read.
    }
  }

  void _handleError(Object error) {
    _syncGeneration++;
    if (error is AnnotationApiException) {
      final message = readingSyncErrorMessage(error);
      _setState(ReadingSyncUiState(
        phase: error.kind == AnnotationApiErrorKind.pluginUnavailable
            ? ReadingSyncPhase.pluginUnavailable
            : ReadingSyncPhase.error,
        pendingCount: _state.pendingCount,
        lastSyncedAt: _state.lastSyncedAt,
        errorMessage: message,
        errorCode: error.kind.name,
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.reading,
            code: error.kind.name,
            message: message,
            occurredAt: _clock(),
          ),
        ),
      ));
    } else {
      const message =
          'No se pudo sincronizar el progreso. Los cambios siguen guardados en local.';
      _setState(_state.copyWith(
        phase: ReadingSyncPhase.error,
        errorMessage: message,
        errorCode: 'unexpected',
        recentErrors: appendSyncError(
          _state.recentErrors,
          SyncErrorRecord(
            source: SyncErrorSource.reading,
            code: 'unexpected',
            message: message,
            occurredAt: _clock(),
          ),
        ),
      ));
    }
  }

  void _setState(ReadingSyncUiState state) {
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

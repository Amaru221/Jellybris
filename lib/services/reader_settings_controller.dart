// Controller for reader settings blob synchronization state (E7-T5).
// Mirrors the conventions of the annotation/reading sync controllers: degraded
// mode when the plugin is missing, local-first fallback and manual retry.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:jellybris/models/reader_settings.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reader_settings_sync_service.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ReaderSettingsSyncPhase { idle, syncing, synced, pluginUnavailable, error }

class ReaderSettingsSyncUiState {
  final ReaderSettingsSyncPhase phase;
  final DateTime? lastSyncedAt;
  final String? errorMessage;
  final String? errorCode;

  const ReaderSettingsSyncUiState({
    this.phase = ReaderSettingsSyncPhase.idle,
    this.lastSyncedAt,
    this.errorMessage,
    this.errorCode,
  });

  bool get isSyncing => phase == ReaderSettingsSyncPhase.syncing;

  bool get isPluginUnavailable =>
      phase == ReaderSettingsSyncPhase.pluginUnavailable;

  bool get isDegraded =>
      phase == ReaderSettingsSyncPhase.pluginUnavailable ||
      phase == ReaderSettingsSyncPhase.error;

  ReaderSettingsSyncUiState copyWith({
    ReaderSettingsSyncPhase? phase,
    DateTime? lastSyncedAt,
    String? errorMessage,
    String? errorCode,
    bool clearError = false,
  }) =>
      ReaderSettingsSyncUiState(
        phase: phase ?? this.phase,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
        errorCode: clearError ? null : errorCode ?? this.errorCode,
      );
}

typedef ReaderSettingsApiFactory = Future<ReaderSettingsBlobApi?> Function(
  SharedPreferences prefs,
);

class ReaderSettingsController extends ChangeNotifier {
  ReaderSettingsController({
    ReaderSettingsApiFactory? apiFactory,
    ReaderSettingsSyncService? service,
    DateTime Function()? clock,
    this.localChangeDebounce = const Duration(milliseconds: 400),
  })  : _apiFactory = apiFactory ?? _defaultApiFactory,
        _service = service ?? ReaderSettingsSyncService(clock: clock),
        _clock = clock ?? (() => DateTime.now().toUtc());

  static ReaderSettingsController instance = ReaderSettingsController();

  final ReaderSettingsApiFactory _apiFactory;
  final ReaderSettingsSyncService _service;
  final DateTime Function() _clock;
  final Duration localChangeDebounce;

  ReaderSettingsSyncUiState _state = const ReaderSettingsSyncUiState();
  Timer? _localChangeTimer;
  bool _syncInFlight = false;
  bool _disposed = false;
  int _sessionGeneration = 0;
  int _activeOperations = 0;
  Completer<void>? _operationsIdle;

  ReaderSettingsSyncUiState get uiState => _state;

  bool _isCurrent(int generation) =>
      !_disposed && generation == _sessionGeneration;

  void _beginOperation() => _activeOperations++;

  void _endOperation() {
    _activeOperations--;
    if (_activeOperations <= 0) {
      _activeOperations = 0;
      _operationsIdle?.complete();
      _operationsIdle = null;
    }
  }

  Future<void> _waitForOperations() async {
    if (_activeOperations == 0) return;
    final completer = _operationsIdle ??= Completer<void>();
    await completer.future;
  }

  /// Stops timers and waits for in-flight settings syncs before switching the
  /// active profile/database (E10-T8).
  Future<void> resetForProfileSwitch() async {
    _sessionGeneration++;
    final generation = _sessionGeneration;
    _localChangeTimer?.cancel();
    _localChangeTimer = null;
    _state = const ReaderSettingsSyncUiState();
    if (!_disposed) notifyListeners();
    await _waitForOperations();
    if (generation == _sessionGeneration) {
      _syncInFlight = false;
      _state = const ReaderSettingsSyncUiState();
      if (!_disposed) notifyListeners();
    }
  }

  static Future<ReaderSettingsBlobApi?> _defaultApiFactory(
    SharedPreferences prefs,
  ) async {
    final api = await ReadingSyncApi.fromPreferences(prefs: prefs);
    return ReadingSyncBlobApiAdapter(api);
  }

  /// Hook called after login: pulls/pushes global reader settings.
  Future<void> onLogin() => syncNow();

  Future<ReaderSettingsSyncResult?> syncNow() async {
    if (_disposed || _syncInFlight) return null;
    _syncInFlight = true;
    _beginOperation();
    final generation = _sessionGeneration;
    _setState(_state.copyWith(
      phase: ReaderSettingsSyncPhase.syncing,
      clearError: true,
    ));
    try {
      final prefs = await SharedPreferences.getInstance();
      final api = await _apiFactory(prefs);
      if (!_isCurrent(generation)) return null;
      if (api == null) {
        _setFailure(
          const AnnotationApiException(
            'No active Jellyfin session.',
            kind: AnnotationApiErrorKind.notConfigured,
          ),
          generation,
        );
        return null;
      }
      final result = await _service.syncGlobal(prefs: prefs, api: api);
      if (!_isCurrent(generation)) return result;
      _setState(ReaderSettingsSyncUiState(
        phase: ReaderSettingsSyncPhase.synced,
        lastSyncedAt: _clock().toUtc(),
      ));
      return result;
    } on AnnotationApiException catch (error) {
      if (_isCurrent(generation)) _setFailure(error, generation);
      return null;
    } on FormatException catch (error) {
      if (_isCurrent(generation)) {
        _setState(_state.copyWith(
          phase: ReaderSettingsSyncPhase.error,
          errorCode: 'invalidRemote',
          errorMessage:
              'El servidor devolvió ajustes de lector inválidos. Se conservan los ajustes locales: ${error.message}',
        ));
      }
      return null;
    } catch (_) {
      if (_isCurrent(generation)) {
        _setState(_state.copyWith(
          phase: ReaderSettingsSyncPhase.error,
          errorCode: 'unexpected',
          errorMessage:
              'No se pudieron sincronizar los ajustes del lector. Se conservan los ajustes locales.',
        ));
      }
      return null;
    } finally {
      _endOperation();
      if (generation == _sessionGeneration) {
        _syncInFlight = false;
      }
    }
  }

  /// Syncs per-book settings for [itemId]; never throws so opening a book
  /// works offline and with the plugin missing.
  Future<ReaderSettingsSyncResult?> syncBook(
    SharedPreferences prefs,
    String itemId,
  ) async {
    if (_disposed) return null;
    _beginOperation();
    final generation = _sessionGeneration;
    try {
      final api = await _apiFactory(prefs);
      if (!_isCurrent(generation)) return null;
      if (api == null) return null;
      final result = await _service.syncBook(
        prefs: prefs,
        itemId: itemId,
        api: api,
      );
      if (_isCurrent(generation)) {
        _setState(ReaderSettingsSyncUiState(
          phase: ReaderSettingsSyncPhase.synced,
          lastSyncedAt: _clock().toUtc(),
        ));
      }
      return result;
    } on AnnotationApiException catch (error) {
      // Degraded mode: keep local reader settings untouched.
      if (error.kind == AnnotationApiErrorKind.notConfigured ||
          error.kind == AnnotationApiErrorKind.notAuthenticated) {
        return null;
      }
      if (_isCurrent(generation)) _setFailure(error, generation);
      return null;
    } catch (_) {
      if (_isCurrent(generation)) {
        _setState(_state.copyWith(
          phase: ReaderSettingsSyncPhase.error,
          errorCode: 'unexpected',
          errorMessage:
              'No se pudieron sincronizar los ajustes de este libro. Se usan los ajustes locales.',
        ));
      }
      return null;
    } finally {
      _endOperation();
    }
  }

  /// Resolves the settings a reader should apply for [itemId]: attempts a
  /// per-book blob sync first (best-effort) and falls back to local values.
  Future<ReaderSettings> resolveSettingsForBook(
    SharedPreferences prefs,
    String itemId, {
    bool sync = true,
  }) async {
    if (sync) {
      await syncBook(prefs, itemId);
    }
    return _service.effectiveSettings(prefs, itemId);
  }

  ReaderSettings effectiveSettingsLocal(
    SharedPreferences prefs,
    String itemId,
  ) =>
      _service.effectiveSettings(prefs, itemId);

  /// Marks local reader prefs as changed and schedules a debounced sync.
  Future<void> markLocalSettingsChanged([SharedPreferences? prefs]) async {
    if (_disposed) return;
    _beginOperation();
    final generation = _sessionGeneration;
    try {
      final instance = prefs ?? await SharedPreferences.getInstance();
      if (!_isCurrent(generation)) return;
      await _service.markGlobalDirty(instance);
      if (!_isCurrent(generation)) return;
      _localChangeTimer?.cancel();
      if (localChangeDebounce == Duration.zero) {
        unawaited(syncNow());
      } else {
        _localChangeTimer = Timer(localChangeDebounce, () {
          unawaited(syncNow());
        });
      }
    } finally {
      _endOperation();
    }
  }

  /// Saves a per-book settings snapshot locally and schedules its sync.
  Future<void> saveBookSettings(
    SharedPreferences prefs,
    String itemId,
    ReaderSettings settings,
  ) async {
    _beginOperation();
    final generation = _sessionGeneration;
    try {
      await _service.saveBookSettings(prefs, itemId, settings);
    } finally {
      _endOperation();
    }
    if (!_isCurrent(generation)) return;
    _localChangeTimer?.cancel();
    if (localChangeDebounce == Duration.zero) {
      unawaited(syncBook(prefs, itemId));
    } else {
      _localChangeTimer = Timer(localChangeDebounce, () {
        unawaited(syncBook(prefs, itemId));
      });
    }
  }

  void _setFailure(AnnotationApiException error, int generation) {
    if (!_isCurrent(generation)) return;
    final plugin = error.kind == AnnotationApiErrorKind.pluginUnavailable ||
        error.kind == AnnotationApiErrorKind.invalidResponse;
    final String message;
    switch (error.kind) {
      case AnnotationApiErrorKind.pluginUnavailable:
        message =
            'Sincronización de ajustes no disponible: instala o actualiza el plugin Jellybris 0.2.0.0 o superior en Jellyfin. Los ajustes se siguen guardando en local.';
        break;
      case AnnotationApiErrorKind.invalidResponse:
        message =
            'El plugin Jellybris no está actualizado o devolvió una respuesta inesperada. Los ajustes se siguen guardando en local.';
        break;
      case AnnotationApiErrorKind.notConfigured:
      case AnnotationApiErrorKind.notAuthenticated:
        message =
            'Inicia sesión en Jellyfin para sincronizar los ajustes del lector. Se mantienen los ajustes locales.';
        break;
      case AnnotationApiErrorKind.forbidden:
        message =
            'No tienes acceso a este libro en Jellyfin para sincronizar sus ajustes. Se usan los ajustes locales.';
        break;
      case AnnotationApiErrorKind.networkError:
        message =
            'Sin conexión con Jellyfin. Los ajustes del lector se guardan en local y se sincronizarán al reconectar.';
        break;
      case AnnotationApiErrorKind.serverError:
        message =
            'El servidor Jellyfin devolvió un error al sincronizar los ajustes. Se mantienen los ajustes locales.';
        break;
      case AnnotationApiErrorKind.validationError:
      case AnnotationApiErrorKind.notFound:
        message =
            'El servidor rechazó los ajustes del lector. Se mantienen los ajustes locales.';
        break;
    }
    _setState(ReaderSettingsSyncUiState(
      phase: plugin
          ? ReaderSettingsSyncPhase.pluginUnavailable
          : ReaderSettingsSyncPhase.error,
      lastSyncedAt: _state.lastSyncedAt,
      errorMessage: message,
      errorCode: error.kind.name,
    ));
  }

  void _setState(ReaderSettingsSyncUiState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _localChangeTimer?.cancel();
    super.dispose();
  }
}

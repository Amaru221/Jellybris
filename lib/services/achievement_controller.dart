// App-level controller for the achievements system (Etapa 10): owns the
// service callbacks, exposes progress to the UI, queues Reddit-style
// celebrations (deferred while reading) and drives blob synchronization.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/achievement_sync_service.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/reader_settings_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AchievementSyncPhase { idle, syncing, synced, pluginUnavailable, error }

class AchievementSyncUiState {
  final AchievementSyncPhase phase;
  final String? errorMessage;
  final DateTime? lastSyncedAt;
  final bool pending;

  const AchievementSyncUiState({
    this.phase = AchievementSyncPhase.idle,
    this.errorMessage,
    this.lastSyncedAt,
    this.pending = false,
  });

  bool get isSyncing => phase == AchievementSyncPhase.syncing;
  bool get isDegraded =>
      phase == AchievementSyncPhase.pluginUnavailable ||
      phase == AchievementSyncPhase.error;
}

class AchievementController extends ChangeNotifier {
  AchievementController({
    AchievementService? service,
    AchievementSyncService? syncService,
    this.autoSync = true,
    this.syncDebounce = const Duration(milliseconds: 400),
  })  : _service = service,
        _syncService = syncService ?? AchievementSyncService();

  static AchievementController instance = AchievementController();

  AchievementService? _service;
  final AchievementSyncService _syncService;
  final bool autoSync;
  final Duration syncDebounce;

  Isar? _isar;
  SharedPreferences? _prefs;
  List<AchievementProgress> _progress = const [];
  final List<AchievementUnlockEvent> _celebrations = [];
  final List<AchievementUnlockEvent> _deferred = [];
  AchievementSyncUiState _syncState = const AchievementSyncUiState();
  Timer? _syncTimer;
  bool _initialized = false;
  bool _disposed = false;

  AchievementService get service =>
      _service ??= AchievementService.instance;

  List<AchievementProgress> get progress => _progress;
  List<AchievementUnlockEvent> get celebrations =>
      List.unmodifiable(_celebrations);
  AchievementSyncUiState get syncState => _syncState;
  bool get isInitialized => _initialized;

  int get unlockedCount =>
      _progress.where((progress) => progress.unlocked).length;

  int get totalCount => _progress.length;

  List<AchievementProgress> get showcase {
    final pinned = _progress
        .where((p) => p.pinned && p.unlocked)
        .toList()
      ..sort((a, b) => a.pinnedOrder.compareTo(b.pinnedOrder));
    final result = <AchievementProgress>[];
    for (final p in pinned) {
      if (result.length >= maxPinnedAchievements) break;
      result.add(p);
    }
    if (result.length < maxPinnedAchievements) {
      final latest = _progress
          .where((p) => p.unlocked && !result.any((r) => r.definition.id == p.definition.id))
          .toList()
        ..sort((a, b) {
          final aAt = a.unlockedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bAt = b.unlockedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bAt.compareTo(aAt);
        });
      for (final p in latest) {
        if (result.length >= maxPinnedAchievements) break;
        result.add(p);
      }
    }
    return result;
  }

  Future<void> initialize({
    Isar? isar,
    SharedPreferences? prefs,
    AchievementService? service,
    bool evaluateNow = true,
    bool syncAfter = true,
  }) async {
    final svc = service ?? this.service;
    _service = svc;
    _isar = isar ?? svc.isar;
    _prefs = prefs ?? svc.prefs;
    final targetIsar = isar ?? _isar;
    final targetPrefs = prefs ?? _prefs;
    if (targetIsar != null) {
      svc.attach(targetIsar, targetPrefs ?? await SharedPreferences.getInstance());
    }
    svc.onUnlocks = _handleUnlocks;
    svc.onLocalChanged = markLocalChanged;
    svc.onReadingSessionClosed = _onReadingSessionClosed;
    _celebrations.clear();
    _deferred.clear();
    _initialized = true;
    if (evaluateNow && svc.isAttached) {
      await svc.evaluate(silent: true);
    }
    await _reloadProgress();
    _notify();
    if (syncAfter && autoSync) {
      unawaited(syncNow());
    }
  }

  Future<void> _reloadProgress() async {
    if (!service.isAttached) {
      _progress = const [];
      return;
    }
    try {
      _progress = await service.progressList();
    } catch (_) {
      // The profile database may be closing during a profile switch or after
      // tests dispose it; keep the last known progress view safely.
    }
  }

  Future<void> refresh() async {
    if (!service.isAttached) return;
    await service.evaluate();
    await _reloadProgress();
    _notify();
  }

  void _handleUnlocks(List<AchievementUnlockEvent> events) {
    if (events.isEmpty) return;
    if (service.isReadingActive) {
      _deferred.addAll(events);
    } else {
      _celebrations.addAll(events);
    }
    unawaited(_reloadProgress().then((_) => _notify()));
  }

  void _onReadingSessionClosed() {
    if (_deferred.isNotEmpty) {
      _celebrations.addAll(_deferred);
      _deferred.clear();
    }
    unawaited(_reloadProgress().then((_) => _notify()));
  }

  /// Moves deferred celebrations to the visible queue (used by tests and as a
  /// safety net when a reader closes without going through the service).
  void releaseDeferredCelebrations() {
    if (_deferred.isEmpty) return;
    _celebrations.addAll(_deferred);
    _deferred.clear();
    _notify();
  }

  Future<void> dismissCelebration() async {
    if (_celebrations.isEmpty) return;
    final event = _celebrations.removeAt(0);
    _notify();
    unawaited(service.markEventNotified(event).catchError((_) {}));
    unawaited(_reloadProgress().then((_) => _notify()).catchError((_) {}));
  }

  Future<void> togglePinned(String id) async {
    if (!service.isAttached) return;
    await service.togglePinned(id);
    await _reloadProgress();
    markLocalChanged();
    _notify();
  }

  void markLocalChanged() {
    final prefs = _prefs ?? service.prefs;
    if (prefs == null) return;
    unawaited(prefs.setBool(achievementSyncDirtyKey, true));
    unawaited(prefs.setBool(ratingsSyncDirtyKey, true));
    _syncState = AchievementSyncUiState(
      phase: _syncState.phase,
      errorMessage: _syncState.errorMessage,
      lastSyncedAt: _syncState.lastSyncedAt,
      pending: true,
    );
    _notify();
    if (autoSync && _initialized) {
      _syncTimer?.cancel();
      _syncTimer = Timer(syncDebounce, () => unawaited(syncNow()));
    }
  }

  Future<void> syncNow({ReaderSettingsBlobApi? api}) async {
    if (_disposed) return;
    final svc = service;
    final prefs = _prefs ?? svc.prefs;
    if (!svc.isAttached || prefs == null) return;
    if (_syncState.isSyncing) return;
    _syncState = AchievementSyncUiState(
      phase: AchievementSyncPhase.syncing,
      lastSyncedAt: _syncState.lastSyncedAt,
      pending: true,
    );
    _notify();
    try {
      ReaderSettingsBlobApi blobApi;
      if (api != null) {
        blobApi = api;
      } else {
        final readingApi =
            await ReadingSyncApi.fromPreferences(prefs: prefs);
        blobApi = ReadingSyncBlobApiAdapter(readingApi);
      }
      final result = await _syncService.syncAll(
        prefs: prefs,
        api: blobApi,
        service: svc,
      );
      await _reloadProgress();
      _syncState = AchievementSyncUiState(
        phase: AchievementSyncPhase.synced,
        lastSyncedAt: result.updatedAt,
        pending: false,
      );
      _notify();
    } on AnnotationApiException catch (error) {
      await _reloadProgress();
      _syncState = AchievementSyncUiState(
        phase: error.isPluginUnavailable
            ? AchievementSyncPhase.pluginUnavailable
            : AchievementSyncPhase.error,
        errorMessage: error.message,
        lastSyncedAt: _syncState.lastSyncedAt,
        pending: true,
      );
      _notify();
    } catch (error) {
      _syncState = AchievementSyncUiState(
        phase: AchievementSyncPhase.error,
        errorMessage: '$error',
        lastSyncedAt: _syncState.lastSyncedAt,
        pending: true,
      );
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _syncTimer?.cancel();
    super.dispose();
  }
}

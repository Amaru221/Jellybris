// Tracks reading sessions started by readers: start on open, periodic
// heartbeat and end on dispose (E6-T6). Failures are silent so reading always
// works offline and without the plugin.

import 'dart:async';

import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef ReadingSyncApiFactory = Future<ReadingSyncApi?> Function();

class ReadingSessionTracker {
  ReadingSessionTracker({
    ReadingSyncApiFactory? apiFactory,
    this.heartbeatInterval = const Duration(minutes: 1),
  }) : _apiFactory = apiFactory ?? _defaultApiFactory;

  static ReadingSessionTracker instance = ReadingSessionTracker();

  final ReadingSyncApiFactory _apiFactory;
  final Duration heartbeatInterval;

  ReadingSyncApi? _api;
  String? _sessionId;
  Timer? _timer;

  String? get sessionId => _sessionId;

  static Future<ReadingSyncApi?> _defaultApiFactory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('UserId')?.trim() ?? '';
      final token = SessionStore.tokenFromPreferences(prefs);
      if (userId.isEmpty || token.isEmpty) return null;
      return await ReadingSyncApi.fromPreferences(prefs: prefs);
    } on AnnotationApiException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> startSession({required String itemId}) async {
    if (_sessionId != null) return;
    try {
      await AchievementService.instance.onReadingSessionStarted(
        itemId: itemId,
      );
    } catch (_) {
      // Achievements are best-effort and never block reading.
    }
    try {
      final api = await _apiFactory();
      if (api == null) return;
      String deviceId = '';
      try {
        final prefs = await SharedPreferences.getInstance();
        deviceId = prefs.getString('deviceId') ?? '';
      } catch (_) {
        deviceId = '';
      }
      final session = await api.startSession(
        itemId: itemId,
        deviceId: deviceId.isEmpty ? null : deviceId,
      );
      if (!session.isActive) return;
      _api = api;
      _sessionId = session.sessionId;
      _timer?.cancel();
      _timer = Timer.periodic(heartbeatInterval, (_) {
        unawaited(heartbeat());
      });
    } catch (_) {
      // Degraded mode: reading continues without session tracking.
    }
  }

  Future<void> heartbeat() async {
    try {
      await AchievementService.instance.onReadingSessionHeartbeat();
    } catch (_) {}
    final api = _api;
    final sessionId = _sessionId;
    if (api == null || sessionId == null) return;
    try {
      final result = await api.heartbeatSession(sessionId);
      if (result.closed) {
        _stopLocal();
      }
    } catch (_) {
      // Retry on the next tick; end() will still run when the reader closes.
    }
  }

  Future<void> endSession() async {
    final api = _api;
    final sessionId = _sessionId;
    _stopLocal();
    try {
      await AchievementService.instance.onReadingSessionEnded();
    } catch (_) {
      // Achievements are best-effort and never block closing a reader.
    }
    if (api == null || sessionId == null) return;
    try {
      await api.endSession(sessionId);
    } catch (_) {
      // Best effort; the server scheduled task closes stale sessions.
    }
  }

  void _stopLocal() {
    _timer?.cancel();
    _timer = null;
    _sessionId = null;
    _api = null;
  }
}

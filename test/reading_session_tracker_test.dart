import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_api.dart';

const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _sessionId = '99999999-9999-9999-9999-999999999999';

ReadingSessionDto _session({String status = 'active'}) => ReadingSessionDto(
      sessionId: _sessionId,
      userId: 'user-1',
      itemId: _item,
      startedAt: DateTime.utc(2026, 12, 16, 10),
      lastActivityAt: DateTime.utc(2026, 12, 16, 10),
      endedAt: status == 'active' ? null : DateTime.utc(2026, 12, 16, 10, 1),
      durationSeconds: status == 'active' ? 0 : 60,
      status: status,
    );

class _FakeReadingSyncApi extends ReadingSyncApi {
  _FakeReadingSyncApi()
      : super(
          session: const AnnotationApiSession(
            serverUrl: 'http://fake-jellyfin',
            accessToken: 'token',
          ),
        );

  final List<String> calls = [];
  String? startedItemId;
  String? startedDeviceId;
  bool closedOnHeartbeat = false;
  bool failStart = false;

  @override
  Future<ReadingSessionDto> startSession({
    required String itemId,
    String? deviceId,
    dynamic cancelToken,
  }) async {
    calls.add('start:$itemId');
    startedItemId = itemId;
    startedDeviceId = deviceId;
    if (failStart) {
      throw const AnnotationApiException(
        'plugin missing',
        kind: AnnotationApiErrorKind.pluginUnavailable,
        statusCode: 404,
      );
    }
    return _session();
  }

  @override
  Future<ReadingSessionHeartbeatResult> heartbeatSession(
    String sessionId, {
    dynamic cancelToken,
  }) async {
    calls.add('heartbeat:$sessionId');
    return ReadingSessionHeartbeatResult(
      session: _session(status: closedOnHeartbeat ? 'timed_out' : 'active'),
      closed: closedOnHeartbeat,
    );
  }

  @override
  Future<ReadingSessionDto> endSession(
    String sessionId, {
    dynamic cancelToken,
  }) async {
    calls.add('end:$sessionId');
    return _session(status: 'ended');
  }
}

void main() {
  test('starts session, sends heartbeat and ends session', () async {
    final api = _FakeReadingSyncApi();
    final tracker = ReadingSessionTracker(
      apiFactory: () async => api,
      heartbeatInterval: const Duration(hours: 1),
    );

    await tracker.startSession(itemId: _item);
    expect(tracker.sessionId, _sessionId);
    expect(api.startedItemId, _item);
    expect(api.calls, ['start:$_item']);

    // Already active: a second start does not create another session.
    await tracker.startSession(itemId: _item);
    expect(api.calls, ['start:$_item']);

    await tracker.heartbeat();
    expect(api.calls, ['start:$_item', 'heartbeat:$_sessionId']);
    expect(tracker.sessionId, _sessionId);

    await tracker.endSession();
    expect(api.calls,
        ['start:$_item', 'heartbeat:$_sessionId', 'end:$_sessionId']);
    expect(tracker.sessionId, isNull);

    await tracker.heartbeat();
    await tracker.endSession();
    expect(api.calls.length, 3);
  });

  test('heartbeat 409 stops the tracker without errors', () async {
    final api = _FakeReadingSyncApi();
    final tracker = ReadingSessionTracker(
      apiFactory: () async => api,
      heartbeatInterval: const Duration(hours: 1),
    );
    await tracker.startSession(itemId: _item);
    api.closedOnHeartbeat = true;

    await tracker.heartbeat();

    expect(tracker.sessionId, isNull);
    expect(api.calls, ['start:$_item', 'heartbeat:$_sessionId']);

    await tracker.heartbeat();
    expect(api.calls.length, 2);
  });

  test('offline or unavailable plugin degrades silently', () async {
    final noSession = ReadingSessionTracker(
      apiFactory: () async => null,
      heartbeatInterval: const Duration(hours: 1),
    );
    await noSession.startSession(itemId: _item);
    expect(noSession.sessionId, isNull);

    final failingApi = _FakeReadingSyncApi()..failStart = true;
    final unavailable = ReadingSessionTracker(
      apiFactory: () async => failingApi,
      heartbeatInterval: const Duration(hours: 1),
    );
    await unavailable.startSession(itemId: _item);
    expect(unavailable.sessionId, isNull);
    await unavailable.endSession();
    expect(failingApi.calls, ['start:$_item']);

    final throwingFactory = ReadingSessionTracker(
      apiFactory: () async => throw Exception('offline'),
      heartbeatInterval: const Duration(hours: 1),
    );
    await throwingFactory.startSession(itemId: _item);
    expect(throwingFactory.sessionId, isNull);
  });

  test('external close reason during end is ignored', () async {
    final api = _FakeReadingSyncApi();
    final tracker = ReadingSessionTracker(
      apiFactory: () async => api,
      heartbeatInterval: const Duration(hours: 1),
    );
    await tracker.startSession(itemId: _item);
    await tracker.endSession();
    expect(tracker.sessionId, isNull);
  });
}

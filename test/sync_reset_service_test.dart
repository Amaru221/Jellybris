import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/sync_reset_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSyncStateApi extends ReadingSyncApi {
  _FakeSyncStateApi(this.state)
      : super(
          session: const AnnotationApiSession(
            serverUrl: 'http://fake-jellyfin/',
            accessToken: 'token',
          ),
        );

  final SyncStateDto state;

  @override
  Future<SyncStateDto> getSyncState({cancelToken}) async => state;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SyncResetService.instance.clearPendingForTests();
  });

  test('detects a newer server epoch and wipes local sync data on confirm',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('achievementRatings:v1', '{"book":{}}');
    await prefs.setString('annotationSyncSince:http://fake-jellyfin|u1|*', 'x');
    await prefs.setString('readerBookSettings:book-1', '{}');
    await prefs.setString('readerSettingsUpdatedAt', '2026-12-22T00:00:00Z');
    final api = _FakeSyncStateApi(SyncStateDto(
      dataEpoch: 2,
      wipedAt: DateTime.utc(2026, 12, 22),
    ));

    final pending = await SyncResetService.instance.checkEpoch(
      api: api,
      prefs: prefs,
      userId: 'u1',
    );
    expect(pending, isTrue);
    expect(SyncResetService.instance.pending?.serverEpoch, 2);

    await SyncResetService.instance.wipeLocalData(prefs: prefs);
    expect(SyncResetService.instance.pending, isNull);
    expect(prefs.getString('achievementRatings:v1'), isNull);
    expect(prefs.getString('annotationSyncSince:http://fake-jellyfin|u1|*'),
        isNull);
    expect(prefs.getString('readerBookSettings:book-1'), isNull);
    expect(prefs.getString('readerSettingsUpdatedAt'), isNull);
    expect(
      prefs.getInt(SyncResetService.instance
          .epochKey('http://fake-jellyfin', 'u1')),
      2,
    );
  });

  test('keeping local data only advances the local epoch', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('achievementRatings:v1', '{"book":{}}');
    final api = _FakeSyncStateApi(const SyncStateDto(dataEpoch: 1));

    expect(
      await SyncResetService.instance.checkEpoch(
        api: api,
        prefs: prefs,
        userId: 'u1',
      ),
      isTrue,
    );
    await SyncResetService.instance.keepLocalData(prefs: prefs);
    expect(SyncResetService.instance.pending, isNull);
    expect(prefs.getString('achievementRatings:v1'), isNotNull);
    expect(
      prefs.getInt(SyncResetService.instance
          .epochKey('http://fake-jellyfin', 'u1')),
      1,
    );

    expect(
      await SyncResetService.instance.checkEpoch(
        api: api,
        prefs: prefs,
        userId: 'u1',
      ),
      isFalse,
    );
  });
}

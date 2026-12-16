import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/reader_settings.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reader_settings_sync_service.dart';
import 'package:jellybris/utils/epub_font_options.dart';
import 'package:jellybris/utils/epub_page_layout.dart';
import 'package:jellybris/utils/epub_reader_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _itemId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

class _FakeBlobApi implements ReaderSettingsBlobApi {
  final Map<String, ClientDataBlobDto> blobs = <String, ClientDataBlobDto>{};
  final List<ClientDataBlobDto> puts = <ClientDataBlobDto>[];
  AnnotationApiException? failure;
  ClientDataBlobDto? forcedPutConflict;
  DateTime now = DateTime.utc(2026, 12, 16, 12);

  @override
  Future<ClientDataBlobDto?> getBlob(
    String itemId, {
    dynamic cancelToken,
  }) async {
    if (failure != null) throw failure!;
    return blobs[itemId];
  }

  @override
  Future<ClientDataBlobWriteResult> putBlob(
    ClientDataBlobDto blob, {
    dynamic cancelToken,
  }) async {
    if (failure != null) throw failure!;
    puts.add(blob);
    if (forcedPutConflict != null) {
      final conflicting = forcedPutConflict!;
      forcedPutConflict = null;
      blobs[blob.itemId] = conflicting;
      return ClientDataBlobWriteResult(blob: conflicting, conflict: true);
    }
    final existing = blobs[blob.itemId];
    if (existing != null && existing.updatedAt.isAfter(blob.updatedAt)) {
      return ClientDataBlobWriteResult(blob: existing, conflict: true);
    }
    final saved = blob.copyWith(
      serverUpdatedAt: now,
      revision: (existing?.revision ?? 0) + 1,
    );
    blobs[blob.itemId] = saved;
    return ClientDataBlobWriteResult(blob: saved, conflict: false);
  }
}

Map<String, dynamic> _payload(
  ReaderSettings settings, {
  required DateTime updatedAt,
  String scope = 'global',
  String? bookId,
}) =>
    settings.toBlobPayload(
      updatedAt: updatedAt,
      scope: scope,
      bookId: bookId,
    );

ClientDataBlobDto _remoteBlob({
  required String itemId,
  required ReaderSettings settings,
  required DateTime updatedAt,
  String scope = 'global',
  String? bookId,
  int revision = 3,
}) =>
    ClientDataBlobDto(
      userId: '11111111-1111-1111-1111-111111111111',
      itemId: itemId,
      data: _payload(
        settings,
        updatedAt: updatedAt,
        scope: scope,
        bookId: bookId,
      ),
      deviceId: 'other-device',
      updatedAt: updatedAt,
      serverUpdatedAt: updatedAt,
      revision: revision,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime.utc(2026, 12, 16, 12);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('ReaderSettings model', () {
    test('normalizes and clamps persisted values', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        readingDirectionPreference: 'rtl',
        epubFontPreference: 'desconocida',
        epubFontScalePreference: 999,
        epubPageLayoutPreference: 'double',
        epubReaderBackgroundPreference: 0xFFF4ECD8,
        epubReaderForegroundPreference: 0xFF3B2F2F,
        audioPlaybackSpeedPreference: 9.0,
      });
      final prefs = await SharedPreferences.getInstance();
      final settings = ReaderSettings.fromPreferences(prefs);

      expect(settings.readingDirection, 'RTL');
      expect(settings.epubFontFamily, epubDefaultFontId);
      expect(settings.epubFontScale, epubMaxFontScale);
      expect(settings.epubPageLayout, epubPageLayoutDoubleValue);
      expect(settings.background, 0xFFF4ECD8);
      expect(settings.foreground, 0xFF3B2F2F);
      expect(settings.audioPlaybackSpeed, 3.0);
      expect(ReaderSettings.fromJson(settings.toJson()), settings);
    });
  });

  group('ReaderSettingsSyncService global settings', () {
    test('migrates legacy SharedPreferences and pushes to the blob', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        readingDirectionPreference: 'RTL',
        epubFontPreference: 'georgia',
        epubFontScalePreference: 130,
        epubPageLayoutPreference: 'double',
        epubReaderBackgroundPreference: 0xFFF4ECD8,
        epubReaderForegroundPreference: 0xFF3B2F2F,
        audioPlaybackSpeedPreference: 1.5,
        'UserId': '11111111-1111-1111-1111-111111111111',
        'deviceId': 'device-a',
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncGlobal(prefs: prefs, api: api);

      expect(result.outcome, ReaderSettingsSyncOutcome.pushed);
      expect(result.settings.readingDirection, 'RTL');
      expect(result.settings.epubFontFamily, 'georgia');
      expect(result.settings.epubFontScale, 130);
      expect(result.settings.epubPageLayout, epubPageLayoutDoubleValue);
      expect(result.settings.audioPlaybackSpeed, 1.5);
      expect(prefs.getBool(readerSettingsDirtyPreference), isFalse);
      expect(
        prefs.getString(readerSettingsUpdatedAtPreference),
        fixedNow.toIso8601String(),
      );
      final saved = api.blobs[readerSettingsGlobalItemId]!;
      expect(saved.deviceId, 'device-a');
      expect(saved.updatedAt, fixedNow);
      final data = saved.data as Map<String, dynamic>;
      expect(data['schemaVersion'], readerSettingsSchemaVersion);
      expect(data['scope'], 'global');
      expect(data['kind'], 'reader-settings');
      expect((data['settings'] as Map)['epubFontScale'], 130);
      expect(api.puts, hasLength(1));
    });

    test('pulls remote newer settings and applies them to SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        readerSettingsUpdatedAtPreference:
            DateTime.utc(2026, 12, 16, 10).toIso8601String(),
        readerSettingsDirtyPreference: false,
        epubFontPreference: 'courier',
        epubFontScalePreference: 90,
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      const remoteSettings = ReaderSettings(
        readingDirection: 'VERTICAL',
        epubFontFamily: 'verdana',
        epubFontScale: 150,
        epubPageLayout: epubPageLayoutDoubleValue,
        background: 0xFF1C1F24,
        foreground: 0xFFD8DEE9,
        audioPlaybackSpeed: 1.75,
      );
      api.blobs[readerSettingsGlobalItemId] = _remoteBlob(
        itemId: readerSettingsGlobalItemId,
        settings: remoteSettings,
        updatedAt: DateTime.utc(2026, 12, 16, 11),
      );
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncGlobal(prefs: prefs, api: api);

      expect(result.outcome, ReaderSettingsSyncOutcome.pulled);
      expect(result.settings, remoteSettings);
      expect(ReaderSettings.fromPreferences(prefs), remoteSettings);
      expect(prefs.getBool(readerSettingsDirtyPreference), isFalse);
      expect(
        prefs.getString(readerSettingsUpdatedAtPreference),
        DateTime.utc(2026, 12, 16, 11).toIso8601String(),
      );
      expect(prefs.getString(readingDirectionPreference), 'VERTICAL');
      expect(prefs.getInt(epubFontScalePreference), 150);
      expect(prefs.getDouble(audioPlaybackSpeedPreference), 1.75);
      expect(api.puts, isEmpty);
    });

    test('conflict resolution by updatedAt: newer remote wins over dirty local',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        readerSettingsUpdatedAtPreference:
            DateTime.utc(2026, 12, 16, 10).toIso8601String(),
        readerSettingsDirtyPreference: true,
        epubFontPreference: 'courier',
        epubFontScalePreference: 90,
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      const remoteSettings =
          ReaderSettings(epubFontFamily: 'arial', epubFontScale: 140);
      api.blobs[readerSettingsGlobalItemId] = _remoteBlob(
        itemId: readerSettingsGlobalItemId,
        settings: remoteSettings,
        updatedAt: DateTime.utc(2026, 12, 16, 11),
      );
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncGlobal(prefs: prefs, api: api);

      expect(result.outcome, ReaderSettingsSyncOutcome.pulled);
      expect(result.settings, remoteSettings);
      expect(ReaderSettings.fromPreferences(prefs).epubFontScale, 140);
      expect(api.puts, isEmpty);
    });

    test('conflict resolution by updatedAt: newer local pushes to server',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        readerSettingsUpdatedAtPreference:
            DateTime.utc(2026, 12, 16, 11).toIso8601String(),
        readerSettingsDirtyPreference: true,
        epubFontPreference: 'courier',
        epubFontScalePreference: 160,
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      api.blobs[readerSettingsGlobalItemId] = _remoteBlob(
        itemId: readerSettingsGlobalItemId,
        settings: const ReaderSettings(epubFontFamily: 'arial'),
        updatedAt: DateTime.utc(2026, 12, 16, 10),
      );
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncGlobal(prefs: prefs, api: api);

      expect(result.outcome, ReaderSettingsSyncOutcome.pushed);
      expect(result.settings.epubFontFamily, 'courier');
      expect(result.settings.epubFontScale, 160);
      final saved = api.blobs[readerSettingsGlobalItemId]!;
      expect((saved.data as Map)['settings']['epubFontScale'], 160);
      expect(prefs.getBool(readerSettingsDirtyPreference), isFalse);
    });

    test('409 conflict returned by server applies newer server snapshot',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        readerSettingsUpdatedAtPreference:
            DateTime.utc(2026, 12, 16, 11).toIso8601String(),
        readerSettingsDirtyPreference: true,
        epubFontPreference: 'courier',
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      const serverSettings = ReaderSettings(
        epubFontFamily: 'verdana',
        epubFontScale: 120,
      );
      api.forcedPutConflict = _remoteBlob(
        itemId: readerSettingsGlobalItemId,
        settings: serverSettings,
        updatedAt: DateTime.utc(2026, 12, 16, 11, 30),
      );
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncGlobal(prefs: prefs, api: api);

      expect(result.outcome, ReaderSettingsSyncOutcome.pulled);
      expect(result.settings, serverSettings);
      expect(ReaderSettings.fromPreferences(prefs), serverSettings);
      expect(prefs.getBool(readerSettingsDirtyPreference), isFalse);
    });

    test('corrupt remote payload keeps local settings untouched', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        readerSettingsUpdatedAtPreference:
            DateTime.utc(2026, 12, 16, 11).toIso8601String(),
        readerSettingsDirtyPreference: false,
        epubFontScalePreference: 125,
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      api.blobs[readerSettingsGlobalItemId] = ClientDataBlobDto(
        itemId: readerSettingsGlobalItemId,
        data: <String, dynamic>{'kind': 'something-else'},
        updatedAt: DateTime.utc(2026, 12, 16, 13),
        serverUpdatedAt: DateTime.utc(2026, 12, 16, 13),
        revision: 4,
      );
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncGlobal(prefs: prefs, api: api);

      expect(result.outcome, ReaderSettingsSyncOutcome.unchanged);
      expect(ReaderSettings.fromPreferences(prefs).epubFontScale, 125);
      expect(api.puts, isEmpty);
    });
  });

  group('ReaderSettingsSyncService per-book settings', () {
    test('pull applies remote book snapshot when opening on another device',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        epubFontPreference: 'courier',
        epubFontScalePreference: 100,
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      const bookSettings = ReaderSettings(
        readingDirection: 'RTL',
        epubFontFamily: 'georgia',
        epubFontScale: 150,
        epubPageLayout: epubPageLayoutDoubleValue,
        audioPlaybackSpeed: 1.25,
      );
      api.blobs[_itemId] = _remoteBlob(
        itemId: _itemId,
        settings: bookSettings,
        updatedAt: DateTime.utc(2026, 12, 16, 13),
        scope: 'book',
        bookId: _itemId,
      );
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncBook(
        prefs: prefs,
        itemId: _itemId,
        api: api,
      );

      expect(result.outcome, ReaderSettingsSyncOutcome.pulled);
      expect(result.settings, bookSettings);
      expect(service.effectiveSettings(prefs, _itemId), bookSettings);
      // Global prefs are not overwritten by a per-book snapshot.
      expect(service.effectiveSettings(prefs, 'other-book').epubFontScale, 100);
      final stored = service.loadBookSettings(prefs, _itemId)!;
      expect(stored.dirty, isFalse);
      expect(stored.settings, bookSettings);
      expect(api.puts, isEmpty);
    });

    test('local newer book snapshot pushes and wins over stale server',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      final service = ReaderSettingsSyncService(clock: () => fixedNow);
      const localSettings = ReaderSettings(
        epubFontFamily: 'arial',
        epubFontScale: 110,
      );
      await service.saveBookSettings(prefs, _itemId, localSettings);
      api.blobs[_itemId] = _remoteBlob(
        itemId: _itemId,
        settings: const ReaderSettings(epubFontScale: 80),
        updatedAt: DateTime.utc(2026, 12, 16, 10),
        scope: 'book',
        bookId: _itemId,
      );

      final result = await service.syncBook(
        prefs: prefs,
        itemId: _itemId,
        api: api,
      );

      expect(result.outcome, ReaderSettingsSyncOutcome.pushed);
      expect(result.settings, localSettings);
      final saved = api.blobs[_itemId]!;
      expect((saved.data as Map)['scope'], 'book');
      expect((saved.data as Map)['bookId'], _itemId);
      expect((saved.data as Map)['settings']['epubFontScale'], 110);
      expect(service.loadBookSettings(prefs, _itemId)!.dirty, isFalse);
    });

    test('remote newer book snapshot wins over dirty local record', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        ReaderBookSettingsRecord.storageKey(_itemId): ReaderBookSettingsRecord(
          itemId: _itemId,
          settings: const ReaderSettings(epubFontScale: 90),
          updatedAt: DateTime.utc(2026, 12, 16, 10),
          dirty: true,
        ).encode(),
      });
      final prefs = await SharedPreferences.getInstance();
      final api = _FakeBlobApi();
      const remoteSettings = ReaderSettings(epubFontScale: 145);
      api.blobs[_itemId] = _remoteBlob(
        itemId: _itemId,
        settings: remoteSettings,
        updatedAt: DateTime.utc(2026, 12, 16, 11),
        scope: 'book',
        bookId: _itemId,
      );
      final service = ReaderSettingsSyncService(clock: () => fixedNow);

      final result = await service.syncBook(
        prefs: prefs,
        itemId: _itemId,
        api: api,
      );

      expect(result.outcome, ReaderSettingsSyncOutcome.pulled);
      expect(result.settings, remoteSettings);
      expect(
          service.loadBookSettings(prefs, _itemId)!.settings, remoteSettings);
      expect(api.puts, isEmpty);
    });
  });

  group('ReaderSettingsController degraded mode and book resolution', () {
    late _FakeBlobApi api;
    late ReaderSettingsController controller;

    setUp(() {
      api = _FakeBlobApi();
      controller = ReaderSettingsController(
        apiFactory: (_) async => api,
        clock: () => fixedNow,
        localChangeDebounce: Duration.zero,
      );
    });

    tearDown(() {
      controller.dispose();
    });

    test('keeps local settings in degraded plugin mode and recovers on retry',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        epubFontPreference: 'courier',
        epubFontScalePreference: 130,
      });
      final prefs = await SharedPreferences.getInstance();
      api.failure = const AnnotationApiException(
        'plugin missing',
        kind: AnnotationApiErrorKind.pluginUnavailable,
        statusCode: 404,
      );

      final failed = await controller.syncNow();

      expect(failed, isNull);
      expect(
          controller.uiState.phase, ReaderSettingsSyncPhase.pluginUnavailable);
      expect(controller.uiState.errorCode, 'pluginUnavailable');
      expect(controller.uiState.errorMessage, contains('plugin Jellybris'));
      expect(ReaderSettings.fromPreferences(prefs).epubFontFamily, 'courier');
      expect(prefs.getBool(readerSettingsDirtyPreference), isTrue);
      expect(api.blobs, isEmpty);

      api.failure = null;
      final recovered = await controller.syncNow();

      expect(recovered, isNotNull);
      expect(controller.uiState.phase, ReaderSettingsSyncPhase.synced);
      expect(controller.uiState.errorCode, isNull);
      expect(api.blobs[readerSettingsGlobalItemId], isNotNull);
      expect(prefs.getBool(readerSettingsDirtyPreference), isFalse);
    });

    test('no Jellyfin session falls back to local settings', () async {
      final controllerWithoutSession = ReaderSettingsController(
        apiFactory: (_) async => null,
        clock: () => fixedNow,
      );
      addTearDown(controllerWithoutSession.dispose);
      SharedPreferences.setMockInitialValues(<String, Object>{
        epubFontScalePreference: 120,
      });
      final prefs = await SharedPreferences.getInstance();

      await controllerWithoutSession.syncNow();

      expect(controllerWithoutSession.uiState.phase,
          ReaderSettingsSyncPhase.error);
      expect(controllerWithoutSession.uiState.errorCode, 'notConfigured');
      expect(controllerWithoutSession.uiState.errorMessage,
          contains('Inicia sesión'));
      expect(ReaderSettings.fromPreferences(prefs).epubFontScale, 120);
    });

    test('resolveSettingsForBook pulls book settings and falls back safely',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        epubFontScalePreference: 100,
      });
      final prefs = await SharedPreferences.getInstance();
      const remote = ReaderSettings(
        epubFontFamily: 'georgia',
        epubFontScale: 140,
        readingDirection: 'RTL',
      );
      api.blobs[_itemId] = _remoteBlob(
        itemId: _itemId,
        settings: remote,
        updatedAt: DateTime.utc(2026, 12, 16, 13),
        scope: 'book',
        bookId: _itemId,
      );

      final resolved = await controller.resolveSettingsForBook(prefs, _itemId);
      expect(resolved, remote);
      expect(controller.effectiveSettingsLocal(prefs, _itemId), remote);
      expect(
          controller.effectiveSettingsLocal(prefs, 'other-book').epubFontScale,
          100);

      // Offline plugin failure while opening a book keeps local snapshot.
      api.failure = const AnnotationApiException(
        'offline',
        kind: AnnotationApiErrorKind.networkError,
      );
      final fallback =
          await controller.resolveSettingsForBook(prefs, 'other-book');
      expect(fallback.epubFontScale, 100);
      expect(controller.uiState.phase, ReaderSettingsSyncPhase.error);
    });

    test('markLocalSettingsChanged marks dirty and syncs with zero debounce',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'epubFontFamily': 'arial',
      });
      final prefs = await SharedPreferences.getInstance();

      await controller.markLocalSettingsChanged(prefs);
      await Future<void>.delayed(Duration.zero);

      expect(prefs.getBool(readerSettingsDirtyPreference), isFalse);
      expect(api.blobs[readerSettingsGlobalItemId], isNotNull);
      expect(
          (api.blobs[readerSettingsGlobalItemId]!.data as Map)['settings']
              ['epubFontFamily'],
          'arial');
    });
  });
}

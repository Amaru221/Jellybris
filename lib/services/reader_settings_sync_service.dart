// Synchronizes reader settings through the Jellybris Client Data Blobs API
// (E6-T3 / E7-T5): global settings under the reserved global blob id and
// optional per-book snapshots under the real book item id.
//
// Local SharedPreferences remain the source for readers; this service migrates
// existing local preferences, resolves conflicts by `updatedAt` and keeps
// local values untouched when the plugin/network is unavailable.

import 'package:dio/dio.dart';
import 'package:jellybris/models/reader_settings.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ReaderSettingsBlobApi {
  Future<ClientDataBlobDto?> getBlob(String itemId, {CancelToken? cancelToken});

  Future<ClientDataBlobWriteResult> putBlob(
    ClientDataBlobDto blob, {
    CancelToken? cancelToken,
  });
}

class ReadingSyncBlobApiAdapter implements ReaderSettingsBlobApi {
  const ReadingSyncBlobApiAdapter(this.api);

  final ReadingSyncApi api;

  @override
  Future<ClientDataBlobDto?> getBlob(
    String itemId, {
    CancelToken? cancelToken,
  }) =>
      api.getBlob(itemId, cancelToken: cancelToken);

  @override
  Future<ClientDataBlobWriteResult> putBlob(
    ClientDataBlobDto blob, {
    CancelToken? cancelToken,
  }) =>
      api.putBlob(blob, cancelToken: cancelToken);
}

enum ReaderSettingsSyncOutcome { pushed, pulled, unchanged, absent }

class ReaderSettingsSyncResult {
  final ReaderSettingsSyncOutcome outcome;
  final ReaderSettings settings;
  final DateTime? updatedAt;
  final int revision;

  const ReaderSettingsSyncResult({
    required this.outcome,
    required this.settings,
    this.updatedAt,
    this.revision = 0,
  });

  bool get pushed => outcome == ReaderSettingsSyncOutcome.pushed;

  bool get pulled => outcome == ReaderSettingsSyncOutcome.pulled;
}

class ReaderSettingsSyncService {
  ReaderSettingsSyncService({DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;

  Future<ReaderSettingsSyncResult> syncGlobal({
    required SharedPreferences prefs,
    required ReaderSettingsBlobApi api,
  }) async {
    final local = await _loadGlobalState(prefs);
    final remote = await api.getBlob(readerSettingsGlobalItemId);
    if (remote != null) {
      final remoteSettings = _parseRemote(remote, expectedScope: 'global');
      if (remoteSettings != null) {
        final remoteAt = remote.updatedAt.toUtc();
        final localAt = local.updatedAt;
        final localNewer = localAt != null && localAt.isAfter(remoteAt);
        if (local.dirty && localNewer) {
          return _pushGlobal(prefs, local.settings, localAt, api);
        }
        if (localAt == null || !remoteAt.isBefore(localAt)) {
          if (local.hasRecord &&
              !local.dirty &&
              localAt != null &&
              localAt.isAtSameMomentAs(remoteAt) &&
              local.settings == remoteSettings) {
            return ReaderSettingsSyncResult(
              outcome: ReaderSettingsSyncOutcome.unchanged,
              settings: local.settings,
              updatedAt: localAt,
              revision: remote.revision,
            );
          }
          await _applyRemoteGlobal(
            prefs,
            remoteSettings,
            remoteAt,
            remote.revision,
          );
          return ReaderSettingsSyncResult(
            outcome: ReaderSettingsSyncOutcome.pulled,
            settings: remoteSettings,
            updatedAt: remoteAt,
            revision: remote.revision,
          );
        }
        if (local.settings != remoteSettings) {
          return _pushGlobal(prefs, local.settings, localAt, api);
        }
        return ReaderSettingsSyncResult(
          outcome: ReaderSettingsSyncOutcome.unchanged,
          settings: local.settings,
          updatedAt: localAt,
          revision: remote.revision,
        );
      }
      // Corrupt or incompatible remote payload: never destroy local settings.
      if (local.dirty && local.updatedAt != null) {
        return _pushGlobal(prefs, local.settings, local.updatedAt!, api);
      }
      return ReaderSettingsSyncResult(
        outcome: ReaderSettingsSyncOutcome.unchanged,
        settings: local.settings,
        updatedAt: local.updatedAt,
        revision: remote.revision,
      );
    }

    if (local.hasRecord && (local.dirty || local.updatedAt != null)) {
      return _pushGlobal(
        prefs,
        local.settings,
        local.updatedAt ?? _clock().toUtc(),
        api,
      );
    }
    return ReaderSettingsSyncResult(
      outcome: ReaderSettingsSyncOutcome.absent,
      settings: local.settings,
      updatedAt: local.updatedAt,
    );
  }

  Future<ReaderSettingsSyncResult> syncBook({
    required SharedPreferences prefs,
    required String itemId,
    required ReaderSettingsBlobApi api,
  }) async {
    final local = loadBookSettings(prefs, itemId);
    final remote = await api.getBlob(itemId);
    if (remote != null) {
      final remoteSettings =
          _parseRemote(remote, expectedScope: 'book', bookId: itemId);
      if (remoteSettings != null) {
        final remoteAt = remote.updatedAt.toUtc();
        final localAt = local?.updatedAt;
        final localNewer = localAt != null && localAt.isAfter(remoteAt);
        if (local != null && local.dirty && localNewer) {
          return _pushBook(
            prefs,
            itemId,
            local.settings,
            local.updatedAt,
            api,
          );
        }
        if (localAt == null || !remoteAt.isBefore(localAt)) {
          if (local != null &&
              !local.dirty &&
              local.updatedAt.isAtSameMomentAs(remoteAt) &&
              local.settings == remoteSettings) {
            return ReaderSettingsSyncResult(
              outcome: ReaderSettingsSyncOutcome.unchanged,
              settings: local.settings,
              updatedAt: local.updatedAt,
              revision: remote.revision,
            );
          }
          await _applyRemoteBook(
            prefs,
            itemId,
            remoteSettings,
            remoteAt,
            remote.revision,
          );
          return ReaderSettingsSyncResult(
            outcome: ReaderSettingsSyncOutcome.pulled,
            settings: remoteSettings,
            updatedAt: remoteAt,
            revision: remote.revision,
          );
        }
        if (local != null) {
          if (local.settings != remoteSettings) {
            return _pushBook(
              prefs,
              itemId,
              local.settings,
              local.updatedAt,
              api,
            );
          }
          return ReaderSettingsSyncResult(
            outcome: ReaderSettingsSyncOutcome.unchanged,
            settings: local.settings,
            updatedAt: local.updatedAt,
            revision: remote.revision,
          );
        }
        return ReaderSettingsSyncResult(
          outcome: ReaderSettingsSyncOutcome.unchanged,
          settings: remoteSettings,
          updatedAt: remoteAt,
          revision: remote.revision,
        );
      }
      if (local != null && local.dirty) {
        return _pushBook(prefs, itemId, local.settings, local.updatedAt, api);
      }
      return ReaderSettingsSyncResult(
        outcome: ReaderSettingsSyncOutcome.unchanged,
        settings: local?.settings ?? ReaderSettings.fromPreferences(prefs),
        updatedAt: local?.updatedAt,
        revision: remote.revision,
      );
    }

    if (local != null) {
      return _pushBook(prefs, itemId, local.settings, local.updatedAt, api);
    }
    return ReaderSettingsSyncResult(
      outcome: ReaderSettingsSyncOutcome.absent,
      settings: ReaderSettings.fromPreferences(prefs),
    );
  }

  /// Effective settings for a book: its per-book snapshot if present, else the
  /// global reader preferences.
  ReaderSettings effectiveSettings(SharedPreferences prefs, String itemId) {
    final book = loadBookSettings(prefs, itemId);
    if (book != null) return book.settings;
    return ReaderSettings.fromPreferences(prefs);
  }

  ReaderBookSettingsRecord? loadBookSettings(
    SharedPreferences prefs,
    String itemId,
  ) {
    final raw = prefs.getString(ReaderBookSettingsRecord.storageKey(itemId));
    if (raw == null || raw.trim().isEmpty) return null;
    return ReaderBookSettingsRecord.fromEncoded(itemId, raw);
  }

  Future<ReaderBookSettingsRecord> saveBookSettings(
    SharedPreferences prefs,
    String itemId,
    ReaderSettings settings, {
    bool dirty = true,
  }) async {
    final record = ReaderBookSettingsRecord(
      itemId: itemId,
      settings: settings,
      updatedAt: _clock().toUtc(),
      dirty: dirty,
    );
    await prefs.setString(
      ReaderBookSettingsRecord.storageKey(itemId),
      record.encode(),
    );
    return record;
  }

  Future<void> clearBookSettings(
    SharedPreferences prefs,
    String itemId,
  ) =>
      prefs.remove(ReaderBookSettingsRecord.storageKey(itemId));

  /// Marks global reader preferences as modified locally (migrating them if
  /// this is the first time) so the next sync uploads them.
  Future<void> markGlobalDirty(SharedPreferences prefs) async {
    final now = _clock().toUtc();
    await prefs.setString(
      readerSettingsUpdatedAtPreference,
      now.toIso8601String(),
    );
    await prefs.setBool(readerSettingsDirtyPreference, true);
  }

  Future<void> markBookDirty(
    SharedPreferences prefs,
    String itemId,
    ReaderSettings settings,
  ) =>
      saveBookSettings(prefs, itemId, settings, dirty: true);

  Future<_GlobalSettingsState> _loadGlobalState(
    SharedPreferences prefs,
  ) async {
    final hasStored = ReaderSettings.hasStoredPreferences(prefs);
    final updatedRaw = prefs.getString(readerSettingsUpdatedAtPreference);
    final parsedUpdated =
        updatedRaw == null ? null : DateTime.tryParse(updatedRaw)?.toUtc();
    final storedDirty = prefs.getBool(readerSettingsDirtyPreference);

    if (hasStored && parsedUpdated == null) {
      // Migration: existing SharedPreferences settings become the first local
      // revision that will be uploaded to the plugin.
      final migratedAt = _clock().toUtc();
      await prefs.setString(
        readerSettingsUpdatedAtPreference,
        migratedAt.toIso8601String(),
      );
      await prefs.setBool(readerSettingsDirtyPreference, true);
      return _GlobalSettingsState(
        settings: ReaderSettings.fromPreferences(prefs),
        updatedAt: migratedAt,
        dirty: true,
        hasRecord: true,
      );
    }

    return _GlobalSettingsState(
      settings: ReaderSettings.fromPreferences(prefs),
      updatedAt: parsedUpdated,
      dirty: storedDirty ?? false,
      hasRecord: hasStored || parsedUpdated != null || storedDirty == true,
    );
  }

  ReaderSettings? _parseRemote(
    ClientDataBlobDto blob, {
    required String expectedScope,
    String? bookId,
  }) {
    final data = blob.data;
    if (data is! Map) return null;
    final map = data.map((key, value) => MapEntry(key.toString(), value));
    if (map['kind'] != 'reader-settings') return null;
    final version = map['schemaVersion'];
    if (version is! int ||
        version <= 0 ||
        version > readerSettingsSchemaVersion) {
      return null;
    }
    final scope = map['scope'];
    if (scope != expectedScope) return null;
    if (expectedScope == 'book' && map['bookId'] != bookId) return null;
    final settings = map['settings'];
    if (settings is! Map) return null;
    return ReaderSettings.fromJson(
      settings.map((key, value) => MapEntry(key.toString(), value)),
    );
  }

  Future<void> _applyRemoteGlobal(
    SharedPreferences prefs,
    ReaderSettings settings,
    DateTime updatedAt,
    int revision,
  ) async {
    await settings.applyToPreferences(prefs);
    await prefs.setString(
      readerSettingsUpdatedAtPreference,
      updatedAt.toUtc().toIso8601String(),
    );
    await prefs.setBool(readerSettingsDirtyPreference, false);
    await prefs.setString(
      readerSettingsLastSyncedAtPreference,
      _clock().toUtc().toIso8601String(),
    );
  }

  Future<ReaderSettingsSyncResult> _pushGlobal(
    SharedPreferences prefs,
    ReaderSettings settings,
    DateTime updatedAt,
    ReaderSettingsBlobApi api,
  ) async {
    final localAt = updatedAt.toUtc();
    final blob = ClientDataBlobDto(
      userId: prefs.getString('UserId') ?? '',
      itemId: readerSettingsGlobalItemId,
      data: settings.toBlobPayload(updatedAt: localAt, scope: 'global'),
      deviceId: prefs.getString('deviceId') ?? '',
      updatedAt: localAt,
      serverUpdatedAt: localAt,
    );
    final response = await api.putBlob(blob);
    if (!response.conflict) {
      final savedAt = response.blob.updatedAt.toUtc();
      await _markGlobalClean(prefs, settings, savedAt);
      return ReaderSettingsSyncResult(
        outcome: ReaderSettingsSyncOutcome.pushed,
        settings: settings,
        updatedAt: savedAt,
        revision: response.blob.revision,
      );
    }
    final server = response.blob;
    final serverSettings = _parseRemote(server, expectedScope: 'global');
    if (serverSettings == null) {
      throw const FormatException(
        'El servidor devolvió ajustes de lector inválidos durante un conflicto.',
      );
    }
    final serverAt = server.updatedAt.toUtc();
    if (localAt.isAfter(serverAt)) {
      // Local timestamp is still newer than the returned server blob; keep
      // local pending for a future retry instead of overwriting it.
      await _markGlobalDirtyAt(prefs, localAt);
      return ReaderSettingsSyncResult(
        outcome: ReaderSettingsSyncOutcome.unchanged,
        settings: settings,
        updatedAt: localAt,
        revision: server.revision,
      );
    }
    await _applyRemoteGlobal(prefs, serverSettings, serverAt, server.revision);
    return ReaderSettingsSyncResult(
      outcome: ReaderSettingsSyncOutcome.pulled,
      settings: serverSettings,
      updatedAt: serverAt,
      revision: server.revision,
    );
  }

  Future<void> _markGlobalClean(
    SharedPreferences prefs,
    ReaderSettings settings,
    DateTime updatedAt,
  ) async {
    await settings.applyToPreferences(prefs);
    await prefs.setString(
      readerSettingsUpdatedAtPreference,
      updatedAt.toUtc().toIso8601String(),
    );
    await prefs.setBool(readerSettingsDirtyPreference, false);
    await prefs.setString(
      readerSettingsLastSyncedAtPreference,
      _clock().toUtc().toIso8601String(),
    );
  }

  Future<void> _markGlobalDirtyAt(
    SharedPreferences prefs,
    DateTime updatedAt,
  ) async {
    await prefs.setString(
      readerSettingsUpdatedAtPreference,
      updatedAt.toUtc().toIso8601String(),
    );
    await prefs.setBool(readerSettingsDirtyPreference, true);
  }

  Future<void> _applyRemoteBook(
    SharedPreferences prefs,
    String itemId,
    ReaderSettings settings,
    DateTime updatedAt,
    int revision,
  ) async {
    final record = ReaderBookSettingsRecord(
      itemId: itemId,
      settings: settings,
      updatedAt: updatedAt.toUtc(),
      dirty: false,
    );
    await prefs.setString(
      ReaderBookSettingsRecord.storageKey(itemId),
      record.encode(),
    );
    await prefs.setString(
      '$readerSettingsLastSyncedAtPreference:$itemId',
      _clock().toUtc().toIso8601String(),
    );
  }

  Future<ReaderSettingsSyncResult> _pushBook(
    SharedPreferences prefs,
    String itemId,
    ReaderSettings settings,
    DateTime updatedAt,
    ReaderSettingsBlobApi api,
  ) async {
    final localAt = updatedAt.toUtc();
    final blob = ClientDataBlobDto(
      userId: prefs.getString('UserId') ?? '',
      itemId: itemId,
      data: settings.toBlobPayload(
        updatedAt: localAt,
        scope: 'book',
        bookId: itemId,
      ),
      deviceId: prefs.getString('deviceId') ?? '',
      updatedAt: localAt,
      serverUpdatedAt: localAt,
    );
    final response = await api.putBlob(blob);
    if (!response.conflict) {
      final savedAt = response.blob.updatedAt.toUtc();
      final record = ReaderBookSettingsRecord(
        itemId: itemId,
        settings: settings,
        updatedAt: savedAt,
        dirty: false,
      );
      await prefs.setString(
        ReaderBookSettingsRecord.storageKey(itemId),
        record.encode(),
      );
      return ReaderSettingsSyncResult(
        outcome: ReaderSettingsSyncOutcome.pushed,
        settings: settings,
        updatedAt: savedAt,
        revision: response.blob.revision,
      );
    }
    final server = response.blob;
    final serverSettings = _parseRemote(
      server,
      expectedScope: 'book',
      bookId: itemId,
    );
    if (serverSettings == null) {
      throw const FormatException(
        'El servidor devolvió ajustes de libro inválidos durante un conflicto.',
      );
    }
    final serverAt = server.updatedAt.toUtc();
    if (localAt.isAfter(serverAt)) {
      final record = ReaderBookSettingsRecord(
        itemId: itemId,
        settings: settings,
        updatedAt: localAt,
        dirty: true,
      );
      await prefs.setString(
        ReaderBookSettingsRecord.storageKey(itemId),
        record.encode(),
      );
      return ReaderSettingsSyncResult(
        outcome: ReaderSettingsSyncOutcome.unchanged,
        settings: settings,
        updatedAt: localAt,
        revision: server.revision,
      );
    }
    await _applyRemoteBook(
      prefs,
      itemId,
      serverSettings,
      serverAt,
      server.revision,
    );
    return ReaderSettingsSyncResult(
      outcome: ReaderSettingsSyncOutcome.pulled,
      settings: serverSettings,
      updatedAt: serverAt,
      revision: server.revision,
    );
  }
}

class _GlobalSettingsState {
  final ReaderSettings settings;
  final DateTime? updatedAt;
  final bool dirty;
  final bool hasRecord;

  const _GlobalSettingsState({
    required this.settings,
    required this.updatedAt,
    required this.dirty,
    required this.hasRecord,
  });
}

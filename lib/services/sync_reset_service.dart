// Detects administrator wipes of the Jellybris plugin database through the
// per-user data epoch and lets the UI offer clearing local synchronized data.

import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/achievement_local.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/reader_settings.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/achievement_sync_service.dart';
import 'package:jellybris/services/annotation_sync_engine.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String syncDataEpochKeyPrefix = 'syncDataEpoch:';

class SyncResetPrompt {
  final String serverUrl;
  final String userId;
  final int serverEpoch;
  final DateTime? wipedAt;

  const SyncResetPrompt({
    required this.serverUrl,
    required this.userId,
    required this.serverEpoch,
    this.wipedAt,
  });
}

class LocalSyncDataWiper {
  static Future<void> wipe({required SharedPreferences prefs}) async {
    final isar = Isar.getInstance();
    if (isar != null) {
      await isar.writeTxn(() async {
        await isar.bookAnnotations.clear();
        await isar.annotationConflicts.clear();
        await isar.readingProgressLocals.clear();
        await isar.clientDataBlobLocals.clear();
        await isar.favoriteLocals.clear();
        await isar.achievementRecords.clear();
        await isar.readingSessionLocals.clear();
        await isar.readingDailyStats.clear();
        await isar.bookReadingHistorys.clear();
        await isar.achievementCounters.clear();
        final entries = await isar.entrys.where().findAll();
        for (final entry in entries) {
          entry.progress = 0;
          entry.pageNum = 0;
          entry.epubCfi = '';
          entry.rating = -1;
          entry.isFavorited = false;
        }
        await isar.entrys.putAll(entries);
      });
    }

    final keys = prefs.getKeys().toList();
    for (final key in keys) {
      if (key.startsWith(SharedPreferencesAnnotationSyncCursorStore.keyPrefix) ||
          key.startsWith(readerBookSettingsKeyPrefix) ||
          key.startsWith('$readerSettingsLastSyncedAtPreference:')) {
        await prefs.remove(key);
      }
    }
    for (final key in const [
      achievementRatingsKey,
      achievementLastActivityKey,
      achievementSyncUpdatedAtKey,
      achievementSyncDirtyKey,
      ratingsSyncUpdatedAtKey,
      ratingsSyncDirtyKey,
      readerSettingsUpdatedAtPreference,
      readerSettingsDirtyPreference,
      readerSettingsLastSyncedAtPreference,
      achievementFirstLaunchKey,
    ]) {
      await prefs.remove(key);
    }
  }
}

class SyncResetService extends ChangeNotifier {
  SyncResetService._();

  static final SyncResetService instance = SyncResetService._();

  SyncResetPrompt? _pending;
  SyncResetPrompt? get pending => _pending;

  String epochKey(String serverUrl, String userId) {
    final normalized = serverUrl.replaceFirst(RegExp(r'/+$'), '');
    return '$syncDataEpochKeyPrefix$normalized|$userId';
  }

  /// Checks the server epoch. Returns true when a reset prompt is pending and
  /// the caller should skip syncing until the user decides.
  Future<bool> checkEpoch({
    required ReadingSyncApi api,
    required SharedPreferences prefs,
    required String userId,
  }) async {
    if (_pending != null) return true;
    try {
      final state = await api.getSyncState();
      final key = epochKey(api.session.normalizedServerUrl, userId);
      final localEpoch = prefs.getInt(key) ?? 0;
      if (state.dataEpoch > localEpoch) {
        _pending = SyncResetPrompt(
          serverUrl: api.session.normalizedServerUrl,
          userId: userId,
          serverEpoch: state.dataEpoch,
          wipedAt: state.wipedAt,
        );
        notifyListeners();
        return true;
      }
      if (localEpoch != state.dataEpoch) {
        await prefs.setInt(key, state.dataEpoch);
      }
      return false;
    } catch (_) {
      // Older plugin or offline: keep normal sync behavior.
      return false;
    }
  }

  Future<void> wipeLocalData({required SharedPreferences prefs}) async {
    final prompt = _pending;
    if (prompt == null) return;
    await LocalSyncDataWiper.wipe(prefs: prefs);
    await prefs.setInt(
      epochKey(prompt.serverUrl, prompt.userId),
      prompt.serverEpoch,
    );
    _pending = null;
    notifyListeners();
  }

  Future<void> keepLocalData({required SharedPreferences prefs}) async {
    final prompt = _pending;
    if (prompt == null) return;
    await prefs.setInt(
      epochKey(prompt.serverUrl, prompt.userId),
      prompt.serverEpoch,
    );
    _pending = null;
    notifyListeners();
  }

  @visibleForTesting
  void clearPendingForTests() {
    _pending = null;
  }
}

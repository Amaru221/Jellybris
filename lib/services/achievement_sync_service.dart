// Synchronizes achievements and user ratings through the Jellybris plugin
// Client Data Blobs API (Etapa 10). Two reserved global GUIDs are used:
//   - achievementsGlobalItemId: unlocked records/phases, counters, daily data
//   - ratingsGlobalItemId: per-item user ratings
// Merges are monotonic so no unlock or rating is ever lost on conflicts.

import 'dart:convert';

import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/reader_settings_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reserved GUIDs whitelisted by the plugin's BlobsController (next plugin
/// release, 0.2.5.0). Older plugins answer 404/403/validation errors; the
/// client then keeps local data dirty for a later retry.
const String achievementsGlobalItemId = 'b7c2f1a4-3e5d-4a6b-8c9d-0e1f2a3b4c5d';
const String ratingsGlobalItemId = 'c8d3e2b5-4f6a-4b7c-9d0e-1f2a3b4c5d6e';

const String achievementSyncUpdatedAtKey = 'achievementSyncUpdatedAt';
const String achievementSyncDirtyKey = 'achievementSyncDirty';
const String ratingsSyncUpdatedAtKey = 'ratingsSyncUpdatedAt';
const String ratingsSyncDirtyKey = 'ratingsSyncDirty';

enum AchievementSyncOutcome { pushed, pulled, unchanged }

class AchievementSyncResult {
  final AchievementSyncOutcome achievementsOutcome;
  final AchievementSyncOutcome ratingsOutcome;
  final DateTime? updatedAt;

  const AchievementSyncResult({
    required this.achievementsOutcome,
    required this.ratingsOutcome,
    this.updatedAt,
  });
}

class AchievementSyncService {
  AchievementSyncService({DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;

  DateTime _now() => _clock().toUtc();

  Future<AchievementSyncResult> syncAll({
    required SharedPreferences prefs,
    required ReaderSettingsBlobApi api,
    required AchievementService service,
  }) async {
    final achOutcome = await _syncAchievements(
      prefs: prefs,
      api: api,
      service: service,
    );
    final ratingsOutcome = await _syncRatings(
      prefs: prefs,
      api: api,
      service: service,
    );
    return AchievementSyncResult(
      achievementsOutcome: achOutcome,
      ratingsOutcome: ratingsOutcome,
      updatedAt: _now(),
    );
  }

  Future<AchievementSyncOutcome> _syncAchievements({
    required SharedPreferences prefs,
    required ReaderSettingsBlobApi api,
    required AchievementService service,
  }) async {
    final now = _now();
    final localPayload = await service.buildSyncPayload();
    final dirty = prefs.getBool(achievementSyncDirtyKey) ?? false;
    final localAt = DateTime.tryParse(
          prefs.getString(achievementSyncUpdatedAtKey) ?? '',
        )?.toUtc() ??
        now;
    localPayload['updatedAt'] = (dirty ? now : localAt).toIso8601String();

    final remote = await api.getBlob(achievementsGlobalItemId);
    if (remote == null) {
      final pushed = await _putMerged(
        api: api,
        itemId: achievementsGlobalItemId,
        payload: localPayload,
        at: now,
        deviceId: prefs.getString('deviceId') ?? '',
      );
      await _applyAndMark(
        prefs: prefs,
        service: service,
        payload: pushed,
        updatedAtKey: achievementSyncUpdatedAtKey,
        dirtyKey: achievementSyncDirtyKey,
        at: now,
      );
      return AchievementSyncOutcome.pushed;
    }

    final remoteData = _asMap(remote.data);
    final remoteValid = remoteData['kind'] == 'achievements';
    if (!remoteValid) {
      // Unknown/corrupt remote: keep local as source and overwrite.
      final pushed = await _putMerged(
        api: api,
        itemId: achievementsGlobalItemId,
        payload: localPayload,
        at: now,
        deviceId: prefs.getString('deviceId') ?? '',
      );
      await _applyAndMark(
        prefs: prefs,
        service: service,
        payload: pushed,
        updatedAtKey: achievementSyncUpdatedAtKey,
        dirtyKey: achievementSyncDirtyKey,
        at: now,
      );
      return AchievementSyncOutcome.pushed;
    }

    final merged = mergeAchievementPayloads(localPayload, remoteData);
    final mergedAt = DateTime.tryParse('${merged['updatedAt']}')?.toUtc() ?? now;
    final changedFromRemote =
        jsonEncode(canonicalJson(mergeComparable(merged))) !=
            jsonEncode(canonicalJson(mergeComparable(remoteData)));
    final localChanged =
        jsonEncode(canonicalJson(mergeComparable(merged))) !=
            jsonEncode(canonicalJson(mergeComparable(localPayload)));
    if (changedFromRemote) {
      merged['updatedAt'] = now.toIso8601String();
      final pushed = await _putMerged(
        api: api,
        itemId: achievementsGlobalItemId,
        payload: merged,
        at: now,
        deviceId: prefs.getString('deviceId') ?? '',
      );
      await _applyAndMark(
        prefs: prefs,
        service: service,
        payload: pushed,
        updatedAtKey: achievementSyncUpdatedAtKey,
        dirtyKey: achievementSyncDirtyKey,
        at: now,
      );
      return AchievementSyncOutcome.pushed;
    }
    await _applyAndMark(
      prefs: prefs,
      service: service,
      payload: merged,
      updatedAtKey: achievementSyncUpdatedAtKey,
      dirtyKey: achievementSyncDirtyKey,
      at: mergedAt.isAfter(now) ? now : mergedAt,
    );
    return localChanged
        ? AchievementSyncOutcome.pulled
        : AchievementSyncOutcome.unchanged;
  }

  Future<AchievementSyncOutcome> _syncRatings({
    required SharedPreferences prefs,
    required ReaderSettingsBlobApi api,
    required AchievementService service,
  }) async {
    final now = _now();
    final dirty = prefs.getBool(ratingsSyncDirtyKey) ?? false;
    final localAt = DateTime.tryParse(
          prefs.getString(ratingsSyncUpdatedAtKey) ?? '',
        )?.toUtc() ??
        now;
    final localPayload = <String, dynamic>{
      'schemaVersion': 1,
      'kind': 'ratings',
      'scope': 'global',
      'updatedAt': (dirty ? now : localAt).toIso8601String(),
      'ratings': service.ratingsMap(),
    };
    final remote = await api.getBlob(ratingsGlobalItemId);
    if (remote == null) {
      final pushed = await _putMerged(
        api: api,
        itemId: ratingsGlobalItemId,
        payload: localPayload,
        at: now,
        deviceId: prefs.getString('deviceId') ?? '',
      );
      await _applyRatings(
        prefs: prefs,
        service: service,
        payload: pushed,
        at: now,
      );
      return AchievementSyncOutcome.pushed;
    }
    final remoteData = _asMap(remote.data);
    if (remoteData['kind'] != 'ratings') {
      final pushed = await _putMerged(
        api: api,
        itemId: ratingsGlobalItemId,
        payload: localPayload,
        at: now,
        deviceId: prefs.getString('deviceId') ?? '',
      );
      await _applyRatings(
        prefs: prefs,
        service: service,
        payload: pushed,
        at: now,
      );
      return AchievementSyncOutcome.pushed;
    }
    final merged = mergeRatingPayloads(localPayload, remoteData);
    final changedFromRemote =
        jsonEncode(canonicalJson(mergeComparable(merged))) !=
            jsonEncode(canonicalJson(mergeComparable(remoteData)));
    final localChanged =
        jsonEncode(canonicalJson(mergeComparable(merged))) !=
            jsonEncode(canonicalJson(mergeComparable(localPayload)));
    if (changedFromRemote) {
      merged['updatedAt'] = now.toIso8601String();
      final pushed = await _putMerged(
        api: api,
        itemId: ratingsGlobalItemId,
        payload: merged,
        at: now,
        deviceId: prefs.getString('deviceId') ?? '',
      );
      await _applyRatings(
        prefs: prefs,
        service: service,
        payload: pushed,
        at: now,
      );
      return AchievementSyncOutcome.pushed;
    }
    await _applyRatings(
      prefs: prefs,
      service: service,
      payload: merged,
      at: DateTime.tryParse('${merged['updatedAt']}')?.toUtc() ?? now,
    );
    return localChanged
        ? AchievementSyncOutcome.pulled
        : AchievementSyncOutcome.unchanged;
  }

  Future<Map<String, dynamic>> _putMerged({
    required ReaderSettingsBlobApi api,
    required String itemId,
    required Map<String, dynamic> payload,
    required DateTime at,
    required String deviceId,
  }) async {
    final blob = ClientDataBlobDto(
      itemId: itemId,
      data: payload,
      deviceId: deviceId,
      updatedAt: at,
      serverUpdatedAt: at,
    );
    final result = await api.putBlob(blob);
    if (!result.conflict) return payload;
    // Conflict: merge again with the server snapshot and push once more if the
    // merged result differs; otherwise accept the server snapshot.
    final serverData = _asMap(result.blob.data);
    final Map<String, dynamic> merged;
    if (payload['kind'] == 'ratings') {
      merged = mergeRatingPayloads(payload, serverData);
    } else {
      merged = mergeAchievementPayloads(payload, serverData);
    }
    final retryAt = _now();
    merged['updatedAt'] = retryAt.toIso8601String();
    final retry = await api.putBlob(
      ClientDataBlobDto(
        itemId: itemId,
        data: merged,
        deviceId: deviceId,
        updatedAt: retryAt,
        serverUpdatedAt: result.blob.serverUpdatedAt,
        revision: result.blob.revision,
      ),
    );
    return retry.conflict ? _asMap(retry.blob.data) : merged;
  }

  Future<void> _applyAndMark({
    required SharedPreferences prefs,
    required AchievementService service,
    required Map<String, dynamic> payload,
    required String updatedAtKey,
    required String dirtyKey,
    required DateTime at,
  }) async {
    await service.applySyncPayload(payload);
    await prefs.setString(updatedAtKey, at.toUtc().toIso8601String());
    await prefs.setBool(dirtyKey, false);
    await service.markAllSynced();
  }

  Future<void> _applyRatings({
    required SharedPreferences prefs,
    required AchievementService service,
    required Map<String, dynamic> payload,
    required DateTime at,
  }) async {
    final raw = payload['ratings'];
    final ratings = <String, Map<String, dynamic>>{};
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is Map) {
          ratings[key.toString()] = value.map(
            (k, v) => MapEntry(k.toString(), v),
          );
        }
      });
    }
    await service.replaceRatingsMap(ratings);
    await prefs.setString(ratingsSyncUpdatedAtKey, at.toUtc().toIso8601String());
    await prefs.setBool(ratingsSyncDirtyKey, false);
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) return value.cast<String, dynamic>();
    return <String, dynamic>{};
  }
}

Map<String, dynamic> mergeAchievementPayloads(
  Map<String, dynamic> local,
  Map<String, dynamic> remote,
) {
  final result = <String, dynamic>{
    'schemaVersion': 1,
    'kind': 'achievements',
    'scope': 'global',
  };
  final localAt = DateTime.tryParse('${local['updatedAt']}')?.toUtc();
  final remoteAt = DateTime.tryParse('${remote['updatedAt']}')?.toUtc();
  final newer = (remoteAt != null &&
          (localAt == null || !localAt.isAfter(remoteAt)))
      ? remote
      : local;
  result['updatedAt'] = (remoteAt != null &&
          (localAt == null || remoteAt.isAfter(localAt)))
      ? remote['updatedAt']
      : (local['updatedAt'] ?? remote['updatedAt']);

  final achievements = <String, dynamic>{};
  final localAch = local['achievements'] is Map
      ? (local['achievements'] as Map)
      : const {};
  final remoteAch = remote['achievements'] is Map
      ? (remote['achievements'] as Map)
      : const {};
  final ids = <String>{
    ...localAch.keys.map((k) => k.toString()),
    ...remoteAch.keys.map((k) => k.toString()),
  };
  for (final id in ids) {
    final a = localAch[id] is Map
        ? (localAch[id] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final b = remoteAch[id] is Map
        ? (remoteAch[id] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final merged = <String, dynamic>{
      'completedPhases': _maxNum(a['completedPhases'], b['completedPhases']),
      'currentValue':
          _maxDouble(a['currentValue'], b['currentValue']),
      'unlockedAt': _earliestIso(a['unlockedAt'], b['unlockedAt']),
      'phaseUnlockedAt':
          _mergePhaseLists(a['phaseUnlockedAt'], b['phaseUnlockedAt']),
    };
    final source = newer == remote ? b : a;
    if (source['pinned'] is bool) merged['pinned'] = source['pinned'];
    if (source['pinnedOrder'] is num) {
      merged['pinnedOrder'] = (source['pinnedOrder'] as num).toInt();
    }
    achievements[id] = merged;
  }
  result['achievements'] = achievements;

  final counters = <String, dynamic>{};
  final localCounters = local['counters'] is Map
      ? (local['counters'] as Map)
      : const {};
  final remoteCounters = remote['counters'] is Map
      ? (remote['counters'] as Map)
      : const {};
  final counterKeys = <String>{
    ...localCounters.keys.map((k) => k.toString()),
    ...remoteCounters.keys.map((k) => k.toString()),
  };
  for (final key in counterKeys) {
    counters[key] =
        _maxNum(localCounters[key], remoteCounters[key]);
  }
  result['counters'] = counters;

  final daily = <String, dynamic>{};
  final localDaily = local['daily'] is Map ? (local['daily'] as Map) : const {};
  final remoteDaily =
      remote['daily'] is Map ? (remote['daily'] as Map) : const {};
  final dayKeys = <String>{
    ...localDaily.keys.map((k) => k.toString()),
    ...remoteDaily.keys.map((k) => k.toString()),
  };
  for (final key in dayKeys) {
    final a = localDaily[key] is Map
        ? (localDaily[key] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final b = remoteDaily[key] is Map
        ? (remoteDaily[key] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    daily[key] = <String, dynamic>{
      'seconds': _maxNum(a['seconds'], b['seconds']),
      'pages': _maxDouble(a['pages'], b['pages']),
      'sessions': _maxNum(a['sessions'], b['sessions']),
      'qualified': _maxNum(a['qualified'], b['qualified']),
      'finished': _maxNum(a['finished'], b['finished']),
      'started': _maxNum(a['started'], b['started']),
      'active': _maxNum(a['active'], b['active']),
      'after22': a['after22'] == true || b['after22'] == true,
      'hourSlots': _maxNum(a['hourSlots'], b['hourSlots']),
      'weekday': _maxNum(a['weekday'], b['weekday']),
      'maxSession': _maxNum(a['maxSession'], b['maxSession']),
      'saturday': _maxNum(a['saturday'], b['saturday']),
      'sunday': _maxNum(a['sunday'], b['sunday']),
      'mondayEarly': a['mondayEarly'] == true || b['mondayEarly'] == true,
    };
  }
  result['daily'] = daily;
  return result;
}

Map<String, dynamic> mergeRatingPayloads(
  Map<String, dynamic> local,
  Map<String, dynamic> remote,
) {
  final result = <String, dynamic>{
    'schemaVersion': 1,
    'kind': 'ratings',
    'scope': 'global',
  };
  final localAt = DateTime.tryParse('${local['updatedAt']}')?.toUtc();
  final remoteAt = DateTime.tryParse('${remote['updatedAt']}')?.toUtc();
  result['updatedAt'] = (remoteAt != null &&
          (localAt == null || remoteAt.isAfter(localAt)))
      ? remote['updatedAt']
      : (local['updatedAt'] ?? remote['updatedAt']);
  final localRatings =
      local['ratings'] is Map ? (local['ratings'] as Map) : const {};
  final remoteRatings =
      remote['ratings'] is Map ? (remote['ratings'] as Map) : const {};
  final ids = <String>{
    ...localRatings.keys.map((k) => k.toString()),
    ...remoteRatings.keys.map((k) => k.toString()),
  };
  final merged = <String, dynamic>{};
  for (final id in ids) {
    final a = localRatings[id] is Map
        ? (localRatings[id] as Map).cast<String, dynamic>()
        : null;
    final b = remoteRatings[id] is Map
        ? (remoteRatings[id] as Map).cast<String, dynamic>()
        : null;
    if (a == null) {
      merged[id] = b;
      continue;
    }
    if (b == null) {
      merged[id] = a;
      continue;
    }
    final aAt = DateTime.tryParse('${a['updatedAt']}')?.toUtc();
    final bAt = DateTime.tryParse('${b['updatedAt']}')?.toUtc();
    merged[id] = (bAt != null && (aAt == null || bAt.isAfter(aAt))) ? b : a;
  }
  result['ratings'] = merged;
  return result;
}

/// Comparable view without the volatile top-level updatedAt field.
Map<String, dynamic> mergeComparable(Map<String, dynamic> payload) {
  final copy = Map<String, dynamic>.from(payload)..remove('updatedAt');
  return copy;
}

/// Recursively sorts map keys so two payloads can be compared independently of
/// insertion order.
dynamic canonicalJson(dynamic value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    return <String, dynamic>{
      for (final key in keys) key: canonicalJson(value[key]),
    };
  }
  if (value is List) {
    return value.map(canonicalJson).toList();
  }
  if (value is num) return value.toDouble();
  return value;
}

num _maxNum(dynamic a, dynamic b) {
  final av = (a as num?) ?? 0;
  final bv = (b as num?) ?? 0;
  return av >= bv ? av : bv;
}

double _maxDouble(dynamic a, dynamic b) {
  final av = (a as num?)?.toDouble() ?? 0;
  final bv = (b as num?)?.toDouble() ?? 0;
  return av >= bv ? av : bv;
}

String? _earliestIso(dynamic a, dynamic b) {
  DateTime? best;
  for (final raw in [a, b]) {
    if (raw is String && raw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(raw)?.toUtc();
      if (parsed != null && (best == null || parsed.isBefore(best))) {
        best = parsed;
      }
    }
  }
  return best?.toIso8601String();
}

List<String?> _mergePhaseLists(dynamic a, dynamic b) {
  final listA = a is List ? a : const [];
  final listB = b is List ? b : const [];
  final maxLength =
      listA.length > listB.length ? listA.length : listB.length;
  final result = <String?>[];
  for (var i = 0; i < maxLength; i++) {
    final av = i < listA.length ? listA[i] : null;
    final bv = i < listB.length ? listB[i] : null;
    result.add(_earliestIso(av, bv));
  }
  return result;
}

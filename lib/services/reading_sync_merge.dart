// Deterministic client-side conflict merges for reading progress and opaque
// JSON client data blobs (E6-T6). Server state is authoritative on scalar
// conflicts (it has the newer timestamp), while local-only data is preserved.

import 'dart:convert';
import 'dart:math' as math;

import 'package:jellybris/models/reading_sync_dto.dart';

ReadingProgressDto mergeProgressConflict(
  ReadingProgressDto local,
  ReadingProgressDto server,
  DateTime nowUtc,
) {
  final now = nowUtc.toUtc();
  final useServer = server.percentage >= local.percentage;
  final winner = useServer ? server : local;
  final fallback = useServer ? local : server;
  final percentage = math.max(local.percentage, server.percentage);

  final latest = _latestDate(<DateTime?>[
    local.lastReadAt,
    server.lastReadAt,
    now,
  ]);

  return ReadingProgressDto(
    userId: server.userId.isNotEmpty ? server.userId : local.userId,
    itemId: server.itemId.isNotEmpty ? server.itemId : local.itemId,
    percentage: percentage.clamp(0.0, 100.0).toDouble(),
    position: winner.position.isNotEmpty ? winner.position : fallback.position,
    isFinished: local.isFinished || server.isFinished,
    currentPage:
        winner.totalPages > 0 ? winner.currentPage : fallback.currentPage,
    totalPages: winner.totalPages > 0 ? winner.totalPages : fallback.totalPages,
    chapterIndex:
        winner.chapterIndex != 0 ? winner.chapterIndex : fallback.chapterIndex,
    chapterTitle: winner.chapterTitle.isNotEmpty
        ? winner.chapterTitle
        : fallback.chapterTitle,
    pageInChapter: winner.totalPagesInChapter > 0
        ? winner.pageInChapter
        : fallback.pageInChapter,
    totalPagesInChapter: winner.totalPagesInChapter > 0
        ? winner.totalPagesInChapter
        : fallback.totalPagesInChapter,
    deviceId: local.deviceId.isNotEmpty ? local.deviceId : server.deviceId,
    lastReadAt: latest,
    updatedAt: server.updatedAt,
    revision: server.revision,
  );
}

ClientDataBlobDto mergeBlobConflict(
  ClientDataBlobDto local,
  ClientDataBlobDto server,
  DateTime nowUtc,
) {
  final latest = _latestDate(<DateTime?>[
    local.updatedAt,
    server.updatedAt,
    nowUtc,
  ]);
  return ClientDataBlobDto(
    userId: server.userId.isNotEmpty ? server.userId : local.userId,
    itemId: server.itemId.isNotEmpty ? server.itemId : local.itemId,
    data: mergeBlobJson(local.data, server.data),
    deviceId: local.deviceId.isNotEmpty ? local.deviceId : server.deviceId,
    updatedAt: latest ?? server.updatedAt,
    serverUpdatedAt: server.serverUpdatedAt,
    revision: server.revision,
  );
}

/// Merges two opaque JSON values without dropping local-only information.
///
/// Objects are merged recursively (server wins scalar conflicts, local-only
/// keys are preserved). Arrays keep server entries first and append local
/// entries not already present (by JSON value). Other conflicts prefer the
/// server value because it is the newer blob.
Object? mergeBlobJson(Object? local, Object? server) {
  if (local is Map && server is Map) {
    final result = <String, Object?>{};
    final serverMap = server.map((k, v) => MapEntry(k.toString(), v));
    final localMap = local.map((k, v) => MapEntry(k.toString(), v));
    for (final entry in serverMap.entries) {
      result[entry.key] = localMap.containsKey(entry.key)
          ? mergeBlobJson(localMap[entry.key], entry.value)
          : entry.value;
    }
    for (final entry in localMap.entries) {
      if (!result.containsKey(entry.key)) result[entry.key] = entry.value;
    }
    return result;
  }
  if (local is List && server is List) {
    final combined = <Object?>[];
    final seen = <String>{};
    for (final item in [...server, ...local]) {
      final key = jsonEncode(item);
      if (seen.add(key)) combined.add(item);
    }
    return combined;
  }
  return server;
}

DateTime? _latestDate(List<DateTime?> values) {
  DateTime? latest;
  for (final value in values) {
    if (value == null) continue;
    final utc = value.toUtc();
    if (latest == null || utc.isAfter(latest)) latest = utc;
  }
  return latest;
}

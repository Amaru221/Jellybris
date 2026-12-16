// Offline-first synchronization engine for reading progress and opaque client
// data blobs against the Jellybris plugin (E6-T6).
//
// Pulls remote state when a book opens, pushes pending local changes (single
// and batch endpoints) and merges 409 conflicts without losing data.

import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/reading_sync_repository.dart';
import 'package:jellybris/utils/item_id.dart';

class ReadingSyncSummary {
  final DateTime serverTime;
  final int pushedProgress;
  final int pushedBlobs;
  final int conflicts;
  final int pulled;

  const ReadingSyncSummary({
    required this.serverTime,
    this.pushedProgress = 0,
    this.pushedBlobs = 0,
    this.conflicts = 0,
    this.pulled = 0,
  });
}

class ReadingSyncEngine {
  ReadingSyncEngine({
    required this.api,
    required this.repository,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final ReadingSyncApi api;
  final ReadingSyncRepository repository;
  final DateTime Function() _clock;

  /// Pushes all pending progress and blobs for [userId] (login / reconnect).
  Future<ReadingSyncSummary> syncPending(String userId) async {
    var pushedProgress = 0;
    var pushedBlobs = 0;
    var conflicts = 0;
    var pulled = 0;
    DateTime? latestServerTime;

    final pendingProgress = await repository.pendingProgress(userId);
    for (final chunk in _chunks(pendingProgress, 100)) {
      final entries = chunk.map(repository.progressToDto).toList();
      final response = await api.putProgressBatch(entries);
      final localById = <String, ReadingProgressDto>{
        for (final entry in entries) canonicalItemId(entry.itemId): entry,
      };
      final retry = <ReadingProgressDto>[];
      for (final result in response.results) {
        final resultId = canonicalItemId(result.itemId);
        latestServerTime = _latest(latestServerTime, result.progress.updatedAt);
        final local = localById[resultId];
        if (!result.conflict) {
          await repository.markProgressSynced(
            userId,
            result.progress.copyWith(itemId: resultId),
          );
          pushedProgress++;
          continue;
        }
        conflicts++;
        if (local == null) continue;
        final resolved = await repository.resolveProgressConflict(
          userId: userId,
          local: local,
          server: result.progress.copyWith(itemId: resultId),
        );
        final record =
            await repository.getProgressRecord(userId, resultId);
        if (record != null && record.dirty) {
          retry.add(resolved);
        } else {
          await repository.applyProgressToEntry(resultId, resolved);
          pulled++;
        }
      }

      if (retry.isNotEmpty) {
        final retryResponse = await api.putProgressBatch(retry);
        final retryById = <String, ReadingProgressDto>{
          for (final entry in retry) canonicalItemId(entry.itemId): entry,
        };
        for (final result in retryResponse.results) {
          final resultId = canonicalItemId(result.itemId);
          latestServerTime =
              _latest(latestServerTime, result.progress.updatedAt);
          if (!result.conflict) {
            await repository.markProgressSynced(
              userId,
              result.progress.copyWith(itemId: resultId),
            );
            pushedProgress++;
          } else {
            conflicts++;
            final local = retryById[resultId];
            if (local != null) {
              final resolved = await repository.resolveProgressConflict(
                userId: userId,
                local: local,
                server: result.progress.copyWith(itemId: resultId),
              );
              final record =
                  await repository.getProgressRecord(userId, resultId);
              if (record == null || !record.dirty) {
                await repository.applyProgressToEntry(resultId, resolved);
                pulled++;
              }
            }
          }
        }
      }
    }

    final pendingBlobs = await repository.pendingBlobs(userId);
    for (final chunk in _chunks(pendingBlobs, 100)) {
      final entries = chunk.map(repository.blobToDto).toList();
      final response = await api.putBlobBatch(entries);
      final localById = <String, ClientDataBlobDto>{
        for (final entry in entries) canonicalItemId(entry.itemId): entry,
      };
      final retry = <ClientDataBlobDto>[];
      for (final result in response.results) {
        final resultId = canonicalItemId(result.itemId);
        latestServerTime =
            _latest(latestServerTime, result.blob.serverUpdatedAt);
        final local = localById[resultId];
        if (!result.conflict) {
          await repository.markBlobSynced(
            userId,
            result.blob.copyWith(itemId: resultId),
          );
          pushedBlobs++;
          continue;
        }
        conflicts++;
        if (local == null) continue;
        final resolved = await repository.resolveBlobConflict(
          userId: userId,
          local: local,
          server: result.blob.copyWith(itemId: resultId),
        );
        final record = (await repository.pendingBlobs(
          userId,
          itemId: resultId,
        ))
            .isNotEmpty;
        if (record) {
          retry.add(resolved);
        } else {
          pulled++;
        }
      }

      if (retry.isNotEmpty) {
        final retryResponse = await api.putBlobBatch(retry);
        final retryById = <String, ClientDataBlobDto>{
          for (final entry in retry) canonicalItemId(entry.itemId): entry,
        };
        for (final result in retryResponse.results) {
          final resultId = canonicalItemId(result.itemId);
          latestServerTime =
              _latest(latestServerTime, result.blob.serverUpdatedAt);
          if (!result.conflict) {
            await repository.markBlobSynced(
              userId,
              result.blob.copyWith(itemId: resultId),
            );
            pushedBlobs++;
          } else {
            conflicts++;
            final local = retryById[resultId];
            if (local != null) {
              final resolved = await repository.resolveBlobConflict(
                userId: userId,
                local: local,
                server: result.blob.copyWith(itemId: resultId),
              );
              final pending = await repository.pendingBlobs(
                userId,
                itemId: resultId,
              );
              if (pending.isEmpty) pulled++;
              // resolved remains dirty if still different from server.
              assert(resolved.itemId == resultId);
            }
          }
        }
      }
    }

    return ReadingSyncSummary(
      serverTime: latestServerTime ?? _clock(),
      pushedProgress: pushedProgress,
      pushedBlobs: pushedBlobs,
      conflicts: conflicts,
      pulled: pulled,
    );
  }

  /// Pulls remote state for [itemId] and pushes any pending local changes.
  Future<ReadingSyncSummary> syncBook({
    required String userId,
    required String itemId,
  }) async {
    final canonical = canonicalItemId(itemId);
    var pushedProgress = 0;
    var pushedBlobs = 0;
    var conflicts = 0;
    var pulled = 0;
    DateTime? latestServerTime;

    final remoteProgress = await api.getProgress(canonical);
    final localRecord = await repository.getProgressRecord(userId, canonical);
    if (localRecord != null && localRecord.dirty) {
      var localDto = repository.progressToDto(localRecord);
      var settled = false;
      for (var attempt = 0; attempt < 3; attempt++) {
        final result = await api.putProgress(localDto);
        latestServerTime = _latest(latestServerTime, result.progress.updatedAt);
        if (!result.conflict) {
          final synced = await repository.markProgressSynced(
            userId,
            result.progress.copyWith(itemId: canonical),
          );
          await repository.applyProgressToEntry(canonical, synced);
          pushedProgress++;
          settled = true;
          break;
        }
        conflicts++;
        final resolved = await repository.resolveProgressConflict(
          userId: userId,
          local: localDto,
          server: result.progress.copyWith(itemId: canonical),
        );
        final current = await repository.getProgressRecord(userId, canonical);
        if (current == null || !current.dirty) {
          await repository.applyProgressToEntry(canonical, resolved);
          pulled++;
          settled = true;
          break;
        }
        localDto = resolved;
      }

      // Leave the row dirty for a future retry if it could not be settled.
      assert(settled || localDto.itemId == canonical);
    } else if (remoteProgress != null) {
      final synced = await repository.markProgressSynced(
        userId,
        remoteProgress.copyWith(itemId: canonical),
      );
      await repository.applyProgressToEntry(canonical, synced);
      pulled++;
      latestServerTime = _latest(latestServerTime, remoteProgress.updatedAt);
    }

    final remoteBlob = await api.getBlob(canonical);
    final pendingBlobRecords =
        await repository.pendingBlobs(userId, itemId: canonical);
    final localBlob = await repository.getBlob(userId, canonical);
    if (pendingBlobRecords.isNotEmpty && localBlob != null) {
      var localDto = localBlob;
      for (var attempt = 0; attempt < 3; attempt++) {
        final result = await api.putBlob(localDto);
        latestServerTime =
            _latest(latestServerTime, result.blob.serverUpdatedAt);
        if (!result.conflict) {
          await repository.markBlobSynced(
            userId,
            result.blob.copyWith(itemId: canonical),
          );
          pushedBlobs++;
          break;
        }
        conflicts++;
        final resolved = await repository.resolveBlobConflict(
          userId: userId,
          local: localDto,
          server: result.blob.copyWith(itemId: canonical),
        );
        final stillDirty = (await repository.pendingBlobs(
          userId,
          itemId: canonical,
        ))
            .isNotEmpty;
        if (!stillDirty) {
          pulled++;
          break;
        }
        localDto = resolved;
      }
    } else if (remoteBlob != null) {
      await repository.markBlobSynced(
        userId,
        remoteBlob.copyWith(itemId: canonical),
      );
      pulled++;
      latestServerTime = _latest(latestServerTime, remoteBlob.serverUpdatedAt);
    }

    return ReadingSyncSummary(
      serverTime: latestServerTime ?? _clock(),
      pushedProgress: pushedProgress,
      pushedBlobs: pushedBlobs,
      conflicts: conflicts,
      pulled: pulled,
    );
  }

  DateTime? _latest(DateTime? current, DateTime candidate) {
    final utc = candidate.toUtc();
    if (current == null || utc.isAfter(current)) return utc;
    return current;
  }

  Iterable<List<T>> _chunks<T>(List<T> items, int size) sync* {
    for (var start = 0; start < items.length; start += size) {
      final end = start + size < items.length ? start + size : items.length;
      yield items.sublist(start, end);
    }
  }
}

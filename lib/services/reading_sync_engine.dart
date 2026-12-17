// Offline-first synchronization engine for reading progress and opaque client
// data blobs against the Jellybris plugin (E6-T6).
//
// Pulls remote state when a book opens, pushes pending local changes (single
// and batch endpoints) and merges 409 conflicts without losing data.

import 'package:jellybris/models/favorite_dto.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/reading_sync_repository.dart';
import 'package:jellybris/utils/item_id.dart';

class ReadingSyncSummary {
  final DateTime serverTime;
  final int pushedProgress;
  final int pushedBlobs;
  final int pushedFavorites;
  final int conflicts;
  final int pulled;
  final int pulledFavorites;

  const ReadingSyncSummary({
    required this.serverTime,
    this.pushedProgress = 0,
    this.pushedBlobs = 0,
    this.pushedFavorites = 0,
    this.conflicts = 0,
    this.pulled = 0,
    this.pulledFavorites = 0,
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
        final record = await repository.getProgressRecord(userId, resultId);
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

    // Pull every remote progress record so books started on another device
    // appear in "Continue reading" even before they are opened here.
    try {
      final remoteProgress = await api.getAllProgress();
      for (final item in remoteProgress) {
        final resultId = canonicalItemId(item.itemId);
        latestServerTime = _latest(latestServerTime, item.updatedAt);
        final local = await repository.getProgressRecord(userId, resultId);
        if (local != null && local.dirty) continue;
        if (local != null && local.revision >= item.revision) continue;
        final synced = await repository.markProgressSynced(
          userId,
          item.copyWith(itemId: resultId),
        );
        await repository.applyProgressToEntry(resultId, synced);
        pulled++;
      }
    } on AnnotationApiException catch (error) {
      if (!_optionalSyncUnsupported(error)) rethrow;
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

    final favoriteSummary = await _syncPendingFavorites(userId);
    if (favoriteSummary.serverTime != null) {
      latestServerTime = _latest(latestServerTime, favoriteSummary.serverTime!);
    }

    return ReadingSyncSummary(
      serverTime: latestServerTime ?? _clock(),
      pushedProgress: pushedProgress,
      pushedBlobs: pushedBlobs,
      pushedFavorites: favoriteSummary.pushed,
      conflicts: conflicts + favoriteSummary.conflicts,
      pulled: pulled,
      pulledFavorites: favoriteSummary.pulled,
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

    var pushedFavorites = 0;
    var pulledFavorites = 0;
    try {
      await repository.seedFavoritesFromEntries(userId);
      var localFavorite = await repository.getFavoriteRecord(userId, canonical);
      if (localFavorite != null && localFavorite.dirty) {
        var localDto = repository.favoriteToDto(localFavorite);
        for (var attempt = 0; attempt < 3; attempt++) {
          final result = await api.putFavorite(localDto);
          latestServerTime =
              _latest(latestServerTime, result.favorite.serverUpdatedAt);
          if (!result.conflict) {
            final synced = await repository.markFavoriteSynced(
              userId,
              result.favorite.copyWith(itemId: canonical),
            );
            await repository.applyFavoriteToEntry(canonical, synced.isFavorite);
            pushedFavorites++;
            break;
          }
          conflicts++;
          final resolved = await repository.resolveFavoriteConflict(
            userId: userId,
            local: localDto,
            server: result.favorite.copyWith(itemId: canonical),
          );
          localFavorite = await repository.getFavoriteRecord(userId, canonical);
          if (localFavorite == null || !localFavorite.dirty) {
            await repository.applyFavoriteToEntry(
              canonical,
              resolved.isFavorite,
            );
            pulledFavorites++;
            break;
          }
          localDto = resolved;
        }
      } else {
        final remoteFavorite = await api.getFavorite(canonical);
        if (remoteFavorite != null) {
          final synced = await repository.markFavoriteSynced(
            userId,
            remoteFavorite.copyWith(itemId: canonical),
          );
          await repository.applyFavoriteToEntry(canonical, synced.isFavorite);
          pulledFavorites++;
          latestServerTime =
              _latest(latestServerTime, remoteFavorite.serverUpdatedAt);
        }
      }
    } on AnnotationApiException catch (error) {
      if (!_optionalSyncUnsupported(error)) rethrow;
    }

    return ReadingSyncSummary(
      serverTime: latestServerTime ?? _clock(),
      pushedProgress: pushedProgress,
      pushedBlobs: pushedBlobs,
      pushedFavorites: pushedFavorites,
      conflicts: conflicts,
      pulled: pulled,
      pulledFavorites: pulledFavorites,
    );
  }

  Future<
      ({
        int pushed,
        int pulled,
        int conflicts,
        DateTime? serverTime,
      })> _syncPendingFavorites(String userId) async {
    var pushed = 0;
    var pulled = 0;
    var conflicts = 0;
    DateTime? latest;
    try {
      await repository.seedFavoritesFromEntries(userId);
      final pending = await repository.pendingFavorites(userId);
      for (final chunk in _chunks(pending, 100)) {
        final entries = chunk.map(repository.favoriteToDto).toList();
        final response = await api.putFavoriteBatch(entries);
        final localById = <String, FavoriteDto>{
          for (final entry in entries) canonicalItemId(entry.itemId): entry,
        };
        final retry = <FavoriteDto>[];
        for (final result in response.results) {
          final resultId = canonicalItemId(result.itemId);
          latest = _latest(latest, result.favorite.serverUpdatedAt);
          final local = localById[resultId];
          final serverFavorite = result.favorite.copyWith(itemId: resultId);
          if (!result.conflict) {
            await repository.markFavoriteSynced(userId, serverFavorite);
            await repository.applyFavoriteToEntry(
              resultId,
              serverFavorite.isFavorite,
            );
            pushed++;
            continue;
          }
          conflicts++;
          if (local == null) continue;
          final resolved = await repository.resolveFavoriteConflict(
            userId: userId,
            local: local,
            server: serverFavorite,
          );
          final stillDirty = (await repository.pendingFavorites(
            userId,
            itemId: resultId,
          ))
              .isNotEmpty;
          if (stillDirty) {
            retry.add(resolved);
          } else {
            await repository.applyFavoriteToEntry(
              resultId,
              resolved.isFavorite,
            );
            pulled++;
          }
        }

        if (retry.isNotEmpty) {
          final retryResponse = await api.putFavoriteBatch(retry);
          final retryById = <String, FavoriteDto>{
            for (final entry in retry) canonicalItemId(entry.itemId): entry,
          };
          for (final result in retryResponse.results) {
            final resultId = canonicalItemId(result.itemId);
            latest = _latest(latest, result.favorite.serverUpdatedAt);
            final serverFavorite = result.favorite.copyWith(itemId: resultId);
            if (!result.conflict) {
              await repository.markFavoriteSynced(userId, serverFavorite);
              await repository.applyFavoriteToEntry(
                resultId,
                serverFavorite.isFavorite,
              );
              pushed++;
            } else {
              conflicts++;
              final local = retryById[resultId];
              if (local != null) {
                final resolved = await repository.resolveFavoriteConflict(
                  userId: userId,
                  local: local,
                  server: serverFavorite,
                );
                final pending = await repository.pendingFavorites(
                  userId,
                  itemId: resultId,
                );
                if (pending.isEmpty) {
                  await repository.applyFavoriteToEntry(
                    resultId,
                    resolved.isFavorite,
                  );
                  pulled++;
                }
              }
            }
          }
        }
      }

      final remote = await api.getFavorites();
      for (final item in remote) {
        final resultId = canonicalItemId(item.itemId);
        latest = _latest(latest, item.serverUpdatedAt);
        final local = await repository.getFavoriteRecord(userId, resultId);
        if (local != null && local.dirty) continue;
        final changed = local == null || local.isFavorite != item.isFavorite;
        final synced = await repository.markFavoriteSynced(
          userId,
          item.copyWith(itemId: resultId),
        );
        await repository.applyFavoriteToEntry(resultId, synced.isFavorite);
        if (changed) pulled++;
      }
    } on AnnotationApiException catch (error) {
      if (!_optionalSyncUnsupported(error)) rethrow;
    }
    return (
      pushed: pushed,
      pulled: pulled,
      conflicts: conflicts,
      serverTime: latest,
    );
  }

  bool _optionalSyncUnsupported(AnnotationApiException error) =>
      error.kind == AnnotationApiErrorKind.pluginUnavailable ||
      error.kind == AnnotationApiErrorKind.notFound ||
      error.kind == AnnotationApiErrorKind.invalidResponse ||
      (error.kind == AnnotationApiErrorKind.serverError &&
          error.errorCode == 'module_disabled');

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

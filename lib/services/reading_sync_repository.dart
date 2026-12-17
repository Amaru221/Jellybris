// Local-first Isar repository for reading progress and opaque client data blobs
// (Etapa 6 / E6-T6). Writes are local and mark rows dirty so they can be
// uploaded later by the reading sync engine.

import 'dart:convert';

import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_dto.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/services/reading_sync_merge.dart';
import 'package:jellybris/utils/item_id.dart';

class ReadingSyncRepository {
  ReadingSyncRepository(
    this._isar, {
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final Isar _isar;
  final DateTime Function() _clock;

  String _key(String userId, String itemId) =>
      '$userId|${canonicalItemId(itemId)}';

  /// Collapses rows written with legacy non-canonical item ids (for example a
  /// compact 32-hex Jellyfin id) into the canonical dashed GUID row used by
  /// the plugin. Without this, a pending compact row survives forever next to
  /// the clean canonical row returned by the server. Local dirty content and
  /// the newest progress are preserved.
  Future<void> migrateLegacyItemIds(String userId) async {
    final progressRows = await _isar.readingProgressLocals
        .filter()
        .userIdEqualTo(userId)
        .findAll();
    for (final legacy in progressRows) {
      final canonical = canonicalItemId(legacy.itemId);
      if (canonical == legacy.itemId) continue;
      final targetKey = _key(userId, canonical);
      final target = await _isar.readingProgressLocals
          .where()
          .localKeyEqualTo(targetKey)
          .findFirst();
      final oldKey = legacy.localKey;
      if (target == null) {
        legacy
          ..localKey = targetKey
          ..itemId = canonical;
        await _isar.writeTxn(() => _isar.readingProgressLocals.put(legacy));
        continue;
      }
      if (target.isarId == legacy.isarId) continue;
      final legacyPreferred = legacy.dirty &&
          (!target.dirty || legacy.updatedAt.isAfter(target.updatedAt));
      final source = legacyPreferred ? legacy : target;
      final merged = ReadingProgressLocal(
        isarId: target.isarId,
        localKey: targetKey,
        userId: userId,
        itemId: canonical,
        percentage: source.percentage,
        position: source.position,
        isFinished: source.isFinished,
        currentPage: source.currentPage,
        totalPages: source.totalPages,
        chapterIndex: source.chapterIndex,
        chapterTitle: source.chapterTitle,
        pageInChapter: source.pageInChapter,
        totalPagesInChapter: source.totalPagesInChapter,
        deviceId: source.deviceId,
        lastReadAt: _latestDate(legacy.lastReadAt, target.lastReadAt),
        updatedAt: legacy.updatedAt.isAfter(target.updatedAt)
            ? legacy.updatedAt
            : target.updatedAt,
        revision: target.revision != 0 ? target.revision : legacy.revision,
        dirty: legacy.dirty || target.dirty,
        lastSyncedAt: _latestDate(legacy.lastSyncedAt, target.lastSyncedAt),
        conflict: legacy.conflict || target.conflict,
      );
      await _isar.writeTxn(() async {
        await _isar.readingProgressLocals.put(merged);
        if (legacy.isarId != target.isarId && oldKey != targetKey) {
          await _isar.readingProgressLocals.delete(legacy.isarId);
        }
      });
    }

    final blobRows = await _isar.clientDataBlobLocals
        .filter()
        .userIdEqualTo(userId)
        .findAll();
    for (final legacy in blobRows) {
      final canonical = canonicalItemId(legacy.itemId);
      if (canonical == legacy.itemId) continue;
      final targetKey = _key(userId, canonical);
      final target = await _isar.clientDataBlobLocals
          .where()
          .localKeyEqualTo(targetKey)
          .findFirst();
      if (target == null) {
        legacy
          ..localKey = targetKey
          ..itemId = canonical;
        await _isar.writeTxn(() => _isar.clientDataBlobLocals.put(legacy));
        continue;
      }
      if (target.isarId == legacy.isarId) continue;
      final legacyPreferred = legacy.dirty &&
          (!target.dirty || legacy.updatedAt.isAfter(target.updatedAt));
      final source = legacyPreferred ? legacy : target;
      final merged = ClientDataBlobLocal(
        isarId: target.isarId,
        localKey: targetKey,
        userId: userId,
        itemId: canonical,
        dataJson: source.dataJson,
        deviceId: source.deviceId,
        updatedAt: legacy.updatedAt.isAfter(target.updatedAt)
            ? legacy.updatedAt
            : target.updatedAt,
        serverUpdatedAt: target.serverUpdatedAt.isAfter(legacy.serverUpdatedAt)
            ? target.serverUpdatedAt
            : legacy.serverUpdatedAt,
        revision: target.revision != 0 ? target.revision : legacy.revision,
        dirty: legacy.dirty || target.dirty,
        lastSyncedAt: _latestDate(legacy.lastSyncedAt, target.lastSyncedAt),
        conflict: legacy.conflict || target.conflict,
      );
      await _isar.writeTxn(() async {
        await _isar.clientDataBlobLocals.put(merged);
        await _isar.clientDataBlobLocals.delete(legacy.isarId);
      });
    }
  }

  static DateTime? _latestDate(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.isAfter(b) ? a : b;
  }

  // -------------------------------------------------------------------------
  // Reading progress
  // -------------------------------------------------------------------------

  Future<ReadingProgressDto?> getProgress(String userId, String itemId) async {
    final local = await _isar.readingProgressLocals
        .where()
        .localKeyEqualTo(_key(userId, itemId))
        .findFirst();
    return local == null ? null : progressToDto(local);
  }

  Future<ReadingProgressLocal?> getProgressRecord(
    String userId,
    String itemId,
  ) =>
      _isar.readingProgressLocals
          .where()
          .localKeyEqualTo(_key(userId, itemId))
          .findFirst();

  Future<List<ReadingProgressLocal>> pendingProgress(
    String userId, {
    String? itemId,
    int? limit,
  }) async {
    final pending = await _isar.readingProgressLocals
        .filter()
        .userIdEqualTo(userId)
        .and()
        .dirtyEqualTo(true)
        .sortByUpdatedAt()
        .findAll();
    final filtered = itemId == null
        ? pending
        : pending.where((p) => sameItemId(p.itemId, itemId)).toList();
    if (limit != null && filtered.length > limit) {
      return filtered.sublist(0, limit);
    }
    return filtered;
  }

  Future<int> pendingProgressCount(String userId, {String? itemId}) async =>
      (await pendingProgress(userId, itemId: itemId)).length;

  Future<ReadingProgressDto> saveLocalProgress({
    required String userId,
    required ReadingProgressDto progress,
    String? deviceId,
    DateTime? lastReadAt,
    bool dirty = true,
    bool conflict = false,
  }) async {
    final canonicalId = canonicalItemId(progress.itemId);
    final existing = await getProgressRecord(userId, canonicalId);
    final now = _clock();
    final local = ReadingProgressLocal(
      isarId: existing?.isarId ?? Isar.autoIncrement,
      localKey: _key(userId, canonicalId),
      userId: userId,
      itemId: canonicalId,
      percentage: progress.percentage.clamp(0.0, 100.0).toDouble(),
      position: progress.position,
      isFinished: progress.isFinished,
      currentPage: progress.currentPage,
      totalPages: progress.totalPages,
      chapterIndex: progress.chapterIndex,
      chapterTitle: progress.chapterTitle,
      pageInChapter: progress.pageInChapter,
      totalPagesInChapter: progress.totalPagesInChapter,
      deviceId: deviceId ?? progress.deviceId,
      lastReadAt:
          (lastReadAt ?? progress.lastReadAt ?? existing?.lastReadAt)?.toUtc(),
      updatedAt: progress.updatedAt.toUtc(),
      revision: progress.revision,
      dirty: dirty,
      lastSyncedAt: dirty ? existing?.lastSyncedAt : now,
      conflict: conflict,
    );
    await _isar.writeTxn(() => _isar.readingProgressLocals.put(local));
    return progressToDto(local);
  }

  Future<ReadingProgressDto> markProgressSynced(
    String userId,
    ReadingProgressDto server,
  ) async {
    final saved = await saveLocalProgress(
      userId: userId,
      progress: server,
      dirty: false,
      conflict: false,
    );
    return saved;
  }

  /// Resolves a 409 progress conflict. Returns the merged DTO and persists it:
  /// clean when it equals the server state, or dirty (for retry upload) when
  /// local-only progress was preserved.
  Future<ReadingProgressDto> resolveProgressConflict({
    required String userId,
    required ReadingProgressDto local,
    required ReadingProgressDto server,
  }) async {
    final merged = mergeProgressConflict(local, server, _clock());
    if (_sameProgressContent(merged, server)) {
      final clean = await markProgressSynced(
        userId,
        server.copyWith(
          lastReadAt: merged.lastReadAt,
          clearLastReadAt: merged.lastReadAt == null,
        ),
      );
      return clean;
    }
    return saveLocalProgress(
      userId: userId,
      progress: merged,
      dirty: true,
      conflict: true,
    );
  }

  // -------------------------------------------------------------------------
  // Client data blobs
  // -------------------------------------------------------------------------

  Future<ClientDataBlobDto?> getBlob(String userId, String itemId) async {
    final local = await _isar.clientDataBlobLocals
        .where()
        .localKeyEqualTo(_key(userId, itemId))
        .findFirst();
    return local == null ? null : blobToDto(local);
  }

  Future<List<ClientDataBlobLocal>> pendingBlobs(
    String userId, {
    String? itemId,
    int? limit,
  }) async {
    final pending = await _isar.clientDataBlobLocals
        .filter()
        .userIdEqualTo(userId)
        .and()
        .dirtyEqualTo(true)
        .sortByUpdatedAt()
        .findAll();
    final filtered = itemId == null
        ? pending
        : pending.where((b) => sameItemId(b.itemId, itemId)).toList();
    if (limit != null && filtered.length > limit) {
      return filtered.sublist(0, limit);
    }
    return filtered;
  }

  Future<int> pendingBlobCount(String userId, {String? itemId}) async =>
      (await pendingBlobs(userId, itemId: itemId)).length;

  Future<int> pendingCount(String userId, {String? itemId}) async =>
      await pendingProgressCount(userId, itemId: itemId) +
      await pendingBlobCount(userId, itemId: itemId) +
      await pendingFavoriteCount(userId, itemId: itemId);

  // -------------------------------------------------------------------------
  // Favorites
  // -------------------------------------------------------------------------

  /// Creates dirty local favorite rows for entries already marked as favorite
  /// before the plugin favorites module existed, so they are uploaded on the
  /// next sync. Existing local rows (clean or dirty) are left untouched.
  Future<int> seedFavoritesFromEntries(String userId) async {
    final entries = await _isar.entrys
        .filter()
        .not()
        .typeEqualTo(EntryType.folder)
        .and()
        .isFavoritedEqualTo(true)
        .findAll();
    if (entries.isEmpty) return 0;
    final existing =
        await _isar.favoriteLocals.filter().userIdEqualTo(userId).findAll();
    final knownKeys = existing.map((f) => f.localKey).toSet();
    final now = _clock().toUtc();
    final created = <FavoriteLocal>[];
    for (final entry in entries) {
      final canonical = canonicalItemId(entry.id);
      final key = _key(userId, canonical);
      if (knownKeys.contains(key)) continue;
      knownKeys.add(key);
      created.add(FavoriteLocal(
        localKey: key,
        userId: userId,
        itemId: canonical,
        isFavorite: true,
        deviceId: '',
        updatedAt: now,
        serverUpdatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        revision: 0,
        dirty: true,
      ));
    }
    if (created.isNotEmpty) {
      await _isar.writeTxn(() => _isar.favoriteLocals.putAll(created));
    }
    return created.length;
  }

  Future<FavoriteLocal?> getFavoriteRecord(String userId, String itemId) =>
      _isar.favoriteLocals
          .where()
          .localKeyEqualTo(_key(userId, itemId))
          .findFirst();

  Future<FavoriteDto?> getFavorite(String userId, String itemId) async {
    final local = await getFavoriteRecord(userId, itemId);
    return local == null ? null : favoriteToDto(local);
  }

  Future<List<FavoriteLocal>> pendingFavorites(
    String userId, {
    String? itemId,
    int? limit,
  }) async {
    final pending = await _isar.favoriteLocals
        .filter()
        .userIdEqualTo(userId)
        .and()
        .dirtyEqualTo(true)
        .sortByUpdatedAt()
        .findAll();
    final filtered = itemId == null
        ? pending
        : pending.where((f) => sameItemId(f.itemId, itemId)).toList();
    if (limit != null && filtered.length > limit) {
      return filtered.sublist(0, limit);
    }
    return filtered;
  }

  Future<int> pendingFavoriteCount(String userId, {String? itemId}) async =>
      (await pendingFavorites(userId, itemId: itemId)).length;

  Future<FavoriteDto> saveLocalFavorite({
    required String userId,
    required FavoriteDto favorite,
    String? deviceId,
    bool dirty = true,
    bool conflict = false,
  }) async {
    final canonicalId = canonicalItemId(favorite.itemId);
    final existing = await getFavoriteRecord(userId, canonicalId);
    final now = _clock();
    final local = FavoriteLocal(
      isarId: existing?.isarId ?? Isar.autoIncrement,
      localKey: _key(userId, canonicalId),
      userId: userId,
      itemId: canonicalId,
      isFavorite: favorite.isFavorite,
      deviceId: deviceId ?? favorite.deviceId,
      updatedAt: favorite.updatedAt.toUtc(),
      serverUpdatedAt: favorite.serverUpdatedAt.toUtc(),
      revision: favorite.revision,
      dirty: dirty,
      lastSyncedAt: dirty ? existing?.lastSyncedAt : now,
      conflict: conflict,
    );
    await _isar.writeTxn(() => _isar.favoriteLocals.put(local));
    return favoriteToDto(local);
  }

  Future<FavoriteDto> markFavoriteSynced(
    String userId,
    FavoriteDto server,
  ) =>
      saveLocalFavorite(
        userId: userId,
        favorite: server,
        dirty: false,
        conflict: false,
      );

  Future<FavoriteDto> resolveFavoriteConflict({
    required String userId,
    required FavoriteDto local,
    required FavoriteDto server,
  }) async {
    if (local.updatedAt.isAfter(server.updatedAt)) {
      return saveLocalFavorite(
        userId: userId,
        favorite: local,
        dirty: true,
        conflict: true,
      );
    }
    return markFavoriteSynced(userId, server);
  }

  /// Applies a synced favorite state to the local library Entry so the
  /// favorites filter and card badges update immediately.
  Future<void> applyFavoriteToEntry(String itemId, bool isFavorite) async {
    final canonical = canonicalItemId(itemId);
    final compact = compactItemId(canonical);
    var entry = await _isar.entrys.where().idEqualTo(canonical).findFirst();
    if (entry == null && compact != canonical) {
      entry = await _isar.entrys.where().idEqualTo(compact).findFirst();
    }
    entry ??= await _isar.entrys.where().idEqualTo(itemId).findFirst();
    final target = entry;
    if (target == null) return;
    target.isFavorited = isFavorite;
    await _isar.writeTxn(() => _isar.entrys.put(target));
  }

  FavoriteDto favoriteToDto(FavoriteLocal local) => FavoriteDto(
        userId: local.userId,
        itemId: local.itemId,
        isFavorite: local.isFavorite,
        deviceId: local.deviceId,
        updatedAt: local.updatedAt.toUtc(),
        serverUpdatedAt: local.serverUpdatedAt.toUtc(),
        revision: local.revision,
      );

  Future<ClientDataBlobDto> saveLocalBlob({
    required String userId,
    required ClientDataBlobDto blob,
    String? deviceId,
    DateTime? updatedAt,
    bool dirty = true,
    bool conflict = false,
  }) async {
    final canonicalId = canonicalItemId(blob.itemId);
    final existing = await _isar.clientDataBlobLocals
        .where()
        .localKeyEqualTo(_key(userId, canonicalId))
        .findFirst();
    final now = _clock();
    final local = ClientDataBlobLocal(
      isarId: existing?.isarId ?? Isar.autoIncrement,
      localKey: _key(userId, canonicalId),
      userId: userId,
      itemId: canonicalId,
      dataJson: jsonEncode(blob.data),
      deviceId: deviceId ?? blob.deviceId,
      updatedAt: (updatedAt ?? blob.updatedAt).toUtc(),
      serverUpdatedAt: blob.serverUpdatedAt.toUtc(),
      revision: blob.revision,
      dirty: dirty,
      lastSyncedAt: dirty ? existing?.lastSyncedAt : now,
      conflict: conflict,
    );
    await _isar.writeTxn(() => _isar.clientDataBlobLocals.put(local));
    return blobToDto(local);
  }

  Future<ClientDataBlobDto> markBlobSynced(
    String userId,
    ClientDataBlobDto server,
  ) async {
    return saveLocalBlob(
      userId: userId,
      blob: server,
      dirty: false,
      conflict: false,
    );
  }

  Future<ClientDataBlobDto> resolveBlobConflict({
    required String userId,
    required ClientDataBlobDto local,
    required ClientDataBlobDto server,
  }) async {
    final merged = mergeBlobConflict(local, server, _clock());
    if (jsonEncode(merged.data) == jsonEncode(server.data)) {
      return markBlobSynced(userId, server);
    }
    return saveLocalBlob(
      userId: userId,
      blob: merged,
      dirty: true,
      conflict: true,
    );
  }

  /// Applies remote progress to the local library Entry so readers resume at
  /// the synced position the next time the book opens.
  Future<void> applyProgressToEntry(
    String itemId,
    ReadingProgressDto progress,
  ) async {
    final canonical = canonicalItemId(itemId);
    final compact = compactItemId(canonical);
    var entry = await _isar.entrys.where().idEqualTo(canonical).findFirst();
    if (entry == null && compact != canonical) {
      entry = await _isar.entrys.where().idEqualTo(compact).findFirst();
    }
    entry ??= await _isar.entrys.where().idEqualTo(itemId).findFirst();
    final target = entry;
    if (target == null) return;
    target.progress = progress.percentage.clamp(0.0, 100.0).toDouble();
    if (progress.position.isNotEmpty) {
      target.epubCfi = progress.position;
      if (target.type == EntryType.audiobook &&
          progress.totalPages == 0 &&
          progress.currentPage == 0) {
        final savedMs = int.tryParse(progress.position);
        if (savedMs != null && savedMs > 0) {
          target.pageNum = savedMs;
        }
      }
    }
    if (progress.totalPages > 0 || progress.currentPage > 0) {
      target.pageNum = progress.currentPage;
    }
    await _isar.writeTxn(() => _isar.entrys.put(target));
  }

  ReadingProgressDto progressToDto(ReadingProgressLocal local) =>
      ReadingProgressDto(
        userId: local.userId,
        itemId: local.itemId,
        percentage: local.percentage,
        position: local.position,
        isFinished: local.isFinished,
        currentPage: local.currentPage,
        totalPages: local.totalPages,
        chapterIndex: local.chapterIndex,
        chapterTitle: local.chapterTitle,
        pageInChapter: local.pageInChapter,
        totalPagesInChapter: local.totalPagesInChapter,
        deviceId: local.deviceId,
        lastReadAt: local.lastReadAt?.toUtc(),
        updatedAt: local.updatedAt.toUtc(),
        revision: local.revision,
      );

  ClientDataBlobDto blobToDto(ClientDataBlobLocal local) => ClientDataBlobDto(
        userId: local.userId,
        itemId: local.itemId,
        data: jsonDecode(local.dataJson),
        deviceId: local.deviceId,
        updatedAt: local.updatedAt.toUtc(),
        serverUpdatedAt: local.serverUpdatedAt.toUtc(),
        revision: local.revision,
      );

  bool _sameProgressContent(ReadingProgressDto a, ReadingProgressDto b) =>
      a.percentage == b.percentage &&
      a.position == b.position &&
      a.isFinished == b.isFinished &&
      a.currentPage == b.currentPage &&
      a.totalPages == b.totalPages &&
      a.chapterIndex == b.chapterIndex &&
      a.chapterTitle == b.chapterTitle &&
      a.pageInChapter == b.pageInChapter &&
      a.totalPagesInChapter == b.totalPagesInChapter;
}

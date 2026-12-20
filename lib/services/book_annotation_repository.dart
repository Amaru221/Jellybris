// Offline-first local repository for book annotations (highlights, notes and
// bookmarks) backed by Isar.
//
// All operations are local and work without a Jellyfin server. Every local
// write marks the annotation as dirty so it can be uploaded later by the
// sync engine (Etapa 4). Deletions are soft deletes (tombstones) that keep the
// record until the server confirms the removal.

import 'dart:async';

import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/annotation_search.dart';
import 'package:jellybris/utils/annotation_id.dart';
import 'package:jellybris/utils/annotation_sync_status.dart';
import 'package:jellybris/utils/item_id.dart';

/// How a book query should order its annotations.
enum AnnotationSort { createdAt, updatedAt, page }

class BookAnnotationRepository {
  BookAnnotationRepository(
    this._isar, {
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final Isar _isar;
  final DateTime Function() _clock;

  // -------------------------------------------------------------------------
  // Queries
  // -------------------------------------------------------------------------

  Future<BookAnnotation?> getById(String id) =>
      _isar.bookAnnotations.where().idEqualTo(id).findFirst();

  /// Returns the annotations of one book for [userId], newest created last.
  /// Deleted annotations (tombstones) are excluded unless [includeDeleted].
  Future<List<BookAnnotation>> listForBook({
    required String itemId,
    required String userId,
    Set<String>? formats,
    AnnotationKind? kind,
    bool includeDeleted = false,
    DateTime? updatedSince,
    AnnotationSort sort = AnnotationSort.createdAt,
  }) async {
    final stored = await _isar.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .findAll();
    final result = stored.where((annotation) {
      if (!sameItemId(annotation.itemId, itemId)) return false;
      if (!includeDeleted && annotation.deletedAt != null) return false;
      if (formats != null && !formats.contains(annotation.format)) {
        return false;
      }
      if (kind != null && annotation.kind != kind) return false;
      if (updatedSince != null && !annotation.updatedAt.isAfter(updatedSince)) {
        return false;
      }
      return true;
    }).toList();
    result.sort((a, b) {
      switch (sort) {
        case AnnotationSort.createdAt:
          return a.createdAt.compareTo(b.createdAt);
        case AnnotationSort.updatedAt:
          return a.updatedAt.compareTo(b.updatedAt);
        case AnnotationSort.page:
          final pageCompare = a.page.compareTo(b.page);
          return pageCompare != 0
              ? pageCompare
              : a.createdAt.compareTo(b.createdAt);
      }
    });
    return result;
  }

  /// Global offline search over all active annotations of [userId] with
  /// filtering by text, type, color, format, date and sync status, sorting
  /// and pagination (E7-T2).
  Future<AnnotationSearchPage> searchAnnotations({
    required String userId,
    AnnotationSearchFilter filter = const AnnotationSearchFilter(),
    int offset = 0,
    int limit = 50,
  }) async {
    final safeLimit = limit <= 0 ? 50 : (limit > 200 ? 200 : limit);
    final safeOffset = offset < 0 ? 0 : offset;
    final stored = await _isar.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .and()
        .deletedAtIsNull()
        .findAll();
    final entries = await _isar.entrys.where().findAll();
    final titles = <String, String>{};
    for (final entry in entries) {
      final title = entry.title.trim();
      if (title.isEmpty) continue;
      titles[entry.id] = title;
      titles[canonicalItemId(entry.id)] = title;
    }

    final query = filter.query.trim().toLowerCase();
    final from = filter.updatedFrom?.toUtc();
    final before = filter.updatedBefore?.toUtc();
    final filtered = stored.where((annotation) {
      if (filter.kind != null && annotation.kind != filter.kind) return false;
      if (filter.color != null && annotation.color != filter.color) {
        return false;
      }
      if (filter.format != null &&
          annotation.format.toLowerCase() != filter.format!.toLowerCase()) {
        return false;
      }
      if (from != null && annotation.updatedAt.toUtc().isBefore(from)) {
        return false;
      }
      if (before != null && !annotation.updatedAt.toUtc().isBefore(before)) {
        return false;
      }
      if (filter.syncStatus != null &&
          annotationSyncStatus(annotation) != filter.syncStatus) {
        return false;
      }
      if (query.isNotEmpty) {
        final note = annotation.note.toLowerCase();
        final selected = annotation.selectedText.toLowerCase();
        final title = (titles[annotation.itemId] ??
                titles[canonicalItemId(annotation.itemId)] ??
                '')
            .toLowerCase();
        if (!note.contains(query) &&
            !selected.contains(query) &&
            !title.contains(query)) {
          return false;
        }
      }
      return true;
    }).toList();

    final sort = filter.sort;
    filtered.sort((a, b) {
      int compare;
      switch (sort) {
        case AnnotationGlobalSort.updatedNewest:
          compare = b.updatedAt.compareTo(a.updatedAt);
          break;
        case AnnotationGlobalSort.updatedOldest:
          compare = a.updatedAt.compareTo(b.updatedAt);
          break;
        case AnnotationGlobalSort.createdNewest:
          compare = b.createdAt.compareTo(a.createdAt);
          break;
        case AnnotationGlobalSort.createdOldest:
          compare = a.createdAt.compareTo(b.createdAt);
          break;
        case AnnotationGlobalSort.bookTitle:
          final titleA = titles[a.itemId] ??
              titles[canonicalItemId(a.itemId)] ??
              a.itemId;
          final titleB = titles[b.itemId] ??
              titles[canonicalItemId(b.itemId)] ??
              b.itemId;
          compare = titleA.toLowerCase().compareTo(titleB.toLowerCase());
          break;
        case AnnotationGlobalSort.page:
          compare = a.page.compareTo(b.page);
          break;
      }
      if (compare != 0) return compare;
      final updated = b.updatedAt.compareTo(a.updatedAt);
      if (updated != 0) return updated;
      return a.id.compareTo(b.id);
    });

    final total = filtered.length;
    if (safeOffset >= total) {
      return AnnotationSearchPage(
        items: const [],
        total: total,
        offset: safeOffset,
        limit: safeLimit,
        hasMore: false,
        titles: titles,
      );
    }
    final end = safeOffset + safeLimit;
    final items = filtered.sublist(
      safeOffset,
      end > total ? total : end,
    );
    final pageTitles = <String, String>{};
    for (final annotation in items) {
      final title = titles[annotation.itemId] ??
          titles[canonicalItemId(annotation.itemId)];
      if (title != null) {
        pageTitles[annotation.itemId] = title;
        pageTitles[canonicalItemId(annotation.itemId)] = title;
      }
    }
    return AnnotationSearchPage(
      items: items,
      total: total,
      offset: safeOffset,
      limit: safeLimit,
      hasMore: safeOffset + items.length < total,
      titles: pageTitles,
    );
  }

  /// Returns every annotation of [userId], optionally including tombstones.
  Future<List<BookAnnotation>> listAllForUser({
    required String userId,
    bool includeDeleted = false,
  }) async {
    final stored =
        await _isar.bookAnnotations.filter().userIdEqualTo(userId).findAll();
    final filtered = includeDeleted
        ? stored
        : stored.where((annotation) => annotation.deletedAt == null).toList();
    filtered.sort((a, b) {
      final updated = b.updatedAt.compareTo(a.updatedAt);
      if (updated != 0) return updated;
      return a.id.compareTo(b.id);
    });
    return filtered;
  }

  /// Watches the annotations of a book, re-emitting after every Isar write.
  Stream<List<BookAnnotation>> watchForBook({
    required String itemId,
    required String userId,
    Set<String>? formats,
    bool includeDeleted = false,
    AnnotationSort sort = AnnotationSort.createdAt,
  }) {
    final query = _isar.bookAnnotations.filter().userIdEqualTo(userId);
    final source = includeDeleted
        ? query.watch(fireImmediately: true)
        : query.and().deletedAtIsNull().watch(fireImmediately: true);
    return source.map((list) {
      final result = list
          .where((a) =>
              sameItemId(a.itemId, itemId) &&
              (formats == null || formats.contains(a.format)))
          .toList();
      result.sort((a, b) {
        switch (sort) {
          case AnnotationSort.createdAt:
            return a.createdAt.compareTo(b.createdAt);
          case AnnotationSort.updatedAt:
            return a.updatedAt.compareTo(b.updatedAt);
          case AnnotationSort.page:
            final pageCompare = a.page.compareTo(b.page);
            return pageCompare != 0
                ? pageCompare
                : a.createdAt.compareTo(b.createdAt);
        }
      });
      return result;
    });
  }

  /// Local changes not yet uploaded (both live annotations and tombstones),
  /// ordered by last update time. Optionally filters by [itemId].
  Future<List<BookAnnotation>> pendingChanges({
    required String userId,
    String? itemId,
    int? limit,
  }) async {
    final pending = await _isar.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .and()
        .dirtyEqualTo(true)
        .sortByUpdatedAt()
        .findAll();
    final filtered = itemId == null
        ? pending
        : pending.where((a) => sameItemId(a.itemId, itemId)).toList();
    if (limit != null && filtered.length > limit) {
      return filtered.sublist(0, limit);
    }
    return filtered;
  }

  /// Pending creations/updates only (no tombstones).
  Future<List<BookAnnotation>> pendingUpserts({
    required String userId,
    String? itemId,
  }) async {
    final pending = await pendingChanges(userId: userId, itemId: itemId);
    return pending.where((a) => a.deletedAt == null).toList();
  }

  /// Pending deletions waiting for server confirmation.
  Future<List<BookAnnotation>> pendingTombstones({
    required String userId,
    String? itemId,
  }) async {
    final pending = await pendingChanges(userId: userId, itemId: itemId);
    return pending.where((a) => a.deletedAt != null).toList();
  }

  /// All tombstones of [userId], optionally only the ones deleted before
  /// [olderThan].
  Future<List<BookAnnotation>> tombstones({
    required String userId,
    DateTime? olderThan,
  }) async {
    final deleted = await _isar.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .and()
        .deletedAtIsNotNull()
        .sortByDeletedAt()
        .findAll();
    if (olderThan == null) return deleted;
    return deleted
        .where((a) => a.deletedAt != null && a.deletedAt!.isBefore(olderThan))
        .toList();
  }

  /// Annotations modified after [since], for incremental sync pulls/pushes.
  Future<List<BookAnnotation>> changesSince({
    required String userId,
    required DateTime since,
    bool includeDeleted = true,
  }) async {
    final changed = await _isar.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .and()
        .updatedAtGreaterThan(since)
        .sortByUpdatedAt()
        .findAll();
    if (includeDeleted) return changed;
    return changed.where((a) => a.deletedAt == null).toList();
  }

  // -------------------------------------------------------------------------
  // Mutations (all local and offline)
  // -------------------------------------------------------------------------

  /// Creates or updates [annotation], marking it dirty and refreshing
  /// `updatedAt`. An existing local row with the same [BookAnnotation.id] is
  /// replaced in place.
  Future<BookAnnotation> save(BookAnnotation annotation) async {
    if (annotation.id.trim().isEmpty) {
      throw ArgumentError.value(annotation.id, 'id', 'must not be empty');
    }
    final existing = await getById(annotation.id);
    if (existing != null) {
      annotation.isarId = existing.isarId;
    }
    annotation
      ..itemId = canonicalItemId(annotation.itemId)
      ..updatedAt = _clock()
      ..dirty = true;
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.put(annotation);
    });
    try {
      unawaited(AchievementService.instance.onAnnotationsChanged());
    } catch (_) {}
    return annotation;
  }

  /// Saves several annotations in a single Isar transaction.
  Future<List<BookAnnotation>> saveAll(
      Iterable<BookAnnotation> annotations) async {
    final list = annotations.toList();
    if (list.isEmpty) return list;
    final now = _clock();
    for (final annotation in list) {
      if (annotation.id.trim().isEmpty) {
        throw ArgumentError.value(annotation.id, 'id', 'must not be empty');
      }
      final existing = await getById(annotation.id);
      if (existing != null) annotation.isarId = existing.isarId;
      annotation
        ..itemId = canonicalItemId(annotation.itemId)
        ..updatedAt = now
        ..dirty = true;
    }
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.putAll(list);
    });
    try {
      unawaited(AchievementService.instance.onAnnotationsChanged());
    } catch (_) {}
    return list;
  }

  /// Logical deletion: keeps the row as a dirty tombstone so the deletion can
  /// be propagated to the server later. Returns null when the id is unknown.
  Future<BookAnnotation?> softDelete(
    String id, {
    DateTime? deletedAt,
  }) async {
    final existing = await getById(id);
    if (existing == null) return null;
    final now = deletedAt ?? _clock();
    existing
      ..deletedAt = now
      ..updatedAt = now
      ..dirty = true;
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.put(existing);
    });
    try {
      unawaited(AchievementService.instance.onAnnotationsChanged());
    } catch (_) {}
    return existing;
  }

  /// Restores a soft-deleted annotation, marking the change as pending.
  Future<BookAnnotation?> restore(String id) async {
    final existing = await getById(id);
    if (existing == null) return null;
    if (existing.deletedAt == null) return existing;
    existing
      ..deletedAt = null
      ..updatedAt = _clock()
      ..dirty = true;
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.put(existing);
    });
    try {
      unawaited(AchievementService.instance.onAnnotationsChanged());
    } catch (_) {}
    return existing;
  }

  /// Removes the row permanently (local only; use softDelete for sync).
  Future<bool> deletePermanently(String id) async {
    final existing = await getById(id);
    if (existing == null) return false;
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.delete(existing.isarId);
    });
    try {
      unawaited(AchievementService.instance.onAnnotationsChanged());
    } catch (_) {}
    return true;
  }

  /// Marks [id] as successfully synchronized with the server.
  Future<BookAnnotation?> markSynced(
    String id, {
    required int serverRevision,
    DateTime? syncedAt,
  }) async {
    final existing = await getById(id);
    if (existing == null) return null;
    existing
      ..dirty = false
      ..conflict = false
      ..lastSyncedAt = syncedAt ?? _clock()
      ..serverRevision = serverRevision;
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.put(existing);
    });
    return existing;
  }

  /// Updates the `conflict` flag of [id] without changing its dirty state.
  Future<BookAnnotation?> setConflictFlag(String id, bool conflict) async {
    final existing = await getById(id);
    if (existing == null) return null;
    existing.conflict = conflict;
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.put(existing);
    });
    return existing;
  }

  /// Ensures a pending local annotation has a valid UUID identifier before it
  /// is sent to the plugin. Legacy IDs such as `ann-...` are replaced in place
  /// while preserving the Isar row and its sync metadata.
  Future<BookAnnotation> ensureSyncableId(
    BookAnnotation annotation, {
    String Function()? idGenerator,
  }) async {
    if (isValidAnnotationUuid(annotation.id)) return annotation;
    final generate = idGenerator ?? newAnnotationId;
    var newId = generate();
    for (var attempt = 0; attempt < 10; attempt++) {
      if (await getById(newId) == null) break;
      newId = generate();
    }
    annotation
      ..id = newId
      ..itemId = canonicalItemId(annotation.itemId);
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.put(annotation);
    });
    return annotation;
  }

  /// Applies a server-returned annotation version to the local store.
  ///
  /// Existing rows keep their local Isar id; new rows (including remote
  /// tombstones) are inserted. The stored row is marked clean/synced with the
  /// server revision and [syncedAt] (or the repository clock).
  Future<BookAnnotation> applyRemote(
    BookAnnotation remote, {
    DateTime? syncedAt,
  }) async {
    final existing = await getById(remote.id);
    final stored = BookAnnotation(
      isarId: existing?.isarId ?? Isar.autoIncrement,
      id: remote.id,
      itemId: canonicalItemId(remote.itemId),
      userId: remote.userId,
      kind: remote.kind,
      format: remote.format,
      cfiStart: remote.cfiStart,
      cfiEnd: remote.cfiEnd,
      page: remote.page,
      rects: List<double>.of(remote.rects),
      selectedText: remote.selectedText,
      note: remote.note,
      color: remote.color,
      createdAt: remote.createdAt,
      updatedAt: remote.updatedAt,
      deletedAt: remote.deletedAt,
      dirty: false,
      conflict: false,
      lastSyncedAt: syncedAt ?? _clock(),
      serverRevision: remote.serverRevision,
    );
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations.put(stored);
    });
    return stored;
  }

  /// Rewrites legacy non-canonical item ids (e.g. compact 32-hex) on local
  /// annotations so queries, pushes and server echoes always share one shape.
  Future<void> migrateLegacyItemIds(String userId) async {
    final rows = await _isar.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .findAll();
    final changed = <BookAnnotation>[];
    for (final row in rows) {
      final canonical = canonicalItemId(row.itemId);
      if (canonical == row.itemId) continue;
      row.itemId = canonical;
      changed.add(row);
    }
    if (changed.isEmpty) return;
    await _isar.writeTxn(() => _isar.bookAnnotations.putAll(changed));
  }

  /// Purges tombstones that are already synchronized (not dirty). When
  /// [olderThan] is given only tombstones deleted before it are purged.
  /// Returns the number of removed rows.
  Future<int> purgeSyncedTombstones({
    required String userId,
    DateTime? olderThan,
  }) async {
    final all = await tombstones(userId: userId, olderThan: olderThan);
    final removable = all.where((a) => !a.dirty).toList();
    if (removable.isEmpty) return 0;
    await _isar.writeTxn(() async {
      await _isar.bookAnnotations
          .deleteAll(removable.map((a) => a.isarId).toList());
    });
    return removable.length;
  }
}

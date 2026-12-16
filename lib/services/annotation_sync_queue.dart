// Local-first sync queue for annotations (Etapa 4 / E4-T7).
//
// All reads happen against Isar through BookAnnotationRepository. Local
// creates/edits/deletes are kept as dirty rows (or dirty tombstones) until the
// sync engine confirms them against the Jellyfin plugin.

import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/book_annotation_repository.dart';

class AnnotationSyncQueueSnapshot {
  final List<BookAnnotation> changes;

  const AnnotationSyncQueueSnapshot(this.changes);

  int get total => changes.length;

  int get upsertCount => changes.where((a) => a.deletedAt == null).length;

  int get tombstoneCount => changes.where((a) => a.deletedAt != null).length;

  bool get isEmpty => changes.isEmpty;

  bool get isNotEmpty => changes.isNotEmpty;
}

class AnnotationSyncQueue {
  AnnotationSyncQueue(this._repository);

  final BookAnnotationRepository _repository;

  /// Queues a local create/edit by saving it dirty.
  Future<BookAnnotation> enqueueUpsert(BookAnnotation annotation) =>
      _repository.save(annotation);

  /// Queues a local deletion as a dirty tombstone.
  Future<BookAnnotation?> enqueueDelete(
    String id, {
    DateTime? deletedAt,
  }) =>
      _repository.softDelete(id, deletedAt: deletedAt);

  Future<BookAnnotation?> getById(String id) => _repository.getById(id);

  /// Replaces legacy non-UUID IDs on pending rows before upload.
  Future<BookAnnotation> ensureSyncableId(
    BookAnnotation annotation, {
    String Function()? idGenerator,
  }) =>
      _repository.ensureSyncableId(annotation, idGenerator: idGenerator);

  Future<List<BookAnnotation>> pending({
    required String userId,
    String? itemId,
    int? limit,
  }) =>
      _repository.pendingChanges(
        userId: userId,
        itemId: itemId,
        limit: limit,
      );

  Future<AnnotationSyncQueueSnapshot> snapshot({
    required String userId,
    String? itemId,
    int? limit,
  }) async {
    final changes = await pending(
      userId: userId,
      itemId: itemId,
      limit: limit,
    );
    return AnnotationSyncQueueSnapshot(changes);
  }

  Future<int> pendingCount({
    required String userId,
    String? itemId,
  }) async =>
      (await pending(userId: userId, itemId: itemId)).length;

  /// Marks a queued row as confirmed by the server without replacing content.
  Future<BookAnnotation?> markSynced(
    String id, {
    required int serverRevision,
    DateTime? syncedAt,
  }) =>
      _repository.markSynced(
        id,
        serverRevision: serverRevision,
        syncedAt: syncedAt,
      );

  Future<BookAnnotation?> setConflictFlag(String id, bool conflict) =>
      _repository.setConflictFlag(id, conflict);

  /// Replaces/inserts the local row with a server version and clears dirty.
  Future<BookAnnotation> applyServerVersion(
    BookAnnotation remote, {
    DateTime? syncedAt,
  }) =>
      _repository.applyRemote(remote, syncedAt: syncedAt);
}

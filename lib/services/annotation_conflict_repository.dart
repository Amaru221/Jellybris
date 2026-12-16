// Repository and resolution actions for annotation conflicts (E7-T1).
// Conflicts are stored in Isar with both local and remote snapshots so no
// content is lost while the user decides how to reconcile them.

import 'dart:async';
import 'dart:convert';

import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_id.dart';

class AnnotationConflictRepository {
  AnnotationConflictRepository(
    this._isar, {
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final Isar _isar;
  final DateTime Function() _clock;

  Future<AnnotationConflict> addConflict({
    required BookAnnotation local,
    required BookAnnotation remote,
    String? conflictCopyId,
    String? id,
  }) async {
    var conflictId = id ?? newAnnotationId();
    for (var attempt = 0; attempt < 5; attempt++) {
      if (await getById(conflictId) == null) break;
      conflictId = newAnnotationId();
    }
    final record = AnnotationConflict(
      id: conflictId,
      userId: local.userId.isNotEmpty ? local.userId : remote.userId,
      itemId: local.itemId,
      annotationId: local.id.isNotEmpty ? local.id : remote.id,
      conflictCopyId: conflictCopyId,
      localJson: encodeAnnotation(local),
      remoteJson: encodeAnnotation(remote),
      detectedAt: _clock(),
    );
    await _isar.writeTxn(() => _isar.annotationConflicts.put(record));
    return record;
  }

  Future<AnnotationConflict?> getById(String id) =>
      _isar.annotationConflicts.where().idEqualTo(id).findFirst();

  Future<List<AnnotationConflict>> listForUser(String userId) async {
    final list = await _isar.annotationConflicts
        .filter()
        .userIdEqualTo(userId)
        .sortByDetectedAt()
        .findAll();
    return list;
  }

  Future<int> countForUser(String userId) =>
      _isar.annotationConflicts.filter().userIdEqualTo(userId).count();

  Stream<List<AnnotationConflict>> watchForUser(String userId) =>
      _isar.annotationConflicts
          .filter()
          .userIdEqualTo(userId)
          .watch(fireImmediately: true)
          .map((list) {
        final copy = List<AnnotationConflict>.of(list)
          ..sort((a, b) => a.detectedAt.compareTo(b.detectedAt));
        return copy;
      });

  Future<void> removeConflict(String id) async {
    final existing = await getById(id);
    if (existing == null) return;
    await _isar.writeTxn(
      () => _isar.annotationConflicts.delete(existing.isarId),
    );
  }

  BookAnnotation localAnnotation(AnnotationConflict conflict) =>
      decodeAnnotation(conflict.localJson, fallbackUserId: conflict.userId);

  BookAnnotation remoteAnnotation(AnnotationConflict conflict) =>
      decodeAnnotation(conflict.remoteJson, fallbackUserId: conflict.userId);

  static String encodeAnnotation(BookAnnotation annotation) => jsonEncode({
        'id': annotation.id,
        'itemId': annotation.itemId,
        'userId': annotation.userId,
        'kind': annotation.kind.name,
        'format': annotation.format,
        'cfiStart': annotation.cfiStart,
        'cfiEnd': annotation.cfiEnd,
        'page': annotation.page,
        'rects': annotation.rects,
        'selectedText': annotation.selectedText,
        'note': annotation.note,
        'color': annotation.color,
        'createdAt': annotation.createdAt.toUtc().toIso8601String(),
        'updatedAt': annotation.updatedAt.toUtc().toIso8601String(),
        'deletedAt': annotation.deletedAt?.toUtc().toIso8601String(),
        'dirty': annotation.dirty,
        'conflict': annotation.conflict,
        'lastSyncedAt': annotation.lastSyncedAt?.toUtc().toIso8601String(),
        'serverRevision': annotation.serverRevision,
      });

  static BookAnnotation decodeAnnotation(
    String json, {
    required String fallbackUserId,
  }) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    final kindName = map['kind'] as String?;
    final kind = AnnotationKind.values.firstWhere(
      (value) => value.name == kindName,
      orElse: () => AnnotationKind.highlight,
    );
    DateTime? parseDate(Object? value) {
      if (value is! String || value.isEmpty) return null;
      return DateTime.parse(value).toUtc();
    }

    return BookAnnotation(
      id: map['id'] as String? ?? '',
      itemId: map['itemId'] as String? ?? '',
      userId: (map['userId'] as String?)?.isNotEmpty == true
          ? map['userId'] as String
          : fallbackUserId,
      kind: kind,
      format: map['format'] as String? ?? 'epub',
      cfiStart: map['cfiStart'] as String? ?? '',
      cfiEnd: map['cfiEnd'] as String? ?? '',
      page: (map['page'] as num?)?.toInt() ?? 0,
      rects: (map['rects'] as List?)
              ?.whereType<num>()
              .map((value) => value.toDouble())
              .toList() ??
          const [],
      selectedText: map['selectedText'] as String? ?? '',
      note: map['note'] as String? ?? '',
      color: (map['color'] as num?)?.toInt() ?? 0xFFFFEB3B,
      createdAt: parseDate(map['createdAt']) ?? DateTime.utc(1970),
      updatedAt: parseDate(map['updatedAt']) ?? DateTime.utc(1970),
      deletedAt: parseDate(map['deletedAt']),
      dirty: map['dirty'] == true,
      conflict: map['conflict'] == true,
      lastSyncedAt: parseDate(map['lastSyncedAt']),
      serverRevision: (map['serverRevision'] as num?)?.toInt() ?? 0,
    );
  }
}

class AnnotationConflictResolver {
  AnnotationConflictResolver({
    required this.conflicts,
    required this.annotations,
    DateTime Function()? clock,
    String Function()? idGenerator,
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        _idGenerator = idGenerator ?? newAnnotationId;

  final AnnotationConflictRepository conflicts;
  final BookAnnotationRepository annotations;
  final DateTime Function() _clock;
  final String Function() _idGenerator;

  /// Keeps the local version as the canonical annotation and removes the
  /// conflict copy. Pending upload is retried by the caller sync controller.
  Future<void> keepLocal(AnnotationConflict conflict) async {
    final local = conflicts.localAnnotation(conflict)
      ..id = conflict.annotationId
      ..dirty = true
      ..conflict = false;
    await annotations.save(local);
    await _softDeleteCopy(conflict);
    await conflicts.removeConflict(conflict.id);
  }

  /// Keeps the remote/server version as the canonical annotation and removes
  /// the conflict copy.
  Future<void> keepRemote(AnnotationConflict conflict) async {
    final remote = conflicts.remoteAnnotation(conflict)
      ..id = conflict.annotationId
      ..dirty = true
      ..conflict = false;
    await annotations.save(remote);
    await _softDeleteCopy(conflict);
    await conflicts.removeConflict(conflict.id);
  }

  /// Keeps both snapshots as independent annotations.
  Future<void> keepBoth(AnnotationConflict conflict) async {
    final local = conflicts.localAnnotation(conflict)
      ..id = conflict.annotationId
      ..dirty = true
      ..conflict = false;
    await annotations.save(local);

    final remote = conflicts.remoteAnnotation(conflict)
      ..id = conflict.conflictCopyId ?? _newCopyId()
      ..dirty = true
      ..conflict = false;
    final existingCopy = await annotations.getById(remote.id);
    if (existingCopy != null) {
      remote.isarId = existingCopy.isarId;
    }
    await annotations.save(remote);
    await conflicts.removeConflict(conflict.id);
  }

  /// Marks the conflict as reviewed, clears conflict flags and preserves the
  /// current annotations (pending rows remain queued for retry).
  Future<void> markResolved(AnnotationConflict conflict) async {
    await annotations.setConflictFlag(conflict.annotationId, false);
    if (conflict.conflictCopyId != null) {
      await annotations.setConflictFlag(conflict.conflictCopyId!, false);
    }
    await conflicts.removeConflict(conflict.id);
  }

  Future<void> _softDeleteCopy(AnnotationConflict conflict) async {
    final copyId = conflict.conflictCopyId;
    if (copyId == null || copyId == conflict.annotationId) return;
    await annotations.softDelete(copyId, deletedAt: _clock());
  }

  String _newCopyId() {
    var id = _idGenerator();
    return id;
  }
}

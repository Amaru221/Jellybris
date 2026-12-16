// Synchronization engine for Jellybris annotations (Etapa 4 / E4-T8).
//
// The engine performs a pull-first, push-second incremental sync:
//   1. Pull remote changes since the stored cursor and merge them locally.
//   2. Push pending local changes (upserts + tombstones) and apply the echoes.
//   3. Persist the new server cursor.
//
// Conflicts are detected by server revision and resolved by updatedAt, keeping
// a copy of the losing version as a new local annotation so both edits survive.

import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:jellybris/models/annotation_dto.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/services/annotation_sync_queue.dart';
import 'package:jellybris/utils/item_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class AnnotationSyncCursorStore {
  Future<DateTime?> read(String scope);
  Future<void> write(String scope, DateTime serverTime);
  Future<void> clear(String scope);
}

class SharedPreferencesAnnotationSyncCursorStore
    implements AnnotationSyncCursorStore {
  SharedPreferencesAnnotationSyncCursorStore({SharedPreferences? prefs})
      : _prefs = prefs;

  static const String keyPrefix = 'annotationSyncSince:';
  SharedPreferences? _prefs;

  Future<SharedPreferences> _resolvePrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<DateTime?> read(String scope) async {
    final prefs = await _resolvePrefs();
    final value = prefs.getString('$keyPrefix$scope');
    if (value == null || value.isEmpty) return null;
    return DateTime.parse(value).toUtc();
  }

  @override
  Future<void> write(String scope, DateTime serverTime) async {
    final prefs = await _resolvePrefs();
    await prefs.setString(
      '$keyPrefix$scope',
      serverTime.toUtc().toIso8601String(),
    );
  }

  @override
  Future<void> clear(String scope) async {
    final prefs = await _resolvePrefs();
    await prefs.remove('$keyPrefix$scope');
  }
}

class InMemoryAnnotationSyncCursorStore implements AnnotationSyncCursorStore {
  final Map<String, DateTime> _cursors = <String, DateTime>{};

  Map<String, DateTime> get cursors =>
      Map<String, DateTime>.unmodifiable(_cursors);

  @override
  Future<DateTime?> read(String scope) async => _cursors[scope];

  @override
  Future<void> write(String scope, DateTime serverTime) async {
    _cursors[scope] = serverTime.toUtc();
  }

  @override
  Future<void> clear(String scope) async {
    _cursors.remove(scope);
  }
}

enum AnnotationSyncWinner { local, remote }

class AnnotationSyncConflict {
  final String annotationId;
  final String? conflictCopyId;
  final AnnotationSyncWinner winner;

  const AnnotationSyncConflict({
    required this.annotationId,
    required this.conflictCopyId,
    required this.winner,
  });
}

class AnnotationSyncSummary {
  final DateTime serverTime;
  final int pulledCount;
  final int pushedCount;
  final int appliedCount;
  final List<AnnotationSyncConflict> conflicts;

  const AnnotationSyncSummary({
    required this.serverTime,
    required this.pulledCount,
    required this.pushedCount,
    required this.appliedCount,
    required this.conflicts,
  });

  bool get hasConflicts => conflicts.isNotEmpty;
}

abstract class AnnotationSynchronizer {
  Future<AnnotationSyncSummary> sync({
    required String userId,
    String? itemId,
    bool push = true,
    DateTime? sinceOverride,
    CancelToken? cancelToken,
  });
}

class AnnotationSyncEngine implements AnnotationSynchronizer {
  AnnotationSyncEngine({
    required this.api,
    required this.queue,
    AnnotationSyncCursorStore? cursorStore,
    this.conflictRepository,
    math.Random? random,
    String Function()? conflictIdGenerator,
    DateTime Function()? clock,
  })  : cursorStore =
            cursorStore ?? SharedPreferencesAnnotationSyncCursorStore(),
        _random = random ?? math.Random.secure(),
        _conflictIdGenerator = conflictIdGenerator,
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AnnotationApi api;
  final AnnotationSyncQueue queue;
  final AnnotationSyncCursorStore cursorStore;
  final AnnotationConflictRepository? conflictRepository;
  final math.Random _random;
  final String Function()? _conflictIdGenerator;
  final DateTime Function() _clock;

  static String cursorScope({
    required String serverUrl,
    required String userId,
    String? itemId,
  }) {
    final normalized = serverUrl.replaceFirst(RegExp(r'/+$'), '');
    return '$normalized|$userId|${itemId ?? '*'}';
  }

  /// Synchronizes the annotations of [userId] (optionally scoped to [itemId]).
  ///
  /// Pulls remote changes first so known remote revisions are merged before
  /// local pending changes are pushed. [sinceOverride] is useful for tests or
  /// explicit full pulls; otherwise the persisted cursor is used.
  @override
  Future<AnnotationSyncSummary> sync({
    required String userId,
    String? itemId,
    bool push = true,
    DateTime? sinceOverride,
    CancelToken? cancelToken,
  }) async {
    final scopedItemId = itemId == null ? null : canonicalItemId(itemId);
    final scope = cursorScope(
      serverUrl: api.session.normalizedServerUrl,
      userId: userId,
      itemId: scopedItemId,
    );
    final since = sinceOverride ?? await cursorStore.read(scope);
    final conflicts = <AnnotationSyncConflict>[];

    final pullResponse = await api.syncAnnotations(
      changes: const <BookAnnotation>[],
      since: since,
      itemId: scopedItemId,
      cancelToken: cancelToken,
    );
    await _mergeRemote(
      pullResponse.annotations,
      fallbackUserId: userId,
      syncedAt: pullResponse.serverTime,
      conflicts: conflicts,
    );

    var cursor = pullResponse.serverTime.toUtc();
    var pushedCount = 0;
    var appliedCount = pullResponse.applied;

    if (push) {
      final pending =
          await queue.pending(userId: userId, itemId: scopedItemId);
      if (pending.isNotEmpty) {
        final syncablePending = <BookAnnotation>[];
        for (final change in pending) {
          change.itemId = canonicalItemId(change.itemId);
          syncablePending.add(await queue.ensureSyncableId(change));
        }
        final pushResponse = await api.syncAnnotations(
          changes: syncablePending,
          since: cursor,
          itemId: scopedItemId,
          cancelToken: cancelToken,
        );
        await _mergeRemote(
          pushResponse.annotations,
          fallbackUserId: userId,
          syncedAt: pushResponse.serverTime,
          conflicts: conflicts,
        );
        pushedCount = syncablePending.length;
        appliedCount = pushResponse.applied;
        cursor = pushResponse.serverTime.toUtc();
      }
    }

    await cursorStore.write(scope, cursor);
    return AnnotationSyncSummary(
      serverTime: cursor,
      pulledCount: pullResponse.annotations.length,
      pushedCount: pushedCount,
      appliedCount: appliedCount,
      conflicts: conflicts,
    );
  }

  Future<void> _mergeRemote(
    List<AnnotationDto> remoteDtos, {
    required String fallbackUserId,
    required DateTime syncedAt,
    required List<AnnotationSyncConflict> conflicts,
  }) async {
    for (final dto in remoteDtos) {
      final remote = dto.toLocal(syncedAt: syncedAt);
      if (remote.userId.isEmpty) remote.userId = fallbackUserId;
      remote.itemId = canonicalItemId(remote.itemId);
      final local = await queue.getById(remote.id);

      if (local == null || !local.dirty) {
        await queue.applyServerVersion(remote, syncedAt: syncedAt);
        continue;
      }

      if (_sameContent(local, remote)) {
        await queue.applyServerVersion(remote, syncedAt: syncedAt);
        continue;
      }

      // The remote row is not newer than the revision the local edit is based
      // on: keep the pending local change for the push phase.
      if (remote.serverRevision <= local.serverRevision) {
        if (local.conflict) {
          local.conflict = false;
          await queue.enqueueUpsert(local);
        }
        continue;
      }

      // Both sides changed the same annotation since the last sync.
      final localWins = local.updatedAt.isAfter(remote.updatedAt);
      if (localWins) {
        final copyId = await _createConflictCopy(remote);
        await _recordConflict(local: local, remote: remote, copyId: copyId);
        final updatedLocal = local
          ..serverRevision = remote.serverRevision
          ..conflict = false;
        await queue.enqueueUpsert(updatedLocal);
        conflicts.add(AnnotationSyncConflict(
          annotationId: local.id,
          conflictCopyId: copyId,
          winner: AnnotationSyncWinner.local,
        ));
      } else {
        final copyId = await _createConflictCopy(local);
        await _recordConflict(local: local, remote: remote, copyId: copyId);
        await queue.applyServerVersion(remote, syncedAt: syncedAt);
        conflicts.add(AnnotationSyncConflict(
          annotationId: local.id,
          conflictCopyId: copyId,
          winner: AnnotationSyncWinner.remote,
        ));
      }
    }
  }

  Future<void> _recordConflict({
    required BookAnnotation local,
    required BookAnnotation remote,
    String? copyId,
  }) async {
    final repository = conflictRepository;
    if (repository == null) return;
    await repository.addConflict(
      local: local,
      remote: remote,
      conflictCopyId: copyId,
    );
    await queue.setConflictFlag(local.id, true);
    if (copyId != null) {
      await queue.setConflictFlag(copyId, true);
    }
  }

  Future<String?> _createConflictCopy(BookAnnotation loser) async {
    // A tombstone has no content worth preserving as a new annotation.
    if (loser.deletedAt != null) return null;

    var newId = _generateConflictId();
    for (var attempt = 0; attempt < 5; attempt++) {
      if (await queue.getById(newId) == null) break;
      newId = _generateConflictId();
    }

    final timestamp = _clock().toUtc();
    final copy = BookAnnotation(
      id: newId,
      itemId: canonicalItemId(loser.itemId),
      userId: loser.userId,
      kind: loser.kind,
      format: loser.format,
      cfiStart: loser.cfiStart,
      cfiEnd: loser.cfiEnd,
      page: loser.page,
      rects: List<double>.of(loser.rects),
      selectedText: loser.selectedText,
      note: loser.note,
      color: loser.color,
      createdAt: loser.createdAt,
      updatedAt: timestamp,
      deletedAt: null,
      dirty: true,
      conflict: false,
      lastSyncedAt: null,
      serverRevision: 0,
    );
    await queue.enqueueUpsert(copy);
    return newId;
  }

  String _generateConflictId() {
    final custom = _conflictIdGenerator;
    if (custom != null) return custom();
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int value) => value.toRadixString(16).padLeft(2, '0');
    final raw = bytes.map(hex).join();
    return '${raw.substring(0, 8)}-${raw.substring(8, 12)}-'
        '${raw.substring(12, 16)}-${raw.substring(16, 20)}-${raw.substring(20)}';
  }

  static bool _sameContent(BookAnnotation a, BookAnnotation b) {
    if (!sameItemId(a.itemId, b.itemId) ||
        a.kind != b.kind ||
        a.format != b.format ||
        a.cfiStart != b.cfiStart ||
        a.cfiEnd != b.cfiEnd ||
        a.page != b.page ||
        a.selectedText != b.selectedText ||
        a.note != b.note ||
        a.color != b.color ||
        !_sameInstant(a.deletedAt, b.deletedAt) ||
        a.rects.length != b.rects.length) {
      return false;
    }
    for (var i = 0; i < a.rects.length; i++) {
      if ((a.rects[i] - b.rects[i]).abs() > 1e-9) return false;
    }
    return true;
  }

  static bool _sameInstant(DateTime? a, DateTime? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return a.toUtc().isAtSameMomentAs(b.toUtc());
  }
}

// Local Isar models for offline-first reading progress and client data blobs
// synchronized with the Jellybris Jellyfin plugin (Etapa 6 / E6-T6).

import 'package:isar/isar.dart';

part 'reading_sync_local.g.dart';

@Collection()
class ReadingProgressLocal {
  Id isarId = Isar.autoIncrement;

  /// Stable per-user/item key: `"$userId|$itemId"`.
  @Index(unique: true, replace: true)
  String localKey;

  @Index()
  String userId;

  @Index()
  String itemId;

  double percentage;
  String position;
  bool isFinished;
  int currentPage;
  int totalPages;
  int chapterIndex;
  String chapterTitle;
  int pageInChapter;
  int totalPagesInChapter;
  String deviceId;

  /// Client timestamp of the last local read event (conflict vector).
  DateTime? lastReadAt;

  /// Last known server timestamp.
  DateTime updatedAt;

  /// Last known server revision.
  int revision;

  /// True while local changes have not been uploaded to the plugin.
  @Index()
  bool dirty;

  DateTime? lastSyncedAt;

  /// True when the last sync detected a conflict that was merged.
  bool conflict;

  ReadingProgressLocal({
    this.isarId = Isar.autoIncrement,
    required this.localKey,
    required this.userId,
    required this.itemId,
    this.percentage = 0,
    this.position = '',
    this.isFinished = false,
    this.currentPage = 0,
    this.totalPages = 0,
    this.chapterIndex = 0,
    this.chapterTitle = '',
    this.pageInChapter = 0,
    this.totalPagesInChapter = 0,
    this.deviceId = '',
    this.lastReadAt,
    required this.updatedAt,
    this.revision = 0,
    this.dirty = true,
    this.lastSyncedAt,
    this.conflict = false,
  });
}

@Collection()
class ClientDataBlobLocal {
  Id isarId = Isar.autoIncrement;

  /// Stable per-user/item key: `"$userId|$itemId"`.
  @Index(unique: true, replace: true)
  String localKey;

  @Index()
  String userId;

  @Index()
  String itemId;

  /// Literal JSON payload.
  String dataJson;
  String deviceId;

  /// Client modification timestamp (conflict vector).
  DateTime updatedAt;

  /// Last known server timestamp.
  DateTime serverUpdatedAt;

  /// Last known server revision.
  int revision;

  /// True while local changes have not been uploaded to the plugin.
  @Index()
  bool dirty;

  DateTime? lastSyncedAt;

  /// True when the last sync detected a conflict that was merged.
  bool conflict;

  ClientDataBlobLocal({
    this.isarId = Isar.autoIncrement,
    required this.localKey,
    required this.userId,
    required this.itemId,
    required this.dataJson,
    this.deviceId = '',
    required this.updatedAt,
    required this.serverUpdatedAt,
    this.revision = 0,
    this.dirty = true,
    this.lastSyncedAt,
    this.conflict = false,
  });
}

// Local Isar model for offline-first favorite synchronization with the
// Jellybris Jellyfin plugin.

import 'package:isar/isar.dart';

part 'favorite_local.g.dart';

@Collection()
class FavoriteLocal {
  Id isarId = Isar.autoIncrement;

  /// Stable per-user/item key: `"$userId|$itemId"`.
  @Index(unique: true, replace: true)
  String localKey;

  @Index()
  String userId;

  @Index()
  String itemId;

  bool isFavorite;
  String deviceId;

  /// Client timestamp of the last local favorite change (conflict vector).
  DateTime updatedAt;

  /// Last known server timestamp.
  DateTime serverUpdatedAt;

  /// Last known server revision.
  int revision;

  /// True while the local change has not been uploaded to the plugin.
  @Index()
  bool dirty;

  DateTime? lastSyncedAt;

  /// True when the last sync detected a conflict that was reconciled.
  bool conflict;

  FavoriteLocal({
    this.isarId = Isar.autoIncrement,
    required this.localKey,
    required this.userId,
    required this.itemId,
    required this.isFavorite,
    this.deviceId = '',
    required this.updatedAt,
    required this.serverUpdatedAt,
    this.revision = 0,
    this.dirty = true,
    this.lastSyncedAt,
    this.conflict = false,
  });
}

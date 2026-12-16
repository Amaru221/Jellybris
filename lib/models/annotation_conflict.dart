// Persisted annotation conflict awaiting user resolution (Etapa 7 / E7-T1).
// Holds both snapshots (local and remote) so resolving never loses content.

import 'package:isar/isar.dart';

part 'annotation_conflict.g.dart';

@Collection()
class AnnotationConflict {
  Id isarId = Isar.autoIncrement;

  /// Stable identifier generated when the conflict is detected.
  @Index(unique: true, replace: true)
  String id;

  @Index()
  String userId;

  @Index()
  String itemId;

  /// Identifier of the original shared server/local annotation.
  String annotationId;

  /// Conflict copy created automatically by the sync engine (loser version).
  String? conflictCopyId;

  /// JSON snapshot of the local version at conflict detection time.
  String localJson;

  /// JSON snapshot of the remote/server version at conflict detection time.
  String remoteJson;

  DateTime detectedAt;

  AnnotationConflict({
    this.isarId = Isar.autoIncrement,
    required this.id,
    required this.userId,
    required this.itemId,
    required this.annotationId,
    this.conflictCopyId,
    required this.localJson,
    required this.remoteJson,
    required this.detectedAt,
  });
}

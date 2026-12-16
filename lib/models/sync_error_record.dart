// Recent sync error snapshots used by the sync diagnostics screen (E7-T4).

enum SyncErrorSource {
  annotations,
  reading,
  session,
}

class SyncErrorRecord {
  final SyncErrorSource source;

  /// Machine-readable code (usually `AnnotationApiErrorKind.name`, or
  /// `noSession`/`unexpected`).
  final String code;
  final String message;
  final DateTime occurredAt;

  const SyncErrorRecord({
    required this.source,
    required this.code,
    required this.message,
    required this.occurredAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'source': source.name,
        'code': code,
        'message': message,
        'occurredAt': occurredAt.toUtc().toIso8601String(),
      };
}

const int maxRecentSyncErrors = 20;

List<SyncErrorRecord> appendSyncError(
  List<SyncErrorRecord> current,
  SyncErrorRecord record,
) {
  final next = <SyncErrorRecord>[record, ...current];
  if (next.length > maxRecentSyncErrors) {
    return next.sublist(0, maxRecentSyncErrors);
  }
  return next;
}

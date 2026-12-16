// Sync status shown in the annotations panel (E3-T2/E5-T6).
//
// The model is local-first: annotations start as "local" (only on this
// device), become "pending" when they have been synced before and are edited
// offline again, become "synced" after markSynced(), and are marked as
// "conflict" by the future sync engine when a merge needs user resolution.

import 'package:jellybris/models/book_annotation.dart';

enum AnnotationSyncStatus { local, pending, synced, conflict }

AnnotationSyncStatus annotationSyncStatus(BookAnnotation annotation) {
  if (annotation.conflict) return AnnotationSyncStatus.conflict;
  if (!annotation.dirty) return AnnotationSyncStatus.synced;
  if (annotation.lastSyncedAt != null || annotation.serverRevision > 0) {
    return AnnotationSyncStatus.pending;
  }
  return AnnotationSyncStatus.local;
}

String annotationSyncLabel(AnnotationSyncStatus status) {
  switch (status) {
    case AnnotationSyncStatus.local:
      return 'Local';
    case AnnotationSyncStatus.pending:
      return 'Pendiente';
    case AnnotationSyncStatus.synced:
      return 'Sincronizada';
    case AnnotationSyncStatus.conflict:
      return 'Conflicto';
  }
}

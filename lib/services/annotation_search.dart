// Global annotation search filter and pagination models (Etapa 7 / E7-T2).

import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/utils/annotation_sync_status.dart';

enum AnnotationGlobalSort {
  updatedNewest,
  updatedOldest,
  createdNewest,
  createdOldest,
  bookTitle,
  page,
}

class AnnotationSearchFilter {
  final String query;
  final AnnotationKind? kind;
  final int? color;
  final String? format;
  final DateTime? updatedFrom;
  final DateTime? updatedBefore;
  final AnnotationSyncStatus? syncStatus;
  final AnnotationGlobalSort sort;

  const AnnotationSearchFilter({
    this.query = '',
    this.kind,
    this.color,
    this.format,
    this.updatedFrom,
    this.updatedBefore,
    this.syncStatus,
    this.sort = AnnotationGlobalSort.updatedNewest,
  });

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      kind != null ||
      color != null ||
      format != null ||
      updatedFrom != null ||
      updatedBefore != null ||
      syncStatus != null;

  AnnotationSearchFilter copyWith({
    String? query,
    AnnotationKind? kind,
    bool clearKind = false,
    int? color,
    bool clearColor = false,
    String? format,
    bool clearFormat = false,
    DateTime? updatedFrom,
    bool clearUpdatedFrom = false,
    DateTime? updatedBefore,
    bool clearUpdatedBefore = false,
    AnnotationSyncStatus? syncStatus,
    bool clearSyncStatus = false,
    AnnotationGlobalSort? sort,
  }) {
    return AnnotationSearchFilter(
      query: query ?? this.query,
      kind: clearKind ? null : (kind ?? this.kind),
      color: clearColor ? null : (color ?? this.color),
      format: clearFormat ? null : (format ?? this.format),
      updatedFrom: clearUpdatedFrom ? null : (updatedFrom ?? this.updatedFrom),
      updatedBefore:
          clearUpdatedBefore ? null : (updatedBefore ?? this.updatedBefore),
      syncStatus: clearSyncStatus ? null : (syncStatus ?? this.syncStatus),
      sort: sort ?? this.sort,
    );
  }
}

class AnnotationSearchPage {
  final List<BookAnnotation> items;
  final int total;
  final int offset;
  final int limit;
  final bool hasMore;
  final Map<String, String> titles;

  const AnnotationSearchPage({
    required this.items,
    required this.total,
    required this.offset,
    required this.limit,
    required this.hasMore,
    this.titles = const {},
  });
}

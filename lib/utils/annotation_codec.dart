// JSON serialization helpers for BookAnnotation snapshots (E7-T1/E7-T3).

import 'dart:convert';

import 'package:jellybris/models/book_annotation.dart';

Map<String, dynamic> bookAnnotationToMap(BookAnnotation annotation) =>
    <String, dynamic>{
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
      if (annotation.deletedAt != null)
        'deletedAt': annotation.deletedAt!.toUtc().toIso8601String(),
      'dirty': annotation.dirty,
      'conflict': annotation.conflict,
      if (annotation.lastSyncedAt != null)
        'lastSyncedAt': annotation.lastSyncedAt!.toUtc().toIso8601String(),
      'serverRevision': annotation.serverRevision,
    };

String encodeBookAnnotation(BookAnnotation annotation) =>
    jsonEncode(bookAnnotationToMap(annotation));

BookAnnotation bookAnnotationFromMap(
  Map<String, dynamic> map, {
  required String fallbackUserId,
}) {
  final kindName = map['kind'] as String?;
  final kind = AnnotationKind.values.firstWhere(
    (value) => value.name == kindName,
    orElse: () => AnnotationKind.highlight,
  );
  DateTime? parseDate(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.parse(value).toUtc();
  }

  final rawUserId = map['userId'];
  return BookAnnotation(
    id: map['id'] as String? ?? '',
    itemId: map['itemId'] as String? ?? '',
    userId: rawUserId is String && rawUserId.isNotEmpty
        ? rawUserId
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

BookAnnotation decodeBookAnnotation(
  String json, {
  required String fallbackUserId,
}) =>
    bookAnnotationFromMap(
      jsonDecode(json) as Map<String, dynamic>,
      fallbackUserId: fallbackUserId,
    );

// Remote DTOs and mapping for the Jellybris Jellyfin plugin annotation API
// (Etapa 4, E4-T6).
//
// The local model is `BookAnnotation` (Isar). `AnnotationDto` mirrors the
// JSON contract of `/Jellybris/Annotations` and converts both ways.

import 'package:jellybris/models/book_annotation.dart';

String annotationKindToWire(AnnotationKind kind) {
  switch (kind) {
    case AnnotationKind.highlight:
      return 'highlight';
    case AnnotationKind.note:
      return 'note';
    case AnnotationKind.bookmark:
      return 'bookmark';
  }
}

AnnotationKind annotationKindFromWire(Object? value) {
  final text = value?.toString().trim().toLowerCase();
  switch (text) {
    case 'highlight':
      return AnnotationKind.highlight;
    case 'note':
      return AnnotationKind.note;
    case 'bookmark':
      return AnnotationKind.bookmark;
    default:
      throw FormatException('Unsupported annotation kind: $value');
  }
}

class AnnotationDto {
  final String id;
  final String userId;
  final String itemId;
  final AnnotationKind kind;
  final String format;
  final String cfiStart;
  final String cfiEnd;
  final int page;
  final List<double> rects;
  final String selectedText;
  final String note;
  final int color;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int revision;

  const AnnotationDto({
    required this.id,
    this.userId = '',
    required this.itemId,
    required this.kind,
    required this.format,
    this.cfiStart = '',
    this.cfiEnd = '',
    this.page = 0,
    this.rects = const [],
    this.selectedText = '',
    this.note = '',
    this.color = 0xFFFFEB3B,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.revision = 0,
  });

  factory AnnotationDto.fromJson(Map<String, dynamic> json) {
    return AnnotationDto(
      id: _requiredString(json, 'id'),
      userId: _optionalString(json, 'userId'),
      itemId: _requiredString(json, 'itemId'),
      kind: annotationKindFromWire(json['kind']),
      format: _optionalString(json, 'format'),
      cfiStart: _optionalString(json, 'cfiStart'),
      cfiEnd: _optionalString(json, 'cfiEnd'),
      page: _optionalInt(json, 'page') ?? 0,
      rects: _doubleList(json['rects']),
      selectedText: _optionalString(json, 'selectedText'),
      note: _optionalString(json, 'note'),
      color: _optionalInt(json, 'color') ?? 0xFFFFEB3B,
      createdAt: _requiredDate(json, 'createdAt'),
      updatedAt: _requiredDate(json, 'updatedAt'),
      deletedAt: _optionalDate(json, 'deletedAt'),
      revision: _optionalInt(json, 'revision') ?? 0,
    );
  }

  /// Builds a remote DTO from the local Isar model (for uploads).
  factory AnnotationDto.fromLocal(BookAnnotation annotation) {
    return AnnotationDto(
      id: annotation.id,
      userId: annotation.userId,
      itemId: annotation.itemId,
      kind: annotation.kind,
      format: annotation.format,
      cfiStart: annotation.cfiStart,
      cfiEnd: annotation.cfiEnd,
      page: annotation.page,
      rects: List<double>.of(annotation.rects),
      selectedText: annotation.selectedText,
      note: annotation.note,
      color: annotation.color,
      createdAt: annotation.createdAt.toUtc(),
      updatedAt: annotation.updatedAt.toUtc(),
      deletedAt: annotation.deletedAt?.toUtc(),
      revision: annotation.serverRevision,
    );
  }

  /// Maps this DTO to the local Isar model. Server-returned annotations are
  /// marked as clean/synced with their server revision.
  BookAnnotation toLocal({DateTime? syncedAt}) {
    return BookAnnotation(
      id: id,
      itemId: itemId,
      userId: userId,
      kind: kind,
      format: format,
      cfiStart: cfiStart,
      cfiEnd: cfiEnd,
      page: page,
      rects: List<double>.of(rects),
      selectedText: selectedText,
      note: note,
      color: color,
      createdAt: createdAt.toUtc(),
      updatedAt: updatedAt.toUtc(),
      deletedAt: deletedAt?.toUtc(),
      dirty: false,
      conflict: false,
      lastSyncedAt: (syncedAt ?? DateTime.now()).toUtc(),
      serverRevision: revision,
    );
  }

  /// Request payload for POST/PUT/Sync changes. `userId` is deliberately not
  /// sent: the plugin always takes it from the authenticated Jellyfin token.
  Map<String, dynamic> toRequestJson() {
    return <String, dynamic>{
      'id': id,
      'itemId': itemId,
      'kind': annotationKindToWire(kind),
      'format': format,
      'cfiStart': cfiStart,
      'cfiEnd': cfiEnd,
      'page': page,
      'rects': rects,
      'selectedText': selectedText,
      'note': note,
      'color': color,
      'createdAt': createdAt.toUtc().toIso8601String(),
      if (deletedAt != null) 'deletedAt': deletedAt!.toUtc().toIso8601String(),
    };
  }
}

class AnnotationSyncResult {
  final DateTime serverTime;
  final int applied;
  final List<AnnotationDto> annotations;

  const AnnotationSyncResult({
    required this.serverTime,
    required this.applied,
    required this.annotations,
  });

  factory AnnotationSyncResult.fromJson(Map<String, dynamic> json) {
    final rawAnnotations = json['annotations'];
    if (rawAnnotations is! List) {
      throw const FormatException('annotations must be a list');
    }
    return AnnotationSyncResult(
      serverTime: _requiredDate(json, 'serverTime'),
      applied: _optionalInt(json, 'applied') ?? 0,
      annotations: rawAnnotations
          .map((e) => AnnotationDto.fromJson(_asStringKeyedMap(e)))
          .toList(growable: false),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Missing or invalid "$key"');
}

String _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  return value is String ? value : '';
}

int? _optionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is num) return value.toInt();
  if (value == null) return null;
  throw FormatException('Invalid number "$key": $value');
}

DateTime _requiredDate(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) {
    return DateTime.parse(value).toUtc();
  }
  throw FormatException('Missing or invalid date "$key"');
}

DateTime? _optionalDate(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String && value.isNotEmpty) {
    return DateTime.parse(value).toUtc();
  }
  throw FormatException('Invalid date "$key": $value');
}

List<double> _doubleList(Object? value) {
  if (value == null) return const [];
  if (value is! List) {
    throw const FormatException('rects must be a list');
  }
  return value.map<double>((e) {
    if (e is num) return e.toDouble();
    throw FormatException('Invalid rect value: $e');
  }).toList(growable: false);
}

Map<String, dynamic> _asStringKeyedMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, dynamic val) => MapEntry(key.toString(), val));
  }
  throw FormatException('Expected a JSON object, got $value');
}

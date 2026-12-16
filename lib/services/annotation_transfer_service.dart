// Export/import of annotations in versioned JSON, Markdown and CSV (E7-T3).

import 'dart:convert';

import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_codec.dart';
import 'package:jellybris/utils/annotation_id.dart';

const String annotationExportFormat = 'jellybris-annotations';
const int annotationExportVersion = 1;

class AnnotationExportData {
  final String userId;
  final List<BookAnnotation> annotations;
  final Map<String, String> bookTitles;
  final DateTime exportedAt;

  const AnnotationExportData({
    required this.userId,
    required this.annotations,
    required this.bookTitles,
    required this.exportedAt,
  });

  String titleFor(BookAnnotation annotation) =>
      bookTitles[annotation.itemId] ?? annotation.itemId;
}

class AnnotationExportService {
  AnnotationExportService({
    required this.repository,
    required this.isar,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final BookAnnotationRepository repository;
  final Isar isar;
  final DateTime Function() _clock;

  Future<AnnotationExportData> load({
    required String userId,
    Set<String>? annotationIds,
    bool includeDeleted = false,
  }) async {
    final all = await repository.listAllForUser(
      userId: userId,
      includeDeleted: includeDeleted,
    );
    final selected = annotationIds == null
        ? all
        : all.where((a) => annotationIds.contains(a.id)).toList();
    final entries = await isar.entrys.where().findAll();
    final titles = <String, String>{
      for (final entry in entries)
        if (entry.title.trim().isNotEmpty) entry.id: entry.title,
    };
    return AnnotationExportData(
      userId: userId,
      annotations: selected,
      bookTitles: titles,
      exportedAt: _clock(),
    );
  }

  String toJson(AnnotationExportData data) {
    final annotations = [
      for (final annotation in data.annotations)
        <String, dynamic>{
          ...bookAnnotationToMap(annotation),
          'bookTitle': data.titleFor(annotation),
        },
    ];
    return const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
      'format': annotationExportFormat,
      'version': annotationExportVersion,
      'exportedAt': data.exportedAt.toUtc().toIso8601String(),
      'userId': data.userId,
      'count': annotations.length,
      'annotations': annotations,
    });
  }

  String toMarkdown(AnnotationExportData data) {
    final buffer = StringBuffer()
      ..writeln('# Anotaciones de Jellybris')
      ..writeln()
      ..writeln('- Exportado: ${data.exportedAt.toUtc().toIso8601String()}')
      ..writeln('- Total: ${data.annotations.length}')
      ..writeln();
    for (final annotation in data.annotations) {
      final title = data.titleFor(annotation);
      final kind = annotation.kind.name;
      final location = annotation.page > 0
          ? 'Página ${annotation.page}'
          : (annotation.cfiStart.isNotEmpty
              ? 'CFI ${annotation.cfiStart}'
              : 'Sin localizador');
      buffer
        ..writeln('## $title — ${_kindLabel(annotation.kind)}')
        ..writeln()
        ..writeln('- Tipo: $kind')
        ..writeln('- Formato: ${annotation.format.toUpperCase()}')
        ..writeln('- Ubicación: $location')
        ..writeln(
            '- Color: #${annotation.color.toRadixString(16).padLeft(8, '0')}')
        ..writeln(
            '- Actualizado: ${annotation.updatedAt.toUtc().toIso8601String()}');
      if (annotation.selectedText.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln('> ${annotation.selectedText.replaceAll('\n', '\n> ')}');
      }
      if (annotation.note.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln(annotation.note);
      }
      buffer.writeln();
    }
    return buffer.toString();
  }

  String toCsv(AnnotationExportData data) {
    const header = [
      'id',
      'itemId',
      'bookTitle',
      'kind',
      'format',
      'page',
      'cfiStart',
      'cfiEnd',
      'selectedText',
      'note',
      'color',
      'createdAt',
      'updatedAt',
      'deletedAt',
    ];
    final rows = <String>[
      header.map(_csv).join(','),
      for (final annotation in data.annotations)
        [
          annotation.id,
          annotation.itemId,
          data.titleFor(annotation),
          annotation.kind.name,
          annotation.format,
          annotation.page.toString(),
          annotation.cfiStart,
          annotation.cfiEnd,
          annotation.selectedText,
          annotation.note,
          annotation.color.toRadixString(16).padLeft(8, '0'),
          annotation.createdAt.toUtc().toIso8601String(),
          annotation.updatedAt.toUtc().toIso8601String(),
          annotation.deletedAt?.toUtc().toIso8601String() ?? '',
        ].map(_csv).join(','),
    ];
    return '${rows.join('\n')}\n';
  }

  static String _kindLabel(AnnotationKind kind) {
    switch (kind) {
      case AnnotationKind.highlight:
        return 'Subrayado';
      case AnnotationKind.note:
        return 'Nota';
      case AnnotationKind.bookmark:
        return 'Marcador';
    }
  }

  static String _csv(String value) => '"${value.replaceAll('"', '""')}"';
}

enum AnnotationImportStrategy {
  addNewOnly,
  updateExisting,
  keepBothOnConflict,
}

class AnnotationImportConflict {
  final BookAnnotation incoming;
  final BookAnnotation existing;

  const AnnotationImportConflict({
    required this.incoming,
    required this.existing,
  });
}

class AnnotationImportPreview {
  final List<BookAnnotation> annotations;
  final Map<String, BookAnnotation> existingById;
  final int newCount;
  final int existingCount;
  final int conflictCount;
  final List<AnnotationImportConflict> conflicts;

  const AnnotationImportPreview({
    required this.annotations,
    required this.existingById,
    required this.newCount,
    required this.existingCount,
    required this.conflictCount,
    required this.conflicts,
  });
}

class AnnotationImportResult {
  final int added;
  final int updated;
  final int keptBoth;
  final int skipped;
  final int conflicts;

  const AnnotationImportResult({
    required this.added,
    required this.updated,
    required this.keptBoth,
    required this.skipped,
    required this.conflicts,
  });

  int get totalProcessed => added + updated + keptBoth + skipped;
}

class AnnotationImportService {
  AnnotationImportService({
    required this.repository,
    DateTime Function()? clock,
    String Function()? idGenerator,
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        _idGenerator = idGenerator ?? newAnnotationId;

  final BookAnnotationRepository repository;
  final DateTime Function() _clock;
  final String Function() _idGenerator;

  Future<AnnotationImportPreview> preview({
    required String userId,
    required String jsonText,
  }) async {
    final annotations = parseExportJson(userId: userId, jsonText: jsonText);
    final existingById = <String, BookAnnotation>{};
    final conflicts = <AnnotationImportConflict>[];
    var newCount = 0;
    var existingCount = 0;
    for (final annotation in annotations) {
      final existing = await repository.getById(annotation.id);
      if (existing == null) {
        newCount++;
        continue;
      }
      existingCount++;
      existingById[annotation.id] = existing;
      if (!_sameContent(existing, annotation)) {
        conflicts.add(AnnotationImportConflict(
          incoming: annotation,
          existing: existing,
        ));
      }
    }
    return AnnotationImportPreview(
      annotations: annotations,
      existingById: existingById,
      newCount: newCount,
      existingCount: existingCount,
      conflictCount: conflicts.length,
      conflicts: conflicts,
    );
  }

  Future<AnnotationImportResult> apply({
    required String userId,
    required String jsonText,
    required AnnotationImportStrategy strategy,
  }) async {
    final previewData = await preview(userId: userId, jsonText: jsonText);
    var added = 0;
    var updated = 0;
    var keptBoth = 0;
    var skipped = 0;
    var conflicts = 0;

    for (final incoming in previewData.annotations) {
      final existing = previewData.existingById[incoming.id];
      if (existing == null) {
        final annotation = incoming
          ..userId = userId
          ..dirty = true
          ..conflict = false
          ..lastSyncedAt = null
          ..serverRevision = 0;
        await repository.save(annotation);
        added++;
        continue;
      }
      if (_sameContent(existing, incoming)) {
        skipped++;
        continue;
      }
      conflicts++;
      switch (strategy) {
        case AnnotationImportStrategy.addNewOnly:
          skipped++;
          break;
        case AnnotationImportStrategy.updateExisting:
          final annotation = incoming
            ..id = existing.id
            ..isarId = existing.isarId
            ..userId = userId
            ..dirty = true
            ..conflict = false
            ..lastSyncedAt = existing.lastSyncedAt
            ..serverRevision = existing.serverRevision;
          await repository.save(annotation);
          updated++;
          break;
        case AnnotationImportStrategy.keepBothOnConflict:
          var newId = _idGenerator();
          for (var attempt = 0; attempt < 10; attempt++) {
            if (await repository.getById(newId) == null) break;
            newId = _idGenerator();
          }
          final copy = incoming
            ..id = newId
            ..isarId = Isar.autoIncrement
            ..userId = userId
            ..dirty = true
            ..conflict = false
            ..lastSyncedAt = null
            ..serverRevision = 0
            ..createdAt = incoming.createdAt
            ..updatedAt = _clock();
          await repository.save(copy);
          keptBoth++;
          break;
      }
    }

    return AnnotationImportResult(
      added: added,
      updated: updated,
      keptBoth: keptBoth,
      skipped: skipped,
      conflicts: conflicts,
    );
  }

  List<BookAnnotation> parseExportJson({
    required String userId,
    required String jsonText,
  }) {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('El archivo no es un objeto JSON válido.');
    }
    final map = decoded.map((key, value) => MapEntry(key.toString(), value));
    if (map['format'] != annotationExportFormat) {
      throw const FormatException(
          'El archivo no es una exportación de anotaciones de Jellybris.');
    }
    final version = map['version'];
    if (version is! int || version <= 0) {
      throw const FormatException('Versión de exportación inválida.');
    }
    if (version > annotationExportVersion) {
      throw FormatException(
          'La exportación usa una versión más reciente ($version) no soportada.');
    }
    final rawAnnotations = map['annotations'];
    if (rawAnnotations is! List) {
      throw const FormatException('La exportación no contiene anotaciones.');
    }
    final annotations = <BookAnnotation>[];
    final seen = <String>{};
    for (var index = 0; index < rawAnnotations.length; index++) {
      final raw = rawAnnotations[index];
      if (raw is! Map) {
        throw FormatException('Anotación ${index + 1} inválida.');
      }
      final entryMap = raw.map((key, value) => MapEntry(key.toString(), value));
      final annotation = bookAnnotationFromMap(entryMap, fallbackUserId: userId)
        ..userId = userId;
      if (annotation.id.trim().isEmpty ||
          !isValidAnnotationUuid(annotation.id)) {
        throw FormatException('Anotación ${index + 1}: id UUID inválido.');
      }
      if (annotation.itemId.trim().isEmpty) {
        throw FormatException('Anotación ${index + 1}: itemId vacío.');
      }
      if (!seen.add(annotation.id)) {
        throw FormatException(
            'Anotación ${index + 1}: id duplicado (${annotation.id}).');
      }
      annotations.add(annotation);
    }
    return annotations;
  }

  static bool _sameContent(BookAnnotation a, BookAnnotation b) {
    if (a.itemId != b.itemId ||
        a.kind != b.kind ||
        a.format != b.format ||
        a.cfiStart != b.cfiStart ||
        a.cfiEnd != b.cfiEnd ||
        a.page != b.page ||
        a.selectedText != b.selectedText ||
        a.note != b.note ||
        a.color != b.color ||
        a.rects.length != b.rects.length ||
        (a.deletedAt == null) != (b.deletedAt == null)) {
      return false;
    }
    if (a.deletedAt != null &&
        !a.deletedAt!.toUtc().isAtSameMomentAs(b.deletedAt!.toUtc())) {
      return false;
    }
    for (var i = 0; i < a.rects.length; i++) {
      if ((a.rects[i] - b.rects[i]).abs() > 1e-9) return false;
    }
    return true;
  }
}

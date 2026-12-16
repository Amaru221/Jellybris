// Local library/metadata backup and restore with integrity validation and
// optional ZIP including covers and readable notes (E7-T3).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/services/annotation_transfer_service.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_codec.dart';
import 'package:path/path.dart' as p;

const String libraryBackupFormat = 'jellybris-backup';
const int libraryBackupVersion = 1;

class LibraryRestoreResult {
  final int entriesRestored;
  final int foldersRestored;
  final int annotationsRestored;
  final int conflictsRestored;
  final int coversRestored;
  final bool integrityVerified;

  const LibraryRestoreResult({
    required this.entriesRestored,
    required this.foldersRestored,
    required this.annotationsRestored,
    required this.conflictsRestored,
    required this.coversRestored,
    required this.integrityVerified,
  });

  Map<String, dynamic> toJson() => {
        'entriesRestored': entriesRestored,
        'foldersRestored': foldersRestored,
        'annotationsRestored': annotationsRestored,
        'conflictsRestored': conflictsRestored,
        'coversRestored': coversRestored,
        'integrityVerified': integrityVerified,
      };
}

class LibraryBackupService {
  LibraryBackupService({
    required this.isar,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final Isar isar;
  final DateTime Function() _clock;

  Future<String> createBackupJson({
    required String userId,
    bool includeConflicts = true,
  }) async {
    final payload = await _buildPayload(
      userId: userId,
      includeConflicts: includeConflicts,
    );
    return _withIntegrity(payload);
  }

  Future<Uint8List> createBackupZip({
    required String userId,
    bool includeCovers = true,
  }) async {
    final entries = await isar.entrys.where().findAll();
    final folders = await isar.folders.where().findAll();
    final annotations =
        await isar.bookAnnotations.filter().userIdEqualTo(userId).findAll();
    final conflicts =
        await isar.annotationConflicts.filter().userIdEqualTo(userId).findAll();
    final archive = Archive();
    final covers = <Map<String, dynamic>>[];
    if (includeCovers) {
      for (final entry in entries) {
        if (entry.imagePath.trim().isEmpty) continue;
        final file = File(entry.imagePath);
        if (!await file.exists()) continue;
        try {
          final bytes = await file.readAsBytes();
          final extension = p.extension(entry.imagePath);
          final fileName = 'cover_${entry.id}$extension';
          final zipPath = 'covers/$fileName';
          archive.addFile(ArchiveFile(zipPath, bytes.length, bytes));
          covers.add(<String, dynamic>{
            'itemId': entry.id,
            'zipPath': zipPath,
            'fileName': fileName,
            'sha256': sha256.convert(bytes).toString(),
          });
        } catch (_) {
          // Skip unreadable cover files without aborting the backup.
        }
      }
    }
    final payload = <String, dynamic>{
      'format': libraryBackupFormat,
      'version': libraryBackupVersion,
      'createdAt': _clock().toUtc().toIso8601String(),
      'userId': userId,
      'entries': entries.map(_entryToMap).toList(),
      'folders': folders.map(_folderToMap).toList(),
      'annotations': annotations.map(bookAnnotationToMap).toList(),
      'conflicts': conflicts.map(_conflictToMap).toList(),
      'covers': covers,
    };
    final backupJson = _withIntegrity(payload);
    final backupBytes = utf8.encode(backupJson);
    archive
        .addFile(ArchiveFile('backup.json', backupBytes.length, backupBytes));

    final exportService = AnnotationExportService(
      repository: BookAnnotationRepository(isar),
      isar: isar,
      clock: _clock,
    );
    final exportData = await exportService.load(userId: userId);
    final markdown = utf8.encode(exportService.toMarkdown(exportData));
    archive.addFile(ArchiveFile('annotations.md', markdown.length, markdown));
    final jsonAnnotations = utf8.encode(exportService.toJson(exportData));
    archive.addFile(ArchiveFile(
        'annotations.json', jsonAnnotations.length, jsonAnnotations));

    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }

  Future<LibraryRestoreResult> restoreBackupJson(
    String jsonText, {
    required String userId,
  }) async {
    final payload = _verifyIntegrity(jsonText);
    return _restorePayload(payload, userId: userId);
  }

  Future<LibraryRestoreResult> restoreBackupZip(
    Uint8List bytes, {
    required String userId,
    Directory? coversDirectory,
  }) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? backupFile;
    for (final file in archive) {
      if (file.isFile && file.name == 'backup.json') {
        backupFile = file;
        break;
      }
    }
    if (backupFile == null) {
      throw const FormatException('El ZIP no contiene backup.json.');
    }
    final jsonText = utf8.decode(backupFile.content as List<int>);
    final payload = _verifyIntegrity(jsonText);
    final extractedCovers = <String, String>{};
    if (coversDirectory != null) {
      await coversDirectory.create(recursive: true);
      final rawCovers = payload['covers'];
      if (rawCovers is List) {
        for (final raw in rawCovers) {
          if (raw is! Map) continue;
          final cover =
              raw.map((key, value) => MapEntry(key.toString(), value));
          final zipPath = cover['zipPath'];
          final fileName = cover['fileName'];
          final itemId = cover['itemId'];
          if (zipPath is! String || fileName is! String || itemId is! String) {
            continue;
          }
          for (final file in archive) {
            if (file.isFile && file.name == zipPath) {
              final content = file.content as List<int>;
              final expected = cover['sha256'];
              if (expected is String &&
                  sha256.convert(content).toString() != expected) {
                throw FormatException(
                    'La portada de $itemId está corrupta (SHA-256 no coincide).');
              }
              final safeName = p.basename(fileName);
              final target = File(p.join(coversDirectory.path, safeName));
              await target.writeAsBytes(content, flush: false);
              extractedCovers[itemId] = target.path;
              break;
            }
          }
        }
      }
    }
    return _restorePayload(
      payload,
      userId: userId,
      extractedCovers: extractedCovers,
      coversRestored: extractedCovers.length,
    );
  }

  Future<Map<String, dynamic>> _buildPayload({
    required String userId,
    required bool includeConflicts,
  }) async {
    final entries = await isar.entrys.where().findAll();
    final folders = await isar.folders.where().findAll();
    final annotations =
        await isar.bookAnnotations.filter().userIdEqualTo(userId).findAll();
    final conflicts = includeConflicts
        ? await isar.annotationConflicts
            .filter()
            .userIdEqualTo(userId)
            .findAll()
        : <AnnotationConflict>[];
    return <String, dynamic>{
      'format': libraryBackupFormat,
      'version': libraryBackupVersion,
      'createdAt': _clock().toUtc().toIso8601String(),
      'userId': userId,
      'entries': entries.map(_entryToMap).toList(),
      'folders': folders.map(_folderToMap).toList(),
      'annotations': annotations.map(bookAnnotationToMap).toList(),
      'conflicts': conflicts.map(_conflictToMap).toList(),
      'covers': const <dynamic>[],
    };
  }

  String _withIntegrity(Map<String, dynamic> payload) {
    final checksum =
        sha256.convert(utf8.encode(jsonEncode(payload))).toString();
    final out = <String, dynamic>{
      ...payload,
      'integrity': <String, dynamic>{
        'algorithm': 'sha256',
        'checksum': checksum,
      },
    };
    return const JsonEncoder.withIndent('  ').convert(out);
  }

  Map<String, dynamic> _verifyIntegrity(String jsonText) {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('El backup no es un JSON válido.');
    }
    final map = decoded.map((key, value) => MapEntry(key.toString(), value));
    if (map['format'] != libraryBackupFormat) {
      throw const FormatException('El archivo no es un backup de Jellybris.');
    }
    final version = map['version'];
    if (version is! int || version <= 0) {
      throw const FormatException('Versión de backup inválida.');
    }
    if (version > libraryBackupVersion) {
      throw FormatException(
          'El backup usa una versión más reciente ($version) no soportada.');
    }
    final integrity = map['integrity'];
    if (integrity is! Map ||
        integrity['algorithm'] != 'sha256' ||
        integrity['checksum'] is! String) {
      throw const FormatException('El backup no contiene integridad SHA-256.');
    }
    final payload = <String, dynamic>{
      for (final entry in map.entries)
        if (entry.key != 'integrity') entry.key: entry.value,
    };
    final expected = integrity['checksum'] as String;
    final actual = sha256.convert(utf8.encode(jsonEncode(payload))).toString();
    if (actual != expected) {
      throw const FormatException(
          'Integridad del backup inválida: el SHA-256 no coincide.');
    }
    return payload;
  }

  Future<LibraryRestoreResult> _restorePayload(
    Map<String, dynamic> payload, {
    required String userId,
    Map<String, String> extractedCovers = const {},
    int coversRestored = 0,
  }) async {
    final rawEntries = payload['entries'];
    final rawFolders = payload['folders'];
    final rawAnnotations = payload['annotations'];
    final rawConflicts = payload['conflicts'];
    if (rawEntries is! List || rawFolders is! List || rawAnnotations is! List) {
      throw const FormatException(
          'El backup no contiene las listas esperadas.');
    }

    final entries = <Entry>[];
    for (final raw in rawEntries) {
      if (raw is! Map) continue;
      final entryMap = raw.map((key, value) => MapEntry(key.toString(), value));
      final entry = _entryFromMap(entryMap);
      final coverPath = extractedCovers[entry.id];
      if (coverPath != null) entry.imagePath = coverPath;
      entries.add(entry);
    }
    final folders = <Folder>[];
    for (final raw in rawFolders) {
      if (raw is! Map) continue;
      final folderMap =
          raw.map((key, value) => MapEntry(key.toString(), value));
      folders.add(_folderFromMap(folderMap));
    }
    final annotations = <BookAnnotation>[];
    for (final raw in rawAnnotations) {
      if (raw is! Map) continue;
      final map = raw.map((key, value) => MapEntry(key.toString(), value));
      annotations.add(
        bookAnnotationFromMap(map, fallbackUserId: userId)..userId = userId,
      );
    }
    final conflicts = <AnnotationConflict>[];
    if (rawConflicts is List) {
      for (final raw in rawConflicts) {
        if (raw is! Map) continue;
        final map = raw.map((key, value) => MapEntry(key.toString(), value));
        final id = map['id'];
        final annotationId = map['annotationId'];
        final itemId = map['itemId'];
        final localJson = map['localJson'];
        final remoteJson = map['remoteJson'];
        if (id is! String ||
            annotationId is! String ||
            itemId is! String ||
            localJson is! String ||
            remoteJson is! String) {
          continue;
        }
        conflicts.add(AnnotationConflict(
          id: id,
          userId: userId,
          itemId: itemId,
          annotationId: annotationId,
          conflictCopyId: map['conflictCopyId'] as String?,
          localJson: localJson,
          remoteJson: remoteJson,
          detectedAt: _parseDate(map['detectedAt']) ?? _clock(),
        ));
      }
    }

    await isar.writeTxn(() async {
      for (final entry in entries) {
        final existing =
            await isar.entrys.where().idEqualTo(entry.id).findFirst();
        if (existing != null) entry.isarId = existing.isarId;
        await isar.entrys.put(entry);
      }
      for (final folder in folders) {
        final existing =
            await isar.folders.filter().idEqualTo(folder.id).findFirst();
        if (existing != null) folder.isarId = existing.isarId;
        await isar.folders.put(folder);
      }
      for (final annotation in annotations) {
        final existing = await isar.bookAnnotations
            .where()
            .idEqualTo(annotation.id)
            .findFirst();
        if (existing != null) annotation.isarId = existing.isarId;
        await isar.bookAnnotations.put(annotation);
      }
      for (final conflict in conflicts) {
        final existing = await isar.annotationConflicts
            .where()
            .idEqualTo(conflict.id)
            .findFirst();
        if (existing != null) conflict.isarId = existing.isarId;
        await isar.annotationConflicts.put(conflict);
      }
    });

    return LibraryRestoreResult(
      entriesRestored: entries.length,
      foldersRestored: folders.length,
      annotationsRestored: annotations.length,
      conflictsRestored: conflicts.length,
      coversRestored: coversRestored,
      integrityVerified: true,
    );
  }

  Map<String, dynamic> _entryToMap(Entry entry) => <String, dynamic>{
        'id': entry.id,
        'title': entry.title,
        'description': entry.description,
        'imagePath': entry.imagePath,
        'releaseDate': entry.releaseDate,
        'downloaded': entry.downloaded,
        'path': entry.path,
        'url': entry.url,
        'tags': entry.tags,
        'rating': entry.rating,
        'progress': entry.progress,
        'pageNum': entry.pageNum,
        'folderPath': entry.folderPath,
        'filePath': entry.filePath,
        'type': entry.type.name,
        'parentId': entry.parentId,
        'epubCfi': entry.epubCfi,
        'isFavorited': entry.isFavorited,
        'writer': entry.writer,
        'penciller': entry.penciller,
        'inker': entry.inker,
        'colorist': entry.colorist,
        'letterer': entry.letterer,
        'coverArtist': entry.coverArtist,
        'editor': entry.editor,
        'translator': entry.translator,
        'publisher': entry.publisher,
        'imprint': entry.imprint,
      };

  Entry _entryFromMap(Map<String, dynamic> map) {
    final typeName = map['type'] as String?;
    final type = EntryType.values.firstWhere(
      (value) => value.name == typeName,
      orElse: () => EntryType.book,
    );
    return Entry(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      imagePath: map['imagePath'] as String? ?? '',
      releaseDate: map['releaseDate'] as String? ?? '',
      downloaded: map['downloaded'] == true,
      path: map['path'] as String? ?? '',
      url: map['url'] as String? ?? '',
      tags: (map['tags'] as List?)?.whereType<String>().toList() ?? const [],
      rating: (map['rating'] as num?)?.toDouble() ?? -1,
      progress: (map['progress'] as num?)?.toDouble() ?? 0,
      pageNum: (map['pageNum'] as num?)?.toInt() ?? 0,
      folderPath: map['folderPath'] as String? ?? '',
      filePath: map['filePath'] as String? ?? '',
      type: type,
      parentId: map['parentId'] as String? ?? '',
      epubCfi: map['epubCfi'] as String? ?? '',
      isFavorited: map['isFavorited'] == true,
      writer: map['writer'] as String?,
      penciller: map['penciller'] as String?,
      inker: map['inker'] as String?,
      colorist: map['colorist'] as String?,
      letterer: map['letterer'] as String?,
      coverArtist: map['coverArtist'] as String?,
      editor: map['editor'] as String?,
      translator: map['translator'] as String?,
      publisher: map['publisher'] as String?,
      imprint: map['imprint'] as String?,
    );
  }

  Map<String, dynamic> _folderToMap(Folder folder) => <String, dynamic>{
        'id': folder.id,
        'name': folder.name,
        'image': folder.image,
        'bookIds': folder.bookIds,
      };

  Folder _folderFromMap(Map<String, dynamic> map) => Folder(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
        image: map['image'] as String? ?? '',
        bookIds: (map['bookIds'] as List?)?.whereType<String>().toList() ??
            const [''],
      );

  Map<String, dynamic> _conflictToMap(AnnotationConflict conflict) =>
      <String, dynamic>{
        'id': conflict.id,
        'userId': conflict.userId,
        'itemId': conflict.itemId,
        'annotationId': conflict.annotationId,
        'conflictCopyId': conflict.conflictCopyId,
        'localJson': conflict.localJson,
        'remoteJson': conflict.remoteJson,
        'detectedAt': conflict.detectedAt.toUtc().toIso8601String(),
      };

  static DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.parse(value).toUtc();
  }
}

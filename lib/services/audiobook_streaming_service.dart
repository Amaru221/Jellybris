// Streaming playback support for audiobooks.
//
// Jellyfin's audio/download endpoints require authentication headers, while
// audio backends such as Windows Media Foundation can only consume a URL (or
// a local file). This service exposes a loopback HTTP endpoint that supports
// Range requests and keeps a persistent chunk cache on disk, fetching only the
// parts needed for playback (or progressively caching when the server ignores
// Range requests).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

const int kAudiobookStreamChunkSize = 512 * 1024;
const int kAudiobookStreamCacheMaxBytes = 2 * 1024 * 1024 * 1024;
const String _metadataFileName = 'metadata.json';
const String _chunkPrefix = 'chunk_';
const String _chunkSuffix = '.part';
const String _metadataMarker = 'jellybris-stream-cache';

class AudiobookStreamException implements Exception {
  final String message;

  const AudiobookStreamException(this.message);

  @override
  String toString() => message;
}

class AudiobookStreamConnection {
  final Uri url;
  final Map<String, String> headers;

  const AudiobookStreamConnection({
    required this.url,
    required this.headers,
  });
}

typedef AudiobookStreamConnectionProvider = Future<AudiobookStreamConnection>
    Function(Entry entry);
typedef AudiobookStreamDirectoryProvider = Future<Directory> Function(
    Entry entry);

class AudiobookStreamSession {
  final Uri localUri;
  final int totalBytes;
  final String? contentType;
  final bool supportsRange;
  final _StreamSession _session;

  AudiobookStreamSession({
    required this.localUri,
    required this.totalBytes,
    required this.contentType,
    required this.supportsRange,
    required _StreamSession session,
  }) : _session = session;

  bool get isDisposed => _session.isDisposed;

  Future<void> dispose() => _session.dispose();
}

class AudiobookStreamingService {
  AudiobookStreamingService({
    AudiobookStreamConnectionProvider? connectionProvider,
    AudiobookStreamDirectoryProvider? directoryProvider,
    this.chunkSize = kAudiobookStreamChunkSize,
    this.maxCacheBytes = kAudiobookStreamCacheMaxBytes,
    DateTime Function()? clock,
  })  : _connectionProvider = connectionProvider ?? _defaultConnection,
        _directoryProvider = directoryProvider ?? _defaultCacheDirectory,
        _clock = clock ?? (() => DateTime.now().toUtc()) {
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'Must be positive');
    }
  }

  static final AudiobookStreamingService instance =
      AudiobookStreamingService();

  final AudiobookStreamConnectionProvider _connectionProvider;
  final AudiobookStreamDirectoryProvider _directoryProvider;
  final DateTime Function() _clock;
  final int chunkSize;
  final int maxCacheBytes;

  Future<AudiobookStreamSession> openSession(Entry entry) async {
    final directory = await _directoryProvider(entry);
    await directory.create(recursive: true);
    final connection = await _connectionProvider(entry);
    final probe = await _probe(connection, entry);
    final existing = await _readMetadata(directory);
    if (existing != null && !existing.isCompatible(probe, chunkSize)) {
      await _clearChunkFiles(directory);
    }

    final metadata = _StreamMetadata(
      totalBytes: probe.totalBytes,
      contentType: probe.contentType,
      acceptsRanges: probe.acceptsRanges,
      etag: probe.etag,
      lastModified: probe.lastModified,
      chunkSize: chunkSize,
      updatedAt: _clock(),
    );
    await _writeMetadata(directory, metadata);
    unawaited(_pruneCache(directory));

    final session = _StreamSession(
      service: this,
      entry: entry,
      directory: directory,
      metadata: metadata,
      connection: connection,
    );
    await session.start();
    return AudiobookStreamSession(
      localUri: session.localUri,
      totalBytes: metadata.totalBytes,
      contentType: metadata.contentType,
      supportsRange: metadata.acceptsRanges,
      session: session,
    );
  }

  Future<_ProbeResult> _probe(
    AudiobookStreamConnection connection,
    Entry entry,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(connection.url);
      connection.headers.forEach(request.headers.set);
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
      final response = await request.close().timeout(
            const Duration(seconds: 25),
          );
      final status = response.statusCode;
      if (status == HttpStatus.unauthorized ||
          status == HttpStatus.forbidden) {
        await _discardResponse(response);
        throw const AudiobookStreamException(
          'La sesión de Jellyfin ha caducado o no tienes permiso para reproducir este audiolibro.',
        );
      }
      if (status == HttpStatus.notFound) {
        await _discardResponse(response);
        throw const AudiobookStreamException(
          'Jellyfin no encuentra el archivo de este audiolibro.',
        );
      }
      if (status != HttpStatus.ok && status != HttpStatus.partialContent) {
        await _discardResponse(response);
        throw AudiobookStreamException(
          'Jellyfin respondió con HTTP $status al preparar el streaming.',
        );
      }

      final contentTypeHeader =
          response.headers.value(HttpHeaders.contentTypeHeader);
      final upstreamContentType = contentTypeHeader
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      final contentType = _resolveContentType(entry, upstreamContentType);
      final etag = response.headers.value(HttpHeaders.etagHeader);
      final lastModified =
          response.headers.value(HttpHeaders.lastModifiedHeader);

      int totalBytes = 0;
      var acceptsRanges = false;
      if (status == HttpStatus.partialContent) {
        totalBytes = _totalFromContentRange(
              response.headers.value(HttpHeaders.contentRangeHeader),
            ) ??
            0;
        acceptsRanges = true;
      } else {
        totalBytes = response.contentLength > 0
            ? response.contentLength
            : int.tryParse(
                    response.headers.value(HttpHeaders.contentLengthHeader) ??
                        '',
                  ) ??
                0;
      }
      await _discardResponse(response);
      if (totalBytes <= 0) {
        throw const AudiobookStreamException(
          'El servidor no indicó el tamaño del audiolibro; no se puede preparar la caché de streaming.',
        );
      }
      return _ProbeResult(
        totalBytes: totalBytes,
        contentType: contentType,
        acceptsRanges: acceptsRanges,
        etag: etag,
        lastModified: lastModified,
      );
    } on AudiobookStreamException {
      rethrow;
    } on TimeoutException {
      throw const AudiobookStreamException(
        'La conexión con Jellyfin tardó demasiado. Comprueba tu red e inténtalo de nuevo.',
      );
    } on SocketException {
      throw const AudiobookStreamException(
        'No se pudo conectar con Jellyfin para reproducir este audiolibro en streaming.',
      );
    } on HandshakeException {
      throw const AudiobookStreamException(
        'No se pudo establecer una conexión segura con Jellyfin.',
      );
    } catch (error) {
      throw AudiobookStreamException(
        'No se pudo preparar el streaming: $error',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _discardResponse(HttpClientResponse response) async {
    try {
      final subscription = response.listen((_) {}, onError: (_) {});
      await subscription.cancel();
    } catch (_) {
      // Best-effort cleanup of the probe response.
    }
  }

  File _metadataFile(Directory directory) =>
      File(p.join(directory.path, _metadataFileName));

  Future<_StreamMetadata?> _readMetadata(Directory directory) async {
    try {
      final file = _metadataFile(directory);
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['marker'] != _metadataMarker) return null;
      return _StreamMetadata.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeMetadata(
    Directory directory,
    _StreamMetadata metadata,
  ) async {
    await directory.create(recursive: true);
    final encoded = jsonEncode(metadata.toJson());
    await _writeAtomically(
      _metadataFile(directory),
      Uint8List.fromList(utf8.encode(encoded)),
    );
  }

  Future<void> _clearChunkFiles(Directory directory) async {
    if (!await directory.exists()) return;
    try {
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if ((name.startsWith(_chunkPrefix) && name.endsWith(_chunkSuffix)) ||
            name.contains('$_chunkPrefix') && name.contains('.tmp-')) {
          try {
            await entity.delete();
          } catch (_) {
            // A chunk may still be closing on Windows; ignore and continue.
          }
        }
      }
    } catch (error) {
      logger.w('Could not clear audiobook stream cache: $error');
    }
  }

  Future<void> _writeAtomically(File target, List<int> bytes) async {
    await target.parent.create(recursive: true);
    final temp = File(
      '${target.path}.tmp-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 30)}',
    );
    try {
      await temp.writeAsBytes(bytes, flush: true);
      if (await target.exists()) {
        try {
          await target.delete();
        } catch (_) {
          // Windows may need a few milliseconds after closing the old handle.
          await Future<void>.delayed(const Duration(milliseconds: 30));
          await target.delete();
        }
      }
      await temp.rename(target.path);
    } finally {
      if (await temp.exists()) {
        try {
          await temp.delete();
        } catch (_) {
          // Best-effort temp cleanup.
        }
      }
    }
  }

  Future<void> _pruneCache(Directory currentDirectory) async {
    try {
      final parent = currentDirectory.parent;
      if (!await parent.exists()) return;
      final entries = <_CacheEntryInfo>[];
      await for (final entity in parent.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final metadata = await _readMetadata(entity);
        if (metadata == null) continue;
        final size = await _directorySize(entity);
        entries.add(_CacheEntryInfo(
          directory: entity,
          metadata: metadata,
          sizeBytes: size,
        ));
      }
      if (entries.isEmpty) return;
      var total = entries.fold<int>(0, (sum, entry) => sum + entry.sizeBytes);
      if (total <= maxCacheBytes) return;
      entries.sort(
        (a, b) => a.metadata.updatedAt.compareTo(b.metadata.updatedAt),
      );
      final currentPath = p.normalize(currentDirectory.path);
      for (final entry in entries) {
        if (total <= maxCacheBytes) break;
        if (p.normalize(entry.directory.path) == currentPath) continue;
        try {
          await entry.directory.delete(recursive: true);
          total -= entry.sizeBytes;
        } catch (error) {
          logger.w('Could not evict audiobook stream cache: $error');
        }
      }
    } catch (error) {
      logger.w('Could not prune audiobook stream cache: $error');
    }
  }

  Future<int> _directorySize(Directory directory) async {
    var total = 0;
    try {
      await for (final entity
          in directory.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            total += await entity.length();
          } catch (_) {
            // Ignore files being written or deleted concurrently.
          }
        }
      }
    } catch (_) {
      return total;
    }
    return total;
  }

  File _chunkFile(Directory directory, int index) => File(
        p.join(
          directory.path,
          '$_chunkPrefix${index.toString().padLeft(6, '0')}$_chunkSuffix',
        ),
      );

  static String _resolveContentType(Entry entry, String? upstream) {
    if (upstream != null &&
        upstream.isNotEmpty &&
        upstream != 'application/octet-stream' &&
        upstream != 'binary/octet-stream') {
      return upstream;
    }
    final ext = fileExtension(entry.path).isNotEmpty
        ? fileExtension(entry.path)
        : fileExtension(entry.filePath);
    switch (ext) {
      case 'mp3':
      case 'mpga':
        return 'audio/mpeg';
      case 'm4a':
      case 'm4b':
      case 'mp4':
        return 'audio/mp4';
      case 'flac':
        return 'audio/flac';
      case 'wav':
        return 'audio/wav';
      case 'ogg':
      case 'oga':
        return 'audio/ogg';
      case 'opus':
        return 'audio/opus';
      default:
        return upstream?.isNotEmpty == true
            ? upstream!
            : 'application/octet-stream';
    }
  }

  static int? _totalFromContentRange(String? header) {
    if (header == null) return null;
    final match = RegExp(r'/(\d+)\s*$').firstMatch(header);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static Future<AudiobookStreamConnection> _defaultConnection(
    Entry entry,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final rawServer = (prefs.getString('server') ?? entry.url).trim();
    if (rawServer.isEmpty) {
      throw const AudiobookStreamException(
        'No hay un servidor Jellyfin configurado para reproducir en streaming.',
      );
    }
    final server = normalizeServerUrl(rawServer);
    final token = SessionStore.tokenFromPreferences(prefs).trim();
    if (token.isEmpty) {
      throw const AudiobookStreamException(
        'Inicia sesión en Jellyfin para reproducir este audiolibro en streaming.',
      );
    }
    final headers = downloadAuthHeaders(
      token: token,
      client: prefs.getString('client') ?? 'Jellybris',
      device: prefs.getString('device') ?? 'Windows PC',
      deviceId: prefs.getString('deviceId') ?? 'Jellybris-Windows',
      version: prefs.getString('version') ?? '',
    );
    headers['Accept'] = '*/*';
    final encodedId = Uri.encodeComponent(entry.id);
    return AudiobookStreamConnection(
      url: Uri.parse('$server/Items/$encodedId/Download'),
      headers: headers,
    );
  }

  static Future<Directory> _defaultCacheDirectory(Entry entry) async {
    final base = await getAppDataDirectory();
    final profileId = await SharedDownloadCache.instance.currentProfileId();
    final safeProfile = _safePathSegment(profileId);
    final safeItem = _safePathSegment(entry.id);
    return Directory(
      p.join(base.path, 'stream_cache', safeProfile, safeItem),
    );
  }

  static String _safePathSegment(String value) {
    final cleaned = value.trim().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') return 'item';
    return cleaned.length > 96 ? cleaned.substring(0, 96) : cleaned;
  }
}

class _ProbeResult {
  final int totalBytes;
  final String? contentType;
  final bool acceptsRanges;
  final String? etag;
  final String? lastModified;

  const _ProbeResult({
    required this.totalBytes,
    required this.contentType,
    required this.acceptsRanges,
    required this.etag,
    required this.lastModified,
  });
}

class _StreamMetadata {
  final int totalBytes;
  final String? contentType;
  final bool acceptsRanges;
  final String? etag;
  final String? lastModified;
  final int chunkSize;
  final DateTime updatedAt;

  const _StreamMetadata({
    required this.totalBytes,
    required this.contentType,
    required this.acceptsRanges,
    required this.etag,
    required this.lastModified,
    required this.chunkSize,
    required this.updatedAt,
  });

  bool isCompatible(_ProbeResult probe, int expectedChunkSize) {
    if (chunkSize != expectedChunkSize) return false;
    if (totalBytes != probe.totalBytes) return false;
    if (etag != null && probe.etag != null && etag != probe.etag) {
      return false;
    }
    if (lastModified != null &&
        probe.lastModified != null &&
        lastModified != probe.lastModified) {
      return false;
    }
    return true;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'marker': _metadataMarker,
        'version': 1,
        'totalBytes': totalBytes,
        'contentType': contentType,
        'acceptsRanges': acceptsRanges,
        'etag': etag,
        'lastModified': lastModified,
        'chunkSize': chunkSize,
        'updatedAt': updatedAt.toIso8601String(),
      };

  static _StreamMetadata? fromJson(Map<String, dynamic> json) {
    final totalBytes = (json['totalBytes'] as num?)?.toInt() ?? 0;
    final chunkSize = (json['chunkSize'] as num?)?.toInt() ?? 0;
    if (totalBytes <= 0 || chunkSize <= 0) return null;
    final updatedRaw = json['updatedAt'] as String?;
    return _StreamMetadata(
      totalBytes: totalBytes,
      contentType: json['contentType'] as String?,
      acceptsRanges: json['acceptsRanges'] as bool? ?? true,
      etag: json['etag'] as String?,
      lastModified: json['lastModified'] as String?,
      chunkSize: chunkSize,
      updatedAt: DateTime.tryParse(updatedRaw ?? '')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

class _CacheEntryInfo {
  final Directory directory;
  final _StreamMetadata metadata;
  final int sizeBytes;

  const _CacheEntryInfo({
    required this.directory,
    required this.metadata,
    required this.sizeBytes,
  });
}

class _ByteRange {
  final int start;
  final int end;
  final bool partial;

  const _ByteRange({
    required this.start,
    required this.end,
    required this.partial,
  });
}

class _StreamSession {
  final AudiobookStreamingService _service;
  final Entry _entry;
  final Directory _directory;
  final _StreamMetadata _metadata;
  final AudiobookStreamConnection _connection;

  late final HttpClient _client;
  HttpServer? _server;
  late Uri localUri;

  final Map<int, Future<File>> _chunkFutures = <int, Future<File>>{};
  final Map<int, List<Completer<void>>> _sequentialWaiters =
      <int, List<Completer<void>>>{};
  Future<void>? _sequentialFuture;
  Object? _sequentialError;
  bool _sequentialDone = false;
  bool _disposed = false;

  _StreamSession({
    required AudiobookStreamingService service,
    required Entry entry,
    required Directory directory,
    required _StreamMetadata metadata,
    required AudiobookStreamConnection connection,
  })  : _service = service,
        _entry = entry,
        _directory = directory,
        _metadata = metadata,
        _connection = connection;

  bool get isDisposed => _disposed;

  int get _chunkSize => _metadata.chunkSize;
  int get _chunkCount => (_metadata.totalBytes + _chunkSize - 1) ~/ _chunkSize;

  int _expectedChunkLength(int index) {
    final start = index * _chunkSize;
    final remaining = _metadata.totalBytes - start;
    return math.min(_chunkSize, remaining);
  }

  File _chunkFile(int index) => _service._chunkFile(_directory, index);

  Future<void> start() async {
    _client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..idleTimeout = const Duration(seconds: 30);
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fileName = _localFileName(_entry);
    localUri = Uri(
      scheme: 'http',
      host: InternetAddress.loopbackIPv4.address,
      port: _server!.port,
      pathSegments: <String>['audio', _entry.id, fileName],
    );
    _server!.listen(
      (request) => unawaited(_handleRequest(request)),
      onError: (Object error) {
        logger.w('Audiobook stream proxy error: $error');
      },
    );
  }

  static String _localFileName(Entry entry) {
    final name = remoteBaseName(entry.path);
    if (name.isNotEmpty) return name;
    final ext = fileExtension(entry.filePath);
    return ext.isEmpty ? 'audiobook' : 'audiobook.$ext';
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    try {
      if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
        await response.close();
        return;
      }
      if (_disposed) {
        response.statusCode = HttpStatus.serviceUnavailable;
        await response.close();
        return;
      }
      final range = _parseRange(
        request.headers.value(HttpHeaders.rangeHeader),
        _metadata.totalBytes,
      );
      if (range == null) {
        response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes */${_metadata.totalBytes}',
        );
        await response.close();
        return;
      }

      if (!_metadata.acceptsRanges) {
        unawaited(_ensureSequentialDownload());
      }

      response.statusCode =
          range.partial ? HttpStatus.partialContent : HttpStatus.ok;
      response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      response.headers.set(
        HttpHeaders.contentTypeHeader,
        _metadata.contentType ?? 'application/octet-stream',
      );
      response.headers.set(
        HttpHeaders.contentLengthHeader,
        '${range.end - range.start + 1}',
      );
      if (range.partial) {
        response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes ${range.start}-${range.end}/${_metadata.totalBytes}',
        );
      }
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      if (request.method == 'HEAD') {
        await response.close();
        return;
      }

      var position = range.start;
      while (position <= range.end && !_disposed) {
        final chunkIndex = position ~/ _chunkSize;
        final chunkFile = await _getChunk(chunkIndex);
        if (_disposed) break;
        final chunkStart = chunkIndex * _chunkSize;
        final chunkLength = _expectedChunkLength(chunkIndex);
        final offset = position - chunkStart;
        final toRead = math.min(
          chunkLength - offset,
          range.end - position + 1,
        );
        final raf = await chunkFile.open(mode: FileMode.read);
        try {
          await raf.setPosition(offset);
          final bytes = await raf.read(toRead);
          if (bytes.isEmpty) {
            throw const AudiobookStreamException(
              'La caché del audiolibro está incompleta.',
            );
          }
          response.add(bytes);
          await response.flush();
          position += bytes.length;
        } finally {
          await raf.close();
        }
      }
      await response.close();
    } catch (error) {
      if (!_disposed) {
        logger.w('Audiobook stream request failed: $error');
      }
      try {
        await response.close();
      } catch (_) {
        // Headers may already be sent or the client may have disconnected.
      }
    }
  }

  _ByteRange? _parseRange(String? header, int totalBytes) {
    if (header == null || header.trim().isEmpty) {
      return _ByteRange(start: 0, end: totalBytes - 1, partial: false);
    }
    final value = header.trim();
    if (!value.toLowerCase().startsWith('bytes=')) return null;
    final spec = value.substring(6).trim();
    if (spec.contains(',')) return null;
    final parts = spec.split('-');
    if (parts.length != 2) return null;
    int start;
    int end;
    if (parts[0].isEmpty) {
      final suffix = int.tryParse(parts[1]);
      if (suffix == null || suffix <= 0) return null;
      final length = math.min(suffix, totalBytes);
      start = totalBytes - length;
      end = totalBytes - 1;
    } else {
      final parsedStart = int.tryParse(parts[0]);
      if (parsedStart == null || parsedStart < 0 || parsedStart >= totalBytes) {
        return null;
      }
      start = parsedStart;
      if (parts[1].isEmpty) {
        end = totalBytes - 1;
      } else {
        final parsedEnd = int.tryParse(parts[1]);
        if (parsedEnd == null || parsedEnd < start) return null;
        end = math.min(parsedEnd, totalBytes - 1);
      }
    }
    return _ByteRange(start: start, end: end, partial: true);
  }

  Future<File> _getChunk(int index) {
    final existing = _chunkFutures[index];
    if (existing != null) return existing;
    late Future<File> future;
    future = _loadChunk(index).catchError((Object error, StackTrace stackTrace) {
      if (identical(_chunkFutures[index], future)) {
        _chunkFutures.remove(index);
      }
      throw error;
    });
    _chunkFutures[index] = future;
    return future;
  }

  Future<File> _loadChunk(int index) async {
    if (index < 0 || index >= _chunkCount) {
      throw const AudiobookStreamException(
        'Se solicitó una parte fuera del audiolibro.',
      );
    }
    final file = _chunkFile(index);
    final expected = _expectedChunkLength(index);
    if (await _chunkIsValid(file, expected)) return file;

    if (!_metadata.acceptsRanges) {
      await _ensureSequentialDownload();
      await _waitForSequentialChunk(index);
      if (await _chunkIsValid(file, expected)) return file;
      throw const AudiobookStreamException(
        'No se pudo cargar esta parte del audiolibro.',
      );
    }

    final start = index * _chunkSize;
    final end = start + expected - 1;
    final bytes = await _fetchChunkFromServer(start, end, expected);
    await _service._writeAtomically(file, bytes);
    return file;
  }

  Future<bool> _chunkIsValid(File file, int expected) async {
    try {
      return await file.exists() && await file.length() == expected;
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List> _fetchChunkFromServer(
    int start,
    int end,
    int expected,
  ) async {
    final request = await _client.getUrl(_connection.url);
    _connection.headers.forEach(request.headers.set);
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');
    final response = await request.close().timeout(
          const Duration(seconds: 25),
        );
    final status = response.statusCode;
    if (status == HttpStatus.partialContent) {
      final bytes = await _readAll(response, expected);
      if (bytes.length != expected) {
        throw AudiobookStreamException(
          'El servidor devolvió una parte incompleta del audiolibro (${bytes.length} de $expected bytes).',
        );
      }
      return bytes;
    }
    if (status == HttpStatus.ok) {
      // Some configurations ignore Range even though the probe succeeded.
      return _readSliceFromFullResponse(response, start, expected);
    }
    await _discard(response);
    if (status == HttpStatus.unauthorized || status == HttpStatus.forbidden) {
      throw const AudiobookStreamException(
        'La sesión de Jellyfin ha caducado al cargar el audiolibro.',
      );
    }
    throw AudiobookStreamException(
      'No se pudo cargar una parte del audiolibro (HTTP $status).',
    );
  }

  Future<Uint8List> _readAll(HttpClientResponse response, int expected) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (_disposed) break;
      builder.add(chunk);
      if (builder.length > expected + 1024 * 1024) {
        break;
      }
    }
    return builder.takeBytes();
  }

  Future<Uint8List> _readSliceFromFullResponse(
    HttpClientResponse response,
    int start,
    int expected,
  ) async {
    final builder = BytesBuilder(copy: false);
    var position = 0;
    await for (final chunk in response) {
      if (_disposed) break;
      final chunkEnd = position + chunk.length;
      if (chunkEnd > start && builder.length < expected) {
        final from = math.max(start, position) - position;
        final take = math.min(chunk.length - from, expected - builder.length);
        if (take > 0) builder.add(chunk.sublist(from, from + take));
      }
      position = chunkEnd;
      if (builder.length >= expected) break;
    }
    final bytes = builder.takeBytes();
    if (bytes.length != expected) {
      throw AudiobookStreamException(
        'El servidor devolvió datos incompletos al cargar el audiolibro (${bytes.length} de $expected bytes).',
      );
    }
    return bytes;
  }

  Future<void> _discard(HttpClientResponse response) async {
    try {
      final subscription = response.listen((_) {}, onError: (_) {});
      await subscription.cancel();
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  Future<void> _ensureSequentialDownload() {
    final existing = _sequentialFuture;
    if (existing != null) return existing;
    final future = _runSequentialDownload();
    _sequentialFuture = future;
    return future;
  }

  Future<void> _runSequentialDownload() async {
    try {
      if (await _allChunksCached()) {
        _sequentialDone = true;
        _notifyAllSequentialWaiters();
        return;
      }
      await _service._clearChunkFiles(_directory);

      final request = await _client.getUrl(_connection.url);
      _connection.headers.forEach(request.headers.set);
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close().timeout(
            const Duration(seconds: 25),
          );
      final status = response.statusCode;
      if (status != HttpStatus.ok && status != HttpStatus.partialContent) {
        await _discard(response);
        throw AudiobookStreamException(
          'No se pudo iniciar la descarga progresiva del audiolibro (HTTP $status).',
        );
      }

      final pending = <int>[];
      var nextChunk = 0;
      await for (final data in response) {
        if (_disposed) break;
        pending.addAll(data);
        while (nextChunk < _chunkCount) {
          final expected = _expectedChunkLength(nextChunk);
          if (pending.length < expected) break;
          final chunkBytes = Uint8List.fromList(pending.sublist(0, expected));
          pending.removeRange(0, expected);
          await _storeSequentialChunk(nextChunk, chunkBytes);
          nextChunk++;
        }
      }
      if (_disposed) return;
      if (nextChunk < _chunkCount) {
        if (pending.isNotEmpty) {
          final expected = _expectedChunkLength(nextChunk);
          if (pending.length == expected) {
            await _storeSequentialChunk(
              nextChunk,
              Uint8List.fromList(pending),
            );
            nextChunk++;
          }
        }
        if (nextChunk != _chunkCount) {
          throw const AudiobookStreamException(
            'La descarga progresiva del audiolibro terminó antes de tiempo.',
          );
        }
      }
      _sequentialDone = true;
      _notifyAllSequentialWaiters();
    } catch (error, stackTrace) {
      if (_disposed) return;
      _sequentialError = error;
      _failAllSequentialWaiters(error, stackTrace);
    }
  }

  Future<bool> _allChunksCached() async {
    for (var index = 0; index < _chunkCount; index++) {
      if (!await _chunkIsValid(_chunkFile(index), _expectedChunkLength(index))) {
        return false;
      }
    }
    return true;
  }

  Future<void> _storeSequentialChunk(int index, Uint8List bytes) async {
    final expected = _expectedChunkLength(index);
    if (bytes.length != expected) {
      throw AudiobookStreamException(
        'Parte del audiolibro con tamaño inesperado (${bytes.length} de $expected bytes).',
      );
    }
    await _service._writeAtomically(_chunkFile(index), bytes);
    if (_sequentialWaiters.containsKey(index)) {
      final waiters = _sequentialWaiters.remove(index)!;
      for (final waiter in waiters) {
        if (!waiter.isCompleted) waiter.complete();
      }
    }
  }

  Future<void> _waitForSequentialChunk(int index) async {
    final file = _chunkFile(index);
    final expected = _expectedChunkLength(index);
    while (true) {
      if (_disposed) {
        throw const AudiobookStreamException('Reproducción cancelada.');
      }
      if (await _chunkIsValid(file, expected)) return;
      if (_sequentialError != null) {
        throw _sequentialError!;
      }
      if (_sequentialDone) {
        throw const AudiobookStreamException(
          'No se pudo cargar esta parte del audiolibro.',
        );
      }
      final waiter = Completer<void>();
      (_sequentialWaiters[index] ??= <Completer<void>>[]).add(waiter);
      await waiter.future;
    }
  }

  void _notifyAllSequentialWaiters() {
    final keys = _sequentialWaiters.keys.toList(growable: false);
    for (final index in keys) {
      final waiters = _sequentialWaiters.remove(index)!;
      for (final waiter in waiters) {
        if (!waiter.isCompleted) waiter.complete();
      }
    }
  }

  void _failAllSequentialWaiters(Object error, StackTrace stackTrace) {
    final keys = _sequentialWaiters.keys.toList(growable: false);
    for (final index in keys) {
      final waiters = _sequentialWaiters.remove(index)!;
      for (final waiter in waiters) {
        if (!waiter.isCompleted) waiter.completeError(error, stackTrace);
      }
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    const cancelled = AudiobookStreamException('Reproducción cancelada.');
    _failAllSequentialWaiters(cancelled, StackTrace.current);
    _client.close(force: true);
    final server = _server;
    _server = null;
    if (server != null) {
      try {
        await server.close(force: true);
      } catch (_) {
        // Best-effort server shutdown.
      }
    }
  }
}

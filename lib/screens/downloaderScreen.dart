// Downloads a book from Jellyfin into the local library and prepares it for
// the readers (unpacks CBZ/CBR, moves PDF/EPUB/audio files into place).

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybook/l10n/app_localizations.dart';
import 'package:jellybook/models/entry.dart';
import 'package:jellybook/providers/ComicInfoXML.dart';
import 'package:jellybook/providers/parseEpub.dart';
import 'package:jellybook/services/archive_extractor.dart';
import 'package:jellybook/utils/app_paths.dart';
import 'package:jellybook/variables.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class DownloadScreen extends StatefulWidget {
  final Entry entry;
  const DownloadScreen({super.key, required this.entry});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

enum DownloadStatus {
  NotDownloaded,
  Downloading,
  Decompressing,
  Downloaded,
  Failed,
}

class _DownloadScreenState extends State<DownloadScreen> {
  static const _archiveExtensions = ['zip', 'cbz', 'rar', 'cbr'];
  static const _audioExtensions = [
    'flac',
    'mpga',
    'mp3',
    'm3u',
    'm3u8',
    'm4a',
    'm4b',
    'wav',
  ];

  late Entry entry;
  double progress = 0.0;
  int receivedBytes = 0;
  int totalBytes = 0;
  DownloadStatus status = DownloadStatus.NotDownloaded;
  String errorMessage = '';
  String currentStep = '';
  CancelToken? _cancelToken;
  bool _disposed = false;
  DateTime _lastProgressUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    entry = widget.entry;
    _start();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelToken?.cancel('Screen closed');
    super.dispose();
  }

  Future<void> _start() async {
    if (entry.downloaded && await _existingDownloadIsValid()) {
      if (!mounted) return;
      setState(() => status = DownloadStatus.Downloaded);
      return;
    }
    await _download();
  }

  Future<bool> _existingDownloadIsValid() async {
    if (entry.folderPath.isEmpty) return false;
    final folder = Directory(entry.folderPath);
    return folder.exists();
  }

  Map<String, String> _headers(SharedPreferences prefs) {
    final token = prefs.getString('accessToken') ?? '';
    final client = prefs.getString('client') ?? 'JellyBook';
    final device = prefs.getString('device') ?? 'Windows PC';
    final deviceId = prefs.getString('deviceId') ?? 'JellyBook-Windows';
    final version = prefs.getString('version') ?? '';
    return {
      'Accept': '*/*',
      'Authorization':
          'MediaBrowser Client="$client", Device="$device", DeviceId="$deviceId", Version="$version", Token="$token"',
    };
  }

  String _nameFromDisposition(String? disposition) {
    if (disposition == null) return '';
    // filename*=UTF-8''name.ext or filename="name.ext"
    final star = RegExp(r"filename\*\s*=\s*UTF-8''([^;]+)", caseSensitive: false)
        .firstMatch(disposition);
    if (star != null) {
      try {
        return Uri.decodeComponent(star.group(1)!.trim());
      } catch (_) {}
    }
    final plain = RegExp(r'filename\s*=\s*"?([^";]+)"?', caseSensitive: false)
        .firstMatch(disposition);
    return plain?.group(1)?.trim() ?? '';
  }

  Future<void> _download() async {
    if (!mounted) return;
    setState(() {
      status = DownloadStatus.Downloading;
      progress = 0.0;
      receivedBytes = 0;
      totalBytes = 0;
      errorMessage = '';
      currentStep = '';
    });

    File? tempFile;
    try {
      final prefs = await SharedPreferences.getInstance();
      final libraryDir = await resolveLibraryDirectory();
      final server = prefs.getString('server') ?? entry.url;

      String remoteName = remoteBaseName(entry.path);
      if (remoteName.isEmpty) remoteName = sanitizeFileName(entry.title);
      String extension = fileExtension(remoteName);

      final safeId = entry.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
      final folderName =
          '${sanitizeFileName(entry.title, fallback: 'book')}_${safeId.length > 8 ? safeId.substring(0, 8) : safeId}';
      final targetDir = p.join(libraryDir, folderName);

      _cancelToken = CancelToken();
      final url = '$server/Items/${entry.id}/Download';
      final dio = Dio();
      final response = await dio.get<ResponseBody>(
        url,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            ..._headers(prefs),
            'Accept-Encoding': 'identity',
          },
          followRedirects: true,
          validateStatus: (code) => code != null && code >= 200 && code < 300,
          receiveTimeout: const Duration(minutes: 30),
          sendTimeout: const Duration(seconds: 30),
        ),
        cancelToken: _cancelToken,
      );

      final dispositionName =
          _nameFromDisposition(response.headers.value('content-disposition'));
      if (dispositionName.isNotEmpty && fileExtension(dispositionName).isNotEmpty) {
        remoteName = dispositionName;
        extension = fileExtension(remoteName);
      }
      final downloadName = sanitizeFileName(remoteName, fallback: 'book${extension.isEmpty ? '' : '.$extension'}');
      await Directory(libraryDir).create(recursive: true);
      tempFile = File(p.join(libraryDir, '.$safeId.download'));
      if (await tempFile.exists()) await tempFile.delete();

      int? declaredTotal = int.tryParse(
          response.headers.value(Headers.contentLengthHeader) ?? '');
      totalBytes = declaredTotal ?? 0;

      final sink = tempFile.openWrite();
      try {
        await for (final chunk in response.data!.stream) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          final now = DateTime.now();
          if (now.difference(_lastProgressUpdate).inMilliseconds > 80) {
            _lastProgressUpdate = now;
            if (mounted) {
              setState(() {
                progress = totalBytes > 0
                    ? (receivedBytes / totalBytes).clamp(0.0, 1.0)
                    : 0.0;
              });
            }
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (_disposed) return;

      if (mounted) {
        setState(() {
          progress = 1.0;
          status = DownloadStatus.Decompressing;
          currentStep = extension.toUpperCase();
        });
      }

      await _prepareFile(
        downloadedFile: tempFile,
        fileName: downloadName,
        extension: extension,
        targetDir: targetDir,
      );

      // Success: persist and return to the previous screen.
      entry.downloaded = true;
      entry.progress = 0.0;
      entry.pageNum = 0;
      final isar = Isar.getInstance();
      await isar?.writeTxn(() async {
        await isar.entrys.put(entry);
      });
      if (!mounted) return;
      setState(() => status = DownloadStatus.Downloaded);
      Navigator.of(context).pop(entry);
    } catch (e, s) {
      logger.e('Download failed: $e\n$s');
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) await tempFile.delete();
        } catch (_) {}
      }
      if (!mounted || _disposed) return;
      final cancelled = e is DioException && CancelToken.isCancel(e);
      setState(() {
        status = DownloadStatus.Failed;
        errorMessage = cancelled ? 'Download cancelled.' : _friendlyError(e);
      });
    }
  }

  String _friendlyError(Object e) {
    if (e is DioException) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        return 'Jellyfin rejected the download (HTTP $code). Sign out and sign in again.';
      }
      if (code != null) return 'Server returned HTTP $code while downloading.';
      if (e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionTimeout) {
        return 'The connection timed out. Check your server and try again.';
      }
      return 'Could not connect to the server. Check your connection and try again.';
    }
    if (e is ArchiveExtractionException) return e.message;
    if (e is FileSystemException) {
      return 'Could not write to the library folder: ${e.message}';
    }
    return e.toString();
  }

  Future<void> _prepareFile({
    required File downloadedFile,
    required String fileName,
    required String extension,
    required String targetDir,
  }) async {
    final target = Directory(targetDir);
    if (await target.exists()) await target.delete(recursive: true);
    await target.create(recursive: true);

    if (_archiveExtensions.contains(extension)) {
      try {
        if (extension == 'zip' || extension == 'cbz') {
          await ArchiveExtractor.extractZip(downloadedFile.path, targetDir);
        } else {
          await ArchiveExtractor.extractRar(downloadedFile.path, targetDir);
        }
      } finally {
        try {
          if (await downloadedFile.exists()) await downloadedFile.delete();
        } catch (_) {}
      }
      entry.folderPath = targetDir;
      // Kept for backwards compatibility: the original archive path tells the
      // reader which kind of archive this entry came from.
      entry.filePath = p.join(p.dirname(targetDir), fileName);
      if (extension == 'zip' || extension == 'cbz' || extension == 'rar' || extension == 'cbr') {
        try {
          await parseXML(entry);
        } catch (e) {
          logger.w('ComicInfo.xml not processed: $e');
        }
      }
      return;
    }

    if (extension == 'pdf' || extension == 'epub' || _audioExtensions.contains(extension)) {
      final finalFile = File(p.join(targetDir, fileName));
      try {
        await downloadedFile.rename(finalFile.path);
      } on FileSystemException {
        await downloadedFile.copy(finalFile.path);
        await downloadedFile.delete();
      }
      entry.folderPath = targetDir;
      entry.filePath = finalFile.path;
      if (extension == 'epub') {
        try {
          await parseEpub(entry);
        } catch (e) {
          logger.w('EPUB metadata could not be read: $e');
        }
      }
      return;
    }

    try {
      if (await downloadedFile.exists()) await downloadedFile.delete();
    } catch (_) {}
    try {
      if (await target.exists()) await target.delete(recursive: true);
    } catch (_) {}
    throw ArchiveExtractionException(
        'The file type ".$extension" is not supported by JellyBook.');
  }

  Future<void> _retry() async {
    _cancelToken?.cancel('Retry');
    await _download();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final busy = status == DownloadStatus.Downloading ||
        status == DownloadStatus.Decompressing;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !busy,
        title: Text(entry.title),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      status == DownloadStatus.Failed
                          ? Icons.error_outline
                          : status == DownloadStatus.Downloaded
                              ? Icons.check_circle_outline
                              : Icons.downloading,
                      size: 56,
                      color: status == DownloadStatus.Failed
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      entry.title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 20),
                    if (status == DownloadStatus.Downloading) ...[
                      LinearProgressIndicator(
                        value: totalBytes > 0 ? progress : null,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        totalBytes > 0
                            ? '${(progress * 100).toStringAsFixed(1)}%  Â·  ${_formatBytes(receivedBytes)} / ${_formatBytes(totalBytes)}'
                            : '${_formatBytes(receivedBytes)} downloaded',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        loc?.downloadingFile ?? 'Downloading File:',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ] else if (status == DownloadStatus.Decompressing) ...[
                      const LinearProgressIndicator(minHeight: 8),
                      const SizedBox(height: 12),
                      Text(
                        '${loc?.extractingContent ?? 'Extracting Content'} (${currentStep.isEmpty ? '...' : currentStep})',
                        style: theme.textTheme.titleMedium,
                      ),
                    ] else if (status == DownloadStatus.Downloaded) ...[
                      Text(
                        loc?.fileDownloaded ?? 'File Downloaded',
                        style: theme.textTheme.titleMedium,
                      ),
                    ] else if (status == DownloadStatus.Failed) ...[
                      Text(
                        loc?.downloadFailed ??
                            'The download was unable to complete. Please try again later.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(color: theme.colorScheme.error),
                      ),
                      if (errorMessage.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SelectableText(
                          errorMessage,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(loc?.cancel ?? 'Cancel'),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh),
                            label: Text(loc?.redownload ?? 'Retry'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

// Resumable download queue (E8-T1).
//
// Downloads are independent from any screen: the queue keeps running while
// the user navigates the app, supports pause/resume/cancel, resumes partial
// files with HTTP Range/If-Range when the server allows it, retries network
// errors with exponential backoff and verifies the finished file before
// preparing it for the readers.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/service_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/download_preparer.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _RangeRestartException implements Exception {
  const _RangeRestartException();
}

enum DownloadTaskState {
  queued,
  downloading,
  paused,
  extracting,
  completed,
  failed,
  cancelled,
}

extension DownloadTaskStateX on DownloadTaskState {
  bool get isActive =>
      this == DownloadTaskState.queued ||
      this == DownloadTaskState.downloading ||
      this == DownloadTaskState.extracting;
  bool get isTerminal =>
      this == DownloadTaskState.completed ||
      this == DownloadTaskState.failed ||
      this == DownloadTaskState.cancelled;
}

class DownloadTask {
  final String id;
  final String entryId;
  String profileId;
  final String title;
  String url;
  Map<String, String> headers;
  final String libraryDir;
  final String folderName;
  String tempPath;
  String fileName;
  String extension;
  String targetDir;
  DownloadTaskState state;
  int receivedBytes;
  int totalBytes;
  int priority;
  int attempts;
  String? error;
  String? etag;
  String? lastModified;
  String? sha256;
  bool supportsRange;
  final DateTime createdAt;
  DateTime updatedAt;

  DownloadTask({
    required this.id,
    required this.entryId,
    required this.title,
    this.profileId = '',
    required this.url,
    required this.headers,
    required this.libraryDir,
    required this.folderName,
    required this.tempPath,
    required this.fileName,
    required this.extension,
    required this.targetDir,
    this.state = DownloadTaskState.queued,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.priority = 0,
    this.attempts = 0,
    this.error,
    this.etag,
    this.lastModified,
    this.sha256,
    this.supportsRange = true,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now().toUtc(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  double get progress {
    if (totalBytes > 0) {
      return (receivedBytes / totalBytes).clamp(0.0, 1.0).toDouble();
    }
    return state == DownloadTaskState.completed ? 1.0 : 0.0;
  }

  /// Never persist authorization/cookie headers to disk (E10-T3). They are
  /// rebuilt from the in-memory/secure session when a download resumes.
  static Map<String, String> sanitizedPersistedHeaders(
      Map<String, String> headers) {
    const sensitive = {
      'authorization',
      'proxy-authorization',
      'cookie',
      'set-cookie',
    };
    return <String, String>{
      for (final entry in headers.entries)
        if (!sensitive.contains(entry.key.toLowerCase()))
          entry.key: entry.value,
    };
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'entryId': entryId,
        'profileId': profileId,
        'title': title,
        'url': url,
        'headers': sanitizedPersistedHeaders(headers),
        'libraryDir': libraryDir,
        'folderName': folderName,
        'tempPath': tempPath,
        'fileName': fileName,
        'extension': extension,
        'targetDir': targetDir,
        'state': state.name,
        'receivedBytes': receivedBytes,
        'totalBytes': totalBytes,
        'priority': priority,
        'attempts': attempts,
        'error': error,
        'etag': etag,
        'lastModified': lastModified,
        'sha256': sha256,
        'supportsRange': supportsRange,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory DownloadTask.fromJson(Map<String, dynamic> json) {
    final rawState = json['state']?.toString() ?? '';
    var state = DownloadTaskState.values.firstWhere(
      (s) => s.name == rawState,
      orElse: () => DownloadTaskState.queued,
    );
    // A task that was mid-transfer when the app closed resumes from its
    // temporary file.
    if (state == DownloadTaskState.downloading ||
        state == DownloadTaskState.extracting) {
      state = DownloadTaskState.queued;
    }
    final headers = <String, String>{};
    final rawHeaders = json['headers'];
    if (rawHeaders is Map) {
      rawHeaders.forEach((key, value) {
        headers[key.toString()] = value.toString();
      });
    }
    final cleanHeaders = sanitizedPersistedHeaders(headers);
    return DownloadTask(
      id: json['id']?.toString() ?? '',
      entryId: json['entryId']?.toString() ?? '',
      profileId: json['profileId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      headers: cleanHeaders,
      libraryDir: json['libraryDir']?.toString() ?? '',
      folderName: json['folderName']?.toString() ?? '',
      tempPath: json['tempPath']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? '',
      extension: json['extension']?.toString() ?? '',
      targetDir: json['targetDir']?.toString() ?? '',
      state: state,
      receivedBytes: (json['receivedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
      priority: (json['priority'] as num?)?.toInt() ?? 0,
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      error: json['error']?.toString(),
      etag: json['etag']?.toString(),
      lastModified: json['lastModified']?.toString(),
      sha256: json['sha256']?.toString(),
      supportsRange: json['supportsRange'] != false,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }
}

typedef ProfileDatabaseRunner = Future<void> Function(
  String profileId,
  Future<void> Function(Isar isar) action,
);

Future<void> _defaultProfileDatabaseRunner(
  String profileId,
  Future<void> Function(Isar isar) action,
) {
  return ProfileManager.instance.runInProfileDatabase(profileId, action);
}

class DownloadManager extends ChangeNotifier {
  DownloadManager({
    Dio? dio,
    Future<String> Function()? libraryDirResolver,
    Future<String> Function()? queueFileResolver,
    Future<void> Function(Duration)? sleep,
    this.maxConcurrency = 2,
    this.maxRetries = 3,
    this.retryBaseDelay = const Duration(seconds: 2),
    Future<Directory> Function()? appDataResolver,
    ProfileDatabaseRunner? profileDatabaseRunner,
    Future<void> Function({
      required String profileId,
      required String entryId,
      required String folderPath,
      required String filePath,
    })? queueProfileCompletion,
  })  : _dio = dio ?? Dio(),
        _libraryDirResolver =
            libraryDirResolver ?? SharedDownloadCache.instance.serverDirectory,
        _useSharedCache = libraryDirResolver == null,
        _sleep = sleep ?? Future<void>.delayed,
        _appDataResolver = appDataResolver ?? getAppDataDirectory,
        _profileDatabaseRunner =
            profileDatabaseRunner ?? _defaultProfileDatabaseRunner,
        _queueProfileCompletion = queueProfileCompletion ??
            ProfileManager.instance.queueDownloadCompletion,
        _explicitQueueFileResolver = queueFileResolver;

  static final DownloadManager instance = DownloadManager();

  final Dio _dio;
  final bool _useSharedCache;
  final Future<String> Function() _libraryDirResolver;
  final Future<Directory> Function() _appDataResolver;
  final Future<String> Function()? _explicitQueueFileResolver;
  final Future<void> Function(Duration) _sleep;
  final ProfileDatabaseRunner _profileDatabaseRunner;
  final Future<void> Function({
    required String profileId,
    required String entryId,
    required String folderPath,
    required String filePath,
  }) _queueProfileCompletion;

  int maxConcurrency;
  int maxRetries;
  Duration retryBaseDelay;

  final Map<String, DownloadTask> _tasks = <String, DownloadTask>{};
  final Map<String, CancelToken> _cancelTokens = <String, CancelToken>{};
  final Set<String> _pausedIds = <String>{};
  final Set<String> _cancelledIds = <String>{};
  bool _processing = false;
  bool _initialized = false;
  Future<void>? _initFuture;
  bool _disposed = false;
  SharedPreferences? _prefs;

  List<DownloadTask> get tasks => _tasks.values.toList(growable: false);

  List<DownloadTask> tasksForProfile(String profileId) => _tasks.values
      .where((t) => t.profileId == profileId)
      .toList(growable: false);

  List<DownloadTask> get activeTasks {
    final list =
        _tasks.values.where((t) => t.state.isActive).toList(growable: false);
    list.sort((a, b) {
      final priority = b.priority.compareTo(a.priority);
      return priority != 0 ? priority : a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  DownloadTask? taskForEntry(String entryId, {String? profileId}) {
    final wantedProfile = profileId?.trim();
    for (final task in _tasks.values) {
      if (task.entryId != entryId) continue;
      if (wantedProfile != null &&
          wantedProfile.isNotEmpty &&
          task.profileId != wantedProfile) {
        continue;
      }
      return task;
    }
    return null;
  }

  String _taskIdFor(String profileId, String entryId) {
    final safeProfile = profileId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final safeEntry = entryId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final profilePart = safeProfile.isEmpty ? 'default' : safeProfile;
    return '${profilePart}_${safeEntry.isNotEmpty ? safeEntry : entryId}';
  }

  Future<File> _queueFile() async {
    final custom = _explicitQueueFileResolver;
    if (custom != null) return File(await custom());
    final dir = await _appDataResolver();
    return File(p.join(dir.path, 'download_queue.json'));
  }

  /// Loads persisted tasks and starts pending downloads. Safe to call many
  /// times.
  Future<void> init() {
    return _initFuture ??= _initInternal();
  }

  Future<void> _initInternal() async {
    if (_initialized) return;
    _initialized = true;
    try {
      _prefs ??= await SharedPreferences.getInstance();
    } catch (e) { logger.w('Swallowed error in download_manager.dart: $e'); }
    try {
      final file = await _queueFile();
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is List) {
          for (final item in raw) {
            if (item is Map) {
              final task =
                  DownloadTask.fromJson(Map<String, dynamic>.from(item));
              // Completed/cancelled tasks are terminal and not restored.
              // Paused and failed tasks are preserved (E10-T5): paused stays
              // paused until the user resumes it and failed keeps its error
              // for manual retry.
              if (task.id.isEmpty ||
                  task.state == DownloadTaskState.completed ||
                  task.state == DownloadTaskState.cancelled) {
                continue;
              }
              if (task.profileId.trim().isEmpty) {
                task.profileId =
                    await SharedDownloadCache.instance.currentProfileId();
              }
              // Validate that a partial file still exists if bytes were
              // counted; otherwise restart from zero.
              if (task.receivedBytes > 0) {
                final temp = File(task.tempPath);
                if (!await temp.exists()) {
                  task.receivedBytes = 0;
                } else {
                  final length = await temp.length();
                  if (length < task.receivedBytes) {
                    task.receivedBytes = length;
                  }
                }
              }
              if (task.state == DownloadTaskState.queued) {
                task.error = null;
              }
              _tasks[task.id] = task;
            }
          }
        }
      }
    } catch (e) {
      logger.w('Could not load download queue: $e');
    }
    _notify();
    unawaited(_processQueue());
  }

  Future<void> _persistQueue() async {
    try {
      final file = await _queueFile();
      await file.parent.create(recursive: true);
      final persistable = _tasks.values
          .where((t) =>
              t.state != DownloadTaskState.completed &&
              t.state != DownloadTaskState.cancelled)
          .map((t) => t.toJson())
          .toList();
      await file.writeAsString(jsonEncode(persistable));
    } catch (e) {
      logger.w('Could not persist download queue: $e');
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _touch(DownloadTask task, {bool persist = true}) {
    task.updatedAt = DateTime.now().toUtc();
    if (persist) unawaited(_persistQueue());
    _notify();
  }

  /// Adds a book to the download queue. If the entry is already queued or
  /// downloading, the existing task is returned (updating its priority).
  Future<DownloadTask> enqueue({
    required String entryId,
    required String title,
    required Map<String, String> headers,
    String? url,
    String? libraryDir,
    String? remoteName,
    int priority = 0,
    String? profileId,
  }) async {
    await init();
    final resolvedProfile = (profileId ?? '').trim().isNotEmpty
        ? profileId!.trim()
        : await SharedDownloadCache.instance.currentProfileId();
    final effectiveProfileId =
        resolvedProfile.isEmpty ? 'default' : resolvedProfile;
    final existing =
        taskForEntry(entryId, profileId: effectiveProfileId);
    if (existing != null &&
        existing.state != DownloadTaskState.cancelled &&
        existing.state != DownloadTaskState.failed) {
      if (existing.state == DownloadTaskState.completed &&
          await Directory(existing.targetDir).exists()) {
        return existing;
      }
      existing.priority = priority;
      if (existing.state == DownloadTaskState.paused) {
        await resume(existing.id);
      }
      return existing;
    }

    final prefsDir = libraryDir ?? await _libraryDirResolver();
    await Directory(prefsDir).create(recursive: true);
    final safeId = entryId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    var name = remoteName ?? '';
    if (name.isEmpty) name = sanitizeFileName(title);
    var extension = fileExtension(name);
    if (extension.isEmpty) {
      // Unknown extension until the response headers arrive.
      extension = '';
    }
    final folderName = downloadFolderName(entryId, title);
    var targetDir = p.join(prefsDir, folderName);
    // Avoid two queued/active tasks sharing the same physical target folder
    // (including the same item being downloaded by two profiles at once).
    var suffix = 2;
    while (_tasks.values.any((t) =>
        t.state.isActive && t.targetDir == targetDir)) {
      targetDir = p.join(prefsDir, '${folderName}_$suffix');
      suffix++;
    }
    final tempPath = p.join(
        prefsDir, '.$safeId.${DateTime.now().microsecondsSinceEpoch}.part');
    final task = DownloadTask(
      id: _taskIdFor(effectiveProfileId, entryId),
      entryId: entryId,
      profileId: effectiveProfileId,
      title: title,
      url: url ?? '',
      headers: headers,
      libraryDir: prefsDir,
      folderName: folderName,
      tempPath: tempPath,
      fileName: sanitizeFileName(name,
          fallback: 'book${extension.isEmpty ? '' : '.$extension'}'),
      extension: extension,
      targetDir: targetDir,
      priority: priority,
    );
    _tasks[task.id] = task;
    _cancelledIds.remove(task.id);
    _pausedIds.remove(task.id);
    _touch(task);
    unawaited(_processQueue());
    return task;
  }

  /// Pauses an active task. The partial file is kept so it can resume later.
  Future<void> pause(String taskId) async {
    final task = _tasks[taskId];
    if (task == null) return;
    if (task.state == DownloadTaskState.queued) {
      task.state = DownloadTaskState.paused;
      _touch(task, persist: false);
      await _persistQueue();
      return;
    }
    if (task.state != DownloadTaskState.downloading) return;
    _pausedIds.add(taskId);
    task.state = DownloadTaskState.paused;
    _cancelTokens[taskId]?.cancel('paused');
    _touch(task, persist: false);
    await _persistQueue();
  }

  /// Resumes a paused or failed task from its last received byte.
  Future<void> resume(String taskId) async {
    final task = _tasks[taskId];
    if (task == null) return;
    if (task.state != DownloadTaskState.paused &&
        task.state != DownloadTaskState.failed) {
      return;
    }
    _pausedIds.remove(taskId);
    _cancelledIds.remove(taskId);
    task.error = null;
    task.attempts = 0;
    task.state = DownloadTaskState.queued;
    _touch(task);
    unawaited(_processQueue());
  }

  /// Cancels a task and removes its temporary/partial files. If extraction is
  /// already in progress, the running [_run] loop performs the cleanup after
  /// [_prepare] returns so no files or cache references are left behind.
  Future<void> cancel(String taskId) async {
    final task = _tasks[taskId];
    if (task == null) return;
    final wasExtracting = task.state == DownloadTaskState.extracting;
    _cancelledIds.add(taskId);
    _pausedIds.remove(taskId);
    _cancelTokens[taskId]?.cancel('cancelled');
    if (task.state != DownloadTaskState.completed) {
      task.state = DownloadTaskState.cancelled;
      task.error = null;
      _touch(task);
    }
    if (!wasExtracting) {
      await _deleteTemp(task);
    }
    unawaited(_persistQueue());
  }

  /// Removes a finished/failed entry from the queue list.
  Future<void> remove(String taskId) async {
    final task = _tasks.remove(taskId);
    if (task == null) return;
    _cancelledIds.remove(taskId);
    _pausedIds.remove(taskId);
    await _deleteTemp(task);
    _touch(task);
  }

  Future<void> _cleanupTargetDir(DownloadTask task) async {
    try {
      final dir = Directory(task.targetDir);
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) { logger.w('Swallowed error in download_manager.dart: $e'); }
  }

  Future<void> _cleanupPrepared(PreparedDownload prepared) async {
    try {
      final folder = Directory(prepared.folderPath);
      if (await folder.exists()) await folder.delete(recursive: true);
    } catch (e) { logger.w('Swallowed error in download_manager.dart: $e'); }
    try {
      final file = File(prepared.filePath);
      final folderPath = p.normalize(prepared.folderPath);
      final filePath = p.normalize(prepared.filePath);
      final insideFolder =
          p.isWithin(folderPath, filePath) || p.equals(folderPath, filePath);
      if (!insideFolder && await file.exists()) await file.delete();
    } catch (e) { logger.w('Swallowed error in download_manager.dart: $e'); }
  }

  Future<void> _deleteTemp(DownloadTask task) async {
    try {
      final temp = File(task.tempPath);
      if (await temp.exists()) await temp.delete();
      final meta = File('${task.tempPath}.meta');
      if (await meta.exists()) await meta.delete();
    } catch (e) { logger.w('Swallowed error in download_manager.dart: $e'); }
  }

  /// Pauses queued/downloading tasks of [profileId] so switching to another
  /// profile does not leave active transfers for the previous one (E10-T8).
  Future<void> pauseProfileTasks(String profileId) async {
    final ids = _tasks.values
        .where((t) =>
            t.profileId == profileId &&
            (t.state == DownloadTaskState.queued ||
                t.state == DownloadTaskState.downloading))
        .map((t) => t.id)
        .toList();
    for (final id in ids) {
      await pause(id);
    }
  }

  /// Pauses all active tasks (used when the user explicitly requests it).
  Future<void> pauseAll() async {
    for (final task in activeTasks) {
      await pause(task.id);
    }
  }

  /// Resumes all paused tasks.
  Future<void> resumeAll() async {
    for (final task in _tasks.values.toList()) {
      if (task.state == DownloadTaskState.paused) {
        await resume(task.id);
      }
    }
  }

  Future<void> clearCompleted() async {
    final ids = _tasks.values
        .where((t) =>
            t.state == DownloadTaskState.completed ||
            t.state == DownloadTaskState.cancelled)
        .map((t) => t.id)
        .toList();
    for (final id in ids) {
      _tasks.remove(id);
    }
    if (ids.isNotEmpty) {
      await _persistQueue();
      _notify();
    }
  }

  Future<void> _processQueue() async {
    if (_processing) return;
    _processing = true;
    try {
      var active = _tasks.values
          .where((t) =>
              t.state == DownloadTaskState.downloading ||
              t.state == DownloadTaskState.extracting)
          .length;
      while (active < maxConcurrency) {
        final next = _nextQueued();
        if (next == null) break;
        active++;
        unawaited(_run(next));
      }
    } finally {
      _processing = false;
    }
  }

  DownloadTask? _nextQueued() {
    final queued = _tasks.values
        .where((t) => t.state == DownloadTaskState.queued)
        .toList();
    if (queued.isEmpty) return null;
    queued.sort((a, b) {
      final priority = b.priority.compareTo(a.priority);
      if (priority != 0) return priority;
      return a.createdAt.compareTo(b.createdAt);
    });
    return queued.first;
  }

  void _scheduleMore() => unawaited(_processQueue());

  Future<void> _run(DownloadTask task) async {
    try {
      if (_cancelledIds.contains(task.id) || _pausedIds.contains(task.id)) {
        return;
      }
      task.state = DownloadTaskState.downloading;
      task.error = null;
      _touch(task, persist: false);
      while (true) {
        final cancelToken = CancelToken();
        _cancelTokens[task.id] = cancelToken;
        try {
          await _downloadStream(task, cancelToken);
          if (_cancelledIds.contains(task.id)) {
            task.state = DownloadTaskState.cancelled;
            _touch(task, persist: false);
            return;
          }
          if (_pausedIds.contains(task.id)) {
            task.state = DownloadTaskState.paused;
            await _syncReceivedFromDisk(task);
            _touch(task);
            return;
          }

          // Integrity verification.
          final tempFile = File(task.tempPath);
          await verifyDownloadedFile(
            file: tempFile,
            expectedBytes: task.totalBytes > 0 ? task.totalBytes : null,
            extension: task.extension,
          );
          if (_cancelledIds.contains(task.id)) {
            await _deleteTemp(task);
            task.state = DownloadTaskState.cancelled;
            task.error = null;
            _touch(task, persist: false);
            return;
          }
          task.sha256 = await _sha256File(tempFile);
          task.receivedBytes = await tempFile.length();
          if (task.totalBytes <= 0) task.totalBytes = task.receivedBytes;

          task.state = DownloadTaskState.extracting;
          _touch(task, persist: false);
          final prepared = await _prepare(task, tempFile);
          // Cancellation may arrive while extracting/preparing: do not mark
          // completed, do not update entries/references and clean all output.
          if (_cancelledIds.contains(task.id)) {
            await _cleanupPrepared(prepared);
            await _deleteTemp(task);
            task.state = DownloadTaskState.cancelled;
            task.error = null;
            _touch(task);
            return;
          }
          await _finalizePrepared(task, prepared);
          if (_cancelledIds.contains(task.id)) {
            // Cancelled during finalization: roll back the prepared files.
            await _cleanupPrepared(prepared);
            task.state = DownloadTaskState.cancelled;
            task.error = null;
            _touch(task);
            return;
          }
          task.state = DownloadTaskState.completed;
          task.error = null;
          await _deleteTemp(task);
          await _persistQueue();
          _notify();
          return;
        } catch (e, s) {
          final cancelled = _cancelledIds.contains(task.id);
          final paused = _pausedIds.contains(task.id);
          if (cancelled) {
            await _deleteTemp(task);
            await _cleanupTargetDir(task);
            task.state = DownloadTaskState.cancelled;
            task.error = null;
            _touch(task, persist: false);
            return;
          }
          if (paused) {
            task.state = DownloadTaskState.paused;
            await _syncReceivedFromDisk(task);
            _touch(task);
            return;
          }
          logger.w('Download ${task.entryId} failed: $e\n$s');
          final canRetry = _isRetryable(e) && task.attempts < maxRetries;
          if (canRetry) {
            task.attempts++;
            task.error = null;
            _touch(task, persist: true);
            final delay = Duration(
              milliseconds: (retryBaseDelay.inMilliseconds *
                      (1 << (task.attempts - 1).clamp(0, 8)))
                  .clamp(0, 60000),
            );
            if (delay > Duration.zero) await _sleep(delay);
            if (_cancelledIds.contains(task.id) ||
                _pausedIds.contains(task.id)) {
              continue;
            }
            continue;
          }
          // Network errors keep the partial file if the server supports ranges
          // so the user can resume manually; integrity errors start over.
          if (e is DownloadIntegrityException) {
            await _deleteTemp(task);
            task.receivedBytes = 0;
          }
          task.state = DownloadTaskState.failed;
          task.error = _friendlyError(e);
          _touch(task);
          return;
        } finally {
          _cancelTokens.remove(task.id);
        }
      }
    } finally {
      _scheduleMore();
    }
  }

  Future<void> _syncReceivedFromDisk(DownloadTask task) async {
    try {
      final temp = File(task.tempPath);
      if (await temp.exists()) {
        task.receivedBytes = await temp.length();
      }
    } catch (e) { logger.w('Swallowed error in download_manager.dart: $e'); }
  }

  bool _isRetryable(Object e) {
    if (e is _RangeRestartException) return true;
    if (e is DownloadIntegrityException) return false;
    if (e is DioException) {
      if (CancelToken.isCancel(e)) return false;
      final code = e.response?.statusCode;
      if (code != null) {
        return code == 408 || code == 429 || code >= 500;
      }
      return e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.unknown;
    }
    if (e is SocketException || e is HttpException || e is TimeoutException) {
      return true;
    }
    return false;
  }

  String _friendlyError(Object e) {
    final l = ServiceLocalizations.current;
    if (e is _RangeRestartException) {
      return l?.downloadRangeRestartError ??
          'The server could not resume the download. Try again.';
    }
    if (e is DownloadIntegrityException) return e.message;
    if (e is DioException) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        return l?.downloadRejected('$code') ??
            'Jellyfin rejected the download (HTTP $code). Sign out and sign in again.';
      }
      if (code != null) {
        return l?.downloadHttpError('$code') ??
            'Server returned HTTP $code while downloading.';
      }
      if (e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionTimeout) {
        return l?.downloadTimeout ??
            'The connection timed out. Check your server and try again.';
      }
      return l?.downloadConnectionError ??
          'Could not connect to the server. Check your connection and try again.';
    }
    if (e is FileSystemException) {
      return l?.downloadWriteError(e.message) ??
          'Could not write to the library folder: ${e.message}';
    }
    return e.toString();
  }

  Future<void> _downloadStream(
      DownloadTask task, CancelToken cancelToken) async {
    final tempFile = File(task.tempPath);
    await tempFile.parent.create(recursive: true);
    var offset = 0;
    if (task.supportsRange && task.receivedBytes > 0) {
      if (await tempFile.exists()) {
        final length = await tempFile.length();
        offset = length < task.receivedBytes ? length : task.receivedBytes;
      }
    }
    if (offset > 0) {
      // Trim any partial tail written after the recorded byte count.
      final raf = await tempFile.open(mode: FileMode.append);
      await raf.truncate(offset);
      await raf.close();
    } else {
      if (await tempFile.exists()) await tempFile.delete();
      task.receivedBytes = 0;
      await tempFile.create(recursive: true);
    }

    final headers = <String, String>{
      ...task.headers,
      'Accept-Encoding': 'identity',
    };
    if (!headers.keys.any((key) => key.toLowerCase() == 'authorization')) {
      final prefs = _prefs;
      final token = prefs != null
          ? SessionStore.tokenFromPreferences(prefs)
          : SessionStore.accessToken;
      if (token.isNotEmpty) {
        headers.addAll(downloadAuthHeaders(
          token: token,
          client: prefs?.getString('client') ?? 'Jellybris',
          device: prefs?.getString('device') ?? 'Windows PC',
          deviceId: prefs?.getString('deviceId') ?? 'Jellybris-Windows',
          version: prefs?.getString('version') ?? '',
        ));
      }
    }
    if (offset > 0) {
      headers['Range'] = 'bytes=$offset-';
      final validator = task.etag ?? task.lastModified;
      if (validator != null && validator.isNotEmpty) {
        headers['If-Range'] = validator;
      }
    }

    final response = await _dio.get<ResponseBody>(
      task.url,
      options: Options(
        responseType: ResponseType.stream,
        headers: headers,
        followRedirects: true,
        validateStatus: (code) =>
            code != null && ((code >= 200 && code < 300) || code == 416),
        receiveTimeout: const Duration(minutes: 30),
        sendTimeout: const Duration(seconds: 30),
      ),
      cancelToken: cancelToken,
    );

    final status = response.statusCode ?? 0;
    if (status == 416 && offset > 0) {
      // The server considers the range unsatisfiable. If we already have the
      // complete file, finish; otherwise restart from zero.
      if (task.totalBytes > 0 && offset >= task.totalBytes) {
        return;
      }
      await tempFile.delete();
      task.receivedBytes = 0;
      task.totalBytes = 0;
      task.etag = null;
      task.lastModified = null;
      // Retry from scratch on the next attempt.
      throw const _RangeRestartException();
    }

    final disposition = response.headers.value('content-disposition');
    final dispositionName = _nameFromDisposition(disposition);
    if (dispositionName.isNotEmpty &&
        fileExtension(dispositionName).isNotEmpty) {
      task.fileName = sanitizeFileName(dispositionName);
      task.extension = fileExtension(dispositionName);
    }
    task.etag = response.headers.value('etag') ?? task.etag;
    task.lastModified =
        response.headers.value('last-modified') ?? task.lastModified;
    final acceptRanges =
        response.headers.value('accept-ranges')?.toLowerCase() ?? '';
    final contentRange = response.headers.value('content-range');
    if (status == 206) {
      task.supportsRange = true;
      final total = _totalFromContentRange(contentRange);
      final length = int.tryParse(
          response.headers.value(Headers.contentLengthHeader) ?? '');
      if (total != null) {
        task.totalBytes = total;
      } else if (length != null) {
        task.totalBytes = offset + length;
      }
      if (length == 0) {
        // Nothing new; if we already have the expected total we are done.
        if (task.totalBytes <= 0 || offset < task.totalBytes) {
          throw DioException(
            requestOptions: response.requestOptions,
            response: response,
            type: DioExceptionType.badResponse,
            error: 'Empty range response',
          );
        }
        return;
      }
    } else {
      // 200: server ignored Range or this is a fresh download.
      if (offset > 0) {
        // Cannot resume with this server; truncate the partial file and start
        // over. Reopening in write mode avoids Windows file-lock races that
        // deleting immediately after closing may hit.
        final reset = await tempFile.open(mode: FileMode.write);
        await reset.truncate(0);
        await reset.close();
        offset = 0;
      }
      task.supportsRange = acceptRanges != 'none';
      final length = int.tryParse(
          response.headers.value(Headers.contentLengthHeader) ?? '');
      task.totalBytes = length ?? 0;
    }
    task.receivedBytes = offset;

    final sink = tempFile.openWrite(mode: FileMode.append);
    try {
      await for (final chunk in response.data!.stream) {
        if (_cancelledIds.contains(task.id) || _pausedIds.contains(task.id)) {
          cancelToken.cancel('stopped');
          break;
        }
        sink.add(chunk);
        task.receivedBytes += chunk.length;
        final now = DateTime.now();
        if (now.difference(_lastProgressEmit).inMilliseconds > 80) {
          _lastProgressEmit = now;
          _notify();
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  DateTime _lastProgressEmit = DateTime.fromMillisecondsSinceEpoch(0);

  int? _totalFromContentRange(String? header) {
    if (header == null) return null;
    final match = RegExp(r'/(\d+)\s*$').firstMatch(header);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  String _nameFromDisposition(String? disposition) {
    if (disposition == null) return '';
    final star =
        RegExp(r"filename\*\s*=\s*UTF-8''([^;]+)", caseSensitive: false)
            .firstMatch(disposition);
    if (star != null) {
      try {
        return Uri.decodeComponent(star.group(1)!.trim());
      } catch (e) { logger.w('Swallowed error in download_manager.dart: $e'); }
    }
    final plain = RegExp(r'filename\s*=\s*"?([^";]+)"?', caseSensitive: false)
        .firstMatch(disposition);
    return plain?.group(1)?.trim() ?? '';
  }

  Future<String> _sha256File(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  Future<PreparedDownload> _prepare(
      DownloadTask task, File tempFile) async {
    final profileId = task.profileId.trim().isNotEmpty
        ? task.profileId.trim()
        : await SharedDownloadCache.instance.currentProfileId();
    PreparedDownload? prepared;
    var handled = false;
    try {
      await _profileDatabaseRunner(profileId, (isar) async {
        handled = true;
        Entry? entry;
        try {
          entry = await isar.entrys
              .where()
              .idEqualTo(task.entryId)
              .findFirst();
        } catch (e) {
          logger.w('Could not load entry before preparing download: $e');
        }
        prepared = await prepareDownloadedFile(
          downloadedFile: tempFile,
          fileName: task.fileName,
          extension: task.extension,
          targetDir: task.targetDir,
          entry: entry,
          isar: isar,
        );
      });
    } catch (e) {
      logger.w('Could not prepare download in profile $profileId: $e');
      rethrow;
    }
    if (!handled) {
      prepared = await prepareDownloadedFile(
        downloadedFile: tempFile,
        fileName: task.fileName,
        extension: task.extension,
        targetDir: task.targetDir,
      );
    }
    return prepared!;
  }

  Future<void> _finalizePrepared(
    DownloadTask task,
    PreparedDownload preparedDownload,
  ) async {
    final profileId = task.profileId.trim().isNotEmpty
        ? task.profileId.trim()
        : await SharedDownloadCache.instance.currentProfileId();
    if (_cancelledIds.contains(task.id)) {
      await _cleanupPrepared(preparedDownload);
      return;
    }
    var persisted = false;
    try {
      await _profileDatabaseRunner(profileId, (isar) async {
        persisted = true;
        try {
          // Re-read after metadata parsing so tags/fields are preserved.
          final current =
              await isar.entrys.where().idEqualTo(task.entryId).findFirst();
          if (current == null) return;
          current.downloaded = true;
          // Keep any progress already made (for example while streaming or
          // reading from another device) when the local copy finishes.
          current.folderPath = preparedDownload.folderPath;
          current.filePath = preparedDownload.filePath;
          await isar.writeTxn(() async {
            await isar.entrys.put(current);
          });
        } catch (e) {
          logger.w('Could not persist downloaded entry: $e');
        }
      });
    } catch (e) {
      logger.w('Could not update profile $profileId for download: $e');
    }
    if (_cancelledIds.contains(task.id)) {
      await _cleanupPrepared(preparedDownload);
      return;
    }
    if (persisted) {
      try {
        await AchievementService.instance.onDownloadCompleted();
      } catch (_) {}
    }
    if (!persisted) {
      await _queueProfileCompletion(
        profileId: profileId,
        entryId: task.entryId,
        folderPath: preparedDownload.folderPath,
        filePath: preparedDownload.filePath,
      );
    }
    if (_cancelledIds.contains(task.id)) {
      await _cleanupPrepared(preparedDownload);
      return;
    }
    if (_useSharedCache) {
      await SharedDownloadCache.instance.addReference(
        preparedDownload.folderPath,
        profileId: profileId,
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final token in _cancelTokens.values) {
      token.cancel('disposed');
    }
    _cancelTokens.clear();
    super.dispose();
  }
}

/// Rebuilds the Jellyfin authorization header from stored preferences.
Map<String, String> downloadAuthHeaders({
  required String token,
  String client = 'Jellybris',
  String device = 'Windows PC',
  String deviceId = 'Jellybris-Windows',
  String version = '',
}) {
  return {
    'Accept': '*/*',
    'Authorization':
        'MediaBrowser Client="$client", Device="$device", DeviceId="$deviceId", Version="$version", Token="$token"',
  };
}

// Downloads a book from Jellyfin into the local library.
//
// The actual transfer is handled by DownloadManager (resumable queue with
// pause/resume/cancel and retries); this screen only presents the state of
// the task for the selected entry.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class DownloadScreen extends StatefulWidget {
  final Entry entry;
  const DownloadScreen({super.key, required this.entry});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  late Entry entry;
  final DownloadManager _manager = DownloadManager.instance;
  String? _taskId;
  String? _profileId;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    entry = widget.entry;
    _manager.addListener(_onManagerChanged);
    unawaited(_start());
  }

  @override
  void dispose() {
    _disposed = true;
    _manager.removeListener(_onManagerChanged);
    super.dispose();
  }

  DownloadTask? get _task {
    if (_taskId != null) {
      for (final task in _manager.tasks) {
        if (task.id == _taskId) return task;
      }
    }
    return _manager.taskForEntry(entry.id, profileId: _profileId);
  }

  void _onManagerChanged() {
    if (!mounted || _disposed) return;
    final task = _task;
    if (task != null &&
        task.state == DownloadTaskState.completed &&
        !entry.downloaded) {
      unawaited(_markCompletedIfValid(task));
    }
    setState(() {});
  }

  Future<void> _markCompletedIfValid(DownloadTask task) async {
    final insideFile = p.join(task.targetDir, task.fileName);
    final siblingFile = p.join(p.dirname(task.targetDir), task.fileName);
    var valid = await SharedDownloadCache.isValidDownload(
      folderPath: task.targetDir,
      filePath: insideFile,
    );
    if (!valid) {
      valid = await SharedDownloadCache.isValidDownload(
        folderPath: task.targetDir,
        filePath: siblingFile,
      );
    }
    if (!valid || !mounted || _disposed) return;
    setState(() {
      entry.downloaded = true;
      entry.progress = 0.0;
      entry.pageNum = 0;
    });
  }

  Future<bool> _existingDownloadIsValid() async {
    if (entry.folderPath.isEmpty && entry.filePath.isEmpty) return false;
    return SharedDownloadCache.isValidDownload(
      folderPath: entry.folderPath,
      filePath: entry.filePath,
    );
  }

  Future<void> _start() async {
    _profileId = await SharedDownloadCache.instance.currentProfileId();
    if (entry.downloaded && await _existingDownloadIsValid()) {
      await SharedDownloadCache.instance
          .addReference(entry.folderPath, profileId: _profileId);
      return;
    }
    // The same book may already be cached by another profile on this device.
    final cached = await SharedDownloadCache.instance.findCachedDownload(
      entryId: entry.id,
      title: entry.title,
      remoteName: remoteBaseName(entry.path),
    );
    if (cached != null) {
      entry.downloaded = true;
      entry.folderPath = cached.folderPath;
      entry.filePath = cached.filePath;
      final isar = Isar.getInstance();
      await isar?.writeTxn(() async {
        await isar.entrys.put(entry);
      });
      await SharedDownloadCache.instance
          .addReference(cached.folderPath, profileId: _profileId);
      if (mounted) setState(() {});
      return;
    }
    await _manager.init();
    final prefs = await SharedPreferences.getInstance();
    final server = prefs.getString('server') ?? entry.url;
    final token = SessionStore.tokenFromPreferences(prefs);
    final existing =
        _manager.taskForEntry(entry.id, profileId: _profileId);
    if (existing != null &&
        existing.state != DownloadTaskState.completed &&
        existing.state != DownloadTaskState.cancelled) {
      _taskId = existing.id;
      if (existing.state == DownloadTaskState.paused) {
        await _manager.resume(existing.id);
      }
      if (mounted) setState(() {});
      return;
    }
    var remoteName = remoteBaseName(entry.path);
    if (remoteName.isEmpty) remoteName = sanitizeFileName(entry.title);
    final task = await _manager.enqueue(
      entryId: entry.id,
      title: entry.title,
      url: '$server/Items/${entry.id}/Download',
      remoteName: remoteName,
      profileId: _profileId,
      headers: downloadAuthHeaders(
        token: token,
        client: prefs.getString('client') ?? 'Jellybris',
        device: prefs.getString('device') ?? 'Windows PC',
        deviceId: prefs.getString('deviceId') ?? 'Jellybris-Windows',
        version: prefs.getString('version') ?? '',
      ),
    );
    _taskId = task.id;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final task = _task;
    final state = task?.state ??
        (entry.downloaded
            ? DownloadTaskState.completed
            : DownloadTaskState.queued);
    final busy = state == DownloadTaskState.queued ||
        state == DownloadTaskState.downloading ||
        state == DownloadTaskState.extracting;
    final progress = task?.progress ?? 0.0;
    final receivedBytes = task?.receivedBytes ?? 0;
    final totalBytes = task?.totalBytes ?? 0;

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
                      state == DownloadTaskState.failed
                          ? Icons.error_outline
                          : state == DownloadTaskState.completed
                              ? Icons.check_circle_outline
                              : state == DownloadTaskState.paused
                                  ? Icons.pause_circle_outline
                                  : Icons.downloading,
                      size: 56,
                      color: state == DownloadTaskState.failed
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
                    if (state == DownloadTaskState.queued) ...[
                      const LinearProgressIndicator(minHeight: 8),
                      const SizedBox(height: 12),
                      Text(
                        'Waiting in download queue…',
                        style: theme.textTheme.titleMedium,
                      ),
                    ] else if (state == DownloadTaskState.downloading) ...[
                      LinearProgressIndicator(
                        value: totalBytes > 0 ? progress : null,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        totalBytes > 0
                            ? '${(progress * 100).toStringAsFixed(1)}%  ·  ${_formatBytes(receivedBytes)} / ${_formatBytes(totalBytes)}'
                            : '${_formatBytes(receivedBytes)} downloaded',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        loc?.downloadingFile ?? 'Downloading File:',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            key: const Key('downloadPauseButton'),
                            onPressed: task == null
                                ? null
                                : () => _manager.pause(task.id),
                            icon: const Icon(Icons.pause),
                            label: const Text('Pause'),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            key: const Key('downloadCancelButton'),
                            onPressed: task == null
                                ? null
                                : () async {
                                    await _manager.cancel(task.id);
                                    if (mounted && !_disposed) {
                                      Navigator.of(context).pop();
                                    }
                                  },
                            icon: const Icon(Icons.close),
                            label: Text(loc?.cancel ?? 'Cancel'),
                          ),
                        ],
                      ),
                    ] else if (state == DownloadTaskState.paused) ...[
                      LinearProgressIndicator(
                        value: totalBytes > 0 ? progress : 0,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Paused  ·  ${_formatBytes(receivedBytes)}${totalBytes > 0 ? ' / ${_formatBytes(totalBytes)}' : ''}',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            key: const Key('downloadCancelButton'),
                            onPressed: task == null
                                ? null
                                : () async {
                                    await _manager.cancel(task.id);
                                    if (mounted && !_disposed) {
                                      Navigator.of(context).pop();
                                    }
                                  },
                            icon: const Icon(Icons.close),
                            label: Text(loc?.cancel ?? 'Cancel'),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            key: const Key('downloadResumeButton'),
                            onPressed: task == null
                                ? null
                                : () => _manager.resume(task.id),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Resume'),
                          ),
                        ],
                      ),
                    ] else if (state == DownloadTaskState.extracting) ...[
                      const LinearProgressIndicator(minHeight: 8),
                      const SizedBox(height: 12),
                      Text(
                        '${loc?.extractingContent ?? 'Extracting Content'} (${(task?.extension ?? '').toUpperCase()})',
                        style: theme.textTheme.titleMedium,
                      ),
                    ] else if (state == DownloadTaskState.completed) ...[
                      Text(
                        loc?.fileDownloaded ?? 'File Downloaded',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(entry),
                        child: const Text('Done'),
                      ),
                    ] else if (state == DownloadTaskState.failed) ...[
                      Text(
                        loc?.downloadFailed ??
                            'The download was unable to complete. Please try again later.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(color: theme.colorScheme.error),
                      ),
                      if (task?.error != null && task!.error!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SelectableText(
                          task.error!,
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
                            key: const Key('downloadRetryButton'),
                            onPressed: task == null
                                ? null
                                : () => _manager.resume(task.id),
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

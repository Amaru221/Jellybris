// Downloaded books: read offline, inspect, or delete from disk.

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/deleteComic.dart';
import 'package:jellybris/screens/download_folder_screen.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  Future<List<Entry>>? _entriesFuture;
  String _libraryPath = '';

  @override
  void initState() {
    super.initState();
    _reload();
    unawaited(DownloadManager.instance.init());
  }

  void _reload() {
    setState(() {
      _entriesFuture = _load();
    });
  }

  Future<List<Entry>> _load() async {
    _libraryPath = await SharedDownloadCache.instance.rootDirectory();
    final isar = Isar.getInstance();
    if (isar == null) return [];
    final list =
        await isar.entrys.where().filter().downloadedEqualTo(true).findAll();
    list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return list;
  }

  Future<void> _openLibraryFolder() async {
    final path = _libraryPath.isNotEmpty
        ? _libraryPath
        : await SharedDownloadCache.instance.rootDirectory();
    await Directory(path).create(recursive: true);
    // Android/iOS keep downloads in the app sandbox and have no xdg-open or
    // desktop file manager access to it; browse the same folder in-app.
    if (Platform.isAndroid || Platform.isIOS) {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DownloadFolderScreen(rootPath: path),
        ),
      );
      return;
    }
    try {
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [path]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [path]);
      } else {
        await Process.start('xdg-open', [path]);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotOpenFolder('$e'))),
      );
    }
  }

  Future<void> _delete(Entry entry) async {
    final deleted = await deleteComic(entry.id, context);
    if (deleted && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final compactAppBar = MediaQuery.sizeOf(context).width < 560;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.refresh_rounded),
          tooltip: loc?.refresh ?? 'Refresh',
          onPressed: _reload,
        ),
        title: Text(
          loc?.downloads ?? 'Downloads',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (compactAppBar)
            IconButton(
              tooltip: context.l10n.openLibraryFolder,
              icon: Icon(Icons.folder_open_rounded),
              onPressed: _openLibraryFolder,
            )
          else
            TextButton.icon(
              onPressed: _openLibraryFolder,
              icon: Icon(Icons.folder_open_rounded, size: 19),
              label: Text(context.l10n.openLibraryFolder),
            ),
          SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          ListenableBuilder(
            listenable: DownloadManager.instance,
            builder: (context, _) => _buildQueueSection(context),
          ),
          Expanded(
            child: FutureBuilder<List<Entry>>(
              future: _entriesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('${snapshot.error}'));
                }
                final entries = snapshot.data ?? [];
                if (entries.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.download_for_offline_outlined,
                              size: 64,
                              color: theme.colorScheme.onSurfaceVariant),
                          SizedBox(height: 14),
                          Text(
                            loc?.noBooksFound ??
                                'No books have been downloaded yet',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Open a book from your library and choose Download to read it offline.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 1040),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(22),
                      itemCount: entries.length,
                      separatorBuilder: (_, __) => SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        InfoScreen(entry: entry)),
                              );
                              if (mounted) _reload();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 58,
                                    child: RoundedImageWithShadow(
                                      imageUrl: entry.imagePath,
                                      radius: 8,
                                    ),
                                  ),
                                  SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700),
                                        ),
                                        SizedBox(height: 4),
                                        Text(
                                          [
                                            entry.type == EntryType.audiobook
                                                ? 'Audiobook'
                                                : 'Book',
                                            if (entry.progress > 0)
                                              '${entry.progress.toStringAsFixed(0)}% ${entry.type == EntryType.audiobook ? 'listened' : 'read'}',
                                            if (entry.releaseDate.isNotEmpty &&
                                                entry.releaseDate != 'null')
                                              entry.releaseDate,
                                          ].join('  ·  '),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant),
                                        ),
                                        if (entry.progress > 0) ...[
                                          SizedBox(height: 8),
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            child: LinearProgressIndicator(
                                              value: (entry.progress / 100)
                                                  .clamp(0.0, 1.0),
                                              minHeight: 5,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  IconButton(
                                    tooltip: loc?.delete ?? 'Delete download',
                                    icon: Icon(Icons.delete_outline),
                                    onPressed: () => _delete(entry),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueSection(BuildContext context) {
    final manager = DownloadManager.instance;
    final activeProfileId = ProfileManager.instance.activeProfileId;
    final visibleTasks = activeProfileId == null
        ? manager.tasks
        : manager.tasksForProfile(activeProfileId);
    final activeTasks = activeProfileId == null
        ? manager.activeTasks
        : manager
            .activeTasks
            .where((t) => t.profileId == activeProfileId)
            .toList(growable: false);
    final tasks = visibleTasks
        .where((t) =>
            t.state != DownloadTaskState.completed &&
            t.state != DownloadTaskState.cancelled)
        .toList();
    if (tasks.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: 280),
      child: Card(
        margin: const EdgeInsets.fromLTRB(22, 16, 22, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(
                children: [
                  Icon(Icons.downloading, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Download queue (${activeTasks.length} active)',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    key: Key('downloadQueuePauseAll'),
                    tooltip: 'Pause all',
                    icon: Icon(Icons.pause_circle_outline),
                    onPressed: activeTasks.isEmpty
                        ? null
                        : () => manager.pauseAll(),
                  ),
                  IconButton(
                    key: Key('downloadQueueResumeAll'),
                    tooltip: 'Resume all',
                    icon: Icon(Icons.play_circle_outline),
                    onPressed:
                        tasks.any((t) => t.state == DownloadTaskState.paused)
                            ? () => manager.resumeAll()
                            : null,
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: tasks.length,
                itemBuilder: (context, index) {
                  final task = tasks[index];
                  final theme = Theme.of(context);
                  final stateLabel = switch (task.state) {
                    DownloadTaskState.queued => 'Queued',
                    DownloadTaskState.downloading =>
                      '${(task.progress * 100).toStringAsFixed(0)}%',
                    DownloadTaskState.paused => 'Paused',
                    DownloadTaskState.extracting => 'Extracting…',
                    DownloadTaskState.failed => 'Failed',
                    DownloadTaskState.completed => 'Completed',
                    DownloadTaskState.cancelled => 'Cancelled',
                  };
                  return ListTile(
                    key: Key('downloadTask-${task.entryId}'),
                    dense: true,
                    title: Text(task.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.state == DownloadTaskState.failed &&
                                  (task.error ?? '').isNotEmpty
                              ? 'Failed: ${task.error}'
                              : stateLabel,
                          style: task.state == DownloadTaskState.failed
                              ? TextStyle(color: theme.colorScheme.error)
                              : null,
                        ),
                        if (task.state == DownloadTaskState.downloading ||
                            task.state == DownloadTaskState.paused)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: LinearProgressIndicator(
                              value: task.totalBytes > 0 ? task.progress : null,
                              minHeight: 4,
                            ),
                          ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (task.state == DownloadTaskState.downloading ||
                            task.state == DownloadTaskState.queued)
                          IconButton(
                            key: Key('downloadQueuePause-${task.entryId}'),
                            tooltip: 'Pause',
                            icon: Icon(Icons.pause),
                            onPressed: () => manager.pause(task.id),
                          ),
                        if (task.state == DownloadTaskState.paused ||
                            task.state == DownloadTaskState.failed)
                          IconButton(
                            key: Key('downloadQueueResume-${task.entryId}'),
                            tooltip: 'Resume',
                            icon: Icon(Icons.play_arrow),
                            onPressed: () => manager.resume(task.id),
                          ),
                        IconButton(
                          key: Key('downloadQueueCancel-${task.entryId}'),
                          tooltip: 'Cancel',
                          icon: Icon(Icons.close),
                          onPressed: () async {
                            if (task.state == DownloadTaskState.failed) {
                              await manager.remove(task.id);
                            } else {
                              await manager.cancel(task.id);
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Downloaded books: read offline, inspect, or delete from disk.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/deleteComic.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/utils/app_paths.dart';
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
  }

  void _reload() {
    setState(() {
      _entriesFuture = _load();
    });
  }

  Future<List<Entry>> _load() async {
    _libraryPath = await resolveLibraryDirectory();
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
        : await resolveLibraryDirectory();
    await Directory(path).create(recursive: true);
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
        SnackBar(content: Text('Could not open folder: $e')),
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
          icon: const Icon(Icons.refresh_rounded),
          tooltip: loc?.refresh ?? 'Refresh',
          onPressed: _reload,
        ),
        title: Text(
          loc?.downloads ?? 'Downloads',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (compactAppBar)
            IconButton(
              tooltip: 'Open library folder',
              icon: const Icon(Icons.folder_open_rounded),
              onPressed: _openLibraryFolder,
            )
          else
            TextButton.icon(
              onPressed: _openLibraryFolder,
              icon: const Icon(Icons.folder_open_rounded, size: 19),
              label: const Text('Open library folder'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<List<Entry>>(
        future: _entriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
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
                        size: 64, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(height: 14),
                    Text(
                      loc?.noBooksFound ?? 'No books have been downloaded yet',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Open a book from your library and choose Download to read it offline.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: ListView.separated(
                padding: const EdgeInsets.all(22),
                itemCount: entries.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => InfoScreen(entry: entry)),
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
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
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
                                    ].join('  Â·  '),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant),
                                  ),
                                  if (entry.progress > 0) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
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
                            const SizedBox(width: 12),
                            IconButton(
                              tooltip: loc?.delete ?? 'Delete download',
                              icon: const Icon(Icons.delete_outline),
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
    );
  }
}

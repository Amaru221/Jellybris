// "Continue Reading" tab: books the user has started and not finished.

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/screens/readingScreen.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';

class ContinueReadingScreen extends StatefulWidget {
  const ContinueReadingScreen({super.key});

  @override
  State<ContinueReadingScreen> createState() => _ContinueReadingScreenState();
}

class _ContinueReadingScreenState extends State<ContinueReadingScreen> {
  Future<List<Entry>>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<List<Entry>> _load() async {
    final isar = Isar.getInstance();
    if (isar == null) return [];
    final entries = await isar.entrys
        .where()
        .filter()
        .downloadedEqualTo(true)
        .and()
        .group((q) => q
            .pageNumGreaterThan(0, include: true)
            .or()
            .epubCfiIsNotEmpty())
        .findAll();
    // Hide books explicitly marked as finished.
    return entries.where((e) => e.progress < 100).toList()
      ..sort((a, b) => b.progress.compareTo(a.progress));
  }

  Future<void> _openReader(Entry entry) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ReadingScreen(title: entry.title, comicId: entry.id),
      ),
    );
    if (mounted) _reload();
  }

  String _progressLabel(AppLocalizations? loc, Entry entry) {
    if (entry.type == EntryType.audiobook) {
      final total = Duration(milliseconds: entry.pageNum);
      final h = total.inHours;
      final m = total.inMinutes.remainder(60);
      final time = h > 0 ? '${h}h ${m}m' : '${m}m';
      return loc?.savedPosition(time) ?? 'Saved position: $time';
    }
    if (entry.epubCfi.isNotEmpty && entry.progress <= 0) {
      return loc?.inProgress ?? 'In progress';
    }
    final percent = entry.progress.clamp(0, 100).round();
    return loc?.percentRead(percent) ?? '$percent% read';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: loc?.refresh ?? 'Refresh',
          onPressed: _reload,
        ),
        title: Text(
          loc?.continueReading ?? 'Continue Reading',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: FutureBuilder<List<Entry>>(
        future: _future,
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
                    Icon(Icons.auto_stories_outlined,
                        size: 64, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(height: 14),
                    Text(
                      loc?.noBooksStarted ??
                          'You have not started any books/comics yet.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      loc?.downloadedBooksHere ??
                          'Downloaded books you start reading will appear here.',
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
                  final isAudio = entry.type == EntryType.audiobook;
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _progressLabel(loc, entry),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant),
                                  ),
                                  if (!isAudio && entry.progress > 0) ...[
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
                            FilledButton.tonalIcon(
                              onPressed: () => _openReader(entry),
                              icon: Icon(isAudio
                                  ? Icons.headphones_rounded
                                  : Icons.play_arrow_rounded),
                              label: Text(isAudio
                                  ? (loc?.listen ?? 'Listen')
                                  : (loc?.continueAction ?? 'Continue')),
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

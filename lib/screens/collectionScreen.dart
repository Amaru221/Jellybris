// Collection (Jellyfin library/folder) screen with a responsive grid.

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybook/l10n/app_localizations.dart';
import 'package:jellybook/models/entry.dart';
import 'package:jellybook/models/folder.dart';
import 'package:jellybook/screens/infoScreen.dart';
import 'package:jellybook/variables.dart';
import 'package:jellybook/widgets/roundedImageWithShadow.dart';

class collectionScreen extends StatefulWidget {
  final String folderId;
  final String name;
  final String image;
  final List<String> bookIds;

  const collectionScreen({
    super.key,
    required this.folderId,
    required this.name,
    required this.image,
    required this.bookIds,
  });

  @override
  State<collectionScreen> createState() => _collectionScreenState();
}

class _collectionScreenState extends State<collectionScreen> {
  final isar = Isar.getInstance();

  Future<List<Entry>> getEntries() async {
    if (isar == null) return [];
    final Folder? folder =
        await isar!.folders.filter().idEqualTo(widget.folderId).findFirst();
    final ids = folder?.bookIds ?? widget.bookIds;
    if (ids.isEmpty) return [];
    final entryList = await isar!.entrys
        .where()
        .filter()
        .anyOf(ids, (q, String id) => q.idEqualTo(id))
        .findAll();
    entryList.sort((a, b) {
      if (a.isFavorited != b.isFavorited) return a.isFavorited ? -1 : 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return entryList;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: FutureBuilder<List<Entry>>(
        future: getEntries(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(loc?.unknownError ?? 'An error has occurred.'),
            );
          }
          final entries = snapshot.data ?? [];
          if (entries.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.folder_open_rounded,
                      size: 64, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(
                    loc?.noResultsFound ?? 'No results found in this folder',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(22),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 230,
              mainAxisExtent: 300,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return _CollectionCard(
                entry: entry,
                onTap: () async {
                  if (entry.type == EntryType.folder) {
                    final Folder? subFolder =
                        await isar!.folders.filter().idEqualTo(entry.id).findFirst();
                    if (!context.mounted) return;
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => collectionScreen(
                          folderId: entry.id,
                          name: entry.title,
                          image: entry.imagePath,
                          bookIds: subFolder?.bookIds ?? const [],
                        ),
                      ),
                    );
                    setState(() {});
                  } else {
                    final result = await Navigator.push<Entry>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => InfoScreen(entry: entry),
                      ),
                    );
                    if (result != null) {
                      await isar?.writeTxn(() async {
                        await isar?.entrys.put(result);
                      });
                      setState(() {});
                    }
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  final Entry entry;
  final VoidCallback onTap;
  const _CollectionCard({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                    child: RoundedImageWithShadow(
                      imageUrl: entry.imagePath,
                      radius: 10,
                    ),
                  ),
                  if (entry.type == EntryType.folder)
                    const Positioned(
                      top: 16,
                      right: 16,
                      child: Icon(Icons.folder_rounded,
                          color: Colors.amber, size: 26),
                    ),
                  if (entry.downloaded)
                    Positioned(
                      bottom: 6,
                      left: 14,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.offline_pin,
                            color: Colors.greenAccent, size: 16),
                      ),
                    ),
                  if (entry.progress > 0 && entry.progress < 100)
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: (entry.progress / 100).clamp(0.0, 1.0),
                        minHeight: 4,
                        backgroundColor: Colors.black38,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, height: 1.25),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    entry.type == EntryType.folder
                        ? 'Collection'
                        : (entry.progress > 0 ? '${entry.progress.toStringAsFixed(0)}% read' : ''),
                    maxLines: 1,
                    style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

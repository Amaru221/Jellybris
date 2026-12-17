// Collection (Jellyfin library/folder) screen with the same responsive,
// cover-first grid used by the main library.

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/utils/library_grid_metrics.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/library_book_card.dart';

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
  late Future<List<Entry>> _entriesFuture;

  @override
  void initState() {
    super.initState();
    _entriesFuture = getEntries();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _entriesFuture = getEntries();
    });
  }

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

  Future<void> _openEntry(Entry entry) async {
    if (entry.type == EntryType.folder) {
      final Folder? subFolder =
          await isar?.folders.filter().idEqualTo(entry.id).findFirst();
      if (!mounted) return;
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
      _reload();
      return;
    }
    if (!mounted) return;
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
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: FutureBuilder<List<Entry>>(
        future: _entriesFuture,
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
          final textScale =
              (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(1.0, 1.6);
          return LayoutBuilder(
            builder: (context, constraints) {
              final metrics = LibraryGridMetrics.forWidth(
                constraints.maxWidth,
                textScale: textScale.toDouble(),
              );
              return GridView.builder(
                padding: EdgeInsets.fromLTRB(
                  metrics.horizontalPadding,
                  20,
                  metrics.horizontalPadding,
                  36,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: metrics.columns,
                  mainAxisExtent: metrics.tileHeight,
                  crossAxisSpacing: metrics.spacing,
                  mainAxisSpacing:
                      metrics.spacing + 4 < 16 ? 16 : metrics.spacing + 4,
                ),
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return LibraryBookCard(
                    key: ValueKey('collectionBookCard-${entry.id}'),
                    entry: entry,
                    onTap: () => _openEntry(entry),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

// Search across the locally cached library (books, comics and audiobooks).

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybook/l10n/app_localizations.dart';
import 'package:jellybook/models/entry.dart';
import 'package:jellybook/providers/fixRichText.dart';
import 'package:jellybook/screens/infoScreen.dart';
import 'package:jellybook/widgets/roundedImageWithShadow.dart';
import 'package:string_similarity/string_similarity.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  List<Entry> _results = [];

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = [];
      });
      return;
    }
    final isar = Isar.getInstance();
    if (isar == null) return;
    final all = await isar.entrys
        .filter()
        .typeEqualTo(EntryType.book)
        .or()
        .typeEqualTo(EntryType.comic)
        .or()
        .typeEqualTo(EntryType.audiobook)
        .findAll();

    final lower = trimmed.toLowerCase();
    final words = lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final scored = <(double, Entry)>[];
    for (final entry in all) {
      final title = entry.title.toLowerCase();
      final haystack =
          '$title ${(entry.writer ?? '').toLowerCase()} ${entry.tags.join(' ').toLowerCase()}';
      double score = 0;
      if (title == lower) {
        score = 1.2;
      } else if (title.startsWith(lower)) {
        score = 1.0;
      } else if (title.contains(lower)) {
        score = 0.85;
      } else if (haystack.contains(lower)) {
        score = 0.65;
      } else {
        final similarity = lower.similarityTo(title);
        double wordScore = 0;
        int matched = 0;
        for (final word in words) {
          double best = 0;
          for (final titleWord in title.split(RegExp(r'\s+'))) {
            final s = word.similarityTo(titleWord);
            if (s > best) best = s;
          }
          if (best >= 0.7) matched++;
          wordScore += best;
        }
        wordScore = words.isEmpty ? 0 : wordScore / words.length;
        score = (similarity + wordScore) / 2;
        if (words.isNotEmpty && matched == words.length && score < 0.55) {
          score = 0.55;
        }
      }
      if (score >= 0.42) scored.add((score, entry));
    }
    scored.sort((a, b) {
      final cmp = b.$1.compareTo(a.$1);
      if (cmp != 0) return cmp;
      return a.$2.title.toLowerCase().compareTo(b.$2.title.toLowerCase());
    });
    if (!mounted) return;
    setState(() {
      _results = scored.take(80).map((e) => e.$2).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: TextField(
            key: const Key('searchField'),
            autofocus: true,
            controller: _searchController,
            focusNode: _focusNode,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _search('');
                        _focusNode.requestFocus();
                      },
                    ),
              hintText: '${loc?.search ?? 'Search'}...',
            ),
            onChanged: (value) {
              setState(() {});
              _search(value);
            },
            onSubmitted: _search,
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: _buildBody(context, loc, theme),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations? loc, ThemeData theme) {
    if (_searchController.text.trim().isEmpty) {
      return _emptyState(
        icon: Icons.search,
        title: loc?.searchBook ?? 'Search your library',
        theme: theme,
      );
    }
    if (_results.isEmpty) {
      return _emptyState(
        icon: Icons.search_off,
        title: loc?.noResults ?? 'No results found',
        theme: theme,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(22),
      itemCount: _results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = _results[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => InfoScreen(entry: entry)),
              );
              _search(_searchController.text);
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  SizedBox(
                    width: 54,
                    child: RoundedImageWithShadow(
                      imageUrl: entry.imagePath,
                      radius: 7,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        if ((entry.writer ?? '').isNotEmpty)
                          Text(
                            entry.writer!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.primary),
                          ),
                        if (entry.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            fixRichText(entry.description),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _tag(
                              entry.type == EntryType.audiobook
                                  ? 'Audiobook'
                                  : entry.type == EntryType.comic
                                      ? 'Comic'
                                      : 'Book',
                              theme,
                            ),
                            if (entry.downloaded) _tag('Offline', theme),
                            if (entry.progress > 0)
                              _tag('${entry.progress.toStringAsFixed(0)}%', theme),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tag(String text, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: theme.textTheme.labelSmall),
    );
  }

  Widget _emptyState({required IconData icon, required String title, required ThemeData theme}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 58, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

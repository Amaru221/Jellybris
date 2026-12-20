// Book details screen: cover, metadata, actions (read/download/favorite) and
// credits. Redesigned with a responsive two-column layout for Windows.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_star/flutter_star.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/Author.dart';
import 'package:jellybris/providers/deleteComic.dart';
import 'package:jellybris/providers/fixRichText.dart';
import 'package:jellybris/providers/updateLike.dart';
import 'package:jellybris/screens/EditScreen.dart';
import 'package:jellybris/screens/downloaderScreen.dart';
import 'package:jellybris/screens/readingScreen.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:package_info_plus/package_info_plus.dart' as p_info;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tentacle/tentacle.dart';

class InfoScreen extends StatefulWidget {
  final bool offline;
  final Entry entry;

  const InfoScreen({super.key, required this.entry, this.offline = false});

  @override
  State<InfoScreen> createState() => _InfoScreenState();
}

class _InfoScreenState extends State<InfoScreen> {
  late Entry entry;
  List<Author> _credits = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    entry = widget.entry;
    _reloadLiked();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCredits());
  }

  Future<void> _reloadLiked() async {
    final isar = Isar.getInstance();
    final stored = await isar?.entrys.where().idEqualTo(entry.id).findFirst();
    if (stored != null && mounted) {
      setState(() => entry.isFavorited = stored.isFavorited);
    }
  }

  Future<void> _saveEntry() async {
    final isar = Isar.getInstance();
    await isar?.writeTxn(() async {
      await isar.entrys.put(entry);
    });
  }

  Future<void> _loadCredits() async {
    final loc = AppLocalizations.of(context);
    final pairs = <(String?, String)>[
      (entry.writer, loc?.writer ?? 'Writer'),
      (entry.penciller, loc?.penciller ?? 'Penciller'),
      (entry.inker, loc?.inker ?? 'Inker'),
      (entry.colorist, loc?.colorist ?? 'Colorist'),
      (entry.letterer, loc?.letterer ?? 'Letterer'),
      (entry.coverArtist, loc?.coverArtist ?? 'Cover Artist'),
      (entry.editor, loc?.editor ?? 'Editor'),
      (entry.translator, loc?.translator ?? 'Translator'),
      (entry.publisher, loc?.publisher ?? 'Publisher'),
      (entry.imprint, loc?.imprint ?? 'Imprint'),
    ];
    final Map<String, Author> byName = {};
    for (final pair in pairs) {
      final name = pair.$1?.trim() ?? '';
      if (name.isEmpty) continue;
      byName.putIfAbsent(name, () => Author(name: name, link: 'asset'));
      if (!byName[name]!.roles.contains(pair.$2)) {
        byName[name]!.addRole(pair.$2);
      }
    }
    if (byName.isEmpty) return;
    if (!widget.offline) {
      for (final author in byName.values) {
        try {
          author.link = await _getAuthorImage(author.name);
        } catch (e) {
          logger.w('Could not load image for ${author.name}: $e');
        }
      }
    }
    if (mounted) setState(() => _credits = byName.values.toList());
  }

  Future<String> _getAuthorImage(String author) async {
    final prefs = await SharedPreferences.getInstance();
    final server = prefs.getString('server') ?? '';
    final token = SessionStore.tokenFromPreferences(prefs);
    if (server.isEmpty) return 'asset';
    final info = await p_info.PackageInfo.fromPlatform();
    final headers = {
      'Accept': 'application/json',
      'Authorization':
          'MediaBrowser Client="Jellybris", Device="${prefs.getString('device') ?? 'Windows PC'}", DeviceId="${prefs.getString('deviceId') ?? 'Jellybris-Windows'}", Version="${info.version}", Token="$token"',
    };
    final api = Tentacle(basePathOverride: server).getPersonApi();
    final person = await api.getPerson(name: author, headers: headers);
    final tags = person.data?.imageTags;
    if (tags == null || tags.isEmpty || tags['Primary'] == null) return 'asset';
    return '$server/Items/${person.data!.id}/Images/Primary?fillHeight=160&fillWidth=160&quality=90&tag=${tags['Primary']}';
  }

  Future<void> _read() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ReadingScreen(title: entry.title, comicId: entry.id),
      ),
    );
    if (!mounted) return;
    // Reading updates progress in the database; reload it.
    final isar = Isar.getInstance();
    final stored = await isar?.entrys.where().idEqualTo(entry.id).findFirst();
    if (stored != null && mounted) {
      setState(() {
        entry.progress = stored.progress;
        entry.pageNum = stored.pageNum;
        entry.epubCfi = stored.epubCfi;
      });
    }
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    final updated = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(builder: (context) => DownloadScreen(entry: entry)),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (updated != null) {
        entry = updated;
      }
    });
  }

  Future<void> _toggleFavorite() async {
    final newValue = !entry.isFavorited;
    setState(() => entry.isFavorited = newValue);
    await _saveEntry();
    try {
      await AchievementService.instance.onFavoriteChanged();
    } catch (_) {}
    try {
      await ReadingSyncController.instance.onFavoriteChanged(
        itemId: entry.id,
        isFavorite: newValue,
      );
    } catch (e) {
      logger.w('Could not queue favorite sync: $e');
    }
    if (!widget.offline) {
      try {
        await updateLike(entry.id);
      } catch (e) {
        logger.w('Could not update favorite on server: $e');
      }
    }
  }

  Future<void> _toggleRead() async {
    final previous = entry.progress;
    final next = previous >= 100 ? 0.0 : 100.0;
    setState(() {
      entry.progress = next;
    });
    await _saveEntry();
    try {
      await AchievementService.instance.onManualProgressChanged(
        itemId: entry.id,
        previousProgress: previous,
        nextProgress: next,
      );
    } catch (_) {}
  }

  Future<void> _edit() async {
    final result = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(
          builder: (context) =>
              EditScreen(entry: entry, offline: widget.offline)),
    );
    if (result != null && mounted) setState(() => entry = result);
  }

  Future<void> _deleteDownload() async {
    await deleteComic(entry.id, context);
    final isar = Isar.getInstance();
    final stored = await isar?.entrys.where().idEqualTo(entry.id).findFirst();
    if (mounted) {
      setState(() {
        entry.downloaded = stored?.downloaded ?? false;
        entry.folderPath = stored?.folderPath ?? '';
        entry.progress = stored?.progress ?? 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final wide = width >= 760;

    final cover = RoundedImageWithShadow(
      imageUrl: entry.imagePath,
      radius: 16,
      ratio: 0.67,
    );

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(
          entry.title,
          style: TextStyle(
            fontSize: wide ? 34 : 26,
            fontWeight: FontWeight.bold,
            height: 1.15,
          ),
        ),
        if ((entry.writer ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            entry.writer!,
            style: theme.textTheme.titleMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (entry.releaseDate.isNotEmpty && entry.releaseDate != 'null')
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_today_outlined,
                      size: 15, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 5),
                  Text(entry.releaseDate,
                      style:
                          TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            if (entry.rating >= 0)
              IgnorePointer(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomRating(
                      max: 5,
                      score: entry.rating / 2,
                      star: Star(
                        fillColor: Color.lerp(
                            Colors.red, Colors.amber, entry.rating / 10)!,
                        emptyColor: Colors.grey.withValues(alpha: 0.4),
                      ),
                      onRating: (double score) {},
                    ),
                    const SizedBox(width: 6),
                    Text('${(entry.rating / 2).toStringAsFixed(1)} / 5',
                        style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            if (entry.downloaded)
              Chip(
                avatar: const Icon(Icons.offline_pin,
                    size: 17, color: Colors.green),
                label: Text(loc?.availableOffline ?? 'Available offline'),
                visualDensity: VisualDensity.compact,
              ),
            if (entry.progress > 0 && entry.progress < 100)
              Chip(
                label: Text(
                    loc?.percentRead(entry.progress.clamp(0, 100).round()) ??
                        '${entry.progress.toStringAsFixed(0)}% read'),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (entry.downloaded)
              FilledButton.icon(
                onPressed: _read,
                icon: Icon(entry.type == EntryType.audiobook
                    ? Icons.headphones_rounded
                    : Icons.menu_book_rounded),
                label: Text(entry.type == EntryType.audiobook
                    ? (loc?.listen ?? 'Listen')
                    : (loc?.read ?? 'Read')),
              )
            else
              FilledButton.icon(
                onPressed: _busy || widget.offline ? null : _download,
                icon: const Icon(Icons.download_rounded),
                label: Text(loc?.download ?? 'Download'),
              ),
            if (!entry.downloaded && widget.offline)
              OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.cloud_off),
                label: Text(loc?.offline ?? 'Offline'),
              ),
            if (entry.downloaded)
              OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.download_done_rounded),
                label: Text(loc?.downloaded ?? 'Downloaded'),
              ),
            OutlinedButton.icon(
              onPressed: _toggleFavorite,
              icon: Icon(
                entry.isFavorited ? Icons.favorite : Icons.favorite_border,
                color: entry.isFavorited ? Colors.redAccent : null,
              ),
              label: Text(entry.isFavorited
                  ? (loc?.favorited ?? 'Favorited')
                  : (loc?.favorite ?? 'Favorite')),
            ),
            OutlinedButton.icon(
              onPressed: _toggleRead,
              icon: Icon(entry.progress >= 100
                  ? Icons.check_circle
                  : Icons.check_circle_outline),
              label: Text(entry.progress >= 100
                  ? (loc?.readCompleted ?? 'Read')
                  : (loc?.markAsRead ?? 'Mark as read')),
            ),
            if (entry.downloaded)
              OutlinedButton.icon(
                onPressed: _deleteDownload,
                icon: const Icon(Icons.delete_outline),
                label: Text(
                    loc?.deleteDownload ?? loc?.delete ?? 'Delete download'),
              ),
            OutlinedButton.icon(
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(loc?.edit ?? 'Edit'),
            ),
          ],
        ),
        if (entry.tags.isNotEmpty) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final tag in entry.tags) Chip(label: Text(tag))],
          ),
        ],
      ],
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, entry),
        ),
        title: Text(entry.title, overflow: TextOverflow.ellipsis),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 240, child: cover),
                      const SizedBox(width: 32),
                      Expanded(child: details),
                    ],
                  )
                else ...[
                  Center(child: SizedBox(width: 190, child: cover)),
                  const SizedBox(height: 20),
                  details,
                ],
                if (entry.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 28),
                  const Divider(),
                  const SizedBox(height: 14),
                  Text(
                    entry.type == EntryType.audiobook
                        ? (loc?.aboutThisAudiobook ?? 'About this audiobook')
                        : (loc?.aboutThisBook ?? 'About this book'),
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  MarkdownBody(
                    data: fixRichText(entry.description),
                    extensionSet: md.ExtensionSet(
                      md.ExtensionSet.gitHubFlavored.blockSyntaxes,
                      <md.InlineSyntax>[
                        md.EmojiSyntax(),
                        ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
                      ],
                    ),
                    selectable: true,
                    styleSheet: MarkdownStyleSheet(
                      p: const TextStyle(
                          inherit: true, fontSize: 15, height: 1.55),
                      pPadding: const EdgeInsets.only(bottom: 6),
                    ),
                  ),
                ],
                if (_credits.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  const Divider(),
                  const SizedBox(height: 14),
                  Text(
                    loc?.credits ?? 'Credits',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final author in _credits)
                        Container(
                          width: 250,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.cardTheme.color,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 44,
                                child: RoundedImageWithShadow(
                                  imageUrl: author.link ?? 'asset',
                                  radius: 22,
                                  ratio: 1,
                                  errorWidgetAsset:
                                      'assets/images/ProfilePicture.png',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      author.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      author.roles.join(', '),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

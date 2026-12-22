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

  /// Optional controller override for tests.
  final ReadingSyncController? syncController;

  const InfoScreen({
    super.key,
    required this.entry,
    this.offline = false,
    this.syncController,
  });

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

  Future<void> _read({bool streaming = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReadingScreen(
          title: entry.title,
          comicId: entry.id,
          preferStreaming: streaming,
        ),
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
      // Manual mark-as-read/unread must go through the same synced progress
      // pipeline as reader updates; otherwise only the local Entry changes
      // and other devices keep the previous percentage.
      await (widget.syncController ?? ReadingSyncController.instance)
          .onProgressChanged(
        itemId: entry.id,
        percentage: next,
        position: entry.epubCfi,
        isFinished: next >= 100,
        currentPage: entry.pageNum,
        preserveMetadata: true,
        trackAchievements: false,
      );
    } catch (e) {
      logger.w('Could not queue manual progress change: $e');
    }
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
        entry.filePath = stored?.filePath ?? '';
        entry.pageNum = stored?.pageNum ?? 0;
        entry.progress = stored?.progress ?? 0;
      });
    }
  }

  String _streamingLabel(
    BuildContext context, {
    required String es,
    required String en,
  }) =>
      Localizations.localeOf(context).languageCode.toLowerCase() == 'es'
          ? es
          : en;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final wide = width >= 760;
    final isAudio = entry.type == EntryType.audiobook;
    final progressValue = entry.progress.clamp(0.0, 100.0).toDouble();
    final isDark = theme.brightness == Brightness.dark;
    final actionSurface = theme.cardTheme.color ??
        (isDark
            ? const Color(0xFF1C2029)
            : theme.colorScheme.surfaceContainerLowest);
    final actionBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);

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
            if (progressValue > 0 && progressValue < 100)
              Chip(
                avatar: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    value: progressValue / 100,
                    strokeWidth: 2.4,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                label: Text(isAudio
                    ? (loc?.percentListened(progressValue.round()) ??
                        '${progressValue.toStringAsFixed(0)}% listened')
                    : (loc?.percentRead(progressValue.round()) ??
                        '${progressValue.toStringAsFixed(0)}% read')),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (entry.downloaded || (isAudio && !widget.offline))
              FilledButton.icon(
                key: const Key('infoPrimaryAction'),
                onPressed: entry.downloaded
                    ? () => _read()
                    : () => _read(streaming: true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                icon: Icon(
                  entry.downloaded
                      ? (isAudio
                          ? Icons.headphones_rounded
                          : Icons.menu_book_rounded)
                      : Icons.cloud_outlined,
                ),
                label: Text(
                  entry.downloaded
                      ? (isAudio
                          ? (loc?.listen ?? 'Listen')
                          : (loc?.read ?? 'Read'))
                      : _streamingLabel(
                          context,
                          es: 'Escuchar en streaming',
                          en: 'Listen via streaming',
                        ),
                ),
              )
            else
              FilledButton.icon(
                key: const Key('infoPrimaryAction'),
                onPressed: _busy || widget.offline ? null : _download,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                icon: Icon(isAudio
                    ? Icons.cloud_outlined
                    : Icons.download_rounded),
                label: Text(isAudio
                    ? _streamingLabel(
                        context,
                        es: 'Escuchar en streaming',
                        en: 'Listen via streaming',
                      )
                    : (loc?.download ?? 'Download')),
              ),
            if (isAudio && !entry.downloaded)
              OutlinedButton.icon(
                key: const Key('infoDownloadAudiobookButton'),
                onPressed: _busy || widget.offline ? null : _download,
                icon: const Icon(Icons.download_rounded),
                label: Text(loc?.download ?? 'Download'),
              ),
            if (isAudio && entry.downloaded)
              OutlinedButton.icon(
                key: const Key('infoStreamButton'),
                onPressed: widget.offline
                    ? null
                    : () => _read(streaming: true),
                icon: const Icon(Icons.cloud_outlined),
                label: Text(_streamingLabel(
                  context,
                  es: 'Reproducir en streaming',
                  en: 'Play via streaming',
                )),
              ),
            if (!entry.downloaded && widget.offline)
              OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.cloud_off),
                label: Text(loc?.offline ?? 'Offline'),
              ),
            if (entry.downloaded)
              Chip(
                avatar: Icon(Icons.download_done_rounded,
                    size: 17, color: theme.colorScheme.primary),
                label: Text(loc?.downloaded ?? 'Downloaded'),
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: actionBorder),
                backgroundColor: actionSurface,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          decoration: BoxDecoration(
            color: actionSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: actionBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('infoFavoriteAction'),
                    onPressed: _toggleFavorite,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      foregroundColor:
                          entry.isFavorited ? Colors.redAccent : null,
                      side: BorderSide(
                        color: entry.isFavorited
                            ? Colors.redAccent.withValues(alpha: 0.6)
                            : actionBorder,
                      ),
                      backgroundColor: entry.isFavorited
                          ? Colors.redAccent.withValues(alpha: 0.08)
                          : null,
                    ),
                    icon: Icon(entry.isFavorited
                        ? Icons.favorite
                        : Icons.favorite_border),
                    label: Text(entry.isFavorited
                        ? (loc?.favorited ?? 'Favorited')
                        : (loc?.favorite ?? 'Favorite')),
                  ),
                  OutlinedButton.icon(
                    key: const Key('infoReadAction'),
                    onPressed: _toggleRead,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      side: BorderSide(color: actionBorder),
                    ),
                    icon: Icon(entry.progress >= 100
                        ? Icons.remove_done
                        : Icons.check_circle_outline),
                    label: Text(entry.progress >= 100
                        ? (isAudio
                            ? (loc?.markAsUnlistened ??
                                'Mark as unlistened')
                            : (loc?.markAsUnread ?? 'Mark as unread'))
                        : (isAudio
                            ? (loc?.markAsListened ?? 'Mark as listened')
                            : (loc?.markAsRead ?? 'Mark as read'))),
                  ),
                  OutlinedButton.icon(
                    key: const Key('infoEditAction'),
                    onPressed: _edit,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      side: BorderSide(color: actionBorder),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(loc?.edit ?? 'Edit'),
                  ),
                ],
              ),
              if (entry.downloaded) ...[
                const SizedBox(height: 10),
                Divider(height: 1, color: actionBorder),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('infoDeleteDownloadAction'),
                    onPressed: _deleteDownload,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(loc?.deleteDownload ??
                        loc?.delete ??
                        'Delete download'),
                  ),
                ),
              ],
            ],
          ),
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
                      p: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        height: 1.55,
                        color: theme.colorScheme.onSurface,
                      ),
                      pPadding: const EdgeInsets.only(bottom: 6),
                      em: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: theme.colorScheme.onSurface,
                      ),
                      strong: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                      listBullet: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.onSurface),
                      blockquote: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                      a: TextStyle(
                        color: theme.colorScheme.primary,
                        decoration: TextDecoration.underline,
                      ),
                      code: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: theme.colorScheme.onSurface,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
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

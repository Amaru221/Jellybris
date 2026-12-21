// "Continue Reading" tab: books the user has started and not finished,
// synchronized across devices. Books not downloaded on this device show a
// Download action; once downloaded the action becomes Continue/Listen.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/screens/downloaderScreen.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/screens/readingScreen.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/continue_reading.dart';
import 'package:jellybris/widgets/book_cover.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ContinueReadingScreen extends StatefulWidget {
  /// Optional loader override used by responsive widget tests.
  final Future<List<ContinueReadingItem>> Function()? loader;

  /// Whether opening the tab should trigger a background sync.
  final bool triggerSync;

  const ContinueReadingScreen({
    super.key,
    this.loader,
    this.triggerSync = true,
  });

  @override
  State<ContinueReadingScreen> createState() => _ContinueReadingScreenState();
}

class _ContinueReadingScreenState extends State<ContinueReadingScreen> {
  Future<List<ContinueReadingItem>>? _future;
  int _lastSyncGeneration = -1;

  @override
  void initState() {
    super.initState();
    _lastSyncGeneration = ReadingSyncController.instance.syncGeneration;
    ReadingSyncController.instance.addListener(_onSyncStateChanged);
    _reload();
    if (widget.triggerSync) {
      unawaited(ReadingSyncController.instance.retry());
    }
  }

  @override
  void dispose() {
    ReadingSyncController.instance.removeListener(_onSyncStateChanged);
    super.dispose();
  }

  void _onSyncStateChanged() {
    if (!mounted) return;
    final generation = ReadingSyncController.instance.syncGeneration;
    if (generation == _lastSyncGeneration) return;
    _lastSyncGeneration = generation;
    _reload();
  }

  void _refresh() {
    if (widget.triggerSync) {
      unawaited(ReadingSyncController.instance.retry());
    }
    _reload();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  Future<List<ContinueReadingItem>> _load() async {
    if (widget.loader != null) return widget.loader!();
    final isar = Isar.getInstance();
    if (isar == null) return [];
    final entries = await isar.entrys
        .filter()
        .not()
        .typeEqualTo(EntryType.folder)
        .findAll();
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('UserId')?.trim() ?? '';
    final List<ReadingProgressLocal> progressRows = userId.isEmpty
        ? const []
        : await isar.readingProgressLocals
            .filter()
            .userIdEqualTo(userId)
            .findAll();
    return buildContinueReadingItems(
      entries: entries,
      progressRows: progressRows,
    );
  }

  Future<void> _openReader(
    ContinueReadingItem item, {
    bool streaming = false,
  }) async {
    item.applyToEntryInMemory();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReadingScreen(
          title: item.entry.title,
          comicId: item.entry.id,
          preferStreaming:
              streaming || (item.isAudio && !item.isDownloaded),
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openInfo(ContinueReadingItem item) async {
    item.applyToEntryInMemory();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => InfoScreen(entry: item.entry)),
    );
    if (mounted) _reload();
  }

  Future<void> _download(ContinueReadingItem item) async {
    item.applyToEntryInMemory();
    await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (context) => DownloadScreen(entry: item.entry)),
    );
    if (mounted) _reload();
  }

  String _progressLabel(AppLocalizations? loc, ContinueReadingItem item) {
    if (item.isAudio && item.pageNum > 0) {
      final total = Duration(milliseconds: item.pageNum);
      final h = total.inHours;
      final m = total.inMinutes.remainder(60);
      final time = h > 0 ? '${h}h ${m}m' : '${m}m';
      return loc?.savedPosition(time) ?? 'Saved position: $time';
    }
    if (item.position.isNotEmpty && item.progress <= 0) {
      return loc?.inProgress ?? 'In progress';
    }
    final percent = item.progress.clamp(0, 100).round();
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
          onPressed: _refresh,
        ),
        title: Text(
          loc?.continueReading ?? 'Continue Reading',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: FutureBuilder<List<ContinueReadingItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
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
                      context.l10n.continueReadingEmptyHint,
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
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return _ContinueReadingCard(
                    key: ValueKey('continueReadingCard-${item.entry.id}'),
                    item: item,
                    progressLabel: _progressLabel(loc, item),
                    onTap: () => _openInfo(item),
                    onRead: () => _openReader(item),
                    onDownload: () => _download(item),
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

class _ContinueReadingCard extends StatelessWidget {
  final ContinueReadingItem item;
  final String progressLabel;
  final VoidCallback onTap;
  final VoidCallback onRead;
  final VoidCallback onDownload;

  const _ContinueReadingCard({
    super.key,
    required this.item,
    required this.progressLabel,
    required this.onTap,
    required this.onRead,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context);
    final entry = item.entry;
    final isAudio = item.isAudio;
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(18);
    final outlineColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);

    final cover = SizedBox(
      width: 64,
      child: BookCover(
        imageUrl: entry.imagePath,
        fallbackTitle: entry.title.trim(),
        fallbackSubtitle:
            (entry.writer ?? '').trim().isEmpty ? null : entry.writer!.trim(),
        fallbackIcon:
            isAudio ? Icons.headphones_rounded : Icons.menu_book_rounded,
        borderRadius: 9,
      ),
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          entry.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            height: 1.2,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              progressLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (!item.isDownloaded)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 
                    isDark ? 0.18 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isAudio
                          ? Icons.cloud_outlined
                          : Icons.cloud_download_outlined,
                      size: 12,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        isAudio
                            ? (Localizations.localeOf(context)
                                        .languageCode
                                        .toLowerCase() ==
                                    'es'
                                ? 'En streaming'
                                : 'Streaming')
                            : (loc?.downloadRequired ?? 'Download required'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (item.progress > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 4.5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (item.progress / 100).clamp(0.0, 1.0),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF00A4DC), Color(0xFFAA5CC3)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );

    final Widget actionButton;
    if (item.isDownloaded) {
      actionButton = FilledButton.tonalIcon(
        onPressed: onRead,
        icon: Icon(
          isAudio ? Icons.headphones_rounded : Icons.play_arrow_rounded,
        ),
        label: Text(
          isAudio
              ? (loc?.listen ?? 'Listen')
              : (loc?.continueAction ?? 'Continue'),
        ),
      );
    } else if (isAudio) {
      final isSpanish =
          Localizations.localeOf(context).languageCode.toLowerCase() == 'es';
      actionButton = Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        children: [
          OutlinedButton.icon(
            key: ValueKey('continueDownload-${entry.id}'),
            onPressed: onDownload,
            icon: const Icon(Icons.download_rounded),
            label: Text(loc?.download ?? 'Download'),
          ),
          FilledButton.icon(
            key: ValueKey('continueStream-${entry.id}'),
            onPressed: onRead,
            icon: const Icon(Icons.cloud_outlined),
            label: Text(
              isSpanish ? 'Escuchar en streaming' : 'Listen via streaming',
            ),
          ),
        ],
      );
    } else {
      actionButton = FilledButton.icon(
        onPressed: onDownload,
        icon: const Icon(Icons.download_rounded),
        label: Text(loc?.download ?? 'Download'),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: theme.cardTheme.color ??
            (isDark ? const Color(0xFF1C2029) : Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: outlineColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 520;
                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          cover,
                          const SizedBox(width: 14),
                          Expanded(child: info),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Align(alignment: Alignment.centerRight, child: actionButton),
                    ],
                  );
                }
                return Row(
                  children: [
                    cover,
                    const SizedBox(width: 16),
                    Expanded(child: info),
                    const SizedBox(width: 16),
                    actionButton,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

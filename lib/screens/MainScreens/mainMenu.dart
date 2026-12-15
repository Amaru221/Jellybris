// Library screen: collections + responsive grid of books/comics/audiobooks.

import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:isar/isar.dart';
import 'package:jellybook/l10n/app_localizations.dart';
import 'package:jellybook/models/entry.dart';
import 'package:jellybook/models/folder.dart';
import 'package:jellybook/models/login.dart';
import 'package:jellybook/providers/fetchCategories.dart';
import 'package:jellybook/screens/MainScreens/searchScreen.dart';
import 'package:jellybook/screens/collectionScreen.dart';
import 'package:jellybook/screens/infoScreen.dart';
import 'package:jellybook/screens/loginScreen.dart';
import 'package:jellybook/variables.dart';
import 'package:jellybook/widgets/roundedImageWithShadow.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MainMenu extends StatefulWidget {
  /// Lets the desktop sidebar switch tabs from empty states.
  final ValueChanged<int>? onNavigate;
  const MainMenu({super.key, this.onNavigate});

  @override
  State<MainMenu> createState() => _MainMenuState();
}

class _MainMenuState extends State<MainMenu> {
  static const _pageSize = 20;
  late final PagingController<int, Entry> _pagingController =
      PagingController<int, Entry>(
    getNextPageKey: (state) {
      if (state.pages == null) return 0;
      final lastPage = state.pages!.last;
      if (lastPage.length < _pageSize) return null;
      return state.keys!.last + lastPage.length;
    },
    fetchPage: _fetchPage,
  );

  bool _force = false;
  SharedPreferences? _prefs;
  Future<(List<Entry>, List<Folder>)>? _categoriesFuture;

  @override
  void initState() {
    super.initState();
    _categoriesFuture = _loadCategories();
    SharedPreferences.getInstance().then((prefs) {
      _prefs = prefs;
      if (mounted) _maybeAskSentry();
    });
  }

  @override
  void dispose() {
    _pagingController.dispose();
    super.dispose();
  }

  Future<(List<Entry>, List<Folder>)> _loadCategories() async {
    final force = _force;
    _force = false;
    return getServerCategories(force: force);
  }

  void _refresh() {
    _force = true;
    setState(() {
      _categoriesFuture = _loadCategories();
    });
    _pagingController.refresh();
  }

  Future<List<Entry>> _fetchPage(int pageKey) async {
    try {
      final result = await fetchEntries(pageKey, _pageSize);
      return result.$2;
    } catch (error, stackTrace) {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('useSentry') ?? false) {
        await Sentry.captureException(error, stackTrace: stackTrace);
      }
      rethrow;
    }
  }

  void _maybeAskSentry() {
    final prefs = _prefs;
    if (prefs == null || prefs.getBool('useSentry') != null) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(dialogContext)?.useSentry ?? 'Use Sentry'),
        content: Text(AppLocalizations.of(dialogContext)?.sentryExplanation ??
            'Enable Sentry logging to help diagnose and fix issues. No data is sent unless you opt in.'),
        actions: [
          TextButton(
            onPressed: () {
              prefs.setBool('useSentry', true);
              Navigator.of(dialogContext).pop();
            },
            child: Text(AppLocalizations.of(dialogContext)?.yes ?? 'Yes'),
          ),
          FilledButton(
            onPressed: () {
              prefs.setBool('useSentry', false);
              Navigator.of(dialogContext).pop();
            },
            child: Text(AppLocalizations.of(dialogContext)?.no ?? 'No'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)?.logout ?? 'Sign out'),
        content: Text(AppLocalizations.of(context)?.logoutConfirm ??
            'Sign out of this Jellyfin server? Your downloaded books will stay on this PC.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppLocalizations.of(context)?.logout ?? 'Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final isar = Isar.getInstance();
    if (isar != null) {
      final List<Login> logins = await isar.logins.where().findAll();
      await isar.writeTxn(() async {
        isar.logins.deleteAll(logins.map((e) => e.isarId).toList());
        // Keep downloaded entries so the offline reader still works.
        final entries = await isar.entrys.where().findAll();
        for (final entry in entries.where((e) => !e.downloaded)) {
          await isar.entrys.delete(entry.isarId);
        }
      });
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('accessToken');
    await prefs.remove('UserId');
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _openSearch() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const SearchScreen()),
    );
    if (mounted) _pagingController.refresh();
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
          loc?.library ?? 'Library',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: TextButton.icon(
                onPressed: _openSearch,
                icon: const Icon(Icons.search, size: 20),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(loc?.search ?? 'Search'),
                    const SizedBox(width: 8),
                    Text(
                      'Ctrl+K',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: loc?.logout ?? 'Sign out',
            onPressed: _logout,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<(List<Entry>, List<Folder>)>(
        future: _categoriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _MessageState(
              icon: Icons.cloud_off_rounded,
              title: loc?.unknownError ?? 'Could not load your library',
              message: snapshot.error.toString(),
              actionLabel: loc?.refresh ?? 'Retry',
              onAction: _refresh,
            );
          }
          final folders = snapshot.data?.$2 ?? <Folder>[];
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (folders.isNotEmpty)
                  SliverToBoxAdapter(child: _collectionsSection(folders, loc)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
                    child: Row(
                      children: [
                        Text(
                          loc?.library ?? 'Library',
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Divider(
                              color: theme.dividerTheme.color, thickness: 1),
                        ),
                      ],
                    ),
                  ),
                ),
                PagingListener<int, Entry>(
                  controller: _pagingController,
                  builder: (context, state, fetchNextPage) =>
                      PagedSliverGrid<int, Entry>(
                    state: state,
                    fetchNextPage: fetchNextPage,
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      mainAxisExtent: 300,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    builderDelegate: PagedChildBuilderDelegate<Entry>(
                      itemBuilder: (context, entry, index) =>
                          GridEntryWidget(entry: entry),
                      firstPageProgressIndicatorBuilder: (_) => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      newPageProgressIndicatorBuilder: (_) => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                      noItemsFoundIndicatorBuilder: (_) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        child: _MessageState(
                          icon: Icons.menu_book_outlined,
                          title: loc?.noBooks ?? 'No books found',
                          message:
                              'Add books, comics or audiobooks to a Books library in Jellyfin, then refresh.',
                          actionLabel: loc?.refresh ?? 'Refresh',
                          onAction: _refresh,
                        ),
                      ),
                      firstPageErrorIndicatorBuilder: (_) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: _MessageState(
                          icon: Icons.error_outline,
                          title: loc?.unknownError ?? 'Something went wrong',
                          message: '${_pagingController.error}',
                          actionLabel: loc?.refresh ?? 'Retry',
                          onAction: _refresh,
                        ),
                      ),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _collectionsSection(List<Folder> folders, AppLocalizations? loc) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 16, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            loc?.collections ?? 'Collections',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 22),
              itemCount: folders.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                final folder = folders[index];
                return SizedBox(
                  width: 300,
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => collectionScreen(
                              folderId: folder.id,
                              name: folder.name,
                              image: folder.image,
                              bookIds: folder.bookIds,
                            ),
                          ),
                        );
                        if (mounted) _pagingController.refresh();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 82,
                              child: RoundedImageWithShadow(
                                imageUrl: folder.image,
                                radius: 8,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    folder.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${folder.bookIds.length} items',
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  const Icon(Icons.arrow_forward_rounded, size: 20),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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
}

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: 18),
                FilledButton.tonalIcon(
                  onPressed: onAction,
                  icon: const Icon(Icons.refresh),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class GridEntryWidget extends StatefulWidget {
  final Entry entry;
  const GridEntryWidget({super.key, required this.entry});

  @override
  State<GridEntryWidget> createState() => _GridEntryWidgetState();
}

class _GridEntryWidgetState extends State<GridEntryWidget> {
  bool _hovered = false;

  String get _badge {
    final remote = widget.entry.path.split(RegExp(r'[\\/]')).last;
    final dot = remote.lastIndexOf('.');
    if (dot > 0 && dot < remote.length - 1) {
      return remote.substring(dot + 1).toUpperCase();
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = widget.entry;
    final hasDate = entry.releaseDate.isNotEmpty && entry.releaseDate != 'null';
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              final Entry? updatedEntry = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => InfoScreen(entry: entry),
                ),
              );
              if (updatedEntry != null && mounted) {
                setState(() {
                  entry.isFavorited = updatedEntry.isFavorited;
                  entry.downloaded = updatedEntry.downloaded;
                  entry.progress = updatedEntry.progress;
                });
              }
            },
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
                      if (_badge.isNotEmpty)
                        Positioned(
                          top: 16,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.68),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _badge,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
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
                      if (entry.isFavorited)
                        Positioned(
                          bottom: 6,
                          right: 14,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.favorite,
                                color: Colors.redAccent, size: 16),
                          ),
                        ),
                      if (entry.progress > 0 && entry.progress < 100)
                        Positioned(
                          left: 10,
                          right: 10,
                          bottom: 0,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(10)),
                            child: LinearProgressIndicator(
                              value: (entry.progress / 100).clamp(0.0, 1.0),
                              minHeight: 4,
                              backgroundColor: Colors.black38,
                            ),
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
                      SizedBox(
                        height: 40,
                        child: AutoSizeText(
                          entry.title,
                          maxLines: 2,
                          minFontSize: 10,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasDate
                            ? entry.releaseDate
                            : (entry.type == EntryType.audiobook
                                ? 'Audiobook'
                                : 'Book'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

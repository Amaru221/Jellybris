// Library screen: collections + responsive grid of books/comics/audiobooks.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/models/login.dart';
import 'package:jellybris/providers/fetchCategories.dart';
import 'package:jellybris/screens/MainScreens/searchScreen.dart';
import 'package:jellybris/screens/collectionScreen.dart';
import 'package:jellybris/screens/loginScreen.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/library_grid_metrics.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/book_cover.dart';
import 'package:jellybris/widgets/library_book_card.dart';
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
  bool _favoritesOnly = false;
  int _favoriteCount = 0;
  int _lastSyncGeneration = -1;
  SharedPreferences? _prefs;
  Future<(List<Entry>, List<Folder>)>? _categoriesFuture;

  @override
  void initState() {
    super.initState();
    _categoriesFuture = _loadCategories();
    _refreshFavoriteCount();
    ReadingSyncController.instance.addListener(_onSyncStateChanged);
    SharedPreferences.getInstance().then((prefs) {
      _prefs = prefs;
      if (mounted) _maybeAskSentry();
    });
  }

  void _onSyncStateChanged() {
    final generation = ReadingSyncController.instance.syncGeneration;
    if (generation == _lastSyncGeneration) return;
    _lastSyncGeneration = generation;
    _refreshFavoriteCount();
  }

  Future<void> _refreshFavoriteCount() async {
    final isar = Isar.getInstance();
    if (isar == null) return;
    try {
      final count = await isar.entrys
          .filter()
          .not()
          .typeEqualTo(EntryType.folder)
          .and()
          .isFavoritedEqualTo(true)
          .count();
      if (!mounted || count == _favoriteCount) return;
      setState(() => _favoriteCount = count);
      if (_favoritesOnly) _pagingController.refresh();
    } catch (_) {
      // The count is purely informational; ignore transient database errors.
    }
  }

  void _setFavoritesOnly(bool value) {
    if (_favoritesOnly == value) return;
    setState(() => _favoritesOnly = value);
    _pagingController.refresh();
  }

  void _onEntryChanged(Entry updated) {
    _refreshFavoriteCount();
  }

  @override
  void dispose() {
    ReadingSyncController.instance.removeListener(_onSyncStateChanged);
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
    _refreshFavoriteCount();
  }

  Future<List<Entry>> _fetchPage(int pageKey) async {
    try {
      final result = await fetchEntries(
        pageKey,
        _pageSize,
        favoritesOnly: _favoritesOnly,
      );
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
        title:
            Text(AppLocalizations.of(dialogContext)?.useSentry ?? 'Use Sentry'),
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
    if (mounted) {
      _pagingController.refresh();
      _refreshFavoriteCount();
    }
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
          final textScale =
              (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(1.0, 1.6);
          return LayoutBuilder(
            builder: (context, constraints) {
              final metrics = LibraryGridMetrics.forWidth(
                constraints.maxWidth,
                textScale: textScale.toDouble(),
              );
              return RefreshIndicator(
                onRefresh: () async => _refresh(),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (folders.isNotEmpty && !_favoritesOnly)
                      SliverToBoxAdapter(
                        child: _collectionsSection(folders, loc, metrics),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          metrics.horizontalPadding,
                          (folders.isEmpty || _favoritesOnly) ? 20 : 26,
                          metrics.horizontalPadding,
                          14,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  loc?.library ?? 'Library',
                                  style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Divider(
                                    color: theme.dividerTheme.color,
                                    thickness: 1,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _LibraryFilterPill(
                                  key: const Key('libraryFilterAll'),
                                  icon: Icons.grid_view_rounded,
                                  label: _isSpanish(context) ? 'Todos' : 'All',
                                  selected: !_favoritesOnly,
                                  onTap: () => _setFavoritesOnly(false),
                                ),
                                _LibraryFilterPill(
                                  key: const Key('libraryFilterFavorites'),
                                  icon: Icons.favorite_rounded,
                                  label: _isSpanish(context)
                                      ? 'Favoritos'
                                      : 'Favorites',
                                  count: _favoriteCount,
                                  selected: _favoritesOnly,
                                  onTap: () => _setFavoritesOnly(true),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: metrics.horizontalPadding,
                      ),
                      sliver: PagingListener<int, Entry>(
                        controller: _pagingController,
                        builder: (context, state, fetchNextPage) =>
                            PagedSliverGrid<int, Entry>(
                          state: state,
                          fetchNextPage: fetchNextPage,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: metrics.columns,
                            mainAxisExtent: metrics.tileHeight,
                            crossAxisSpacing: metrics.spacing,
                            mainAxisSpacing: math.max(
                              metrics.spacing + 4,
                              16,
                            ),
                          ),
                          builderDelegate: PagedChildBuilderDelegate<Entry>(
                            itemBuilder: (context, entry, index) =>
                                LibraryBookCard(
                              key: ValueKey('libraryBookCard-${entry.id}'),
                              entry: entry,
                              onEntryChanged: _onEntryChanged,
                            ),
                            firstPageProgressIndicatorBuilder: (_) =>
                                const Center(
                              child: Padding(
                                padding: EdgeInsets.all(40),
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            newPageProgressIndicatorBuilder: (_) =>
                                const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                            noItemsFoundIndicatorBuilder: (_) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 60),
                              child: _favoritesOnly
                                  ? _MessageState(
                                      icon: Icons.favorite_border_rounded,
                                      title: _isSpanish(context)
                                          ? 'Aún no tienes favoritos'
                                          : 'No favorites yet',
                                      message: _isSpanish(context)
                                          ? 'Abre cualquier libro y pulsa el corazón para verlo aquí.'
                                          : 'Open any book and tap the heart to keep it here.',
                                      actionLabel: _isSpanish(context)
                                          ? 'Ver toda la biblioteca'
                                          : 'View all books',
                                      onAction: () => _setFavoritesOnly(false),
                                    )
                                  : _MessageState(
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
                                title:
                                    loc?.unknownError ?? 'Something went wrong',
                                message: '${_pagingController.error}',
                                actionLabel: loc?.refresh ?? 'Retry',
                                onAction: _refresh,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 36)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _collectionsSection(
    List<Folder> folders,
    AppLocalizations? loc,
    LibraryGridMetrics metrics,
  ) {
    final cardWidth = metrics.viewportWidth < 400 ? 252.0 : 300.0;
    return Padding(
      padding: EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding:
                EdgeInsets.symmetric(horizontal: metrics.horizontalPadding),
            child: Text(
              loc?.collections ?? 'Collections',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(
                horizontal: metrics.horizontalPadding,
              ),
              itemCount: folders.length,
              separatorBuilder: (_, __) => SizedBox(width: metrics.spacing),
              itemBuilder: (context, index) {
                final folder = folders[index];
                return SizedBox(
                  width: cardWidth,
                  child: _CollectionCard(
                    folder: folder,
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
                      if (mounted) {
                        _pagingController.refresh();
                        _refreshFavoriteCount();
                      }
                    },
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

class _CollectionCard extends StatefulWidget {
  final Folder folder;
  final VoidCallback onTap;

  const _CollectionCard({required this.folder, required this.onTap});

  @override
  State<_CollectionCard> createState() => _CollectionCardState();
}

class _CollectionCardState extends State<_CollectionCard> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final active = _hovered || _focused;
    final radius = BorderRadius.circular(18);
    final cardColor = theme.cardTheme.color ??
        (isDark ? const Color(0xFF1C2029) : Colors.white);
    final borderColor = active
        ? theme.colorScheme.primary.withOpacity(0.55)
        : (isDark
            ? Colors.white.withOpacity(0.07)
            : Colors.black.withOpacity(0.06));
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, active ? -3 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: radius,
          color: cardColor,
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.28 : 0.08),
              blurRadius: active ? 22 : 10,
              offset: Offset(0, active ? 10 : 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              onFocusChange: (value) => setState(() => _focused = value),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 76,
                      child: BookCover(
                        imageUrl: widget.folder.image,
                        fallbackTitle: widget.folder.name,
                        fallbackIcon: Icons.collections_bookmark_rounded,
                        borderRadius: 9,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.folder.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Icon(
                                Icons.auto_stories_outlined,
                                size: 14,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  '${widget.folder.bookIds.length} items',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.colorScheme.primary
                                  .withOpacity(isDark ? 0.18 : 0.10),
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: theme.colorScheme.primary,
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
        ),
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

bool _isSpanish(BuildContext context) =>
    Localizations.localeOf(context).languageCode.toLowerCase() == 'es';

class _LibraryFilterPill extends StatefulWidget {
  final IconData icon;
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _LibraryFilterPill({
    super.key,
    required this.icon,
    required this.label,
    this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_LibraryFilterPill> createState() => _LibraryFilterPillState();
}

class _LibraryFilterPillState extends State<_LibraryFilterPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selected = widget.selected;
    final bg = selected
        ? theme.colorScheme.primary
        : (isDark
            ? Colors.white.withOpacity(_hovered ? 0.10 : 0.06)
            : Colors.black.withOpacity(_hovered ? 0.07 : 0.04));
    final fg = selected
        ? theme.colorScheme.onPrimary
        : (_hovered
            ? theme.colorScheme.onSurface
            : theme.colorScheme.onSurfaceVariant);
    final border = selected
        ? theme.colorScheme.primary
        : (isDark
            ? Colors.white.withOpacity(0.08)
            : Colors.black.withOpacity(0.07));
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: theme.colorScheme.primary.withOpacity(0.24),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.icon,
                  size: 16,
                  color: selected && widget.icon == Icons.favorite_rounded
                      ? const Color(0xFFFFD5DB)
                      : fg,
                ),
                const SizedBox(width: 7),
                Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fg,
                    letterSpacing: -0.1,
                  ),
                ),
                if (widget.count != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? theme.colorScheme.onPrimary.withOpacity(0.20)
                          : theme.colorScheme.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${widget.count}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                        color: selected
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

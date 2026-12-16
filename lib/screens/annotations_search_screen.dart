// Global offline search over all user's annotations (Etapa 7 / E7-T2):
// search by note/selected text/book title, filters by type/color/format/date/
// sync status, sort, pagination and direct jump to the book/page/CFI.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/screens/readingScreen.dart';
import 'package:jellybris/services/annotation_search.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/annotation_sync_status.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef AnnotationSearchOpenCallback = Future<void> Function(
  BookAnnotation annotation,
  String title,
  int? page,
  String? cfi,
);

class AnnotationsSearchScreen extends StatefulWidget {
  final BookAnnotationRepository? repository;
  final String? userId;
  final int pageSize;
  final AnnotationSearchOpenCallback? onOpenBook;

  const AnnotationsSearchScreen({
    super.key,
    this.repository,
    this.userId,
    this.pageSize = 40,
    this.onOpenBook,
  });

  @override
  State<AnnotationsSearchScreen> createState() =>
      _AnnotationsSearchScreenState();
}

class _AnnotationsSearchScreenState extends State<AnnotationsSearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  BookAnnotationRepository? _repository;
  String _userId = '';
  AnnotationSearchFilter _filter = const AnnotationSearchFilter();
  List<BookAnnotation> _items = const [];
  Map<String, String> _titles = const {};
  int _total = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    unawaited(_init());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      _repository = widget.repository ??
          (Isar.getInstance() != null
              ? BookAnnotationRepository(Isar.getInstance()!)
              : null);
      if (widget.userId?.trim().isNotEmpty ?? false) {
        _userId = widget.userId!.trim();
      }
      if (_userId.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        _userId =
            widget.userId?.trim() ?? prefs.getString('UserId')?.trim() ?? '';
      }
      if (_repository == null || _userId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'No hay una sesión local de Jellyfin disponible.';
        });
        return;
      }
      await _runSearch(reset: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 240 &&
        _hasMore &&
        !_loading &&
        !_loadingMore) {
      unawaited(_runSearch(reset: false));
    }
  }

  Future<void> _runSearch({required bool reset}) async {
    final repository = _repository;
    if (repository == null || _userId.isEmpty) return;
    final generation = ++_generation;
    if (reset) {
      if (mounted) {
        setState(() {
          _loading = true;
          _error = null;
        });
      }
    } else {
      if (mounted) setState(() => _loadingMore = true);
    }
    try {
      final offset = reset ? 0 : _items.length;
      final page = await repository.searchAnnotations(
        userId: _userId,
        filter: _filter,
        offset: offset,
        limit: widget.pageSize,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = reset ? page.items : [..._items, ...page.items];
        _total = page.total;
        _hasMore = page.hasMore;
        _titles = {..._titles, ...page.titles};
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = '$error';
      });
    }
  }

  void _onQueryChanged(String value) {
    _filter = _filter.copyWith(query: value);
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(_runSearch(reset: true));
    });
  }

  void _updateFilter(AnnotationSearchFilter filter) {
    setState(() => _filter = filter);
    unawaited(_runSearch(reset: true));
  }

  int get _activeFilterCount {
    var count = 0;
    if (_filter.kind != null) count++;
    if (_filter.color != null) count++;
    if (_filter.format != null) count++;
    if (_filter.updatedFrom != null || _filter.updatedBefore != null) count++;
    if (_filter.syncStatus != null) count++;
    return count;
  }

  String _titleFor(BookAnnotation annotation) =>
      _titles[annotation.itemId] ?? annotation.itemId;

  Future<void> _openAnnotation(BookAnnotation annotation) async {
    final title = _titleFor(annotation);
    final page = annotation.page > 0 ? annotation.page : null;
    final cfi =
        annotation.cfiStart.trim().isEmpty ? null : annotation.cfiStart.trim();
    if (widget.onOpenBook != null) {
      await widget.onOpenBook!(annotation, title, page, cfi);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReadingScreen(
          title: title,
          comicId: annotation.itemId,
          initialPage: page,
          initialCfi: cfi,
        ),
      ),
    );
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    DateTime localDate(DateTime utc) {
      final local = utc.toLocal();
      return DateTime(local.year, local.month, local.day);
    }

    final initial = _filter.updatedFrom != null && _filter.updatedBefore != null
        ? DateTimeRange(
            start: localDate(_filter.updatedFrom!),
            end: localDate(
                _filter.updatedBefore!.subtract(const Duration(days: 1))),
          )
        : null;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: initial,
    );
    if (range == null) return;
    final from =
        DateTime(range.start.year, range.start.month, range.start.day).toUtc();
    final before = DateTime(
      range.end.year,
      range.end.month,
      range.end.day,
    ).add(const Duration(days: 1)).toUtc();
    _updateFilter(_filter.copyWith(updatedFrom: from, updatedBefore: before));
  }

  String _dateFilterLabel() {
    if (_filter.updatedFrom == null && _filter.updatedBefore == null) {
      return 'Cualquier fecha';
    }
    String format(DateTime value) {
      final local = value.toLocal();
      String two(int n) => n.toString().padLeft(2, '0');
      return '${two(local.day)}/${two(local.month)}/${local.year}';
    }

    if (_filter.updatedFrom != null && _filter.updatedBefore != null) {
      final end = _filter.updatedBefore!.subtract(const Duration(days: 1));
      return '${format(_filter.updatedFrom!)} – ${format(end)}';
    }
    if (_filter.updatedFrom != null) {
      return 'Desde ${format(_filter.updatedFrom!)}';
    }
    return 'Hasta ${format(_filter.updatedBefore!.subtract(const Duration(days: 1)))}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Búsqueda global',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () => unawaited(_runSearch(reset: true)),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: TextField(
                  key: const Key('annotationSearchField'),
                  controller: _queryController,
                  onChanged: _onQueryChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar por nota, texto o título del libro',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _queryController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _queryController.clear();
                              _onQueryChanged('');
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      '$_total resultado${_total == 1 ? '' : 's'}',
                      key: const Key('annotationSearchCount'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    DropdownButton<AnnotationGlobalSort>(
                      key: const Key('annotationSearchSort'),
                      value: _filter.sort,
                      isDense: true,
                      underline: const SizedBox.shrink(),
                      style: theme.textTheme.bodySmall,
                      items: const [
                        DropdownMenuItem(
                          value: AnnotationGlobalSort.updatedNewest,
                          child: Text('Recientes primero'),
                        ),
                        DropdownMenuItem(
                          value: AnnotationGlobalSort.updatedOldest,
                          child: Text('Más antiguos primero'),
                        ),
                        DropdownMenuItem(
                          value: AnnotationGlobalSort.createdNewest,
                          child: Text('Creados recientemente'),
                        ),
                        DropdownMenuItem(
                          value: AnnotationGlobalSort.createdOldest,
                          child: Text('Creados primero'),
                        ),
                        DropdownMenuItem(
                          value: AnnotationGlobalSort.bookTitle,
                          child: Text('Título del libro (A-Z)'),
                        ),
                        DropdownMenuItem(
                          value: AnnotationGlobalSort.page,
                          child: Text('Página'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        _updateFilter(_filter.copyWith(sort: value));
                      },
                    ),
                  ],
                ),
              ),
              ExpansionTile(
                key: const Key('annotationSearchFilters'),
                tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                title: Text(
                  _activeFilterCount == 0
                      ? 'Filtros'
                      : 'Filtros ($_activeFilterCount activos)',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                trailing: const Icon(Icons.tune_rounded),
                children: [_buildFilters(theme)],
              ),
              const Divider(height: 1),
              Expanded(child: _buildResults(theme)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilters(ThemeData theme) {
    final filter = _filter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              key: const Key('annotationSearchKindAll'),
              label: const Text('Todos'),
              selected: filter.kind == null,
              onSelected: (_) =>
                  _updateFilter(filter.copyWith(clearKind: true)),
            ),
            ChoiceChip(
              key: const Key('annotationSearchKindHighlight'),
              label: const Text('Subrayados'),
              selected: filter.kind == AnnotationKind.highlight,
              onSelected: (_) => _updateFilter(
                  filter.copyWith(kind: AnnotationKind.highlight)),
            ),
            ChoiceChip(
              key: const Key('annotationSearchKindNote'),
              label: const Text('Notas'),
              selected: filter.kind == AnnotationKind.note,
              onSelected: (_) =>
                  _updateFilter(filter.copyWith(kind: AnnotationKind.note)),
            ),
            ChoiceChip(
              key: const Key('annotationSearchKindBookmark'),
              label: const Text('Marcadores'),
              selected: filter.kind == AnnotationKind.bookmark,
              onSelected: (_) =>
                  _updateFilter(filter.copyWith(kind: AnnotationKind.bookmark)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Todos los formatos'),
              selected: filter.format == null,
              onSelected: (_) =>
                  _updateFilter(filter.copyWith(clearFormat: true)),
            ),
            for (final format in const ['epub', 'pdf', 'cbz', 'cbr'])
              ChoiceChip(
                key: Key('annotationSearchFormat-$format'),
                label: Text(format.toUpperCase()),
                selected: filter.format == format,
                onSelected: (_) =>
                    _updateFilter(filter.copyWith(format: format)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            GestureDetector(
              onTap: () => _updateFilter(filter.copyWith(clearColor: true)),
              child: Chip(
                label: Text(filter.color == null
                    ? 'Todos los colores'
                    : 'Cualquier color'),
              ),
            ),
            for (final color in annotationSearchColors)
              Semantics(
                button: true,
                selected: filter.color == color,
                label: 'Filtrar por color',
                child: InkWell(
                  key: Key('annotationSearchColor-$color'),
                  customBorder: const CircleBorder(),
                  onTap: () => _updateFilter(
                    filter.copyWith(
                      color: filter.color == color ? null : color,
                      clearColor: filter.color == color,
                    ),
                  ),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Color(color),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: filter.color == color
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                        width: filter.color == color ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Cualquier estado'),
              selected: filter.syncStatus == null,
              onSelected: (_) =>
                  _updateFilter(filter.copyWith(clearSyncStatus: true)),
            ),
            for (final status in AnnotationSyncStatus.values)
              ChoiceChip(
                key: Key('annotationSearchSync-${status.name}'),
                label: Text(annotationSyncLabel(status)),
                selected: filter.syncStatus == status,
                onSelected: (_) =>
                    _updateFilter(filter.copyWith(syncStatus: status)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('annotationSearchDateRange'),
              onPressed: _pickDateRange,
              icon: const Icon(Icons.date_range_outlined, size: 18),
              label: Text(_dateFilterLabel()),
            ),
            if (filter.updatedFrom != null || filter.updatedBefore != null)
              TextButton(
                onPressed: () => _updateFilter(filter.copyWith(
                  clearUpdatedFrom: true,
                  clearUpdatedBefore: true,
                )),
                child: const Text('Quitar fecha'),
              ),
            if (_activeFilterCount > 0)
              TextButton.icon(
                key: const Key('annotationSearchClearFilters'),
                onPressed: () => _updateFilter(
                  AnnotationSearchFilter(
                    query: _filter.query,
                    sort: _filter.sort,
                  ),
                ),
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                label: const Text('Limpiar filtros'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildResults(ThemeData theme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: theme.colorScheme.error),
              const SizedBox(height: 10),
              Text('No se pudieron cargar las anotaciones.\n$_error',
                  textAlign: TextAlign.center),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () => unawaited(_runSearch(reset: true)),
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off_rounded,
                  size: 56, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 10),
              Text(
                _filter.hasActiveFilters
                    ? 'No hay anotaciones que coincidan con la búsqueda.'
                    : 'No hay anotaciones guardadas todavía.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              if (_filter.hasActiveFilters)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Prueba con otro texto o limpia los filtros.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      key: const Key('annotationSearchResults'),
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
      itemCount: _items.length + (_loadingMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index >= _items.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        return _buildResultCard(context, theme, _items[index]);
      },
    );
  }

  Widget _buildResultCard(
    BuildContext context,
    ThemeData theme,
    BookAnnotation annotation,
  ) {
    final status = annotationSyncStatus(annotation);
    final title = _titleFor(annotation);
    final location = annotation.page > 0
        ? 'Página ${annotation.page}'
        : (annotation.cfiStart.isNotEmpty
            ? 'CFI ${annotation.cfiStart}'
            : 'Sin localizador');
    final preview =
        annotation.note.isNotEmpty ? annotation.note : annotation.selectedText;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('annotationSearchTile-${annotation.id}'),
        onTap: () => unawaited(_openAnnotation(annotation)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 6,
                height: 58,
                decoration: BoxDecoration(
                  color: Color(annotation.color),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(_kindIcon(annotation.kind),
                            size: 17, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _kindLabel(annotation.kind),
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: theme.colorScheme.primary),
                        ),
                        Text(
                          location,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_syncIcon(status),
                                size: 13, color: _syncColor(status, theme)),
                            const SizedBox(width: 3),
                            Text(
                              annotationSyncLabel(status),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: _syncColor(status, theme),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        preview,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    if (annotation.selectedText.isNotEmpty &&
                        annotation.note.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        annotation.selectedText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 5),
                    Text(
                      _formatDateTime(annotation.updatedAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  static String _kindLabel(AnnotationKind kind) {
    switch (kind) {
      case AnnotationKind.highlight:
        return 'Subrayado';
      case AnnotationKind.note:
        return 'Nota';
      case AnnotationKind.bookmark:
        return 'Marcador';
    }
  }

  static IconData _kindIcon(AnnotationKind kind) {
    switch (kind) {
      case AnnotationKind.highlight:
        return Icons.border_color;
      case AnnotationKind.note:
        return Icons.edit_note;
      case AnnotationKind.bookmark:
        return Icons.bookmark;
    }
  }

  static IconData _syncIcon(AnnotationSyncStatus status) {
    switch (status) {
      case AnnotationSyncStatus.local:
        return Icons.cloud_off_outlined;
      case AnnotationSyncStatus.pending:
        return Icons.cloud_upload_outlined;
      case AnnotationSyncStatus.synced:
        return Icons.cloud_done_outlined;
      case AnnotationSyncStatus.conflict:
        return Icons.sync_problem_outlined;
    }
  }

  static Color _syncColor(AnnotationSyncStatus status, ThemeData theme) {
    switch (status) {
      case AnnotationSyncStatus.local:
        return theme.colorScheme.onSurfaceVariant;
      case AnnotationSyncStatus.pending:
        return Colors.orange.shade700;
      case AnnotationSyncStatus.synced:
        return Colors.green.shade700;
      case AnnotationSyncStatus.conflict:
        return theme.colorScheme.error;
    }
  }

  static String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    String two(int part) => part.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}

final List<int> annotationSearchColors = <int>{
  ...kAnnotationColors,
}.toList(growable: false);

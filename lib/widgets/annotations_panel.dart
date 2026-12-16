// Shared adaptive annotations panel (E3-T2 / E5-T6).
//
// Desktop/wide layouts show it as a side panel inside the reader; narrow
// layouts open it as a bottom sheet via [showAnnotationsBottomSheet].
// Includes type/color filters, sync status, jump, edit and delete actions.

import 'package:flutter/material.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/screens/annotation_conflicts_screen.dart';
import 'package:jellybris/screens/annotations_search_screen.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/utils/annotation_sync_status.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:jellybris/widgets/annotation_sync_banner.dart';

/// Width threshold used to decide between the desktop side panel and the
/// mobile bottom sheet.
const double wideAnnotationsLayoutBreakpoint = 840;

bool isWideAnnotationsLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideAnnotationsLayoutBreakpoint;

enum _TypeFilter { all, bookmark, note, highlight }

class AnnotationsPanel extends StatefulWidget {
  final List<BookAnnotation> annotations;
  final bool showPage;
  final bool sortByPage;
  final VoidCallback? onClose;
  final ValueChanged<BookAnnotation> onJump;
  final ValueChanged<BookAnnotation> onEdit;
  final ValueChanged<BookAnnotation> onDelete;
  final AnnotationSyncController? syncController;

  const AnnotationsPanel({
    super.key,
    required this.annotations,
    required this.onJump,
    required this.onEdit,
    required this.onDelete,
    this.showPage = true,
    this.sortByPage = true,
    this.onClose,
    this.syncController,
  });

  @override
  State<AnnotationsPanel> createState() => _AnnotationsPanelState();
}

class _AnnotationsPanelState extends State<AnnotationsPanel> {
  late List<BookAnnotation> _annotations;
  _TypeFilter _typeFilter = _TypeFilter.all;
  int? _colorFilter;

  @override
  void initState() {
    super.initState();
    _annotations = List<BookAnnotation>.of(widget.annotations);
  }

  @override
  void didUpdateWidget(covariant AnnotationsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _annotations = List<BookAnnotation>.of(widget.annotations);
  }

  List<BookAnnotation> get _filtered {
    final result = _annotations.where((annotation) {
      if (annotation.isDeleted) return false;
      switch (_typeFilter) {
        case _TypeFilter.all:
          break;
        case _TypeFilter.bookmark:
          if (annotation.kind != AnnotationKind.bookmark) return false;
          break;
        case _TypeFilter.note:
          if (annotation.kind != AnnotationKind.note) return false;
          break;
        case _TypeFilter.highlight:
          if (annotation.kind != AnnotationKind.highlight) return false;
          break;
      }
      if (_colorFilter != null && annotation.color != _colorFilter) {
        return false;
      }
      return true;
    }).toList();
    result.sort((a, b) {
      if (widget.sortByPage) {
        final pageCompare = a.page.compareTo(b.page);
        if (pageCompare != 0) return pageCompare;
      }
      return a.createdAt.compareTo(b.createdAt);
    });
    return result;
  }

  String _kindLabel(BookAnnotation annotation) {
    switch (annotation.kind) {
      case AnnotationKind.bookmark:
        return 'Marcador';
      case AnnotationKind.note:
        return annotation.rects.isNotEmpty ? 'Nota en zona' : 'Nota';
      case AnnotationKind.highlight:
        return annotation.rects.isNotEmpty ? 'Zona resaltada' : 'Subrayado';
    }
  }

  IconData _kindIcon(BookAnnotation annotation) {
    switch (annotation.kind) {
      case AnnotationKind.bookmark:
        return Icons.bookmark;
      case AnnotationKind.note:
        return annotation.rects.isNotEmpty
            ? Icons.sticky_note_2
            : Icons.edit_note;
      case AnnotationKind.highlight:
        return annotation.rects.isNotEmpty
            ? Icons.crop_free
            : Icons.border_color;
    }
  }

  IconData _syncIcon(AnnotationSyncStatus status) {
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

  Color _syncColor(AnnotationSyncStatus status, ThemeData theme) {
    switch (status) {
      case AnnotationSyncStatus.local:
        return theme.colorScheme.onSurfaceVariant;
      case AnnotationSyncStatus.pending:
        return Colors.orange;
      case AnnotationSyncStatus.synced:
        return Colors.green;
      case AnnotationSyncStatus.conflict:
        return theme.colorScheme.error;
    }
  }

  Future<void> _delete(BookAnnotation annotation) async {
    setState(() => _annotations.removeWhere((a) => a.id == annotation.id));
    widget.onDelete(annotation);
  }

  String _titleFor(BookAnnotation annotation) {
    final kind = _kindLabel(annotation);
    if (widget.showPage && annotation.page > 0) {
      return 'Página ${annotation.page} · $kind';
    }
    return kind;
  }

  Widget _buildFilters(ThemeData theme) {
    final colorOptions = <int>{
      ...kAnnotationColors,
      for (final annotation in _annotations) annotation.color,
    }.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _TypeChip(
                label: 'Todos',
                selected: _typeFilter == _TypeFilter.all,
                onSelected: () => setState(() => _typeFilter = _TypeFilter.all),
              ),
              _TypeChip(
                label: 'Marcadores',
                selected: _typeFilter == _TypeFilter.bookmark,
                onSelected: () =>
                    setState(() => _typeFilter = _TypeFilter.bookmark),
              ),
              _TypeChip(
                label: 'Notas',
                selected: _typeFilter == _TypeFilter.note,
                onSelected: () =>
                    setState(() => _typeFilter = _TypeFilter.note),
              ),
              _TypeChip(
                label: 'Resaltados',
                selected: _typeFilter == _TypeFilter.highlight,
                onSelected: () =>
                    setState(() => _typeFilter = _TypeFilter.highlight),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _colorFilter = null),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _colorFilter == null
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: Text('Todos los colores',
                    style: theme.textTheme.labelSmall),
              ),
            ),
            for (final color in colorOptions)
              Semantics(
                button: true,
                selected: _colorFilter == color,
                label: 'Filtrar por color',
                child: InkWell(
                  key: Key('annotationFilterColor-$color'),
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() {
                    _colorFilter = _colorFilter == color ? null : color;
                  }),
                  child: Container(
                    width: 26,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: Color(color),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _colorFilter == color
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                        width: _colorFilter == color ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filtered;
    return Material(
      color: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 4, 6),
            child: Row(
              children: [
                Icon(Icons.bookmarks_outlined,
                    color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Anotaciones (${_annotations.length})',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  key: const Key('annotationsSearchButton'),
                  tooltip: 'Buscar anotaciones',
                  icon: const Icon(Icons.search),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AnnotationsSearchScreen(),
                    ),
                  ),
                ),
                const AnnotationConflictsIconButton(),
                if (widget.onClose != null)
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: widget.onClose,
                  ),
              ],
            ),
          ),
          AnnotationSyncBanner(
            controller:
                widget.syncController ?? AnnotationSyncController.instance,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _buildFilters(theme),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Text(
              '${filtered.length} de ${_annotations.length}',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _annotations.isEmpty
                            ? 'Sin anotaciones todavía.\nSelecciona texto o usa los botones de anotación del lector.'
                            : 'Ninguna anotación coincide con los filtros.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final annotation = filtered[index];
                      final status = annotationSyncStatus(annotation);
                      final syncColor = _syncColor(status, theme);
                      final subtitle = annotation.note.isNotEmpty
                          ? annotation.note
                          : annotation.selectedText;
                      return InkWell(
                        key: Key('annotationTile-${annotation.id}'),
                        onTap: () => widget.onJump(annotation),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  _kindIcon(annotation),
                                  color: Color(annotation.color),
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _titleFor(annotation),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w600),
                                    ),
                                    if (subtitle.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitle,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 5),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(_syncIcon(status),
                                            size: 14, color: syncColor),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            annotationSyncLabel(status),
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(color: syncColor),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Editar',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 20),
                                    onPressed: () => widget.onEdit(annotation),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20),
                                    onPressed: () => _delete(annotation),
                                  ),
                                ],
                              ),
                            ],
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

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// Opens the annotations panel as a bottom sheet for narrow/mobile layouts.
Future<void> showAnnotationsBottomSheet(
  BuildContext context, {
  required List<BookAnnotation> annotations,
  required bool showPage,
  required bool sortByPage,
  required ValueChanged<BookAnnotation> onJump,
  required ValueChanged<BookAnnotation> onEdit,
  required ValueChanged<BookAnnotation> onDelete,
  AnnotationSyncController? syncController,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.82,
      child: AnnotationsPanel(
        annotations: annotations,
        showPage: showPage,
        sortByPage: sortByPage,
        syncController: syncController,
        onClose: () => Navigator.of(sheetContext).pop(),
        onJump: (annotation) {
          Navigator.of(sheetContext).pop();
          onJump(annotation);
        },
        onEdit: (annotation) {
          Navigator.of(sheetContext).pop();
          onEdit(annotation);
        },
        onDelete: onDelete,
      ),
    ),
  );
}

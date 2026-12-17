// Annotation conflict center (Etapa 7 / E7-T1): lists pending annotation
// conflicts with side-by-side local/remote versions and explicit resolution
// actions that never lose content.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/annotation_conflict_repository.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/utils/item_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AnnotationConflictAction { keepLocal, keepRemote, keepBoth, markResolved }

typedef AnnotationConflictsLoader = Future<List<AnnotationConflict>> Function();
typedef AnnotationConflictResolveHandler = Future<void> Function(
  AnnotationConflict conflict,
  AnnotationConflictAction action,
);
typedef AnnotationConflictsRetry = Future<void> Function();

String annotationConflictKindLabel(AnnotationKind kind) {
  switch (kind) {
    case AnnotationKind.highlight:
      return 'Subrayado';
    case AnnotationKind.note:
      return 'Nota';
    case AnnotationKind.bookmark:
      return 'Marcador';
  }
}

IconData annotationConflictIcon(AnnotationKind kind) {
  switch (kind) {
    case AnnotationKind.highlight:
      return Icons.border_color;
    case AnnotationKind.note:
      return Icons.edit_note;
    case AnnotationKind.bookmark:
      return Icons.bookmark;
  }
}

/// Resolves the display title for an annotation conflict. Jellyfin library
/// entries use compact 32-hex ids while conflicts/annotations use canonical
/// dashed GUIDs, so both sides are compared in canonical form.
String resolveAnnotationConflictTitle(
  AnnotationConflict conflict, {
  String Function(String itemId)? titleResolver,
  required Map<String, String> titlesByCanonicalId,
}) {
  final custom = titleResolver?.call(conflict.itemId);
  if (custom != null && custom.trim().isNotEmpty) return custom;
  final canonical = canonicalItemId(conflict.itemId);
  final stored = titlesByCanonicalId[canonical] ??
      titlesByCanonicalId[conflict.itemId];
  if (stored != null && stored.trim().isNotEmpty) return stored;
  return conflict.itemId;
}

class AnnotationConflictsScreen extends StatefulWidget {
  final AnnotationConflictsLoader? conflictsLoader;
  final AnnotationConflictResolveHandler? onResolve;
  final AnnotationConflictsRetry? onRetry;
  final String Function(String itemId)? titleResolver;
  final String? userId;

  const AnnotationConflictsScreen({
    super.key,
    this.conflictsLoader,
    this.onResolve,
    this.onRetry,
    this.titleResolver,
    this.userId,
  });

  @override
  State<AnnotationConflictsScreen> createState() =>
      _AnnotationConflictsScreenState();
}

class _AnnotationConflictsScreenState extends State<AnnotationConflictsScreen> {
  List<AnnotationConflict> _conflicts = const [];
  final Map<String, String> _titles = <String, String>{};
  bool _loading = true;
  String? _error;
  String? _busyConflictId;

  Isar? _isar;
  String _userId = '';
  AnnotationConflictRepository? _conflictRepository;
  AnnotationConflictResolver? _resolver;
  AnnotationSyncController? _annotationSyncController;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _ensureDefaults() async {
    _isar ??= Isar.getInstance();
    if (widget.conflictsLoader != null && widget.onResolve != null) return;
    if (_isar == null) return;
    if (_userId.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      _userId =
          widget.userId?.trim() ?? prefs.getString('UserId')?.trim() ?? '';
    }
    _conflictRepository ??= AnnotationConflictRepository(_isar!);
    _resolver ??= AnnotationConflictResolver(
      conflicts: _conflictRepository!,
      annotations: BookAnnotationRepository(_isar!),
    );
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      await _ensureDefaults();
      final conflicts = widget.conflictsLoader != null
          ? await widget.conflictsLoader!()
          : (_isar != null && _userId.isNotEmpty && _conflictRepository != null
              ? await _conflictRepository!.listForUser(_userId)
              : <AnnotationConflict>[]);
      final titles = <String, String>{};
      if (_isar != null) {
        final entries = await _isar!.entrys.where().findAll();
        for (final entry in entries) {
          if (entry.title.trim().isNotEmpty) {
            titles[canonicalItemId(entry.id)] = entry.title;
            titles[entry.id] = entry.title;
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _conflicts = conflicts;
        _titles
          ..clear()
          ..addAll(titles);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _resolve(
    AnnotationConflict conflict,
    AnnotationConflictAction action,
  ) async {
    if (_busyConflictId != null) return;
    setState(() => _busyConflictId = conflict.id);
    try {
      if (widget.onResolve != null) {
        await widget.onResolve!(conflict, action);
      } else {
        await _ensureDefaults();
        final resolver = _resolver;
        if (resolver == null) {
          throw StateError('No hay base de datos local disponible.');
        }
        switch (action) {
          case AnnotationConflictAction.keepLocal:
            await resolver.keepLocal(conflict);
            break;
          case AnnotationConflictAction.keepRemote:
            await resolver.keepRemote(conflict);
            break;
          case AnnotationConflictAction.keepBoth:
            await resolver.keepBoth(conflict);
            break;
          case AnnotationConflictAction.markResolved:
            await resolver.markResolved(conflict);
            break;
        }
      }
      final retry = widget.onRetry ?? AnnotationSyncController.instance.retry;
      try {
        await retry();
      } catch (_) {
        // The resolution is already persisted locally; sync can be retried.
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Conflicto resuelto.')),
        );
      }
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo resolver el conflicto: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyConflictId = null);
    }
  }

  String _titleFor(AnnotationConflict conflict) {
    return resolveAnnotationConflictTitle(
      conflict,
      titleResolver: widget.titleResolver,
      titlesByCanonicalId: _titles,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sync_problem_outlined, size: 22),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'Conflictos de anotaciones',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (_conflicts.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                key: const Key('annotationConflictsCount'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_conflicts.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: _buildBody(context, theme),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ThemeData theme) {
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
              const SizedBox(height: 12),
              Text('No se pudieron cargar los conflictos.\n$_error',
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    if (_conflicts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.task_alt_rounded,
                  size: 56, color: theme.colorScheme.primary),
              const SizedBox(height: 12),
              Text(
                'No hay conflictos de anotaciones pendientes.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Las anotaciones locales y las del servidor están sincronizadas.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: _conflicts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) =>
          _buildConflictCard(context, theme, _conflicts[index]),
    );
  }

  Widget _buildConflictCard(
    BuildContext context,
    ThemeData theme,
    AnnotationConflict conflict,
  ) {
    final local = AnnotationConflictRepository.decodeAnnotation(
      conflict.localJson,
      fallbackUserId: conflict.userId,
    );
    final remote = AnnotationConflictRepository.decodeAnnotation(
      conflict.remoteJson,
      fallbackUserId: conflict.userId,
    );
    final busy = _busyConflictId == conflict.id;
    final bookTitle = _titleFor(conflict);
    final detected = _formatDateTime(conflict.detectedAt);
    return Card(
      key: Key('annotationConflictCard-${conflict.id}'),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.menu_book_outlined,
                    color: theme.colorScheme.primary, size: 21),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bookTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${annotationConflictKindLabel(local.kind)} · '
                        '${local.format.toUpperCase()} · $detected',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 620;
                final localCard = _buildVersionCard(
                  context,
                  theme,
                  label: 'Versión local',
                  annotation: local,
                  local: true,
                );
                final remoteCard = _buildVersionCard(
                  context,
                  theme,
                  label: 'Versión remota',
                  annotation: remote,
                  local: false,
                );
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: localCard),
                      const SizedBox(width: 12),
                      Expanded(child: remoteCard),
                    ],
                  );
                }
                return Column(
                  children: [
                    localCard,
                    const SizedBox(height: 10),
                    remoteCard,
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: Key('conflictKeepLocal-${conflict.id}'),
                  onPressed: busy
                      ? null
                      : () => _resolve(
                          conflict, AnnotationConflictAction.keepLocal),
                  icon: const Icon(Icons.phone_android_rounded, size: 17),
                  label: const Text('Conservar local'),
                ),
                FilledButton.tonalIcon(
                  key: Key('conflictKeepRemote-${conflict.id}'),
                  onPressed: busy
                      ? null
                      : () => _resolve(
                          conflict, AnnotationConflictAction.keepRemote),
                  icon: const Icon(Icons.cloud_done_outlined, size: 17),
                  label: const Text('Conservar remota'),
                ),
                OutlinedButton.icon(
                  key: Key('conflictKeepBoth-${conflict.id}'),
                  onPressed: busy
                      ? null
                      : () =>
                          _resolve(conflict, AnnotationConflictAction.keepBoth),
                  icon: const Icon(Icons.copy_all_outlined, size: 17),
                  label: const Text('Conservar ambas'),
                ),
                TextButton.icon(
                  key: Key('conflictMarkResolved-${conflict.id}'),
                  onPressed: busy
                      ? null
                      : () => _resolve(
                          conflict, AnnotationConflictAction.markResolved),
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: const Text('Marcar resuelto'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVersionCard(
    BuildContext context,
    ThemeData theme, {
    required String label,
    required BookAnnotation annotation,
    required bool local,
  }) {
    final deleted = annotation.isDeleted;
    final statusColor = local ? Colors.orange.shade700 : Colors.blue.shade700;
    final statusText = deleted
        ? 'Eliminada'
        : local
            ? 'Local · sin subir'
            : 'Servidor · revisión ${annotation.serverRevision}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                deleted
                    ? Icons.delete_outline
                    : annotationConflictIcon(annotation.kind),
                size: 18,
                color: statusColor,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: statusColor, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 8),
          _fieldRow(
              theme, 'Tipo', annotationConflictKindLabel(annotation.kind)),
          _fieldRow(
            theme,
            'Libro',
            annotation.itemId,
          ),
          _fieldRow(
            theme,
            'Ubicación',
            annotation.page > 0
                ? 'Página ${annotation.page}'
                : (annotation.cfiStart.isNotEmpty
                    ? 'CFI ${annotation.cfiStart}'
                    : 'Sin localizador'),
          ),
          _fieldRow(
            theme,
            'Fecha',
            _formatDateTime(annotation.updatedAt),
          ),
          if (!deleted && annotation.selectedText.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Texto seleccionado',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            SelectableText(
              annotation.selectedText,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (!deleted && annotation.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Nota',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            SelectableText(
              annotation.note,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (deleted ||
              (annotation.note.isEmpty && annotation.selectedText.isEmpty))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                deleted ? 'Anotación eliminada en esta versión.' : 'Sin texto.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fieldRow(ThemeData theme, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 62,
              child: Text(
                label,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: theme.textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );

  static String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    String two(int part) => part.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}

Future<int> loadAnnotationConflictCount({String? userId}) async {
  try {
    final isar = Isar.getInstance();
    if (isar == null) return 0;
    final prefs = await SharedPreferences.getInstance();
    final resolved = userId?.trim() ?? prefs.getString('UserId')?.trim() ?? '';
    if (resolved.isEmpty) return 0;
    return AnnotationConflictRepository(isar).countForUser(resolved);
  } catch (_) {
    // Databases opened before E7 or in tests without the conflict schema.
    return 0;
  }
}

class AnnotationConflictsIconButton extends StatefulWidget {
  final String? userId;

  const AnnotationConflictsIconButton({super.key, this.userId});

  @override
  State<AnnotationConflictsIconButton> createState() =>
      _AnnotationConflictsIconButtonState();
}

class _AnnotationConflictsIconButtonState
    extends State<AnnotationConflictsIconButton> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final count = await loadAnnotationConflictCount(userId: widget.userId);
    if (mounted) setState(() => _count = count);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('annotationConflictsButton'),
      tooltip: _count > 0
          ? 'Conflictos de anotaciones ($_count pendientes)'
          : 'Conflictos de anotaciones',
      onPressed: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AnnotationConflictsScreen(userId: widget.userId),
          ),
        );
        await _refresh();
      },
      icon: Badge.count(
        count: _count,
        isLabelVisible: _count > 0,
        child: const Icon(Icons.sync_problem_outlined),
      ),
    );
  }
}
